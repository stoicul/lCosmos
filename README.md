# 🪐 LocalCosmos — Local Port & Process Inspector for macOS

**LocalCosmos** is a high-performance, native macOS menu bar and dashboard utility built with Swift and SwiftUI. Engineered specifically for developers, LocalCosmos helps you inspect, monitor, profile, and control all local development servers, background services, AI engines, and network ports running on your machine.

---

## 🌟 Key Highlights

- **🪐 Minimalist Orbital Vector Logo**: Clean, transparent-background brand icon with 3-dot network state indicators (Active 🟢, Connecting 🟡, Established 🔵) and matching macOS menu bar template icon.
- **📂 Automatic Monorepo & Project Folder Derivation**: Automatically detects the exact workspace working directory (`CWD`) of your processes (e.g. `Clearunion`, `retro/apps/web`, `crawler/frontend`) rather than generic `node` or `Next.js` duplicates.
- **📈 Process Trackers & Performance Profiler**:
  - **Auto-Discovery**: Launch any script with `LOCAL_COSMOS_TRACK=1 <cmd>` or `--track-cosmos` to automatically profile it.
  - **1-Second Real-Time Curves**: Live vector time-series charts for CPU% and RSS Memory.
  - **Crash & Exit Diagnostics**: Captures termination signals, exit codes, and system diagnostic error logs (`log show`).
  - **Session History Persistence**: Persisted locally in `~/Library/Application Support/LocalCosmos/tracked_sessions.json`.
- **🚨 System-Wide Desktop Alert Notifications**:
  - Native macOS desktop notification banners when any process exceeds critical thresholds (**80% CPU** or **1.5 GB Memory**).
  - **Interactive Click-to-Focus**: Clicking the desktop banner immediately brings LocalCosmos forward and opens the offending process.
- **🔥 Top 10 Consumers with Rolling Averages**:
  - Stable rankings over configurable rolling average windows (**5m**, **15m**, **30m**, **1h (default)**, **2h**).
- **🛑 Advanced Process Controls**:
  - Graceful termination (**SIGTERM**)
  - Force kill (**SIGKILL**)
  - **Kill Process Tree** (kills parent and all spawned child worker processes)
- **💾 Full Local Persistence**:
  - Remembers all user preferences, alert thresholds, hidden ports, and favorite services in `UserDefaults`.

---

## 📸 Overview of Views

```
+------------------------------------------------------------------------------------------------+
|  LocalCosmos Dashboard                                                                         |
|                                                                                                |
|  [Sidebar]                 [Process List]                                  [Inspector Pane]    |
|  - All (73)                Port 3000 • Clearunion (Next.js)                Clearunion          |
|  - Process Trackers (2)    Port 3200 • retro/apps/web (Next.js)            PID: 37683          |
|  - Top 10 Consumers (10)   Port 5173 • crawler/frontend (Vite)             Memory: 16.1 MB     |
|  - AI & ML                 Port 5000 • crawler/backend (FastAPI)           CPU: 0.0%           |
|  - Frontend & Web          Port 11434 • Ollama (AI Runner)                 CWD: ~/Clearunion   |
|  - Backend & API           ---------------------------------------------   [Reveal in Finder]  |
|  - Database & Vector       [Live Search: search port, name, PID...]        [Kill Process Tree] |
+------------------------------------------------------------------------------------------------+
```

---

## 🚀 Installation

### One-Command Installer (Recommended)
Clone the repository and run the install script:
```bash
git clone https://github.com/alexstoia/localCosmos.git
cd localCosmos
./scripts/install.sh
```
This builds the release binary, codesigns the bundle, and installs it into `/Applications/LocalCosmos.app`.

### Launching the App
Once installed, launch LocalCosmos anytime via:
- **Spotlight**: Press `Cmd + Space` ➔ Type `LocalCosmos` ➔ Press `Enter`.
- **Launchpad** or **Finder ➔ Applications**.
- **Top Menu Bar**: Click the Minimalist Orbital icon in your macOS status bar.

---

## 📖 How to Use

### 1. Inspecting Listening Ports
- Open LocalCosmos to view all active listening ports.
- Filter by category using the sidebar (**AI & ML**, **Frontend & Web**, **Backend & API**, **Database & Vector**, **Containers & VMs**, **Tunnels & Proxies**, **System & OS**).
- **Hover Tooltips**: Hover over any row to view its derived project name, binary path, full command line execution, PID, and live resource metrics.
- **Inspect Details**: Click any process to slide open the details inspector. Press **`Esc`** or click **`x`** to close it.

### 2. Auto-Tracking & Performance Profiling Scripts
You can automatically profile any script or long-running command by setting `LOCAL_COSMOS_TRACK=1`:

```bash
# Python script profiling
LOCAL_COSMOS_TRACK=1 python3 benchmark.py

# Node / Next.js profiling
LOCAL_COSMOS_TRACK=1 npm run dev

# Any CLI binary or script
LOCAL_COSMOS_TRACK=1 ./my-service
```
- LocalCosmos will automatically detect the process, open a new session in **Process Trackers**, and stream 1-second interval CPU and Memory metrics.
- If the script crashes or throws a fatal signal, LocalCosmos captures the termination status and unified system diagnostic logs.

### 3. Manual Process Tracking & PID Profiling
- **From Process List**: Click the action menu (`...` or `x`) on any process and choose **"Track Performance & Crashes"**.
- **Track Any PID**: In the **Process Trackers** section, click **"+ Track PID"** and enter any system process ID.

### 4. Critical Resource Alerts & Notifications
- Enable **High Usage Alerts** in the sidebar.
- If any process exceeds 80% CPU or 1.5 GB Memory, macOS will trigger a native desktop banner alert.
- Click the notification banner on your desktop to immediately jump to and focus that process in LocalCosmos.
- Click **"Test System Alert"** under Filters in the sidebar to verify your notification setup.

### 5. Terminating Rogue Dev Servers
When a port is blocked or an orphaned process is consuming memory:
- **Quick Stop**: Click the action menu on the row ➔ **Terminate Process (SIGTERM)**.
- **Force Kill**: Select **Force Kill (SIGKILL)**.
- **Kill Process Tree**: Select **Kill Process Tree** to terminate webpack/vite/next workers and their parent daemon simultaneously.

---

## 🛠️ CLI Mode

LocalCosmos can also be run directly from the terminal for quick port audits:
```bash
# Quick terminal scan
swift run LocalCosmos --scan

# Terminal scan including UDP ports
swift run LocalCosmos --scan --udp
```

---

## 🏗️ Technical Architecture

| Component | Responsibility |
| :--- | :--- |
| **`PortScannerService`** | Native non-blocking scanning via `lsof` and batch `ps` inspection; CWD extraction. |
| **`ProcessTrackerService`** | 1s high-resolution performance sampler, auto-detection engine, and JSON persistence. |
| **`KnownPortsRegistry`** | Curated catalog of standard development ports, frameworks, databases, and AI runtimes. |
| **`ProcessControlService`** | Native POSIX signal dispatcher supporting single processes and recursive process trees. |
| **`AppState`** | Observable state managing timer cadences, rolling average windows, and notifications. |
| **`Views`** | SwiftUI components (`DashboardView`, `TrackersView`, `PerformanceChartView`, `PortRowView`). |

---

## 📄 License
MIT License. Created by Alex Stoia.
