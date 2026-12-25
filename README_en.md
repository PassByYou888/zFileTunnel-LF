# zFileTunnel-LF

> English version: [README_en.md](README_en.md) | 中文版：[README.md](README.md)

**zFileTunnel-LF is an encrypted file tunnel over the LingoFuse mesh — a server plus clients that replace plaintext FTP for server file deployment, maintenance and controlled retrieval (Pascal / Lazarus / Free Pascal, MIT License).**

## What this repository is for

- **An encrypted replacement for plaintext FTP**: every chunk is sealed with AES-256-CBC + HMAC-SHA256; passwords never cross the wire and are derived with PBKDF2-HMAC-SHA256 for challenge-response authentication.
- **Server and clients as a set**: `zft_server` confines one root folder on the target server as a sandbox; `zft_cli` provides scriptable maintenance commands; `zft_studio` is a graphical studio with local and remote file lists that can attach to a local or remote service.
- **Built for deployment and maintenance**: directory browsing, mkdir, rename, recursive remove, SHA-256 verification, resumable upload/download and a read-only mode.
- **Server-side security boundary**: rejects absolute paths, `..`, ADS colons, Windows reserved device names and symlinks/reparse points; write operations are refused in read-only mode.
- **Reusable core library**: the 5 units under `source/` are layered so they can be embedded in your own Pascal program, or you can use `Z.FileTunnel.LingoFuse` alone to join a LingoFuse mesh.

### Typical uses

- Encrypted file publishing and rollback for servers without a graphical deployment tool.
- Maintaining directories across machines on a LAN or trusted network instead of configuring plaintext FTP.
- Studying a LingoFuse sample that registers a set of file operations as LingoFuse APIs.
- Serving as the transport layer of a self-hosted sync, backup or deployment tool.

## How it works and its security model

```mermaid
flowchart LR
  Studio["zft_studio (LCL GUI)"] --> Client["TFTClient high-level client"]
  Cli["zft_cli (command line)"] --> Client
  Client --> Proto["Z.FileTunnel.Protocol<br/>TDFE request/response frames"]
  Proto --> LF["Z.FileTunnel.LingoFuse<br/>17 LingoFuse APIs"]
  LF --> Mesh["LingoFuse TCP mesh (default 9897)"]
  Mesh --> Server["TFTLFServer"]
  Server --> Service["TFileTunnelService<br/>auth, sandbox, chunks, hashes"]
  Service --> Disk["Server sandbox root"]
```

- **Transport**: LingoFuse sets up the TCP link, registers the application and dispatches API callbacks. `Z.FileTunnel.LingoFuse` registers 17 operations as same-named LingoFuse APIs: `ping`, `challenge`, `auth`, `logout`, `list`, `stat`, `mkdir`, `remove`, `rename`, `hash`, `upload_begin`, `upload_chunk`, `upload_commit`, `upload_abort`, `download_begin`, `download_chunk`, `download_end`.
- **Application protocol**: requests and responses travel as TDFE frames with scalar fields first and one optional binary payload stream. Upload/download chunk payloads are sealed as `IV(16) || ciphertext || HMAC-SHA256(32)`.
- **Authentication and sessions**: `challenge` returns a 32-byte random nonce; the client derives `AuthKey = PBKDF2-HMAC-SHA256(password, 'zFileTunnel-LF/auth/v1|' + LowerCase(AppName), 20000, 32)` and answers with `HMAC-SHA256(AuthKey, 'auth|' + user + '|' + LowerCase(nonce))`. A successful answer yields a 32-byte random hex session token, from which chunk encryption and MAC keys are derived.
- **Integrity and resume**: each chunk carries AAD binding uploadId or downloadId, index, offset, plaintext length and the remote relative path for uploads; substitution, reordering or truncation is rejected by the HMAC. Uploads write `<target>.zft.part`, stream-compute SHA-256 at commit and atomically rename only after matching the client's digest. Downloads resume from a local `.zft.part` and rename only after the local SHA-256 matches the server's.
- **Path sandbox**: the server accepts only paths relative to the sandbox root, rejecting absolute paths, `..`, colons/ADS, trailing Windows dots/spaces and reserved device names (`CON`, `PRN`, `AUX`, `NUL`, `COM1-9`, `LPT1-9`), as well as symlinks and reparse points; removing the root is forbidden.

See [docs/architecture.md](docs/architecture.md), [docs/protocol.md](docs/protocol.md) and [docs/security.md](docs/security.md).

## Repository layout and quick start

- `source/` — 5 original core units: `Z.FileTunnel.Crypto`, `Z.FileTunnel.Protocol`, `Z.FileTunnel.Service`, `Z.FileTunnel.LingoFuse`, `Z.FileTunnel.Client`.
- `demos/zft_server/` — server console program: root, listen address, password, read-only mode and chunk size.
- `demos/zft_cli/` — client console program: `ping`, `ls`, `stat`, `mkdir`, `mv`, `rm`, `hash`, `upload`, `download`.
- `demos/zft_selftest/` — 63 automated checks: crypto vectors, protocol frames, service layer, path sandbox, resume and LingoFuse loopback.
- `demos/zft_studio/` — LCL graphical studio: dual local/remote lists, progress bar, log and light/dark themes.
- `demos/pmmake.pms` and four `.lpi` files — Pascal Make project script and Lazarus project files. The `Z.Define.inc` beside each demo is a vendored copy for compilation includes, identical to `dep/zNetV2/source/Z.Define.inc`.
- `dep/` — vendored LingoFuse, zNetV2 and zIPC sources and runtime binaries, so a fresh clone builds without any external Z tree.
- `docs/` — architecture, protocol, security, UI design, verification notes and real screenshots.
- `scripts/verify-selfcontained.ps1` — self-contained and absolute-path audit.
- `build.ps1` / `build.cmd` — one-command Windows build scripts.

