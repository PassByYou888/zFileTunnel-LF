#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""zFileTunnel-LF Web console smoke test.

Runs against an already-started zft_server Web endpoint (default
http://127.0.0.1:9898).  Uses only the Python standard library so it works on
Windows, Linux and macOS CI/developer machines.

Example:
    python scripts/web_smoke.py --base=http://127.0.0.1:9898 \
        --user=demo --password=zft-local-demo
"""
import argparse
import hashlib
import hmac
import http.client
import json
import sys
import time
import urllib.parse


class WebClient:
    def __init__(self, base, user, password):
        u = urllib.parse.urlparse(base)
        self.host = u.hostname or "127.0.0.1"
        self.port = u.port or (443 if u.scheme == "https" else 80)
        self.user = user
        self.password = password
        self.cookie = ""
        self.conn = http.client.HTTPConnection(self.host, self.port, timeout=30)

    def request(self, method, path, body=None, headers=None):
        h = dict(headers or {})
        h["Connection"] = "close"
        if self.cookie:
            h["Cookie"] = self.cookie
        conn = http.client.HTTPConnection(self.host, self.port, timeout=30)
        try:
            conn.request(method, path, body=body, headers=h)
            r = conn.getresponse()
            data = r.read()
            hdrs = {}
            for k, v in r.getheaders():
                hdrs.setdefault(k.lower(), []).append(v)
            return r.status, hdrs, data
        finally:
            conn.close()

    def get(self, path, headers=None):
        return self.request("GET", path, None, headers)

    def post_json(self, path, obj, web_header=True):
        headers = {"Content-Type": "application/json; charset=utf-8"}
        if web_header:
            headers["X-ZFT-Web"] = "1"
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        return self.request("POST", path, body, headers)

    def post_raw(self, path, data, headers=None):
        h = {"Content-Type": "application/octet-stream", "X-ZFT-Web": "1"}
        if headers:
            h.update(headers)
        return self.request("POST", path, data, h)

    def json(self, method, path, obj=None, headers=None, web_header=True):
        if obj is not None:
            st, h, b = self.post_json(path, obj, web_header=web_header)
        else:
            st, h, b = self.get(path, headers)
        try:
            data = json.loads(b.decode("utf-8"))
        except Exception:
            data = {"_raw": b}
        return st, h, data


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default="http://127.0.0.1:9898")
    ap.add_argument("--user", default="demo")
    ap.add_argument("--password", default="zft-local-demo")
    ap.add_argument("--client-name", default="")
    args = ap.parse_args()

    c = WebClient(args.base, args.user, args.password)
    passed = 0
    failed = 0

    def check(name, cond, detail=""):
        nonlocal passed, failed
        if cond:
            passed += 1
            print("PASS  " + name)
        else:
            failed += 1
            print("FAIL  " + name + (" :: " + str(detail) if detail else ""))

    base_dir = "zft_web_smoke"
    root_file = base_dir + "/" + "中文 测试.bin"
    renamed_file = base_dir + "/" + "已重命名 文件.bin"
    payload = bytes((i * 37 + 11) & 0xFF for i in range(150 * 1024 + 321))
    sha = hashlib.sha256(payload).hexdigest()

    # ---- Static console assets ----
    st, hd, body = c.get("/")
    check("GET / serves console html", st == 200 and b"zFileTunnel" in body, st)
    check("console has strict security headers",
          "DENY" in " ".join(hd.get("x-frame-options", [])) and
          "nosniff" in " ".join(hd.get("x-content-type-options", [])),
          hd.get("x-frame-options"))
    for asset, ctype in (("/assets/app.css", "text/css"),
                         ("/assets/app.js", "javascript"),
                         ("/assets/logo.svg", "image/svg+xml")):
        st, hd, body = c.get(asset)
        check("GET %s" % asset, st == 200 and len(body) > 100 and
              ctype in " ".join(hd.get("content-type", [])).lower(), st)

    # ---- Public API ----
    st, h, meta = c.json("GET", "/api/meta")
    check("GET /api/meta", st == 200 and meta.get("ok") and
          meta.get("app") == "zFileTunnel" and meta.get("version") == "5.0.0", meta)

    st, h, clients = c.json("GET", "/api/clients")
    names = [x.get("name") for x in clients.get("clients", [])]
    check("GET /api/clients", st == 200 and clients.get("ok"), clients)
    if args.client_name:
        client_name = args.client_name
    elif names:
        client_name = names[0]
    else:
        client_name = ""

    # ---- Authentication challenge/response ----
    st, h, ch = c.json("GET", "/api/auth/challenge")
    check("GET /api/auth/challenge", st == 200 and ch.get("ok") and
          len(ch.get("nonce", "")) >= 16 and int(ch.get("iterations", 0)) > 0, ch)

    def login_proof(nonce, password):
        salt = (ch.get("salt", "zFileTunnel-LF/auth/v1|") + "zfiletunnel").encode("utf-8")
        auth_key = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt,
                                       int(ch.get("iterations", 20000)), 32)
        msg = ("auth|" + args.user + "|" + nonce.lower()).encode("utf-8")
        return hmac.new(auth_key, msg, hashlib.sha256).hexdigest()

    st, h, bad = c.json("POST", "/api/auth/login",
                        {"user": args.user, "nonce": ch["nonce"],
                         "proof": login_proof(ch["nonce"], "definitely-wrong")})
    check("bad password rejected (401)", st == 401 and not bad.get("ok"), (st, bad))

    st, h, ch = c.json("GET", "/api/auth/challenge")
    proof = login_proof(ch["nonce"], args.password)
    st, h, login = c.json("POST", "/api/auth/login",
                          {"user": args.user, "nonce": ch["nonce"], "proof": proof})
    set_cookie = " ".join(h.get("set-cookie", []))
    if "zft_web_session=" in set_cookie:
        c.cookie = set_cookie.split(";")[0]
    check("login succeeds with HMAC proof",
          st == 200 and login.get("ok") and login.get("user") == args.user, (st, login))
    check("session cookie is HttpOnly + SameSite=Strict",
          "HttpOnly" in set_cookie and "SameSite=Strict" in set_cookie, set_cookie)

    st, h, sess = c.json("GET", "/api/auth/session")
    check("GET /api/auth/session", st == 200 and sess.get("ok") and
          sess.get("user") == args.user, (st, sess))

    # POST without X-ZFT-Web must be rejected
    st, h, mkd = c.json("POST", "/api/mkdir", {"path": base_dir}, web_header=False)
    check("POST without X-ZFT-Web rejected (403)", st == 403 and not mkd.get("ok"), (st, mkd))

    st, h, state = c.json("GET", "/api/state")
    check("GET /api/state", st == 200 and state.get("ok") and
          isinstance(state.get("stats"), dict), state)

    # Clean left-over test directory, then create it.
    c.post_json("/api/remove", {"path": base_dir, "recursive": True})
    st, h, res = c.json("POST", "/api/mkdir", {"path": base_dir})
    check("mkdir %s" % base_dir, st == 200 and res.get("ok"), (st, res))
    st, h, res = c.json("POST", "/api/mkdir", {"path": base_dir + "/sub"})
    check("mkdir nested", st == 200 and res.get("ok"), (st, res))

    # ---- Upload (multi-chunk, UTF-8 + space in name) ----
    st, h, begin = c.json("POST", "/api/upload/begin",
                          {"path": root_file, "size": len(payload), "sha256": sha,
                           "overwrite": False, "resume": True})
    check("upload begin", st == 200 and begin.get("ok") and begin.get("offset") == 0, (st, begin))
    upload_id = begin.get("uploadId", "")
    chunk_size = int(begin.get("chunkSize", 65536))

    offset = 0
    index = 0
    upload_ok = bool(upload_id)
    while offset < len(payload) and upload_ok:
        part = payload[offset:offset + chunk_size]
        qs = urllib.parse.urlencode({"uploadId": upload_id, "index": index,
                                     "offset": offset, "path": begin.get("path", root_file)})
        st, h, raw = c.post_raw("/api/upload/chunk?" + qs, part)
        try:
            j = json.loads(raw.decode("utf-8"))
        except Exception:
            j = {"_raw": raw}
        if st != 200 or not j.get("ok") or j.get("offset") != offset + len(part):
            upload_ok = False
            check("upload chunk #%d" % index, False, (st, j))
            break
        offset += len(part)
        index += 1
    if upload_ok:
        check("upload %d chunks (%d bytes)" % (index, len(payload)), True)

    st, h, commit = c.json("POST", "/api/upload/commit", {"uploadId": upload_id})
    check("upload commit verifies sha256",
          st == 200 and commit.get("ok") and commit.get("sha256") == sha and
          commit.get("size") == len(payload), (st, commit))

    st, h, hs = c.json("POST", "/api/hash", {"path": root_file})
    check("hash endpoint matches uploaded bytes",
          st == 200 and hs.get("ok") and hs.get("sha256") == sha, (st, hs))

    st, h, lst = c.json("GET", "/api/list?" + urllib.parse.urlencode({"path": base_dir}))
    entry_names = [e.get("name") for e in lst.get("entries", [])]
    check("list shows UTF-8 / space filename",
          st == 200 and lst.get("ok") and "中文 测试.bin" in entry_names and "sub" in entry_names,
          (st, entry_names))

    st, h, stt = c.json("POST", "/api/stat", {"path": root_file})
    check("stat endpoint", st == 200 and stt.get("ok") and stt.get("size") == len(payload),
          (st, stt))

    st, h, dup = c.json("POST", "/api/upload/begin",
                        {"path": root_file, "size": len(payload), "sha256": sha,
                         "overwrite": False, "resume": True})
    check("duplicate upload begin returns 409 already_exists",
          st == 409 and dup.get("code") == "already_exists", (st, dup))

    # ---- Rename ----
    st, h, rn = c.json("POST", "/api/rename", {"path": root_file, "path2": renamed_file})
    check("rename file", st == 200 and rn.get("ok"), (st, rn))

    # ---- Download ----
    st, h, db = c.json("POST", "/api/download/begin", {"path": renamed_file})
    check("download begin", st == 200 and db.get("ok") and db.get("size") == len(payload) and
          db.get("sha256") == sha, (st, db))
    download_id = db.get("downloadId", "")
    dl_chunk = int(db.get("chunkSize", 65536))
    got = bytearray()
    didx = 0
    dl_ok = bool(download_id)
    while len(got) < len(payload) and dl_ok:
        qs = urllib.parse.urlencode({"downloadId": download_id, "index": didx})
        st, h, part = c.get("/api/download/chunk?" + qs, {"X-ZFT-Web": "1"})
        if st != 200 or not part:
            dl_ok = False
            check("download chunk #%d" % didx, False, (st, part[:200]))
            break
        got.extend(part)
        didx += 1
    if dl_ok:
        check("download bytes match upload (%d chunks)" % didx, bytes(got) == payload,
              (len(got), len(payload)))
    st, h, de = c.json("POST", "/api/download/end", {"downloadId": download_id})
    check("download end", st == 200 and de.get("ok"), (st, de))

    # ---- Remove / recursive / traversal ----
    st, h, rm1 = c.json("POST", "/api/remove", {"path": renamed_file, "recursive": False})
    check("remove file", st == 200 and rm1.get("ok"), (st, rm1))
    st, h, rm2 = c.json("POST", "/api/remove", {"path": base_dir + "/sub", "recursive": False})
    check("remove empty dir", st == 200 and rm2.get("ok"), (st, rm2))
    st, h, rm3 = c.json("POST", "/api/remove", {"path": base_dir, "recursive": True})
    check("remove recursive dir", st == 200 and rm3.get("ok"), (st, rm3))

    st, h, trav = c.json("POST", "/api/mkdir", {"path": "../zft_escape"})
    check("path traversal rejected", st >= 400 and not trav.get("ok"), (st, trav))

    # ---- Client package download ----
    if client_name:
        st, h, pkg = c.get("/downloads/client/" + urllib.parse.quote(client_name))
        check("client package download",
              st == 200 and len(pkg) > 0 and
              "attachment" in " ".join(h.get("content-disposition", [])).lower(),
              (st, len(pkg), h.get("content-disposition")))
        bad_name = "../" + client_name
        st, h, pkg_bad = c.get("/downloads/client/" + urllib.parse.quote(bad_name, safe=""))
        check("client download traversal rejected", st in (400, 403, 404), st)

    # ---- Logout ----
    st, h, lo = c.json("POST", "/api/auth/logout", {})
    check("logout", st == 200 and lo.get("ok"), (st, lo))
    c.cookie = ""
    st, h, after = c.json("GET", "/api/state")
    check("state requires login after logout", st == 401, (st, after))

    print("RESULT pass=%d fail=%d" % (passed, failed))
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())