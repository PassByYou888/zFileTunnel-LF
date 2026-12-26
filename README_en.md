# zFileTunnel-LF

> English version: [README_en.md](README_en.md) | 中文版：[README.md](README.md)

**zFileTunnel-LF is an encrypted file tunnel over the LingoFuse mesh — a server, desktop/CLI/MCP clients and a built-in web console that replace plaintext FTP for server file deployment, maintenance and AI-tool integration (Pascal / Lazarus / Free Pascal, MIT License, current version 3.0.0).**

## What this repository is for

- **An encrypted replacement for plaintext FTP**: every chunk is sealed with AES-256-CBC + HMAC-SHA256; passwords never cross the wire and are derived with PBKDF2-HMAC-SHA256 for challenge-response authentication.
- **Server, clients and web console as a set**: `zft_server` confines one root folder on the target server as a sandbox and exposes both a LingoFuse encrypted endpoint and a built-in web console; `zft_cli` provides scriptable maintenance commands; `zft_studio` is a modern LCL desktop studio; a browser can log in, browse, upload, download, rename, delete, manage folders and fetch client packages.
- **MCP support (new in 3.0.0)**: `zft_mcp` exposes the same file tunnel through a standard MCP Server over stdio or Streamable HTTP (`POST /mcp`), with 9 tools (`zft_ping`, `zft_list`, `zft_stat`, `zft_hash`, `zft_mkdir`, `zft_rename`, `zft_remove`, `zft_upload`, `zft_download`), a `local-root` sandbox for local paths, `--readonly`, and HTTP Bearer/Token authentication.
- **Modern UI (rebuilt in 3.0.0)**: `zft_studio` uses standard LCL controls and a `.lfm` form (`TSpeedButton`, `TEdit`, `TStringGrid`, custom slim progress bar) with no legacy ListBox styling; light and dark themes are consistent, body text is 12pt+, and four workspaces cover files, queue/log, MCP/automation and help.
- **Installers with dependency manifests**: `installers/` contains a Windows x64 self-extracting `Setup.exe` (bundles all five executables, web assets, docs, licenses and `deps-manifest.json`, creates Start Menu/Desktop shortcuts and an uninstall entry), a Linux x86_64 `tar.gz` whose `install.sh` checks GTK2 dependencies and installs a desktop entry, and a macOS source-build script.
- **Built for deployment and maintenance**: directory browsing, mkdir, rename, recursive remove, SHA-256 verification, resumable upload/download and a read-only mode.
- **Server-side security boundary**: rejects absolute paths, `..`, ADS colons, Windows reserved device names and symlinks/reparse points; writes are refused in read-only mode. The web console adds HMAC challenge login, an HttpOnly + SameSite=Strict session cookie and a custom request-header CSRF guard; MCP local file access is confined to `--local-root`.
- **Reusable core library**: the layered Pascal units under `source/` can be embedded in your own program, or you can use `Z.FileTunnel.LingoFuse` alone to join a LingoFuse mesh.
- **An out-of-the-box open-source tool**: deploy one `zft_server` on the server and install clients when needed; the web frontend and static assets are embedded into the server binary, with no Python, Node or external web server required at runtime.

### Typical uses

- Encrypted file publishing and rollback for servers without a graphical deployment tool.
- Maintaining directories across machines on a LAN or trusted network instead of configuring plaintext FTP.
- Letting some teammates use the desktop client while others use a browser against the same server sandbox and read-only setting.
- Letting Claude Desktop, Cursor, Z-AgentHub and other MCP clients safely inspect or deploy server files through `zft_mcp`.
- Studying a LingoFuse sample that registers file operations as LingoFuse APIs and serves web and MCP management entries.
- Serving as the transport layer of a self-hosted sync, backup or deployment tool.

## How it works and its security model

```mermaid
flowchart LR
  Studio["zft_studio (LCL GUI)"] --> Client["TFTClient high-level client"]
  Cli["zft_cli (command line)"] --> Client
  Mcp["zft_mcp (MCP stdio/HTTP)"] --> Client
  Browser["Browser (built-in web console)"] --> Web["TFTWebServer<br/>HTTP API + embedded frontend"]
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE request/response frames"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 LingoFuse APIs"]
  LF --> Mesh["LingoFuse TCP mesh (default 9897)"]
  Web --> Service["TFileTunnelService<br/>auth, sandbox, chunks, hashes"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service
  Service --> Disk["Server sandbox root"]
```

