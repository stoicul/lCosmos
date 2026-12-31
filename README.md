# 🪐 pCosmos

**pCosmos** ("processes cosmos") is a fast desktop process and port inspector. See what is running and listening, follow CPU and memory, and stop runaway processes, on this PC or on a remote Windows server. It was called LocalCosmos before version 0.2.

## 💻 Platforms

pCosmos is built as two dedicated native platform editions:

- **[macOS](./macos)**: Native macOS menu bar and dashboard inspector built with **Swift & SwiftUI** + AppKit (`lsof` / `ps` scanning and POSIX process control).
- **[Windows](./windows)**: Windows desktop application built with **Tauri 2 (WebView2)**, **React 19 + TypeScript + Tailwind CSS**, and a **Rust** backend powered by `sysinfo` and `netstat`.

---

### 🍎 macOS Edition (`macos/`)
- Native Swift 5.9 + SwiftUI + AppKit (`macOS 13+`) with zero external SPM dependencies.
- **Remote machines**: switch between this Mac and Windows servers over SSH, with the same interface and tunnels to remote ports. Nothing is installed on the server.
- Dashboard and menu bar popover with the Observatory `p` Emerald-Teal brand mark.
- Listening ports, apps with network activity and, on request, every background process, grouped by app and named after their project folder.
- Process Trackers with live CPU and memory charts and saved history (`PCOSMOS_TRACK=1` / `--track-cosmos`), top consumers, and desktop alerts.
- Process control that asks first (`SIGTERM`, `SIGKILL`, whole tree), and a command line mode (`--scan`, `--scan --udp`).
- For build and `/Applications/pCosmos.app` install instructions, see [macOS README](./macos/README.md).

### 🪟 Windows Edition (`windows/`)
- Tauri 2 (WebView2) + React 19 + TypeScript + Tailwind CSS + Rust.
- **Remote machines**: switch between this PC and Windows servers over SSH or WinRM, with the same interface. Remote ports open here through an SSH tunnel. Nothing is installed on the server.
- Listening TCP ports, apps with network activity and, on request, every background process, including the CPU and memory of protected services.
- Automatic service categorization (AI & ML, Frontend & Web, Backend & API, IDEs, Browsers, Databases, Containers, Tunnels, Productivity, Games) and app grouping.
- Process Trackers that follow a process and report when it exits, CPU and memory charts, rolling average top consumers (`5m`–`2h`), and process tree control (`taskkill` `/F` `/T`).
- System tray integration and dark-mode dashboard UI.
- For dev setup and build instructions, see [Windows README](./windows/README.md).
