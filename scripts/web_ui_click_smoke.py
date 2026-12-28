#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Real-browser click regression for the zFileTunnel-LF Web console.

Requires an already running zft_server Web endpoint and Playwright + Edge
(or Chromium).  The test drives the real DOM with mouse clicks, keyboard
input and drag-free file chooser hooks:

  login page dialogs -> wrong password -> login -> theme -> About -> Clients
  -> new-folder prompt (cancel, empty validation, create) -> folder enter/back
  -> rename prompt -> file details + SHA-256 + Close -> upload (file input)
  -> search filter -> refresh -> delete confirm (cancel + confirm) -> download
  -> logout

It was added after v5.2.1 shipped with a P0 modal-footer regression:
buttons without an explicit onClick ("关闭", "知道了") called undefined
`b.onClick()` and showed a toast `b.onClick is not a function`.

Example:
    python scripts/web_ui_click_smoke.py --base=http://127.0.0.1:9898/ \
        --user=admin --password=TestPass1234
"""
import argparse
import hashlib
import os
import re
import sys
import tempfile
import time

from playwright.sync_api import sync_playwright, TimeoutError as PWTimeout


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="http://127.0.0.1:9898/")
    ap.add_argument("--user", default="admin")
    ap.add_argument("--password", default="TestPass1234")
    ap.add_argument("--edge", default=r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")
    ap.add_argument("--headless", action="store_true", default=True)
    ap.add_argument("--headed", action="store_true")
    args = ap.parse_args()

    checks = []

    def ok(name, cond, detail=""):
        if not cond:
            raise AssertionError("%s failed%s" % (name, (": " + detail) if detail else ""))
        checks.append(name)
        print("  [PASS] " + name + (("  " + detail) if detail else ""))

    upload_name = "ui-click-upload-测试.txt"
    upload_bytes = ("zft web ui click smoke " + time.strftime("%Y-%m-%d %H:%M:%S")).encode("utf-8")
    upload_path = os.path.join(tempfile.gettempdir(), "zft_web_ui_upload.txt")
    with open(upload_path, "wb") as f:
        f.write(upload_bytes)
    download_path = os.path.join(tempfile.gettempdir(), "zft_web_ui_download.bin")

    page_errors = []
    console_errors = []
    native_dialogs = []

    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=args.edge, headless=not args.headed)
        ctx = browser.new_context(viewport={"width": 1440, "height": 920}, accept_downloads=True)
        page = ctx.new_page()
        page.set_default_timeout(10000)
        page.on("pageerror", lambda e: page_errors.append(str(e)))
        page.on("console", lambda m: console_errors.append(m.text) if m.type == "error" else None)
        page.on("dialog", lambda d: (native_dialogs.append(d.message), d.dismiss()))

        def modal_visible():
            return page.eval_on_selector("#modalBackdrop", "el => !el.hidden")

        def toast_texts():
            return [t.strip() for t in page.locator("#toastWrap .toast").all_inner_texts() if t.strip()]

        def error_toasts():
            return [t.strip() for t in page.locator("#toastWrap .toast.error").all_inner_texts() if t.strip()]

        def click_modal_button(label):
            btn = page.locator("#modalFoot button").filter(has_text=label)
            btn.wait_for(state="visible", timeout=5000)
            btn.click()

        def close_modal_and_check(label, name):
            before = len(error_toasts())
            click_modal_button(label)
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            page.wait_for_timeout(250)
            after = len(error_toasts())
            ok(name + "_closed", not modal_visible())
            ok(name + "_no_error_toast", after == before and not error_toasts(), str(error_toasts()))

        try:
            # ---------------------------------------------------------------
            # Login page + dialogs
            # ---------------------------------------------------------------
            page.goto(args.base, wait_until="networkidle")
            page.wait_for_selector("#loginView:not([hidden])", timeout=10000)
            ok("login_view_visible", page.locator("#loginView").is_visible())

            # password visibility button
            page.fill("#loginPassword", "x")
            page.click("#togglePassword")
            ok("password_toggle_show", page.get_attribute("#loginPassword", "type") == "text")
            page.click("#togglePassword")
            ok("password_toggle_hide", page.get_attribute("#loginPassword", "type") == "password")

            # Download clients dialog on login page (hard-coded "关闭" button)
            page.click("#loginClientsBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.wait_for_timeout(500)
            ok("login_clients_modal_open", page.inner_text("#modalTitle") == "下载桌面客户端")
            close_modal_and_check("关闭", "login_clients_modal")

            # wrong password stays on login page with inline Chinese error
            page.fill("#loginUser", args.user)
            page.fill("#loginPassword", "definitely-wrong-password")
            page.click("#loginSubmit")
            page.wait_for_selector("#loginError:not(:empty)", timeout=15000)
            ok("wrong_password_inline_error", page.locator("#loginView").is_visible() and len(page.inner_text("#loginError").strip()) > 0,
               page.inner_text("#loginError").strip()[:60])

            # correct login
            page.fill("#loginPassword", args.password)
            page.click("#loginSubmit")
            page.wait_for_selector("#appView:not([hidden])", timeout=15000)
            page.wait_for_selector("#listLoading[hidden]", state="attached", timeout=10000)
            ok("login_success_app_visible", page.locator("#appView").is_visible())

            # theme toggle
            before_theme = page.get_attribute("html", "data-theme")
            page.click("#themeAppBtn")
            after_theme = page.get_attribute("html", "data-theme")
            ok("theme_toggle", before_theme != after_theme, "%s -> %s" % (before_theme, after_theme))
            page.click("#themeAppBtn")

            # About + clients dialogs logged in
            page.click("#sideInfoBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            ok("about_modal_open", page.inner_text("#modalTitle") == "关于 zFileTunnel-LF")
            close_modal_and_check("知道了", "side_about_modal")

            # About via footer link + modal X (close icon) button
            page.click("#aboutBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.click("#modalCloseBtn")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            ok("about_footer_link_and_modal_x_close", not modal_visible())
            page.wait_for_timeout(200)
            ok("modal_x_no_error_toast", not error_toasts(), str(error_toasts()))

            page.click("#quickClientsBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.wait_for_timeout(400)
            close_modal_and_check("关闭", "quick_clients_modal")

            page.click("#sideClientsBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.wait_for_timeout(400)
            close_modal_and_check("关闭", "side_clients_modal")

            # ---------------------------------------------------------------
            # New folder: cancel, empty validation, create
            # ---------------------------------------------------------------
            page.click("#newFolderBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            ok("new_folder_modal_open", page.inner_text("#modalTitle") == "新建文件夹")
            click_modal_button("取消")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            ok("new_folder_cancel_closed", not modal_visible())
            ok("new_folder_cancel_not_created", page.locator("#fileRows tr").filter(has_text="ui-click-folder").count() == 0)

            page.click("#newFolderBtn")
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            click_modal_button("创建")  # empty name: must stay open, no crash
            page.wait_for_timeout(200)
            ok("new_folder_empty_stays_open", modal_visible())

            page.fill("#modalBody input", "ui-click-folder")
            page.keyboard.press("Enter")  # Enter submits prompt dialog
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            page.locator("#fileRows tr", has_text="ui-click-folder").wait_for(state="visible", timeout=8000)
            ok("new_folder_created_by_enter", True)

            # enter folder via row action, then back via breadcrumb
            folder_row = page.locator("#fileRows tr").filter(has_text="ui-click-folder")
            folder_row.locator('button[aria-label="进入文件夹"]').click()
            page.locator("#breadcrumbs button", has_text="ui-click-folder").wait_for(state="visible", timeout=8000)
            page.wait_for_selector("#listLoading[hidden]", state="attached", timeout=8000)
            ok("enter_folder", page.locator("#emptyState").is_visible())
            page.locator('#breadcrumbs button').filter(has_text="根目录").click()
            page.locator("#breadcrumbs button", has_text="ui-click-folder").wait_for(state="detached", timeout=8000)
            page.wait_for_selector("#listLoading[hidden]", state="attached", timeout=8000)
            ok("breadcrumb_back_root", page.locator("#fileRows tr").filter(has_text="ui-click-folder").count() == 1)

            # rename prompt: cancel first, then save
            folder_row = page.locator("#fileRows tr").filter(has_text="ui-click-folder")
            folder_row.locator('button[aria-label="重命名"]').click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            ok("rename_prefill", page.input_value("#modalBody input") == "ui-click-folder")
            click_modal_button("取消")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            ok("rename_cancel_keeps_name", page.locator("#fileRows tr").filter(has_text="ui-click-folder").count() == 1)

            folder_row = page.locator("#fileRows tr").filter(has_text="ui-click-folder")
            folder_row.locator('button[aria-label="重命名"]').click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.fill("#modalBody input", "ui-click-folder-renamed")
            click_modal_button("保存")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            page.locator("#fileRows tr", has_text="ui-click-folder-renamed").wait_for(state="visible", timeout=8000)
            names_after_rename = page.locator("#fileRows .name-text").all_inner_texts()
            ok("rename_saved", "ui-click-folder-renamed" in names_after_rename and "ui-click-folder" not in names_after_rename, str(names_after_rename))

            # ---------------------------------------------------------------
            # Upload via hidden file input (real click on upload button opens
            # chooser; Playwright fills the chooser through the input event)
            # ---------------------------------------------------------------
            page.set_input_files("#fileInput", upload_path)
            page.locator("#fileRows tr", has_text="zft_web_ui_upload.txt").wait_for(state="visible", timeout=15000)
            page.wait_for_timeout(500)
            ok("upload_appears", page.locator("#fileRows tr").filter(has_text="zft_web_ui_upload.txt").count() == 1)
            ok("upload_toast_success", any("上传完成" in t for t in toast_texts()), str(toast_texts()))

            # file details modal + Close button (another hard-coded "关闭")
            file_row = page.locator("#fileRows tr").filter(has_text="zft_web_ui_upload.txt")
            file_row.locator('button[aria-label="查看详情与 SHA-256"]').click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.wait_for_selector("#modalBody code", timeout=10000)
            deadline = time.time() + 10
            while time.time() < deadline:
                txt = page.inner_text("#modalBody code").strip()
                if re.fullmatch(r"[0-9a-f]{64}", txt):
                    break
                page.wait_for_timeout(150)
            else:
                raise AssertionError("SHA-256 did not finish computing")
            hash_text = page.inner_text("#modalBody code").strip()
            ok("file_details_sha256", hash_text == hashlib.sha256(upload_bytes).hexdigest(), hash_text[:16] + "…")
            # click copy SHA-256 (clipboard may be restricted in headless, should not throw)
            page.locator("#modalFoot button").filter(has_text="复制 SHA-256").click()
            page.wait_for_timeout(300)
            ok("copy_sha_no_error_toast", not error_toasts(), str(error_toasts()))
            close_modal_and_check("关闭", "file_details_modal")

            # open by clicking the file name too
            page.locator("#fileRows tr").filter(has_text="zft_web_ui_upload.txt").locator("button.name-main").click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            page.wait_for_timeout(500)
            page.keyboard.press("Escape")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            ok("file_details_escape_close", not modal_visible())

            # search filter + refresh button
            page.fill("#searchInput", "zft_web_ui_upload")
            page.wait_for_timeout(200)
            ok("search_filter", page.locator("#fileRows tr").count() == 1)
            page.fill("#searchInput", "")
            page.wait_for_timeout(200)
            page.click("#refreshBtn")
            page.wait_for_selector("#listLoading[hidden]", state="attached", timeout=8000)
            ok("refresh_button", page.locator("#fileRows tr").filter(has_text="zft_web_ui_upload.txt").count() == 1)

            # download via row button (blob download + toast)
            with page.expect_download(timeout=15000) as dl_info:
                page.locator("#fileRows tr").filter(has_text="zft_web_ui_upload.txt").locator('button[aria-label="下载"]').click()
            download = dl_info.value
            download.save_as(download_path)
            with open(download_path, "rb") as f:
                dl_bytes = f.read()
            ok("download_click_content", dl_bytes == upload_bytes, "suggested=" + download.suggested_filename)
            page.wait_for_timeout(500)
            ok("download_toast_success", any("下载完成" in t for t in toast_texts()), str(toast_texts()))

            # delete confirm: cancel first, then confirm
            row = page.locator("#fileRows tr").filter(has_text="ui-click-folder-renamed")
            row.locator('button[aria-label="删除"]').click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            ok("delete_modal_open", page.inner_text("#modalTitle") == "删除文件夹")
            click_modal_button("取消")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            page.wait_for_timeout(200)
            ok("delete_cancel_keeps_folder", page.locator("#fileRows tr").filter(has_text="ui-click-folder-renamed").count() == 1)

            page.locator("#fileRows tr").filter(has_text="ui-click-folder-renamed").locator('button[aria-label="删除"]').click()
            page.wait_for_selector("#modalBackdrop:not([hidden])", timeout=5000)
            click_modal_button("确认删除")
            page.wait_for_selector("#modalBackdrop[hidden]", state="attached", timeout=5000)
            page.locator("#fileRows tr", has_text="ui-click-folder-renamed").wait_for(state="detached", timeout=8000)
            ok("delete_confirm_removes_folder", True)

            # transfer dock toggle if visible (upload/download produced toasts, dock visible only during transfer;
            # it is okay if already hidden -> exercise collapse button when present)
            if page.locator("#transferDock").is_visible():
                page.click("#dockToggleBtn")
                ok("transfer_dock_toggle", "collapsed" in (page.get_attribute("#transferDock", "class") or ""))

            # logout returns to login
            page.click("#logoutBtn")
            page.wait_for_selector("#loginView:not([hidden])", timeout=8000)
            ok("logout_returns_login", page.locator("#loginView").is_visible())

            # global invariants
            ok("no_page_errors", len(page_errors) == 0, str(page_errors))
            ok("no_unexpected_error_toasts", len(error_toasts()) == 0, str(error_toasts()))
            # console errors: ignore the expected 401 from probing an unauthenticated session on boot
            real_console = [x for x in console_errors if "401" not in x]
            ok("no_console_errors_except_expected_401", len(real_console) == 0, str(real_console))
            ok("no_native_dialogs", len(native_dialogs) == 0, str(native_dialogs))
        finally:
            try:
                browser.close()
            except Exception:
                pass
            try:
                os.remove(upload_path)
            except OSError:
                pass
            try:
                os.remove(download_path)
            except OSError:
                pass

    print("WEB_UI_CLICK_SMOKE_OK pass=%d fail=0" % len(checks))


if __name__ == "__main__":
    try:
        main()
    except (AssertionError, PWTimeout) as e:
        print("WEB_UI_CLICK_SMOKE_FAIL:", e)
        sys.exit(1)