- **Transport**: LingoFuse sets up the TCP link, registers the application and dispatches API callbacks. `Z.FileTunnel.LingoFuse` registers 17 operations as same-named LingoFuse APIs: `ping`, `challenge`, `auth`, `logout`, `list`, `stat`, `mkdir`, `remove`, `rename`, `hash`, `upload_begin`, `upload_chunk`, `upload_commit`, `upload_abort`, `download_begin`, `download_chunk`, `download_end`.
- **Application protocol**: requests and responses travel as TDFE frames with scalar fields first and one optional binary payload stream. Upload/download chunk payloads are sealed as `IV(16) || ciphertext || HMAC-SHA256(32)`.
- **Authentication and sessions**: `challenge` returns a 32-byte random nonce; the client derives `AuthKey = PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` and answers with `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))`. A successful answer yields a session token from which chunk encryption and MAC keys are derived.
- **Web console**: `Z.FileTunnel.Web` uses FPC `fphttpserver` on a background thread (default `0.0.0.0:9898`) and shares the same `TFileTunnelService` instance and server password. Sessions use a random cookie; mutating requests require `X-ZFT-Web: 1`. The frontend lives under `web/` and is embedded into `Z.FileTunnel.WebAssets.pas` by `scripts/embed_web.py`. `/downloads/client/<file>` serves client packages from `--client-dir`.
- **MCP bridge**: `Z.FileTunnel.MCP` implements JSON-RPC 2.0 / MCP `2025-06-18` (accepting `2025-03-26` and `2024-11-05`) on top of `TFTClient`; `zft_mcp` supports stdio and HTTP (default `127.0.0.1:19899/mcp`). Tool-level errors return `isError:true`, unknown tools return `-32602`, notifications return HTTP 202 with an empty body, and HTTP mode validates `Authorization: Bearer` or `X-MCP-Token`; `GET /health` reports readiness.
- **Integrity and resume**: each chunk carries AAD binding uploadId or downloadId, index, offset, plaintext length and the remote relative path for uploads; substitution, reordering or truncation is rejected by the HMAC. Uploads write `<target>.zft.part`, stream-compute SHA-256 at commit and atomically rename only after matching the client's digest. Downloads resume from a local `.zft.part` and rename only after the local SHA-256 matches the server's.
- **Path sandbox**: the server accepts only paths relative to the sandbox root, rejecting absolute paths, `..`, colons/ADS, trailing Windows dots/spaces and reserved device names (`CON`, `PRN`, `AUX`, `NUL`, `COM1-9`, `LPT1-9`), as well as symlinks and reparse points; removing the root is forbidden.

See [docs/architecture.md](docs/architecture.md), [docs/protocol.md](docs/protocol.md) and [docs/security.md](docs/security.md).

## Repository layout and quick start

- `source/` — 8 core units: `Z.FileTunnel.Crypto`, `Z.FileTunnel.Protocol`, `Z.FileTunnel.Service`, `Z.FileTunnel.LingoFuse`, `Z.FileTunnel.Client`, `Z.FileTunnel.Web`, `Z.FileTunnel.WebAssets` (generated embedded frontend) and `Z.FileTunnel.MCP`.
- `web/` — self-contained web console frontend: `index.html`, `app.css`, `app.js`, `logo.svg` (no external CDN).
- `demos/zft_server/` — server program: root, listen address, password, read-only, chunk size and built-in web console options.
- `demos/zft_cli/` — client program: `ping`, `ls`, `stat`, `mkdir`, `mv`, `rm`, `hash`, `upload`, `download`.
- `demos/zft_selftest/` — 63 automated checks: crypto vectors, protocol frames, service layer, path sandbox, resume and LingoFuse loopback.
- `demos/zft_studio/` — LCL studio using standard LCL controls + `.lfm` form (`zftstudio.main.lfm`, `zftstudio.main.pas`, `zftstudio.theme.pas`), modern light/dark themes, no legacy ListBox controls.
- `demos/zft_mcp/` — MCP bridge with stdio and HTTP transports and 9 file-management tools.
- `installers/` — Windows/Linux/macOS installer scripts, `deps-manifest.json`, `mcp-config.example.json` and artifacts under `installers/dist/`.
- `demos/pmmake.pms` and five `.lpi` files — Pascal Make project script and Lazarus project files. Each demo's `Z.Define.inc` is a vendored include copy matching `dep/zNetV2/source/Z.Define.inc`.
- `dep/` — vendored LingoFuse, zNetV2 and zIPC sources and runtime binaries, so a fresh clone builds without any external Z tree.
- `docs/` — architecture, protocol, security, UI design, verification notes and real screenshots.
- `scripts/embed_web.py` — builds `Z.FileTunnel.WebAssets.pas` from `web/` (rerun after frontend edits).
- `scripts/web_smoke.py` — 35-case web console API smoke test using only the Python standard library.
- `scripts/mcp_smoke.py` — 38-check MCP end-to-end test (HTTP + stdio + read-only + UTF-8 paths) using only the Python standard library.
- `scripts/build_windows_installer.ps1` — builds the Windows portable zip and IExpress self-extracting installer.
- `scripts/verify-selfcontained.ps1` — self-contained and absolute-path audit.
- `build.ps1` / `build.cmd` — one-command Windows build scripts.

