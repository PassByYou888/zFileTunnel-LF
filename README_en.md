# zFileTunnel-LF

> English version: [README_en.md](README_en.md) | 中文版：[README.md](README.md)

**zFileTunnel-LF is an encrypted file tunnel over the LingoFuse mesh — a server, desktop/CLI clients and a built-in web console that replace plaintext FTP for server file deployment, maintenance and controlled retrieval (Pascal / Lazarus / Free Pascal, MIT License, current version 2.0.0).**

## What this repository is for

- **An encrypted replacement for plaintext FTP**: every chunk is sealed with AES-256-CBC + HMAC-SHA256; passwords never cross the wire and are derived with PBKDF2-HMAC-SHA256 for challenge-response authentication.
- **Server, clients and web console as a set**: `zft_server` confines one root folder on the target server as a sandbox and exposes both a LingoFuse encrypted endpoint and a built-in web console; `zft_cli` provides scriptable maintenance commands; `zft_studio` is a modern LCL desktop studio; a browser can log in, browse, upload, download, rename, delete, manage folders and fetch client packages.
- **Built for deployment and maintenance**: directory browsing, mkdir, rename, recursive remove, SHA-256 verification, resumable upload/download and a read-only mode.
- **Server-side security boundary**: rejects absolute paths, `..`, ADS colons, Windows reserved device names and symlinks/reparse points; write operations are refused in read-only mode. The web console adds HMAC challenge login, an HttpOnly + SameSite=Strict session cookie and a custom request-header CSRF guard.
- **Reusable core library**: the layered Pascal units under `source/` can be embedded in your own program, or you can use `Z.FileTunnel.LingoFuse` alone to join a LingoFuse mesh.
- **An out-of-the-box open-source tool**: deploy one `zft_server` on the server and grab desktop/CLI clients when needed; the web frontend and static assets are embedded into the server binary, with no Python, Node or external web server required.

### Typical uses

- Encrypted file publishing and rollback for servers without a graphical deployment tool.
- Maintaining directories across machines on a LAN or trusted network instead of configuring plaintext FTP.
- Letting some teammates use the desktop client while others use a browser against the same server sandbox and read-only setting.
- Studying a LingoFuse sample that registers file operations as LingoFuse APIs and serves a web management entry in the same process.
- Serving as the transport layer of a self-hosted sync, backup or deployment tool.

## How it works and its security model

