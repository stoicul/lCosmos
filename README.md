# 🪐 LocalCosmos

**LocalCosmos** is a native macOS menu bar and dashboard application built with Swift and SwiftUI to help developers effortlessly inspect, search, and manage all software, servers, and background services running locally on their machine.

Inspired by port managers like **SeePorts**, LocalCosmos is engineered specifically for local software development workflows—detecting forgotten dev servers, database instances, Docker/OrbStack containers, and tunnels, while providing one-click browser access, PID inspection, and kill controls.

---

## ✨ Features

- ⚡ **Menu Bar Status Item**: Always accessible with live listening port counter badge and clean dropdown popup.
- 🖥️ **Full Window Dashboard**: Detailed split-view dashboard for deep inspection of processes, memory, and command lines.
- 🎯 **Smart Framework & Service Categorization**:
  - **Frontend & Web**: Next.js, Vite, React, Astro, Nuxt, Remix, Angular, Storybook.
  - **Backend & APIs**: Node.js, Python (FastAPI, Django, Flask, Uvicorn), Go, Rust, Ruby on Rails, Java (Spring Boot), Bun, Deno.
  - **Databases & Caches**: PostgreSQL (5432), MySQL (3306), Redis (6379), MongoDB (27017), Elasticsearch, SQLite.
  - **Containers & Virtualization**: Docker, OrbStack, Kubernetes (k3s, minikube, kind).
  - **Tunnels & Proxies**: Cloudflare tunnels, ngrok, Caddy, Nginx, Tailscale.
  - **System Daemons**: Automatic grouping and optional filtering of macOS background services.
- 🛑 **Process Controls**:
  - **Graceful Termination (SIGTERM)**
  - **Force Kill (SIGKILL)**
  - **Kill Process Tree** (terminates parent process and all child workers)
- 🌐 **Developer Quick Actions**:
  - One-click **Open in Browser** (`http://localhost:PORT`)
  - **Copy URL**, **Copy Port**, **Copy PID**, or **Copy Command Line**
  - **Search Web** for unfamiliar ports / service documentation
- 🔍 **Search & Filters**: Real-time filtering by port number, app name, command line path, or PID.
- ⏱️ **Auto-Refresh**: Configurable live updates (2s, 3s, 5s, 10s, 30s, or manual).

---

## 🚀 Getting Started

### Prerequisites
- macOS 13.0 (Ventura) or later
- Swift 5.9+ / Xcode Command Line Tools

### Quick Run
To run the app directly using Swift Package Manager:
```bash
swift run LocalCosmos
```

Or run a quick terminal scan:
```bash
swift run LocalCosmos --scan
```

### Build Application Bundle (`LocalCosmos.app`)
To build the standalone `.app` bundle:
```bash
./scripts/build_app.sh
```
You can now open `LocalCosmos.app` or move it to your `/Applications` folder!

---

## 🛠️ Architecture

- **`PortScannerService`**: Low-overhead native port detection using `lsof` and process metadata querying (`ps`).
- **`KnownPortsRegistry`**: Curated database of standard development ports, databases, cloud tools, and regex/signature matching.
- **`ProcessControlService`**: Native POSIX signal dispatcher supporting single processes and process trees.
- **`AppState`**: Observable main-thread state manager providing live timer updates, user preferences, and filtering.
- **`Views`**:
  - `MenuBarPopupView`: Compact SeePorts-style menu bar popover.
  - `DashboardView`: Full macOS NavigationSplitView dashboard.
  - `ProcessDetailView`: Process inspection panel with command line and memory stats.
  - `PortRowView`: Reusable row component with badges and action menus.