### Generate projects and build

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

On Linux, compile the console/MCP projects and the LCL GTK2 studio directly with FPC; the Lazarus projects also open in Lazarus on macOS (macOS is currently source-level L3, not compiled on a real Mac; `installers/macos/build_and_install.sh` provides a local build/install helper). After editing `web/`, regenerate embedded assets:

```powershell
python scripts\embed_web.py
```

Build outputs land in `Binary/`: `zft_server.exe`, `zft_cli.exe`, `zft_selftest.exe`, `zft_studio.exe`, `zft_mcp.exe` (same names without suffix on Linux). Build the Windows installer with:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1
```

Artifacts appear in `installers/dist/`: `zFileTunnel-LF_v3.0.0_windows-x64-setup.exe`, `...portable.zip` and `SHA256SUMS-windows-v3.0.0.txt`.

### Install and dependencies

- **Windows x64**: run `zFileTunnel-LF_v3.0.0_windows-x64-setup.exe`. It installs to `%LOCALAPPDATA%\Programs\zFileTunnel-LF`, creates Start Menu and Desktop shortcuts plus a per-user uninstall entry (Settings → Apps or Start Menu). The package contains all five executables, web assets, docs, licenses and `deps-manifest.json`; **no Python / Node.js / .NET / Java / VC++ runtime is required** — the Pascal runtime and LCL are statically linked and only Windows system DLLs are used. Supported switches: `/Q` for a silent install; the uninstall script accepts `-Quiet` and `-InstallDir`.
- **Linux x86_64**: extract `zFileTunnel-LF_v3.0.0_linux-x86_64.tar.gz` and run `./install.sh` (override `ZFT_INSTALL_DIR` / `ZFT_BIN_DIR` if desired). `install.sh` checks GTK2 runtime libraries (Debian/Ubuntu: `sudo apt-get install libgtk2.0-0 libgdk-pixbuf2.0-0 libpango-1.0-0 libx11-6`), installs `~/.local/bin` symlinks and a desktop entry; `zft_server / zft_cli / zft_mcp / zft_selftest` need only glibc. Uninstall with `~/.local/opt/zFileTunnel-LF/uninstall.sh`.
- **macOS**: currently L3 source-level support, not built on a real Mac. With Xcode CLT and Lazarus/FPC installed, run `installers/macos/build_and_install.sh` from the source package to build the Cocoa studio locally and install to `~/.local/opt/zFileTunnel-LF`; verify with `zft_selftest`.

### Start the server (with web console)

```powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --web 0.0.0.0:9898 --client-dir .\clients
```

The password may also come from `ZFT_PASSWORD`; without `--password` the server prompts interactively. It prints `root / listen / advert / app / label / readonly / chunk / web / clients` and prints `calls / auths / bytes_up / bytes_down` on exit. Press Enter to stop.

- `--web=0.0.0.0:9898` sets the web console listen address (default `0.0.0.0:9898`; a bare port binds all interfaces); `--no-web` disables the web console and keeps only the encrypted LingoFuse port.
- `--client-dir=<dir>` lists downloadable client packages in the web console and serves them at `/downloads/client/<file>`; place the Windows installer and Linux tarball from `installers/dist/` there for browser downloads.
- The web console and clients share the same password, sandbox root and read-only switch; browser, `zft_studio`, `zft_cli` and `zft_mcp` can be online at the same time.

### Use the CLI client

```powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
```

`ping` uses the low-level LingoFuse layer without application authentication and is useful for checking whether the server is online.

### Desktop GUI

Run `zft_studio.exe` (Linux: `zft_studio`). Enter endpoint/app/user/password and connect, or click “Start Local Demo” to launch a loopback demo server on `127.0.0.1:19897` and connect automatically. Double-click local files to upload, remote files to download, and folders to enter. The left workspace navigation switches between Files, Transfer Queue & Log, MCP & Automation and Help. `--smoke` runs an automated upload/download, directory management and SHA-256 check then exits; `--theme=dark` switches theme; `--shot=<png>` captures the real client area.

### Use the MCP server

stdio mode (typical for Claude Desktop / Cursor; prefer `--password-file` or the `ZFT_PASSWORD` environment variable):

```powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=stdio
```

HTTP mode (defaults to `127.0.0.1:19899/mcp`; override with `--http` / `--http-path`; set `--token` when exposed beyond localhost):

```powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=http --http=127.0.0.1:19899 --http-path=/mcp --token=change-me-mcp-token
```

- Configuration examples are in `installers/mcp-config.example.json`; stdio uses `command` + `args`, HTTP uses `url` + an `Authorization: Bearer <token>` header.
- Tools: `zft_ping`, `zft_list`, `zft_stat`, `zft_hash`, `zft_mkdir`, `zft_rename`, `zft_remove`, `zft_upload`, `zft_download`.
- Security: local paths are confined to `--local-root` (escaping `../` is rejected); `--readonly` or a read-only server blocks writes; HTTP requests without the correct token receive 401.
- Health: `GET http://127.0.0.1:19899/health` returns `ok/server/version/transport/path/authRequired/tools/calls`.

