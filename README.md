# 🪐 LocalCosmos

**LocalCosmos** is a high-performance local port and process inspector utility engineered for developers to inspect, monitor, profile, and control local development servers, background services, AI engines, and network ports.

## 💻 Platforms

LocalCosmos is available for both macOS and Windows:

- **[macOS](./macos)**: Native macOS menu bar and dashboard utility built with Swift and SwiftUI.
- **[Windows](./windows)**: Windows desktop application built with Tauri v2 (Rust backend) and React + TypeScript + Tailwind CSS.

---

### 🍎 macOS Edition (`macos/`)
- Swift & SwiftUI native implementation.
- Menu bar popup and full floating dashboard.
- Automatic monorepo and workspace folder derivation.
- Live vector CPU & Memory curves, diagnostic crash logs, and session history.
- System-wide desktop notification banners with click-to-focus.
- Graceful termination, force kill, and process tree termination.
- For complete features and build/install scripts, see [macOS README](./macos/README.md).

### 🪟 Windows Edition (`windows/`)
- Tauri v2 (Rust backend) + React 19 + TypeScript + Tailwind CSS.
- Fast Windows socket and TCP/UDP listener enumeration.
- Windows process tree control (graceful `taskkill` and terminate tree).
- Live charts for CPU% and memory profiling.
- Tray integration and dark mode UI.
- For dev setup and build instructions, see [Windows README](./windows/README.md).
