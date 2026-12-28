# zFileTunnel-LF

> English version: [README_en.md](README_en.md) | 中文版: [README.md](README.md)

**zFileTunnel-LF is an encrypted file tunnel over the LingoFuse mesh — a server, desktop client, CLI, built-in web console and MCP bridge that replace plaintext FTP for server file deployment, maintenance and AI-tool integration (Pascal / Lazarus / Free Pascal, MIT License, current version 5.2.3).**

## What this repository is for

- **Encrypted replacement for plaintext FTP**: every chunk is sealed with AES-256-CBC + HMAC-SHA256; passwords never travel on the wire and are used through a PBKDF2-HMAC-SHA256 challenge-response handshake.
- **Server + clients + web console as one set**: `zft_server` confines the target server to a sandbox root directory and serves both the LingoFuse encrypted port and the built-in web console; `zft_cli` provides scripted maintenance; `zft_studio` is a cross-platform LCL desktop client; a browser can log in to the web console to browse, upload, download, rename, delete, manage folders and download desktop client packages.
- **Product-grade desktop client (full 5.2.0 Flux Workbench redesign)**: follows the latest Z-Studio 2.15 Flux Workbench and light-first guidelines — a 76 px icon navigation rail (gradient Z brand tile + Files / MCP / Help / Server shortcut / Theme), a 64 px top command bar, dual rounded-16 `TZCardPanel` file cards with 60 px custom-painted lists, collapsible transfer queue + YaHei activity log, indigo-purple gradient primary buttons, `TZToggleSwitch` pill switches, MCP 14-tool card page, help page and 72 Suite UI icons; Windows GDI+ uses `AntiAliasGridFit` text rendering to eliminate colored fringes/blur; always starts in light theme (dark is a session-only toggle) with sanitized log paths; 1360×860 default with 1120×720 responsive narrow layout.
- **Login fix (5.2.1)**: fixes the 5.2.0 login dialog opening with focus on the server-address field and selecting it, so typing/pasting the server's random password overwrote the address and connections failed. Focus now starts in the password field; pasting the server console's copied connection summary (`服务地址：… 口令：…`) into either the address or password field parses both values; Web-console URLs, passwords in the address field and missing ports get immediate Chinese hints; in-progress connections and wrong-password/unreachable-server errors show clear messages.
- **Full real-device UI acceptance and consistency fixes (5.2.3)**: replaced the five native Studio message/input/confirm dialogs with Flux Workbench modal forms (`zftstudio.modal.lfm/.pas`), default light theme with matching buttons, inline validation and danger confirm; fixed premature card-height measurement clipping text on the Help and MCP pages; fixed double-fire on single clicks; implemented the listed F1/F5/Ctrl+N/Ctrl+Shift+N/Ctrl+Shift+U/Ctrl+J/Ctrl+Q shortcuts; clicking Server now reuses/focuses an existing graphical-server window instead of spawning hidden duplicates; removed the bright native scrollbar from the dark server log; fixed UTF-8 Chinese filename uploads (UTF-8 path token + `u8hex:` AAD with legacy fallback); added Web console empty-name validation and mobile-sidebar close reset.
- **Web console dialog fix (5.2.2)**: fixes the Download desktop clients, About and file details dialogs where clicking Close / Got it raised `b.onClick is not a function` and left the modal open. Footer buttons without an explicit callback now close the dialog by default. Adds `scripts/web_ui_click_smoke.py`, a 48-check real-browser click regression, and completes full-system simulated-click testing across the console server, graphical server and desktop client.
- **Graphical server console (new in 5.1.0, redesigned in 5.2.0)**: `zft_server_gui` shares the same light Flux Workbench UI (1120×820, rounded input shells, pill toggles, uncut status details, YaHei logs with sanitized paths) and lets users pick a shared folder, generate a password, start the encrypted service with one click, view live logs, copy connection details and open the Web console — no CLI knowledge required. `zft_server` also fixes Windows console mojibake and immediate exit: double-clicking with no arguments enters one-click local sharing and opens the Web console; `--help` and errors print clear Chinese text and pause on failure.
- **MCP support (expanded to 14 tools in 5.1.0, carried forward in 5.2.0)**: `zft_mcp` speaks stdio and Streamable HTTP (`POST /mcp`) with `zft_ping`, `zft_list`, `zft_stat`, `zft_hash`, `zft_mkdir`, `zft_rename`, `zft_remove`, `zft_upload`, `zft_download`, `zft_upload_tree`, `zft_download_tree`, `zft_read_text`, `zft_write_text` and `zft_search`; `--local-root` sandbox, `--readonly`, and Bearer/`X-MCP-Token` auth; verified end-to-end with a real Z-AgentHub instance.
- **Installer carries the agent knowledge base**: packages include `agent-kb/` (`Z-AGENTHUB.md`, `AGENTS.md`, `TOOLS.md`, `mcp-config.z-agenthub.json` and playbooks) so agents can immediately follow rules and drive uploads, downloads, search, text maintenance and release checks through MCP.
- **Standalone installers**: Windows x64 Inno Setup 6 `setup.exe` (Start Menu/Desktop shortcuts, Agent KB shortcut, uninstall entry, embedded icon, `/Q` silent install) plus a portable zip; Linux x86_64 `tar.gz` (`install.sh` checks GTK2 and installs a desktop entry + icon); macOS source build helper (creates an `.app` bundle with `.icns` icon).
- **Security boundary lives on the server**: absolute paths, `..`, ADS colons, Windows reserved device names and symlinks/reparse points are rejected; write operations are refused in read-only mode. The web console uses HMAC challenge login, HttpOnly + SameSite=Strict session cookies and a custom CSRF header; MCP local file access is confined to `--local-root`.
- **Reusable core library and turnkey open-source tool**: clearly layered Pascal units under `source/` can be embedded in your own Pascal programs, and the whole repo works out of the box as an operations tool; the web frontend and static assets are embedded into the server binary with no Python, Node or external web server required.

