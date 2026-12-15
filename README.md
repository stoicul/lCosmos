# 🪐 LocalCosmos

**LocalCosmos** is a fast, local-first desktop port and process inspector engineered for developers and power users to inspect listening ports, profile running services, monitor CPU and memory usage, and terminate rogue process trees cleanly.

## 💻 Platforms

LocalCosmos is built as two dedicated native platform editions:

- **[macOS](./macos)**: Native macOS menu bar and dashboard inspector built with **Swift & SwiftUI** + AppKit (`lsof` / `ps` scanning and POSIX process control).
- **[Windows](./windows)**: Windows desktop application built with **Tauri 2 (WebView2)**, **React 19 + TypeScript + Tailwind CSS**, and a **Rust** backend powered by `sysinfo` and `netstat`.

---

### 🍎 macOS Edition (`macos/`)
- Native Swift 5.9 + SwiftUI + AppKit (`macOS 13+`) with zero external SPM dependencies.
- Menu bar popover and full floating dashboard with the Observatory `l` Emerald-Teal brand mark.
- Automatic monorepo and workspace folder derivation (`CWD` inspection) for generic runtimes (`node`, `python`, `Next.js`, `Vite`).
- Process Trackers with 1-second live CPU & RSS memory vector charts, crash/exit diagnostics, and persistent session history (`LOCAL_COSMOS_TRACK=1` / `--track-cosmos`).
- System-wide desktop alert banners (`80% CPU` / `1.5 GB Memory`) with click-to-focus.
- Graceful termination (`SIGTERM`), force kill (`SIGKILL`), recursive process tree termination, and CLI port audit mode (`--scan`, `--scan --udp`).
- For build and `/Applications/LocalCosmos.app` install instructions, see [macOS README](./macos/README.md).

### 🪟 Windows Edition (`windows/`)
- Tauri 2 (WebView2) + React 19 + TypeScript + Tailwind CSS + Rust (`sysinfo`, `tauri-plugin-shell`).
- Fast Windows TCP/UDP listening port and active network application enumeration via `netstat -ano` and `sysinfo`.
- Automatic service categorization (AI & ML, Frontend & Web, Backend & API, IDEs, Browsers, Databases, Containers, Tunnels, Productivity, Games) and app grouping.
- Process Trackers with real-time CPU% and memory charts, rolling average top consumers (`5m`–`2h`), and process tree control (`taskkill` `/F` `/T`).
- System tray integration and dark-mode dashboard UI.
- For dev setup and build instructions, see [Windows README](./windows/README.md).
