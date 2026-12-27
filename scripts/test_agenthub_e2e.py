#!/usr/bin/env python3
"""Real end-to-end test: Z-AgentHub -> zFileTunnel-LF MCP (HTTP) -> zft_server.

Requires a Z-AgentHub checkout (src/hub_server.py). Default search order:
  --agenthub-dir, $Z_AGENTHUB_DIR, sibling ../Z-AgentHub
  (set Z_AGENTHUB_DIR when the checkout lives on another drive or directory).

Usage:
  python scripts/test_agenthub_e2e.py --binary-dir Binary [--agenthub-dir <dir>] [--workdir <dir>]
"""
import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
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


def wait_http(url: str, token: str = "", timeout: float = 25.0):
    end = time.time() + timeout
    while time.time() < end:
        try:
            status, body = http_json("GET", url, token=token, timeout=3.0)
            if status == 200:
                return body
        except Exception:
            pass
        time.sleep(0.25)
    return None


def http_json(method: str, url: str, payload=None, token: str = "", timeout: float = 60.0):
    data = None
    req = urllib.request.Request(url, method=method)
    if payload is not None:
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    req.add_header("Accept", "application/json, text/event-stream")
    try:
        with urllib.request.urlopen(req, data=data, timeout=timeout) as r:
            raw = r.read()
            return r.status, (json.loads(raw.decode("utf-8")) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw.decode("utf-8")) if raw else None
        except Exception:
            return e.code, raw.decode("utf-8", "replace")


def hub_call_tool(base: str, token: str, name: str, args=None, rid: int = 1):
    st, body = http_json("POST", base + "/mcp", {
        "jsonrpc": "2.0", "id": rid, "method": "tools/call",
        "params": {"name": name, "arguments": args or {}},
    }, token=token)
    if st != 200 or not isinstance(body, dict):
        return st, body, None, True
    res = body.get("result") or {}
    text = ""
    for c in res.get("content", []):
        if c.get("type") == "text":
            text += c.get("text", "")
    inner = None
    # Z-AgentHub wraps the downstream MCP result text as a JSON string in result.
    try:
        outer = json.loads(text)
        if isinstance(outer, dict) and isinstance(outer.get("result"), str):
            inner = json.loads(outer["result"])
        elif isinstance(outer, dict):
            inner = outer
        else:
            inner = outer
    except Exception:
        inner = None
    return st, body, inner, bool(res.get("isError"))