### Typical use cases

- Encrypted file deployment and rollback for servers that lack a graphical deploy tool.
- Maintaining directories on several machines over a LAN or trusted network instead of plaintext FTP.
- Teams mixing Windows / Linux desktop clients and an occasional browser, all sharing server permissions and a file sandbox.
- Letting Claude Desktop, Cursor, Z-AgentHub and other MCP clients safely read/write server files, search trees or deploy artifacts via `zft_mcp`.
- Learning how to register file operations as LingoFuse APIs and expose both web and MCP management in one process.

## How it works and security model

``mermaid
flowchart LR
  Studio["zft_studio (LCL desktop)"] --> Client["TFTClient high-level client"]
  Cli["zft_cli (CLI)"] --> Client
  Mcp["zft_mcp (MCP stdio/HTTP)"] --> Client
  Browser["Browser (built-in web console)"] --> Web["TFTWebServer<br/>HTTP API + embedded frontend"]
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE request/response frames"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 LingoFuse APIs"]
  LF --> Mesh["LingoFuse TCP mesh (default 9897)"]
  Web --> Service["TFileTunnelService<br/>auth, path sandbox, chunks, hashing"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service
  Service --> Disk["Server sandbox root directory"]
``

- **Transport**: LingoFuse handles TCP connection, app registration and API callback dispatch; `Z.FileTunnel.LingoFuse` registers 17 APIs: `ping`, `challenge`, `auth`, `logout`, `list`, `stat`, `mkdir`, `remove`, `rename`, `hash`, `upload_begin`, `upload_chunk`, `upload_commit`, `upload_abort`, `download_begin`, `download_chunk`, `download_end`.
- **Application protocol**: requests and responses use TDFE frames with scalar fields first and optional binary payloads last; chunk payloads are sealed as `IV(16) || ciphertext || HMAC-SHA256(32)`.
- **Authentication & sessions**: `challenge` returns a 32-byte random nonce; the client derives `AuthKey = PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` and answers with `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))`; on success the server issues a session token and derives chunk encryption/MAC keys.
- **Web console**: `Z.FileTunnel.Web` uses FPC `fphttpserver` on a background thread (default `0.0.0.0:9898`) and shares the same `TFileTunnelService` instance and password; sessions are random cookies, write operations require the `X-ZFT-Web: 1` header; frontend sources live in `web/` and are embedded into `Z.FileTunnel.WebAssets.pas` by `scripts/embed_web.py`. `/downloads/client/<name>` serves desktop client packages from `--client-dir`.
- **MCP bridge**: `Z.FileTunnel.MCP` implements JSON-RPC 2.0 / MCP `2025-06-18` (also accepts `2025-03-26`, `2024-11-05`) on top of `TFTClient`; `zft_mcp` offers stdio and HTTP (default `127.0.0.1:19899/mcp`). Tool errors return `isError:true`, unknown tools return `-32602`,
otifications/initialized` returns HTTP 202 with an empty body; HTTP checks `Authorization: Bearer` or `X-MCP-Token`; `GET /health` returns readiness and the live tool count.
- **Integrity & resume**: every chunk is AAD-bound (upload binds uploadId, index, offset, plaintext length and remote relative path; download binds downloadId etc.), so substitution, reordering or truncation is rejected by HMAC. Uploads write `<target>.zft.part`, stream SHA-256 and compare with the client's claim before atomic rename; downloads resume from a local `.zft.part` and only publish when local SHA-256 matches the server.
- **Path sandbox**: the server accepts only paths relative to the sandbox root and rejects absolute paths, `..`, colons/ADS, trailing dots/spaces on Windows, reserved names (`CON/PRN/AUX/NUL/COM1-9/LPT1-9`) and symlinks/reparse points; deleting the root is forbidden.

See [docs/PRODUCT.md](docs/PRODUCT.md), [docs/DESIGN.md](docs/DESIGN.md), [docs/architecture.md](docs/architecture.md), [docs/protocol.md](docs/protocol.md) and [docs/security.md](docs/security.md) for details.

## Repository layout and quick start

- `source/` — 8 core units: `Z.FileTunnel.Crypto`, `Z.FileTunnel.Protocol`, `Z.FileTunnel.Service`, `Z.FileTunnel.LingoFuse`, `Z.FileTunnel.Client`, `Z.FileTunnel.Web`, `Z.FileTunnel.WebAssets` (generated embedded frontend), `Z.FileTunnel.MCP`.
- `web/` — self-contained web console frontend: `index.html`, `app.css`, `app.js`, `logo.svg` (no external CDN).
- `demos/zft_server/` — server CLI: root directory, listen address, password, read-only, chunk size and built-in web console flags.
- `demos/zft_cli/` — operations CLI: `ping`, `ls`, `stat`, `mkdir`, `mv`, `rm`, `hash`, `upload`, `download`.
- `demos/zft_selftest/` — 63 automatic checks: crypto vectors, protocol frames, service layer, path sandbox, resume and LingoFuse loopback.
- `demos/zft_studio/` — cross-platform LCL desktop client: `zftstudio.main.lfm/.pas`, `zftstudio.login.lfm/.pas`, `zftstudio.theme.pas`, `zft_studio.lpi/.lpr/.rc/.res`; standard LCL controls in `.lfm` forms.
- `demos/zft_mcp/` — MCP bridge: stdio and HTTP transports with 14 file management tools.
- `assets/` — application icons (`zft.ico`, `zft.icns`, `zft_icon_256.png`, `zft_icon.svg`) and theme glyphs (`assets/icons/`).
- `agent-kb/` — Z-AgentHub agent knowledge pack: rules, 14-tool reference, MCP config fragment, deploy and maintenance playbooks.
- `installers/` — Windows/Linux/macOS installers, `deps-manifest.json`, `mcp-config.example.json` and output directory `installers/dist/`.
- `demos/pmmake.pms` and five `.lpi` projects. Each demo keeps a vendored `Z.Define.inc` matching `dep/zNetV2/source/Z.Define.inc`.
- `dep/` — vendored LingoFuse, zNetV2 and zIPC sources and runtime binaries so a clone builds directly.
- `docs/` — product definition, design notes, architecture, protocol, security, UI design, verification records and real screenshots.
- `scripts/embed_web.py` — packs `web/` into `Z.FileTunnel.WebAssets.pas` (run after frontend edits, then rebuild the server).
- `scripts/web_smoke.py` — stdlib-only web console API smoke test.
- `scripts/mcp_smoke.py` — stdlib-only MCP end-to-end test (HTTP + stdio + read-only + Chinese paths + recursive tree/text/search).
- `scripts/test_agenthub_e2e.py` — real Z-AgentHub integration test for all 14 MCP tools.
- `scripts/make_icons.py` — deterministic Pillow generator for `.ico`, PNGs and theme glyphs.
- `scripts/build_windows_installer.ps1` — builds the Windows portable zip and an Inno Setup 6 installer (wizard + silent install; bundles the 6 exes, `z_ipc_64.dll`, `assets/` incl. 72 UI icons, `agent-kb/`, `web/`, `docs/` and dependency manifests).
- `scripts/verify-selfcontained.ps1` — self-contained and absolute-path verification script.
- `build.ps1` / `build.cmd` — one-shot Windows build scripts.

### Generating projects and building

``powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
``

The Windows desktop icon is embedded via `demos/zft_studio/zft_studio.rc` and the vendored `zft_studio.res`; after changing `assets/zft.ico`, regenerate the `.res` with FPC's bundled `windres`. On Linux, compile the console/MCP projects and the LCL GTK2 studio with FPC/Lazarus. The Lazarus projects can be opened on macOS (L3 source-level support, not verified on real hardware; `installers/macos/build_and_install.sh` builds a Cocoa desktop app, packages a `.app` bundle and installs). After editing `web/`:

``powershell
python scripts\embed_web.py
``

Binaries are written to `Binary/`: `zft_server.exe`, `zft_cli.exe`, `zft_selftest.exe`, `zft_studio.exe`, `zft_mcp.exe` (extension-less on Linux). Build the Windows installer with:

``powershell
powershell -ExecutionPolicy Bypass -File scripts\build_windows_installer.ps1
``

Artifacts appear in `installers/dist/`: `zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`, `...portable.zip` and `SHA256SUMS-windows-v5.2.3.txt`.

### Installation and dependencies

- **Windows x64**: run `zFileTunnel-LF_v5.2.3_windows-x64-setup.exe`. It installs to `%LOCALAPPDATA%\Programs\zFileTunnel-LF`, creates Start Menu/Desktop shortcuts for both `zFileTunnel Studio` and `zFileTunnel 服务端控制台` with the custom icon, an Agent KB shortcut and a per-user uninstall entry (Settings → Apps or Start Menu). The package contains all 6 executables (`zft_studio.exe`, `zft_server_gui.exe`, `zft_server.exe`, `zft_cli.exe`, `zft_mcp.exe`, `zft_selftest.exe`), web assets, docs, licenses, `assets/` icons, `agent-kb/` knowledge pack and `deps-manifest.json`; **no Python / Node.js / .NET / Java / VC++ runtime is required** — the Pascal runtime and LCL are statically linked and only Windows system DLLs are used. Switches: `/Q` silent install; the uninstaller accepts `-Quiet` and `-InstallDir`.
- **Linux x86_64**: extract `zFileTunnel-LF_v5.2.3_linux-x86_64.tar.gz` and run `./install.sh` (`ZFT_INSTALL_DIR`, `ZFT_BIN_DIR` override paths). `install.sh` checks GTK2 runtime libraries (Debian/Ubuntu: `sudo apt-get install libgtk2.0-0 libgdk-pixbuf2.0-0 libpango-1.0-0 libx11-6`), installs `~/.local/bin` symlinks, a desktop entry using `assets/zft_icon_256.png`, plus `assets/` and `agent-kb/`; `zft_server / zft_cli / zft_mcp / zft_selftest` need glibc only. Uninstall with `~/.local/opt/zFileTunnel-LF/uninstall.sh`.
- **macOS**: L3 source-level support, not built on real hardware here. With Xcode CLT and Lazarus/FPC, run `installers/macos/build_and_install.sh` from the source tree to build the Cocoa desktop binary, create `zFileTunnel Studio.app` with `zft.icns`, and install to `~/.local/opt/zFileTunnel-LF` (including `assets/` and `agent-kb/`); run `zft_selftest` to verify.

### Starting the server (with web console)

``powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --web 0.0.0.0:9898 --client-dir .\clients
``

The password may also come from `ZFT_PASSWORD`; without `--password` the server prompts interactively. It prints `root / listen / advert / app / label / readonly / chunk / web / clients` on startup and `calls / auths / bytes_up / bytes_down` on exit. Press Enter to stop.

- `--web=0.0.0.0:9898` sets the web console listen address (default `0.0.0.0:9898`; a bare port binds all interfaces); `--no-web` disables the console and keeps only the LingoFuse encrypted port.
- `--client-dir=<dir>` points to desktop client packages; the web console's "Download desktop client" dialog lists files there and serves them via `/downloads/client/<name>`.
- The web console and native clients share the same password, sandbox root and read-only switch; browser, `zft_studio`, `zft_cli` and `zft_mcp` can all be online at once.

### Using the CLI client

``powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
``

`ping` uses the low-level LingoFuse layer and needs no application authentication; use it to check whether the server is alive.

### Desktop GUI

Run `zft_studio.exe` (`zft_studio` on Linux). A standalone Flux Workbench login window appears first (gradient header + card form): enter server address/username/password and connect, or click "Start local demo" to launch an in-process loopback demo server (127.0.0.1:19897) and connect automatically. In the main window the card sidebar switches between Files, MCP Automation and Help & Shortcuts while showing server status; double-click folders to enter, double-click local files to upload, double-click remote files to download; drop OS files into the window to upload them to the current remote directory; supports `Ctrl+C` / `Ctrl+V` copy/paste, `F5` refresh, and context menus (upload/download/new folder/rename/delete/verify SHA-256). The bottom queue card collapses and splits against the log card via a draggable splitter. `--smoke --auto` runs the full 49-check demo and exits; `--theme=light|dark|system` switches theme; `--shot=<png>`, `--shot-login=<png>`, `--shot-mcp=<png>`, `--shot-narrow=<png>` save real client-area screenshots.

### Using the MCP server

stdio mode (for Claude Desktop / Cursor etc.; pass the password via `--password-file` or `ZFT_PASSWORD`):

``powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=stdio
``

HTTP mode (defaults to `127.0.0.1:19899/mcp`, override with `--http` and `--http-path`; always set `--token` in production):

``powershell
zft_mcp.exe --endpoint=127.0.0.1:9897 --user=deploy --password-file=.\client.pass --local-root=.\mcp-local --transport=http --http=127.0.0.1:19899 --http-path=/mcp --token=change-me-mcp-token
``

- Client configuration examples live in `installers/mcp-config.example.json`; the Z-AgentHub rules and config fragment are installed under `agent-kb/` (`mcp-config.z-agenthub.json`, `Z-AGENTHUB.md`, `AGENTS.md`, `TOOLS.md`).
- Tools (14): `zft_ping`, `zft_list`, `zft_stat`, `zft_hash`, `zft_mkdir`, `zft_rename`, `zft_remove`, `zft_upload`, `zft_download`, `zft_upload_tree`, `zft_download_tree`, `zft_read_text`, `zft_write_text`, `zft_search`.
- Safety: local paths stay inside `--local-root` (escapes rejected); `--readonly` or a read-only server blocks writes (read-only still allows reading text and search); missing/wrong HTTP tokens return 401.
- Health: `GET http://127.0.0.1:19899/health` returns `ok/server/version/transport/path/authRequired/tools/calls`.

### Using the web console

Open `http://<server>:9898/` in a browser and log in with the server password to:

- browse directories, click into folders, go up and refresh;
- drag-and-drop or pick files to upload (chunked upload, Chinese and spaced file names supported);
- download, rename and delete files/folders, inspect size/mtime and trigger SHA-256 verification;
- view and download desktop client packages from `--client-dir` in "Download desktop client";
- switch between light and dark themes, visually consistent with the desktop client.

## Verification and boundaries

- **Selftest**: `zft_selftest` covers SHA-256, HMAC (RFC 4231), PBKDF2, AES-256 (FIPS-197 C.3), empty-plaintext/tamper/AAD rejection, TDFE rounds, auth, path sandbox, chunked upload/download, resume, read-only, logout and LingoFuse loopback; `RESULT pass=63 fail=0` on both Windows and Linux.
- **Web smoke**: `scripts/web_smoke.py` covers static assets, security headers, challenge login, cookie attributes, unauthenticated rejection, CSRF header check, mkdir/upload chunks/Chinese spaced names/hash/rename/chunked download/delete/out-of-bounds rejection/client package download/logout; `RESULT pass=33 fail=0` on both platforms.
- **MCP smoke**: `scripts/mcp_smoke.py` covers `/health`, 401 auth, `initialize` version negotiation, 202 notifications, schemas and calls for all 14 tools, Chinese spaced 180 KB round-trip, UTF-8 text read/write and truncation, recursive upload/download tree, Chinese search, `local-root` escape rejection, recursive/non-recursive delete, unknown tool `-32602`, read-only interception and stdio line interaction; `MCP_SMOKE_OK pass=50 fail=0`.
- **Real Z-AgentHub E2E**: `scripts/test_agenthub_e2e.py` starts a real Z-AgentHub with `zft_server`/`zft_mcp`, verifies `/api/tools` exposes 14 `mcp__zfiletunnel__zft_*` tools and calls ping/write_text/read_text/upload_tree/search/download_tree/hash through the Hub; `ZFT_AGENTHUB_E2E_OK pass=14 fail=0`.
- **Desktop GUI smoke**: `zft_studio --smoke --auto` reports `SMOKE_OK pass=58 fail=0` on Windows x64 (light/dark) and Linux x86_64 + GTK2 + Xvfb (light/dark), covering Flux Workbench structure (76 px icon rail, 64 px top command bar, dual file cards, painted lists, 72 UI icons), password-field login focus, pasted connection-summary parsing, address validation and wrong-password hints, login-dialog connect/auth, local/remote listing, upload/download with SHA-256, directory operations, queue collapse/expand, MCP 14-tool page, help page, theme switching, narrow layout and real client-area screenshots; a real external `zft_server.exe` was also tested end-to-end (open server → type password + Enter in studio and connect).
- **Installer**: the Windows Inno Setup 6 installer (`/VERYSILENT` tested) installs the 6 exes (including `zft_server_gui.exe`) + `z_ipc_64.dll` + `assets/` + `agent-kb/`; Start Menu/Desktop shortcuts, uninstall registry entry, installed `zft_selftest` (63/0), installed `zft_studio --smoke` (58/0) and uninstall cleanup were verified on Windows x64; the Linux package was verified on Linux x86_64 for install, GTK2 check, desktop icon, Agent KB, installed selftest/studio smoke and uninstall.
- **Cross-process CLI**: verified on Windows x64 and Linux x86_64 with Chinese folders and Chinese spaced names for `mkdir`, `upload`, `hash`, `ls`, `download`, `mv`, `rm --recursive`, with matching SHA-256.
- **Platform coverage**: Windows x64 and Linux x86_64 are fully verified (server, CLI, MCP, selftest, LCL GUI, web console and installer scripts). **macOS is source-level support (L3)**: POSIX paths, `DARWIN` fonts and Unix screenshot branch exist, the LCL project opens in macOS Lazarus, and `installers/macos/build_and_install.sh` produces a `.app`/`.icns`, but there is no macOS hardware or cross-compiler in this repository, so it is neither built nor run here; Delphi is unverified. AES has standard single-block vectors and loopback only, no external OpenSSL/.NET interop test. `ipc:` local endpoints, multi-client concurrency, multi-GB files and reconnect are unverified boundaries.
- **What it is not**: this is not a full FTP protocol implementation, opens no passive data ports and has no per-user ACL tiers; it exposes a single server process confined to one sandbox root with a single-password model. The web console and MCP HTTP are plaintext HTTP by default — use them only on trusted networks or behind an HTTPS reverse proxy; when exposed, set an MCP `--token` and restrict ports with a firewall.

## Dependencies and code size

- **Dependencies**: the core library uses vendored `dep/lingofuse`, `dep/zNetV2` (including `source/sec`) and `dep/zIPC`; LingoFuse depends on zNetV2's `Z.Core`, `Z.DFE` and network units; the web console and MCP HTTP only need FPC's bundled `fphttpserver` and `fcl-json`, and the frontend has zero external dependencies. Running compiled binaries needs no Python/Node. `dep/zNetV2/binary/` keeps upstream zIPC runtime and third-party allocator binaries (only needed for IPC).
- **Code size**: 8 core units in `source/` (including web server, embedded frontend assets and MCP bridge); 4 files in `web/`; 5 demos in `demos/` plus `demos/pmmake.pms`; icons/glyphs in `assets/`; the agent knowledge pack in `agent-kb/`; installers and dependency manifests in `installers/`; docs cover product, design, architecture, protocol, security, UI, verification, self-build and dependency patch notes with real screenshots.
- **AI regeneration cost estimate**: roughly 600k tokens of context for the core library, web frontend, MCP and demos (a rough estimate that varies with model and context trimming); vendored dependencies excluded.

## Z-Series Tool System and Repository Links

- Base of the tool system: Z-AgentHub (including the Z-AgentHub RAG information support subsystem).
- Tools that depend on Z-AgentHub: Z-AgentHub RAG, Z-AgentChat, ZSearch Studio, zWiki-LF.
- Layering: Z-AgentChat is the top-level application; below it sits ZSearch Studio in the middle; the base is Z-AgentHub (with RAG).
- Retrieval chain: when Z-AgentChat triggers a search, it forwards the request to ZSearch Studio; ZSearch Studio decides by environment whether to search zWiki-LF, and forwards the query to Z-AgentHub RAG at the same time.
- This repository: This repository is one of the tools in the Z-series tool system; it does not sit directly on the Z-AgentChat → ZSearch Studio → zWiki-LF / Z-AgentHub RAG retrieval chain.

### Other Z-series tool repositories

- Z-Studio Desktop: https://github.com/PassByYou888/Z-Studio
- Z-AgentHub (with RAG): https://github.com/PassByYou888/Z-AgentHub
- Z-AgentChat: https://github.com/PassByYou888/Z-AgentChat
- ZSearch Studio: https://github.com/PassByYou888/ZSearch-Studio
- Z-MediaStudio: https://github.com/PassByYou888/Z-MediaStudio
- Z.ImLang Studio: https://github.com/PassByYou888/Z-ImLang
- zCaption Studio (zCaption-LF): https://github.com/PassByYou888/zCaption-LF
- zWiki-LF: https://github.com/PassByYou888/zWiki-LF
- Z-Snap: https://github.com/PassByYou888/Z-Snap
- zSDCPP-LF (zSDStudio): https://github.com/PassByYou888/zSDCPP-LF
- zShell (remote execution studio): https://github.com/PassByYou888/zShell

## Screenshots and demos

### LCL desktop client `zft_studio` (Windows)

`zft_studio` is the graphical client (fully redesigned in 5.2.0 on top of Z-Studio 2.15 Flux Workbench): a standalone login window (indigo-purple gradient header + white rounded card + site menu button + purple pill switch); the main window has a 76 px icon rail (Files / MCP / Help / Server shortcut / Theme), a 64 px top command bar, dual local/server file cards with 60 px list rows and rounded selection bars, collapsible queue card + YaHei activity log card and a 28 px status bar; forms are declared in `.lfm` with events bound in `.pas`, and custom controls sit on the cross-platform `ZFTStudio*` surface (Windows GDI+ `AntiAliasGridFit` / Linux LCL Canvas); always starts light (dark is a session-only toggle), sanitizes absolute paths from the layout, and resizes freely.

Windows light main window (1360×860, after an automated upload/download verification):

![zft_studio Windows light main window](docs/screenshots/zft_studio_light.png)

Windows dark main window:

![zft_studio Windows dark main window](docs/screenshots/zft_studio_dark.png)

Standalone login dialog (light / dark):

![zft_studio login light](docs/screenshots/zft_studio_login_light.png)

![zft_studio login dark](docs/screenshots/zft_studio_login_dark.png)

MCP & automation page (14 agent tools, light / dark):

![zft_studio MCP light](docs/screenshots/zft_studio_mcp_light.png)

![zft_studio MCP dark](docs/screenshots/zft_studio_mcp_dark.png)

1120×720 narrow window layout (light / dark; log card auto-hidden, type column hidden, dual panes never overlap):

![zft_studio narrow light](docs/screenshots/zft_studio_narrow_light.png)

![zft_studio narrow dark](docs/screenshots/zft_studio_narrow_dark.png)
Graphical server console `zft_server_gui` (5.2.0 redesign: 1120×820, rounded input shells, purple pill switches, uncut status details and YaHei logs):

### LCL desktop client `zft_studio` (Linux GTK2)

Linux light / dark main window:

![zft_studio Linux light](docs/screenshots/zft_studio_linux_light.png)

![zft_studio Linux dark](docs/screenshots/zft_studio_linux_dark.png)

Linux login dialog (light / dark):

![zft_studio Linux login light](docs/screenshots/zft_studio_linux_login_light.png)

![zft_studio Linux login dark](docs/screenshots/zft_studio_linux_login_dark.png)

Linux MCP page (light / dark):

![zft_studio Linux MCP light](docs/screenshots/zft_studio_linux_mcp_light.png)

![zft_studio Linux MCP dark](docs/screenshots/zft_studio_linux_mcp_dark.png)

Linux 1000×667 narrow window (light / dark):

![zft_studio Linux narrow light](docs/screenshots/zft_studio_linux_narrow_light.png)

![zft_studio Linux narrow dark](docs/screenshots/zft_studio_linux_narrow_dark.png)

### Built-in web console

Once the server is running, open it in a browser; no external web server is needed. Since 5.2.0 the web console shares the indigo-purple light Flux Workbench look with the desktop apps: light by default (dark is a session-only toggle), white cards, blue-gray shadows, a 76 px translucent top bar and indigo-purple gradient buttons/logo; the login page has a brand panel and password form, while the console provides directory stats, a file table, upload queue, transfer progress overlay, desktop client downloads and action dialogs.

Light / dark login page:

![web console light login](docs/screenshots/web_login_light.png)

![web console dark login](docs/screenshots/web_login_dark.png)

Light / dark console main view (file list and desktop client downloads):

![web console light main view](docs/screenshots/web_console_light.png)

![web console dark main view](docs/screenshots/web_console_dark.png)

"Download desktop client" dialog and the "New folder" action dialog:

![web download client dialog](docs/screenshots/web_clients_light.png)

![web new folder dialog](docs/screenshots/web_newfolder_light.png)

## License

Original parts are MIT License, see [LICENSE](LICENSE); third-party attributions and licenses are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).

## About the author

Author: 老张 (PassByYou888). This project turns LingoFuse's encrypted transport into a practical everyday replacement for FTP so file deployment and maintenance are safer and simpler. Version 5.2.0 rebuilds the desktop studio around modern UI standards and mainstream FTP client habits; 5.2.1 fixes login-dialog focus and connection guidance; 5.2.2 fixes Web console dialog buttons; 5.2.3 completes real-device UI acceptance and unifies modal dialogs, text cards, shortcuts and server launching; MCP provides 14 agent tools, and installers ship with custom icons and the Z-AgentHub knowledge pack, so Windows, Linux and browsers can all manage server files and AI tools can take over safely. Issues and PRs are welcome; compile and verify it yourself before adoption, and in production evaluate password management, exposed ports and backup policy first. Maintained since 2026; status follows repository commits and Issues.