### Use the web console

Open `http://<server>:9898/` and sign in with the server password to:

- browse folders, enter folders, go up and refresh;
- drag-and-drop or pick files to upload (chunked uploads with Chinese and space-containing names);
- download, rename, delete files and folders, inspect size/mtime and compute SHA-256;
- view and download client packages from `--client-dir` under “Download desktop client”;
- switch light/dark themes matching the desktop studio.

## Verification and boundaries

- **Self-test**: `zft_selftest` reports `RESULT pass=63 fail=0` on both Windows x64 and Linux x86_64 with FPC 3.2.2, covering SHA-256, HMAC (RFC 4231), PBKDF2, AES-256 (FIPS-197 C.3 vectors), empty/tamper/AAD rejection, TDFE round-trips, authentication, path sandbox, chunked upload/download, resume, read-only mode, logout and LingoFuse loopback.
- **Web smoke test**: `scripts/web_smoke.py` reports `RESULT pass=35 fail=0` on Windows x64 and Linux x86_64, covering console/static assets, security headers, challenge login, cookie attributes, unauthenticated rejection, CSRF header checks, mkdir, 3-chunk upload, UTF-8/space filenames, hashing, rename, chunked download, delete, traversal rejection, client package download and logout.
- **MCP end-to-end test**: `scripts/mcp_smoke.py` reports `MCP_SMOKE_OK pass=38 fail=0` on Windows x64 and Linux x86_64, covering `/health`, 401 auth, `initialize` version negotiation, 202 notifications, schemas and calls for all 9 tools, 180 KB UTF-8/space filename upload/hash/download round-trip, `local-root` escape rejection, recursive/non-recursive remove, unknown tool `-32602`, read-only blocking, stdio line interaction and UTF-8 paths.
- **Desktop GUI test**: `zft_studio --smoke` reports `SMOKE_OK pass=10 fail=0` on Windows x64 (light/dark) and Linux x86_64 + GTK2 + Xvfb (light/dark), covering connect/auth, local/remote listing, upload/download with SHA-256, remote mkdir/rename/hash/remove, MCP page, queue page, theme switch and real screenshots (4 desktop screenshots in `docs/screenshots/`).
- **Installer test**: Windows `Setup.exe /Q` silent install, shortcuts, uninstall registry entry, installed `zft_selftest` (63/0), installed `zft_studio --smoke` (10/0) and clean uninstall were verified on Windows x64; the Linux package install, dependency check and uninstall were verified on Linux x86_64.
- **Cross-process CLI test**: `zft_server` + `zft_cli` completed `mkdir`, `upload`, `hash`, `ls`, `download`, `mv` and `rm --recursive` with Chinese and space-containing names on both Windows x64 and Linux x86_64, with matching SHA-256 digests.
- **Platform coverage**: Windows x64 and Linux x86_64 are fully verified platforms (server, CLI, MCP, selftest, LCL GUI, web console and install scripts). **macOS is currently source-level L3**: POSIX paths, `DARWIN` fonts and Unix screenshot paths are implemented and the Lazarus project opens on macOS, with `installers/macos/build_and_install.sh` provided, but no Mac host or cross-compiler was available here — it is not compiled or run. Delphi is not verified on real tools. AES has only standard single-block vectors and local loopback checks, not external OpenSSL/.NET interop. `ipc:` endpoints, multi-client concurrency, multi-GB files and reconnect-after-disconnect are unverified boundaries.
- **What it is not**: this is not a full FTP wire-protocol implementation, does not open passive data ports and has no per-user ACL; it confines one server process to one sandbox root with a single-password model. The web console and MCP HTTP are plain HTTP by default — use them only on a trusted LAN or behind an HTTPS reverse proxy, set MCP `--token` and firewall the service ports when exposed.