```mermaid
flowchart LR
  Studio["zft_studio (LCL GUI)"] --> Client["TFTClient high-level client"]
  Cli["zft_cli (command line)"] --> Client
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
- **Web console**: `Z.FileTunnel.Web` uses FPC `fphttpserver` on a background thread (default `0.0.0.0:9898`) and shares the same `TFileTunnelService` instance and server password. Sessions use a random cookie; mutating requests require `X-ZFT-Web: 1`. The frontend lives under `web/` and is embedded into `Z.FileTunnel.WebAssets.pas` by `scripts/embed_web.py`. The endpoint `/downloads/client/<file>` serves client packages from `--client-dir`.
- **Integrity and resume**: each chunk carries AAD binding uploadId or downloadId, index, offset, plaintext length and the remote relative path for uploads; substitution, reordering or truncation is rejected by the HMAC. Uploads write `<target>.zft.part`, stream-compute SHA-256 at commit and atomically rename only after matching the client's digest. Downloads resume from a local `.zft.part` and rename only after the local SHA-256 matches the server's.
- **Path sandbox**: the server accepts only paths relative to the sandbox root, rejecting absolute paths, `..`, colons/ADS, trailing Windows dots/spaces and reserved device names (`CON`, `PRN`, `AUX`, `NUL`, `COM1-9`, `LPT1-9`), as well as symlinks and reparse points; removing the root is forbidden.

See [docs/architecture.md](docs/architecture.md), [docs/protocol.md](docs/protocol.md) and [docs/security.md](docs/security.md).

## Repository layout and quick start

- `source/` — 7 core units: `Z.FileTunnel.Crypto`, `Z.FileTunnel.Protocol`, `Z.FileTunnel.Service`, `Z.FileTunnel.LingoFuse`, `Z.FileTunnel.Client`, `Z.FileTunnel.Web`, `Z.FileTunnel.WebAssets` (embedded frontend assets generated by script).
- `web/` — self-contained web console frontend: `index.html`, `app.css`, `app.js`, `logo.svg` (no external CDN).
- `demos/zft_server/` — server console program: root, listen address, password, read-only, chunk size and built-in web console options.
- `demos/zft_cli/` — client console program: `ping`, `ls`, `stat`, `mkdir`, `mv`, `rm`, `hash`, `upload`, `download`.
- `demos/zft_selftest/` — 63 automated checks: crypto vectors, protocol frames, service layer, path sandbox, resume and LingoFuse loopback.
- `demos/zft_studio/` — LCL graphical studio: custom rounded cards and file lists, dual local/remote lists, progress bar, log and light/dark themes (`.lfm` + `.pas` + `zftstudio.controls.pas` + `zftstudio.theme.pas`).
- `demos/pmmake.pms` and four `.lpi` files — Pascal Make project script and Lazarus project files. The `Z.Define.inc` beside each demo is a vendored copy for compilation includes, identical to `dep/zNetV2/source/Z.Define.inc`.
- `dep/` — vendored LingoFuse, zNetV2 and zIPC sources and runtime binaries, so a fresh clone builds without any external Z tree.
- `docs/` — architecture, protocol, security, UI design, verification notes and real screenshots.
- `scripts/embed_web.py` — builds `Z.FileTunnel.WebAssets.pas` from `web/` (rerun after frontend edits).
- `scripts/web_smoke.py` — 35-case web console API smoke test using only the Python standard library.
- `scripts/verify-selfcontained.ps1` — self-contained and absolute-path audit.
- `build.ps1` / `build.cmd` — one-command Windows build scripts.

### Generate projects and build

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

Console demos and the LCL GTK2 build can also be compiled on Linux with FPC; the Lazarus project can be opened in Lazarus on macOS (source-level portability only, not compiled or verified on macOS here). After editing `web/`:

```powershell
python scripts\embed_web.py
```

Built executables go to `Binary/`: `zft_server.exe`, `zft_cli.exe`, `zft_selftest.exe`, `zft_studio.exe` (same names without `.exe` on Linux).

### Start the server (with web console)

```powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --web 0.0.0.0:9898 --client-dir .\clients
```

The password may also come from `ZFT_PASSWORD`; when no `--password` is given the program prompts interactively. It prints `root / listen / advert / app / label / readonly / chunk / web / clients`, and on exit prints `calls / auths / bytes_up / bytes_down`. Press Enter to stop.

- `--web=0.0.0.0:9898` sets the web console listen address (default `0.0.0.0:9898`; a bare port binds all interfaces); `--no-web` disables the web console and keeps only the LingoFuse endpoint.
- `--client-dir=<dir>` lists desktop client packages in the web console's "Download desktop client" dialog and serves them via `/downloads/client/<file>`.
- Browser sessions, `zft_studio` and `zft_cli` share the same password, sandbox root and read-only switch and can be online at the same time.

### Use the CLI client

```powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
```

`ping` goes directly through low-level LingoFuse without application authentication and is handy for checking liveness.

### Graphical studio

Run `Binary\zft_studio.exe` (`zft_studio` on Linux). Fill in endpoint/app/user/password and connect, or click the local demo button to start and join an in-process loopback service (127.0.0.1:19897). Double-click a local file to upload, a remote file to download, or a folder to enter it. `--smoke` runs one upload/download with SHA-256 checks and exits; `--theme=dark` selects the dark palette; `--shot=<png>` writes a client-area screenshot.

### Web console

Open `http://<server>:9898/` in a browser and sign in with the server password to browse folders, drag/drop or pick files to upload (chunked, UTF-8/space filenames), download, rename, delete, trigger SHA-256 verification, download client packages from `--client-dir`, and switch between the light and dark themes.

## Verification and boundaries