def find_agenthub(explicit: str) -> str:
    cands = []
    if explicit:
        cands.append(explicit)
    if os.environ.get("Z_AGENTHUB_DIR"):
        cands.append(os.environ["Z_AGENTHUB_DIR"])
    root = Path(__file__).resolve().parent.parent
    cands.append(str(root.parent / "Z-AgentHub"))
    for c in cands:
        p = Path(c)
        if (p / "src" / "hub_server.py").exists():
            return str(p)
    return ""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--binary-dir", default=str(Path(__file__).resolve().parent.parent / "Binary"))
    ap.add_argument("--agenthub-dir", default="")
    ap.add_argument("--workdir", default="")
    ap.add_argument("--keep", action="store_true")
    args = ap.parse_args()

    bdir = Path(args.binary_dir).resolve()
    exe = ".exe" if os.name == "nt" else ""
    server_exe = str(bdir / ("zft_server" + exe))
    mcp_exe = str(bdir / ("zft_mcp" + exe))
    hubdir = find_agenthub(args.agenthub_dir)
    if not hubdir:
        print("Z-AgentHub checkout not found (pass --agenthub-dir or set Z_AGENTHUB_DIR)")
        return 2
    for p in (server_exe, mcp_exe):
        if not os.path.exists(p):
            print(f"missing binary: {p}")
            return 2

    work = Path(args.workdir).resolve() if args.workdir else Path(tempfile.mkdtemp(prefix="zft_agenthub_e2e_"))
    work.mkdir(parents=True, exist_ok=True)
    root = work / "server_root"
    local = work / "mcp_local"
    hub_ws = work / "hub_workspace"
    for d in (root, local, hub_ws, local / "tree_src" / "sub"):
        d.mkdir(parents=True, exist_ok=True)
    (root / "docs").mkdir(parents=True, exist_ok=True)
    (root / "docs" / "readme.txt").write_text("zFileTunnel via Z-AgentHub\n", encoding="utf-8")
    (local / "tree_src" / "hello.txt").write_text("tree-hello\n", encoding="utf-8")
    (local / "tree_src" / "sub" / "中文.txt").write_text("hub-tree-中文\n", encoding="utf-8")

    password = "zft-hub-pass"
    mcp_token = "zft-hub-mcp-token"
    hub_token = "zft-hub-admin-token"
    server_port = free_port()
    mcp_port = free_port()
    hub_port = free_port()

    base_cfg_path = Path(hubdir) / "z_agenthub.json"
    cfg = json.loads(base_cfg_path.read_text(encoding="utf-8"))
    cfg["workspace"] = str(hub_ws)
    cfg.setdefault("context", {})
    cfg["context"]["memory_file"] = str(hub_ws / ".z_agenthub" / "memory.jsonl")
    cfg["context"]["plan_file"] = str(hub_ws / ".z_agenthub" / "plan.json")
    cfg["context"]["audit_file"] = str(hub_ws / ".z_agenthub" / "audit.jsonl")
    cfg.setdefault("evaluation", {})
    cfg["evaluation"]["trace_file"] = str(hub_ws / ".z_agenthub" / "traces.jsonl")
    cfg["evaluation"]["report_dir"] = str(hub_ws / ".z_agenthub" / "reports")
    cfg["deployment"] = {
        "host": "127.0.0.1", "port": hub_port,
        "auth": {"enabled": True, "tokens": [
            {"token": hub_token, "user": "admin", "role": "admin", "tenant": "default"}
        ]},
        "tenants": {},
    }
    cfg.setdefault("sources", {})
    cfg["sources"]["mcp_servers"] = [{
        "id": "zfiletunnel",
        "language": "pascal",
        "transport": "http",
        "url": f"http://127.0.0.1:{mcp_port}/mcp",
        "headers": {"Authorization": "Bearer " + mcp_token},
        "risk": "execute",
        "timeout_s": 90,
    }]
    hub_cfg = work / "agenthub.zft.json"
    hub_cfg.write_text(json.dumps(cfg, ensure_ascii=False, indent=2), encoding="utf-8")

    srv_log = open(work / "server.log", "wb")
    mcp_log = open(work / "mcp.log", "wb")
    hub_out = open(work / "hub.out.log", "wb")
    hub_err = open(work / "hub.err.log", "wb")
    procs = []
    try:
        srv = subprocess.Popen([
            server_exe, f"--root={root}", f"--listen=127.0.0.1:{server_port}", "--no-web",
            f"--password={password}", "--chunk=64K",
        ], cwd=str(work), stdout=srv_log, stderr=srv_log)
        procs.append(srv)
        ok = False
        for _ in range(60):
            try:
                with socket.create_connection(("127.0.0.1", server_port), timeout=0.3):
                    ok = True
                    break
            except OSError:
                time.sleep(0.2)
        if not check("zft_server listening", ok, str(server_port)):
            return 1

        pwd_file = work / "pwd.txt"
        pwd_file.write_text(password + "\n", encoding="utf-8")
        mcp = subprocess.Popen([
            mcp_exe, f"--endpoint=127.0.0.1:{server_port}", "--user=hubagent",
            f"--password-file={pwd_file}", f"--local-root={local}", "--transport=http",
            f"--http=127.0.0.1:{mcp_port}", "--http-path=/mcp", f"--token={mcp_token}",
            "--server-name=zfiletunnel-mcp", "--run-ms=180000",
        ], cwd=str(work), stdout=subprocess.DEVNULL, stderr=mcp_log)
        procs.append(mcp)
        health = wait_http(f"http://127.0.0.1:{mcp_port}/health", timeout=20)
        if not check("zft_mcp HTTP listening", isinstance(health, dict) and health.get("ok") is True, str(health)):
            return 1
        check("zft_mcp health reports 14 tools", health.get("tools") == 14 and health.get("version") == "5.0.0", str(health))

        python_exe = sys.executable
        hub = subprocess.Popen([
            python_exe, "-X", "utf8", str(Path(hubdir) / "src" / "hub_server.py"),
            "--config", str(hub_cfg), "--quiet",
        ], cwd=hubdir, stdout=hub_out, stderr=hub_err)
        procs.append(hub)
        hub_base = f"http://127.0.0.1:{hub_port}"
        hh = wait_http(hub_base + "/api/health", token=hub_token, timeout=30)
        if not check("Z-AgentHub HTTP up with auth", isinstance(hh, dict) and hh.get("ok") is True, str(hh)):
            hub_err.flush()
            print((work / "hub.err.log").read_text(encoding="utf-8", errors="replace")[-800:])
            return 1

        st, body = http_json("GET", hub_base + "/api/tools", token=hub_token)
        api_names = [t.get("name", "") for t in (body or {}).get("tools", [])] if isinstance(body, dict) else []
        expected_suffixes = ["ping", "list", "stat", "hash", "mkdir", "rename", "remove",
                             "upload", "download", "upload_tree", "download_tree",
                             "read_text", "write_text", "search"]
        expected = ["mcp__zfiletunnel__zft_" + x for x in expected_suffixes]
        missing = [n for n in expected if n not in api_names]
        check("Hub /api/tools registers all 14 mcp__zfiletunnel__* tools", st == 200 and not missing, f"missing={missing}")

        st, init = http_json("POST", hub_base + "/mcp", {
            "jsonrpc": "2.0", "id": 1, "method": "initialize",
            "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                       "clientInfo": {"name": "zft_e2e", "version": "1.0"}},
        }, token=hub_token)
        check("Hub /mcp initialize -> serverInfo z-agenthub",
              st == 200 and (init or {}).get("result", {}).get("serverInfo", {}).get("name") == "z-agenthub", str(init))

        st, tl = http_json("POST", hub_base + "/mcp", {
            "jsonrpc": "2.0", "id": 2, "method": "tools/list",
        }, token=hub_token)
        hub_tools = [t.get("name", "") for t in (tl or {}).get("result", {}).get("tools", [])]
        missing2 = [n for n in expected if n not in hub_tools]
        check("Hub /mcp tools/list exposes 14 zFileTunnel tools", st == 200 and not missing2, f"missing={missing2}")

        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_ping", {}, 10)
        check("Hub -> zft_ping through encrypted tunnel",
              st == 200 and not is_err and isinstance(inner, dict) and inner.get("ok") is True
              and inner.get("user") == "hubagent", f"inner={inner} body={str(body)[:220]}")

        note = "经 Z-AgentHub 写入的中文内容\nline two\n"
        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_write_text",
                                                {"path": "docs/hub_note 中文.txt", "content": note}, 11)
        check("Hub -> zft_write_text", st == 200 and not is_err and isinstance(inner, dict) and inner.get("ok") is True,
              f"inner={inner}")
        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_read_text",
                                                {"path": "docs/hub_note 中文.txt"}, 12)
        check("Hub -> zft_read_text roundtrip", st == 200 and not is_err and isinstance(inner, dict)
              and inner.get("text") == note, f"inner={inner}")

        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_upload_tree",
                                                {"localPath": "tree_src", "remotePath": "hub_tree"}, 13)
        check("Hub -> zft_upload_tree", st == 200 and not is_err and isinstance(inner, dict)
              and inner.get("files") == 2 and (root / "hub_tree" / "sub" / "中文.txt").exists(), f"inner={inner}")

        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_search",
                                                {"path": "hub_tree", "pattern": "中文"}, 14)
        found = [e.get("path") for e in (inner or {}).get("entries", [])] if isinstance(inner, dict) else []
        check("Hub -> zft_search Chinese recursive", st == 200 and not is_err and "hub_tree/sub/中文.txt" in found,
              f"inner={inner}")

        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_download_tree",
                                                {"remotePath": "hub_tree", "localPath": "hub_back"}, 15)
        ok_back = (st == 200 and not is_err and isinstance(inner, dict) and inner.get("files") == 2
                   and (local / "hub_back" / "sub" / "中文.txt").exists())
        check("Hub -> zft_download_tree", ok_back, f"inner={inner}")

        st, body, inner, is_err = hub_call_tool(hub_base, hub_token, "mcp__zfiletunnel__zft_hash",
                                                {"path": "hub_tree/sub/中文.txt"}, 16)
        check("Hub -> zft_hash", st == 200 and not is_err and isinstance(inner, dict)
              and len(inner.get("sha256", "")) == 64, f"inner={inner}")
    finally:
        for p in reversed(procs):
            try:
                if p.poll() is None:
                    p.terminate()
                    try:
                        p.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        p.kill()
            except Exception:
                pass
        for f in (srv_log, mcp_log, hub_out, hub_err):
            try:
                f.close()
            except Exception:
                pass
        if not args.keep:
            shutil.rmtree(work, ignore_errors=True)

    if FAIL == 0:
        print(f"ZFT_AGENTHUB_E2E_OK pass={PASS} fail={FAIL}")
        return 0
    print(f"ZFT_AGENTHUB_E2E_FAIL pass={PASS} fail={FAIL}")
    return 1


if __name__ == "__main__":
    sys.exit(main())