## Project dependencies and code size

- **Dependencies**: the core depends on vendored `dep/lingofuse`, `dep/zNetV2` (including `source/sec`) and `dep/zIPC`; LingoFuse needs zNetV2's `Z.Core`, `Z.DFE` and networking units; the web console and MCP HTTP need only FPC's bundled `fphttpserver` and `fcl-json`, with a zero-dependency frontend. Running compiled binaries requires no Python or Node. `dep/zNetV2/binary/` keeps upstream zIPC runtime and allocator binaries (needed only when using IPC).
- **Code size**: `source/` has 8 core units (web server, embedded frontend assets and MCP bridge included); `web/` has 4 files; `demos/` has 5 samples (server, CLI, selftest, LCL studio, MCP) plus `demos/pmmake.pms`; `installers/` holds Windows/Linux/macOS installer scripts and the dependency manifest; `docs/` covers architecture, protocol, security, UI, verification, self-build, dependency patch notes and 10 real screenshots.
- **AI regeneration cost estimate**: roughly 600k tokens of context for the core, web frontend, MCP and samples (rough estimate; actual usage varies). Vendored dependencies are excluded.

## Screenshots and demos

### LCL desktop `zft_studio`

`zft_studio` is the graphical studio (rebuilt for 3.0.0): brand bar and connection/auth area on top, workspace navigation on the left, local/server file panes in the middle, recent transfers/queue, slim progress bar and log/status bar below. Every control is a standard LCL control from a `.lfm` form; light and dark themes are consistent, with no legacy ListBox controls.

Windows light theme after an automatic upload/download verification:

![zft_studio Windows light theme](docs/screenshots/zft_studio_light.png)

Same view in Windows dark theme:

![zft_studio Windows dark theme](docs/screenshots/zft_studio_dark.png)

Linux (GTK2 + Xvfb) light theme:

![zft_studio Linux light theme](docs/screenshots/zft_studio_linux_light.png)

Linux dark theme:

![zft_studio Linux dark theme](docs/screenshots/zft_studio_linux_dark.png)

### Built-in web console

Visit it directly after starting the server; no external web server is required. The login page has brand information on the left and the password form on the right; the console includes directory stats, a file table, upload queue, progress overlay and a desktop client download entry.

Light login page:

![Web console light login](docs/screenshots/web_login_light.png)

Dark login page:

![Web console dark login](docs/screenshots/web_login_dark.png)

Light console (file list and desktop client entry):

![Web console light main view](docs/screenshots/web_console_light.png)

Dark console:

![Web console dark main view](docs/screenshots/web_console_dark.png)

“Download desktop client” dialog (lists packages from `--client-dir`):

![Web download client dialog](docs/screenshots/web_clients_light.png)

Console after a successful Chinese filename upload (toast and transfer overlay):

![Web upload success](docs/screenshots/web_upload_light.png)

## License

Original parts are licensed under the MIT License; see [LICENSE](LICENSE). Third-party attribution and licenses are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).

## About the author

Author: 老张 (PassByYou888). This project turns LingoFuse's encrypted transport into a practical everyday replacement for FTP so file deployment and maintenance are both safer and simpler. Version 3.0.0 rebuilds the desktop studio to current LCL standards, adds MCP support and ships installers with bundled dependencies, so Windows, Linux and browsers can all manage server files and AI tools can take over safely. Issues and PRs are welcome; compile and verify it yourself before adoption, and in production evaluate password management, exposed ports and backup policy first. Maintained since 2026; status follows repository commits and Issues.