### Generate projects and build

```powershell
pmmake demos\pmmake.pms --dry-run
pmmake demos\pmmake.pms
pmmake demos\pmmake.pms --build --mode=Release --rebuild
```

Or run `build.ps1` (outputs to a temporary directory by default so the working tree stays clean). Built executables go to `Binary/`: `zft_server.exe`, `zft_cli.exe`, `zft_selftest.exe`, `zft_studio.exe`.

### Start the server

```powershell
zft_server.exe --root .\deploy\www --listen 0.0.0.0:9897 --password-file .\server.pass --readonly
```

The password may also come from `ZFT_PASSWORD`; when no `--password` is given the program prompts interactively. It prints `root / listen / advert / app / label / readonly / chunk`, and on exit prints `calls / auths / bytes_up / bytes_down`. Press Enter to stop.

### Use the CLI client

```powershell
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass ls docs
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass upload .\build\site.zip docs/site.zip --resume
zft_cli.exe --endpoint 127.0.0.1:9897 --user deploy --password-file .\client.pass download docs/readme.txt .\readme.txt --resume
zft_cli.exe --endpoint 127.0.0.1:9897 ping
```

`ping` goes directly through low-level LingoFuse without application authentication and is handy for checking liveness.

### Graphical studio

Run `Binary\zft_studio.exe`. Fill in endpoint/app/user/password and connect, or click the local demo button to start and join an in-process loopback service (127.0.0.1:19897). Double-click a local file to upload, a remote file to download, or a folder to enter it. `--smoke` runs one upload/download with SHA-256 checks and exits; `--theme=dark` selects the dark palette; `--shot=<png>` writes a client-area screenshot.

## Verification and boundaries

- **Automated self-test**: `zft_selftest.exe` passed `RESULT pass=63 fail=0` on Windows x64 + FPC 3.2.2 in this round, covering SHA-256, HMAC (RFC 4231), PBKDF2, AES-256 (FIPS-197 C.3 vectors), empty plaintext/tamper/AAD rejection, TDFE round trips, authentication, path sandbox, chunked upload/download, resume, read-only, logout and LingoFuse loopback.
- **Linux cross-platform verification**: on Linux x86_64 + FPC 3.2.2 the five core units and three console demos (`zft_server`, `zft_cli`, `zft_selftest`) were compiled; `zft_selftest` reported `RESULT pass=63 fail=0`. The LCL GUI was not compiled or run on Linux.
- **Cross-process test**: real `zft_server.exe` + `zft_cli.exe` uploaded, downloaded, resumed upload and resumed download a 2.5 MiB binary with matching SHA-256, and verified wrong-password rejection, read-only refusal and `bad_path` for escaping paths.
- **GUI test**: `zft_studio.exe --smoke` reported `SMOKE_OK pass=6 fail=0` in both light and dark themes and produced the two screenshots under `docs/screenshots/`.
- **Covered and not covered**: Windows x64 + FPC 3.2.2 is the fully verified platform (four demos, cross-process CLI and the LCL GUI). Linux x86_64 + FPC 3.2.2 has verified compilation of the five core units and three console demos plus the 63-case selftest. Delphi has not been compiled in this round, and the LCL GUI is verified on Windows only. AES was checked with standard single-block vectors and local round trips, not external interop with OpenSSL/.NET. The `ipc:` local endpoint, multi-client concurrency, very large (GB-scale) files and reconnect after network loss remain unverified boundaries.
- **What this is not**: it is not an FTP protocol-compatible implementation, opens no passive data ports and does not implement per-user permission levels. It confines one server process to one sandbox root and uses a single-password authentication model.

## Dependencies and code statistics

- **Dependencies**: the core library depends on vendored `dep/lingofuse`, `dep/zNetV2` (with `source/sec`) and `dep/zIPC`; LingoFuse depends on zNetV2 units such as `Z.Core`, `Z.DFE` and networking. `dep/zNetV2/binary/` keeps upstream zIPC runtimes and third-party allocator binaries; running `zft_*` only needs `z_ipc_64.dll` if IPC is used.
- **Code size**: 5 core units under `source/` (about 4,000 lines of Pascal, 4,024 measured), 4 demos under `demos/` plus `demos/pmmake.pms`, documentation under `docs/` (architecture, protocol, security, UI, verification, self-contained build and dependency patch) and 2 real screenshots.
- **AI regeneration cost estimate**: roughly 300k tokens of context for the core library and demos (a rough assumption that varies with model and context trimming); vendored dependencies are excluded.

## Screenshots and demos

`zft_studio` is the graphical demo of this repository: connection and authentication on top, local files on the left, server files on the right, transfer progress and log below, and a status bar at the bottom with the remote entry count and version.

Light theme after an automatic upload and download verification:

![zft_studio light theme](docs/screenshots/zft_studio_light.png)

Dark theme of the same screen:

![zft_studio dark theme](docs/screenshots/zft_studio_dark.png)

## License

Original work in this repository is licensed under the MIT License; see [LICENSE](LICENSE). Third-party attribution and licenses are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).

## About the author

Author: 老张 (PassByYou888). This project exists to turn LingoFuse's encrypted transport into a practical everyday replacement for FTP, making file deployment and maintenance both safer and simpler. Issues and PRs are welcome; compile and verify it yourself before adoption, and in production evaluate password management, exposed ports and backup policy first. Maintained since 2026; status follows repository commits and Issues.