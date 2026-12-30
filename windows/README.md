# 🪟 pCosmos — Windows Edition

Process and port inspector for this PC and for remote Windows machines, built with **Tauri 2 (WebView2)**, **React 19 + TypeScript + Tailwind CSS**, and a **Rust** backend (`src-tauri/`).

## Remote machines

Use the switcher at the top of the sidebar to add a server and to move between machines. The process list, inspector, trackers and stop actions work the same on all of them.

| | SSH | WinRM |
|---|---|---|
| The server needs | The OpenSSH Server optional feature | PowerShell Remoting (`Enable-PSRemoting`) |
| Sign in with | Key, agent or password | Current Windows account or password |
| Open remote ports here | Yes, through a tunnel | Only ports that accept network connections |

- pCosmos sends a small PowerShell collector over the connection. It runs in memory and ends with the connection; nothing is installed or written on the server.
- Sign in as an administrator to see every command line and to stop every process.
- Passwords stay in memory until you disconnect and are never saved.
- A new server's key fingerprint is shown for you to confirm, then stored in your `known_hosts` file.
- For WinRM outside a domain, either use HTTPS or add the server to this PC's `TrustedHosts`.
- Windows does not report the working folder of remote processes, so projects are named after the script path where there is one.

## Commands

Building the frontend needs Node.js 20.19 or later.

```powershell
npm ci                  # install frontend dependencies
npm run lint
npm run build           # typecheck and build the frontend
npm run tauri dev       # run the app in development mode
npm run tauri build     # release executable and MSI / NSIS installers
cargo test --manifest-path src-tauri/Cargo.toml
```

The end-to-end SSH test is skipped by default because it needs a server; see `works_over_ssh` in `src-tauri/src/remote.rs`.

## Coming from LocalCosmos

Favorites and settings are copied on first start. The MSI installer replaces an installed LocalCosmos; with the NSIS installer, uninstall LocalCosmos yourself.

For the platform overview and macOS edition, see [../README.md](../README.md).