- **Automated self-test**: `zft_selftest` reported `RESULT pass=63 fail=0` on both Windows x64 and Linux x86_64 with FPC 3.2.2, covering SHA-256, HMAC (RFC 4231), PBKDF2, AES-256 (FIPS-197 C.3 vectors), empty plaintext/tamper/AAD rejection, TDFE round trips, authentication, path sandbox, chunked upload/download, resume, read-only, logout and LingoFuse loopback.
- **Web console tests**: `scripts/web_smoke.py` reported `RESULT pass=35 fail=0` on Windows x64 and Linux x86_64, covering console/static assets, security headers, challenge login, cookie attributes, unauthenticated rejection, CSRF header check, mkdir, 3-chunk upload, Chinese + space filename, hash, rename, chunked download, delete, escaping-path refusal, client package download and logout.
- **Desktop GUI tests**: `zft_studio --smoke` reported `SMOKE_OK pass=6 fail=0` on Windows x64 (light/dark) and on Linux x86_64 + GTK2 + Xvfb (light/dark); four desktop screenshots are under `docs/screenshots/`. Linux fixes covered `cthreads` startup, UTF-8 code page handling and LFM hint clipping.
- **Cross-process CLI test**: on Windows x64, `zft_server` + `zft_cli` performed `mkdir`, `upload`, `hash`, `ls`, `download`, `mv` and `rm --recursive` with Chinese directory and Chinese+space filenames and matching SHA-256; on Linux the same Chinese-path flow passed with `cmp` identical.
- **Platform coverage**: Windows x64 and Linux x86_64 are fully verified platforms (server, CLI, selftest, LCL studio and web console). **macOS is currently source-level portability only**: POSIX paths, `DARWIN` font handling and the Unix screenshot branch are in place and the LCL project opens in Lazarus on macOS, but there is no macOS machine or cross-compiler here — it has not been compiled or run. Delphi is not verified in this round. AES was checked with standard single-block vectors and local round trips, not external interop with OpenSSL/.NET. The `ipc:` local endpoint, multi-client concurrency, very large (GB-scale) files and reconnect after network loss remain unverified boundaries.
- **What this is not**: it is not an FTP protocol-compatible implementation, opens no passive data ports and does not implement per-user permission levels. It confines one server process to one sandbox root and uses a single-password authentication model. The web console defaults to plain HTTP; use it only on a trusted LAN or behind an HTTPS reverse proxy.

## Dependencies and code statistics

- **Dependencies**: the core library depends on vendored `dep/lingofuse`, `dep/zNetV2` (with `source/sec`) and `dep/zIPC`; LingoFuse depends on zNetV2 units such as `Z.Core`, `Z.DFE` and networking. The web console only uses FPC's bundled `fphttpserver`; the frontend has zero external dependencies. `dep/zNetV2/binary/` keeps upstream zIPC runtimes and third-party allocator binaries; running `zft_*` only needs `z_ipc_64.dll` if IPC is used.
- **Code size**: 7 core units under `source/` (about 10,200 lines including the web server and embedded frontend assets, where `Z.FileTunnel.WebAssets.pas` is generated from `web/`); 4 frontend files under `web/` (about 98 KB); 4 demos under `demos/` plus `demos/pmmake.pms`; documentation under `docs/` (architecture, protocol, security, UI, verification, self-contained build and dependency patch) and 10 real screenshots.
- **AI regeneration cost estimate**: roughly 450k tokens of context for the core library, web frontend and demos (a rough assumption that varies with model and context trimming); vendored dependencies are excluded.

## Screenshots and demos

### LCL desktop studio `zft_studio`

Connection and authentication cards on top, local files on the left, server files on the right, transfer progress and log below, and a status bar at the bottom. The UI uses custom rounded cards, flat buttons and file lists with 12pt+ body text and strictly consistent light/dark themes.

Windows light theme after an automatic upload and download verification:

![zft_studio Windows light theme](docs/screenshots/zft_studio_light.png)

Windows dark theme of the same screen:

![zft_studio Windows dark theme](docs/screenshots/zft_studio_dark.png)

Linux (GTK2 + Xvfb) light theme:

![zft_studio Linux light theme](docs/screenshots/zft_studio_linux_light.png)

Linux dark theme:

![zft_studio Linux dark theme](docs/screenshots/zft_studio_linux_dark.png)

### Built-in web console

Open the server's web port directly in a browser. The login page has brand copy on the left and the password form on the right; the console includes folder statistics, a file table, upload queue, transfer task overlay and the desktop client download entry.

Light login page:

![Web console light login](docs/screenshots/web_login_light.png)

Dark login page:

![Web console dark login](docs/screenshots/web_login_dark.png)

Light console main view:

![Web console light main view](docs/screenshots/web_console_light.png)

Dark console main view:

![Web console dark main view](docs/screenshots/web_console_dark.png)

"Download desktop client" dialog (listing packages from `--client-dir`):

![Web download desktop client dialog](docs/screenshots/web_clients_light.png)

Console after a successful upload with a Chinese filename (toast and transfer task overlay):

![Web upload success view](docs/screenshots/web_upload_light.png)

## License

Original work in this repository is licensed under the MIT License; see [LICENSE](LICENSE). Third-party attribution and licenses are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).

## About the author

Author: 老张 (PassByYou888). This project exists to turn LingoFuse's encrypted transport into a practical everyday replacement for FTP, making file deployment and maintenance both safer and simpler. Version 2.0.0 refreshes the desktop studio and embeds a web console right into the server so files can be managed from Windows, Linux or a browser. Issues and PRs are welcome; compile and verify it yourself before adoption, and in production evaluate password management, exposed ports and backup policy first. Maintained since 2026; status follows repository commits and Issues.