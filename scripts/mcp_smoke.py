#!/usr/bin/env python3
"""End-to-end smoke test for zFileTunnel-LF MCP server (HTTP + stdio).

Usage:
  python scripts/mcp_smoke.py --binary-dir Binary [--workdir <dir>] [--keep]
"""
import argparse
import hashlib
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path

PASS = 0
FAIL = 0


def check(name: str, ok: bool, detail: str = "") -> bool:
    global PASS, FAIL
    if ok:
        PASS += 1
        print(f"PASS  {name}")
    else:
        FAIL += 1
        print(f"FAIL  {name}" + (f"  [{detail}]" if detail else ""))
    return ok


def free_port() -> int:
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


def wait_port(port: int, timeout: float = 15.0) -> bool:
    end = time.time() + timeout
    while time.time() < end:
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.5):
                return True
        except OSError:
            time.sleep(0.15)
    return False


def http_post(url: str, payload, token=None, timeout=30.0):
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(url, data=data, method="POST")
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw = r.read()
            return r.status, (json.loads(raw.decode("utf-8")) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read()
        body = None
        try:
            body = json.loads(raw.decode("utf-8")) if raw else None
        except Exception:
            body = raw.decode("utf-8", "replace")
        return e.code, body


def http_get(url: str, timeout=10.0):
    try:
        with urllib.request.urlopen(url, timeout=timeout) as r:
            raw = r.read()
            return r.status, (json.loads(raw.decode("utf-8")) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, None


def call_tool(url: str, token, name: str, args=None, rid=100):
    status, body = http_post(url, {
        "jsonrpc": "2.0", "id": rid, "method": "tools/call",
        "params": {"name": name, "arguments": args or {}},
    }, token)
    if status != 200 or not isinstance(body, dict) or "result" not in body:
        return status, body, None, True
    res = body["result"]
    text = ""
    for item in res.get("content", []):
        if item.get("type") == "text":
            text += item.get("text", "")
    parsed = None
    try:
        parsed = json.loads(text)
    except Exception:
        parsed = None
    return status, body, parsed, bool(res.get("isError"))


def stop_proc(proc):
    if proc is None:
        return
    try:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
    except Exception:
        pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--binary-dir", default=str(Path(__file__).resolve().parent.parent / "Binary"))
    ap.add_argument("--workdir", default="")
    ap.add_argument("--keep", action="store_true")
    args = ap.parse_args()

    bdir = Path(args.binary_dir).resolve()
    server_exe = str(bdir / ("zft_server.exe" if os.name == "nt" else "zft_server"))
    mcp_exe = str(bdir / ("zft_mcp.exe" if os.name == "nt" else "zft_mcp"))
    for exe in (server_exe, mcp_exe):
        if not os.path.exists(exe):
            print(f"missing binary: {exe}")
            return 2

    work = Path(args.workdir).resolve() if args.workdir else Path(tempfile.mkdtemp(prefix="zft_mcp_smoke_"))
    work.mkdir(parents=True, exist_ok=True)
    root = work / "server_root"
    local = work / "local"
    (root / "docs").mkdir(parents=True, exist_ok=True)
    local.mkdir(parents=True, exist_ok=True)
    (root / "docs" / "readme.txt").write_text("zFileTunnel MCP smoke readme\n", encoding="utf-8")
    pwd_file = work / "pwd.txt"
    pwd_file.write_text("mcp-demo-pass\n", encoding="utf-8")
    password = "mcp-demo-pass"
    token = "mcp-smoke-token-2026"

    server_port = free_port()
    server_log = open(work / "server.log", "wb")
    server = subprocess.Popen([
        server_exe, f"--root={root}", f"--listen=127.0.0.1:{server_port}", "--no-web",
        f"--password={password}", "--chunk=64K", "--app=zFileTunnel",
    ], cwd=str(work), stdout=server_log, stderr=server_log)

    http_port = free_port()
    http_log = open(work / "mcp_http.log", "wb")
    http_proc = None
    http_proc2 = None
    stdio_proc = None

    try:
        if not check("server listening", wait_port(server_port), str(server_port)):
            return 1

        # ---- HTTP transport ----
        http_proc = subprocess.Popen([
            mcp_exe, f"--endpoint=127.0.0.1:{server_port}", "--user=ops",
            f"--password-file={pwd_file}", f"--local-root={local}", "--transport=http",
            f"--http=127.0.0.1:{http_port}", "--http-path=/mcp", f"--token={token}",
            "--run-ms=120000",
        ], cwd=str(work), stdout=subprocess.PIPE, stderr=http_log)
        if not check("mcp http listening", wait_port(http_port), str(http_port)):
            return 1
        url = f"http://127.0.0.1:{http_port}/mcp"

        status, health = http_get(f"http://127.0.0.1:{http_port}/health")
        check("GET /health", status == 200 and isinstance(health, dict) and health.get("ok") is True
              and health.get("authRequired") is True and health.get("tools") == 14, f"{status} {health}")

        status, body = http_post(url, {"jsonrpc": "2.0", "id": 1, "method": "ping"})
        check("HTTP auth rejects missing token", status == 401, f"{status} {body}")

        status, init = http_post(url, {
            "jsonrpc": "2.0", "id": 1, "method": "initialize",
            "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                       "clientInfo": {"name": "mcp_smoke", "version": "1.0"}},
        }, token)
        res = (init or {}).get("result", {})
        check("initialize", status == 200 and res.get("protocolVersion") == "2025-06-18"
              and res.get("serverInfo", {}).get("name") == "zfiletunnel-mcp"
              and "tools" in res.get("capabilities", {}), f"{status} {init}")

        status, notif = http_post(url, {"jsonrpc": "2.0", "method": "notifications/initialized"}, token)
        check("notifications/initialized -> 202", status == 202 and notif is None, f"{status} {notif}")

        status, tl = http_post(url, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"}, token)
        names = [t["name"] for t in (tl or {}).get("result", {}).get("tools", [])]
        expected = ["zft_ping", "zft_list", "zft_stat", "zft_hash", "zft_mkdir",
                    "zft_rename", "zft_remove", "zft_upload", "zft_download",
                    "zft_upload_tree", "zft_download_tree", "zft_read_text",
                    "zft_write_text", "zft_search"]
        check("tools/list exposes 14 tools", status == 200 and names == expected, str(names))
        check("tools/list has schemas", all("inputSchema" in t and t["inputSchema"].get("type") == "object"
              for t in (tl or {}).get("result", {}).get("tools", [])), "")

        st, body = http_post(url, {"jsonrpc": "2.0", "id": 3, "method": "no/such"}, token)
        check("unknown method -> -32601", st == 200 and (body or {}).get("error", {}).get("code") == -32601, str(body))

        st, body, parsed, is_err = call_tool(url, token, "zft_ping")
        check("zft_ping", st == 200 and not is_err and parsed and parsed.get("ok") is True
              and parsed.get("user") == "ops", f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_list", {"path": "docs"})
        entries = {e["name"]: e for e in (parsed or {}).get("entries", [])} if parsed else {}
        check("zft_list docs", st == 200 and not is_err and "readme.txt" in entries
              and entries["readme.txt"].get("isDir") is False, f"{body}")

        # upload a binary file with a Chinese file name
        local_file = local / "上传 测试.bin"
        payload = bytes((i * 37 + (i >> 8)) & 0xFF for i in range(180000))
        local_file.write_bytes(payload)
        sha_local = hashlib.sha256(payload).hexdigest()
        st, body, parsed, is_err = call_tool(url, token, "zft_upload",
                                              {"localPath": "上传 测试.bin", "remotePath": "docs/上传 测试.bin"})
        check("zft_upload (Chinese name, 180KB)", st == 200 and not is_err and parsed
              and parsed.get("size") == len(payload), f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_hash", {"path": "docs/上传 测试.bin"})
        check("zft_hash matches local sha256", st == 200 and not is_err and parsed
              and parsed.get("sha256") == sha_local and parsed.get("size") == len(payload), f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_stat", {"path": "docs/上传 测试.bin"})
        check("zft_stat", st == 200 and not is_err and parsed
              and parsed.get("isDir") is False and parsed.get("size") == len(payload), f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_download",
                                              {"remotePath": "docs/上传 测试.bin", "localPath": "out/downloaded.bin"})
        out_file = local / "out" / "downloaded.bin"
        ok_dl = st == 200 and not is_err and out_file.exists() and out_file.read_bytes() == payload
        check("zft_download roundtrip bytes", ok_dl, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_download",
                                              {"remotePath": "docs/上传 测试.bin", "localPath": "out/downloaded.bin",
                                               "overwrite": False})
        check("zft_download overwrite=false rejects", st == 200 and is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_upload",
                                              {"localPath": "../escape.txt", "remotePath": "docs/escape.txt"})
        check("upload local-root escape rejected", st == 200 and is_err and parsed is None
              and "local-root" in str(body), f"{body}")

        # ---- v4 extended tools: text, tree transfer, recursive search ----
        note_text = "第一行：来自 MCP 的中文内容\nsecond line\n"
        st, body, parsed, is_err = call_tool(url, token, "zft_write_text",
                                              {"path": "docs/notes 中文.txt", "content": note_text})
        check("zft_write_text (UTF-8)", st == 200 and not is_err and parsed
              and parsed.get("bytes") == len(note_text.encode("utf-8")), f"{body}")
        st, body, parsed, is_err = call_tool(url, token, "zft_read_text", {"path": "docs/notes 中文.txt"})
        check("zft_read_text (UTF-8 roundtrip)", st == 200 and not is_err and parsed
              and parsed.get("ok") is True and parsed.get("text") == note_text
              and parsed.get("truncated") is False, f"{body}")
        st, body, parsed, is_err = call_tool(url, token, "zft_read_text",
                                              {"path": "docs/notes 中文.txt", "maxBytes": 6})
        check("zft_read_text maxBytes truncates", st == 200 and not is_err and parsed
              and parsed.get("truncated") is True and parsed.get("bytesRead") == 6, f"{body}")

        tree_src = local / "tree_src"
        (tree_src / "sub").mkdir(parents=True, exist_ok=True)
        (tree_src / "a.txt").write_text("alpha-tree\n", encoding="utf-8")
        (tree_src / "sub" / "b 中文.txt").write_text("beta-tree-中文\n", encoding="utf-8")
        st, body, parsed, is_err = call_tool(url, token, "zft_upload_tree",
                                              {"localPath": "tree_src", "remotePath": "tree_dst"})
        tree_src_bytes = (tree_src / "a.txt").stat().st_size + (tree_src / "sub" / "b 中文.txt").stat().st_size
        check("zft_upload_tree", st == 200 and not is_err and parsed
              and parsed.get("files") == 2 and parsed.get("bytes") == tree_src_bytes, f"{body}")
        check("upload_tree server files", (root / "tree_dst" / "a.txt").exists()
              and (root / "tree_dst" / "sub" / "b 中文.txt").exists(), "")
        st, body, parsed, is_err = call_tool(url, token, "zft_download_tree",
                                              {"remotePath": "tree_dst", "localPath": "tree_out"})
        ok_tree = (st == 200 and not is_err and parsed and parsed.get("files") == 2
                   and (local / "tree_out" / "a.txt").read_text(encoding="utf-8") == "alpha-tree\n"
                   and (local / "tree_out" / "sub" / "b 中文.txt").read_text(encoding="utf-8") == "beta-tree-中文\n")
        check("zft_download_tree", ok_tree, f"{body}")
        st, body, parsed, is_err = call_tool(url, token, "zft_search",
                                              {"path": "", "pattern": "notes", "maxResults": 10})
        paths = [e.get("path") for e in (parsed or {}).get("entries", [])] if parsed else []
        check("zft_search finds written text", st == 200 and not is_err and "docs/notes 中文.txt" in paths, f"{body}")
        st, body, parsed, is_err = call_tool(url, token, "zft_search",
                                              {"path": "tree_dst", "pattern": "b 中文"})
        paths = [e.get("path") for e in (parsed or {}).get("entries", [])] if parsed else []
        check("zft_search recursive subdir", st == 200 and not is_err and "tree_dst/sub/b 中文.txt" in paths, f"{body}")
        st, body, parsed, is_err = call_tool(url, token, "zft_search", {"path": "", "maxResults": 2})
        check("zft_search maxResults", st == 200 and not is_err and parsed
              and len(parsed.get("entries", [])) == 2 and parsed.get("truncated") is True, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_mkdir", {"path": "mcp_dir"})
        check("zft_mkdir", st == 200 and not is_err and parsed and parsed.get("created") is True, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_list", {"path": ""})
        names_root = [e["name"] for e in (parsed or {}).get("entries", [])] if parsed else []
        check("root lists mcp_dir", "mcp_dir" in names_root and "docs" in names_root, str(names_root))

        st, body, parsed, is_err = call_tool(url, token, "zft_upload",
                                              {"localPath": "out/downloaded.bin", "remotePath": "mcp_dir/inner.bin"})
        check("zft_upload into new dir", st == 200 and not is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_rename",
                                              {"oldPath": "docs/上传 测试.bin", "newPath": "docs/改名 测试.bin"})
        check("zft_rename", st == 200 and not is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_hash", {"path": "docs/改名 测试.bin"})
        check("hash after rename", st == 200 and not is_err and parsed
              and parsed.get("sha256") == sha_local, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_remove", {"path": "mcp_dir"})
        check("non-recursive remove of non-empty dir fails", st == 200 and is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_remove", {"path": "mcp_dir", "recursive": True})
        check("zft_remove recursive", st == 200 and not is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "zft_list", {"path": ""})
        names_root = [e["name"] for e in (parsed or {}).get("entries", [])] if parsed else []
        check("mcp_dir removed", "mcp_dir" not in names_root, str(names_root))

        st, body, parsed, is_err = call_tool(url, token, "zft_remove", {"path": "docs/改名 测试.bin"})
        check("zft_remove file", st == 200 and not is_err, f"{body}")

        st, body, parsed, is_err = call_tool(url, token, "no_such_tool")
        check("unknown tool -> JSON-RPC -32602", st == 200 and (body or {}).get("error", {}).get("code") == -32602,
              str(body))

        # ---- read-only bridge ----
        ro_port = free_port()
        ro_log = open(work / "mcp_ro.log", "wb")
        http_proc2 = subprocess.Popen([
            mcp_exe, f"--endpoint=127.0.0.1:{server_port}", "--user=ops",
            f"--password-file={pwd_file}", f"--local-root={local}", "--transport=http",
            f"--http=127.0.0.1:{ro_port}", "--readonly", "--run-ms=120000",
        ], cwd=str(work), stdout=subprocess.PIPE, stderr=ro_log)
        check("readonly mcp http listening", wait_port(ro_port), str(ro_port))
        ro_url = f"http://127.0.0.1:{ro_port}/mcp"
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_list", {"path": "docs"})
        check("readonly allows zft_list", st == 200 and not is_err and parsed, f"{body}")
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_mkdir", {"path": "nope"})
        check("readonly blocks zft_mkdir", st == 200 and is_err and "read-only" in str(body), f"{body}")
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_download",
                                              {"remotePath": "docs/readme.txt", "localPath": "ro.txt"})
        check("readonly blocks zft_download", st == 200 and is_err and "read-only" in str(body), f"{body}")
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_read_text", {"path": "docs/readme.txt"})
        check("readonly allows zft_read_text", st == 200 and not is_err and parsed
              and "zFileTunnel MCP smoke readme" in parsed.get("text", ""), f"{body}")
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_write_text",
                                              {"path": "docs/nope.txt", "content": "x"})
        check("readonly blocks zft_write_text", st == 200 and is_err and "read-only" in str(body), f"{body}")
        st, body, parsed, is_err = call_tool(ro_url, None, "zft_upload_tree",
                                              {"localPath": "tree_src", "remotePath": "ro_tree"})
        check("readonly blocks zft_upload_tree", st == 200 and is_err and "read-only" in str(body), f"{body}")

        # ---- stdio transport ----
        stdio_log_path = work / "mcp_stdio.log"
        stdio_log = open(stdio_log_path, "wb")
        stdio_proc = subprocess.Popen([
            mcp_exe, f"--endpoint=127.0.0.1:{server_port}", "--user=ops",
            f"--password={password}", f"--local-root={local}", "--transport=stdio",
        ], cwd=str(work), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=stdio_log)

        def send(obj):
            line = json.dumps(obj, ensure_ascii=False).encode("utf-8") + b"\n"
            stdio_proc.stdin.write(line)
            stdio_proc.stdin.flush()

        def recv(timeout=30.0):
            # stdout is read line by line in a worker-free way using a pipe poll trick
            box = {}

            def reader():
                box["line"] = stdio_proc.stdout.readline()
            t = threading.Thread(target=reader, daemon=True)
            t.start()
            t.join(timeout)
            if "line" not in box:
                return None
            raw = box["line"]
            if not raw:
                return None
            return json.loads(raw.decode("utf-8"))

        send({"jsonrpc": "2.0", "id": "s1", "method": "initialize",
              "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                         "clientInfo": {"name": "mcp_smoke_stdio", "version": "1.0"}}})
        r = recv()
        check("stdio initialize", isinstance(r, dict) and r.get("id") == "s1"
              and r.get("result", {}).get("protocolVersion") == "2025-06-18", str(r))
        send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        send({"jsonrpc": "2.0", "id": "s2", "method": "tools/list"})
        r = recv()
        check("stdio notifications produce no reply; tools/list", isinstance(r, dict) and r.get("id") == "s2"
              and len(r.get("result", {}).get("tools", [])) == 14, str(r))
        send({"jsonrpc": "2.0", "id": "s3", "method": "tools/call",
              "params": {"name": "zft_list", "arguments": {"path": "docs"}}})
        r = recv()
        text = ""
        if isinstance(r, dict) and r.get("result"):
            text = "".join(c.get("text", "") for c in r["result"].get("content", []))
        ok_list = False
        try:
            ok_list = "readme.txt" in [e["name"] for e in json.loads(text).get("entries", [])]
        except Exception:
            pass
        check("stdio tools/call zft_list", ok_list, str(r))
        send({"jsonrpc": "2.0", "id": "s4", "method": "tools/call",
              "params": {"name": "zft_upload",
                         "arguments": {"localPath": "上传 测试.bin", "remotePath": "docs/stdio 上传.bin"}}})
        r = recv()
        text = ""
        if isinstance(r, dict) and r.get("result"):
            text = "".join(c.get("text", "") for c in r["result"].get("content", []))
        ok_up = False
        try:
            ok_up = json.loads(text).get("ok") is True
        except Exception:
            pass
        check("stdio tools/call zft_upload (UTF-8)", ok_up, str(r))
        try:
            stdio_proc.stdin.close()
        except Exception:
            pass
        try:
            stdio_proc.wait(timeout=10)
            check("stdio exits on EOF", stdio_proc.returncode == 0, str(stdio_proc.returncode))
        except subprocess.TimeoutExpired:
            check("stdio exits on EOF", False, "timeout")
        stdio_log.close()
        err_text = stdio_log_path.read_text(encoding="utf-8", errors="replace")
        check("stdio diagnostics on stderr", "[ready]" in err_text and "[stopped]" in err_text, err_text[-300:])
        check("stdio uploaded file exists on server", (root / "docs" / "stdio 上传.bin").exists(), "")
    finally:
        stop_proc(http_proc)
        stop_proc(http_proc2)
        stop_proc(stdio_proc)
        stop_proc(server)
        for f in (server_log, http_log):
            try:
                f.close()
            except Exception:
                pass
        if not args.keep:
            shutil.rmtree(work, ignore_errors=True)

    if FAIL == 0:
        print(f"MCP_SMOKE_OK pass={PASS} fail={FAIL}")
        return 0
    print(f"MCP_SMOKE_FAIL pass={PASS} fail={FAIL}")
    return 1


if __name__ == "__main__":
    sys.exit(main())