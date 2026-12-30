# 🪐 pCosmos — Native macOS Port & Process Inspector

**pCosmos for macOS** is a native Swift & SwiftUI menu bar and dashboard utility engineered to inspect listening ports, derive project working directories, profile live CPU and memory usage, alert on runaway processes, and terminate process trees cleanly.

---

## 🌟 Highlights

- **Native Swift + SwiftUI + AppKit**: Built with zero external SPM dependencies (`macOS 13.0+`), a floating dashboard, and a native macOS menu bar quick-inspector popover.
- **Observatory `p` Emerald-Teal Branding**: Aligned with the Cosmos suite using the `+32°` orbital ring, `#34D399` / `#0D9488` palette, and matching menu bar template icon.
- **Automatic Project Folder Derivation**: Extracts process `CWD` to surface exact workspace names (e.g. `Clearunion`, `retro/apps/web`) rather than generic `node` or `python` entries.
- **Process Trackers & Performance Profiler**: Launch commands with `PCOSMOS_TRACK=1` or `--track-cosmos` (or attach any PID) for 1-second CPU% and RSS memory charts, crash/signal diagnostics, and session history (`~/Library/Application Support/pCosmos/tracked_sessions.json`).
- **Top 10 Consumers & Resource Alerts**: Rolling average rankings (`5m`, `15m`, `30m`, `1h`, `2h`) and native macOS desktop notifications (`80% CPU` or `1.5 GB Memory`) with click-to-focus.
- **Process Controls**: Graceful termination (`SIGTERM`), force kill (`SIGKILL`), and recursive process tree cleanup.

---

## 🚀 Build & Install (on macOS)

```bash
cd macos

# Build & run tests
swift test

# Run directly
swift run pCosmos

# Or build .app bundle and install to /Applications/pCosmos.app
chmod +x scripts/build_app.sh scripts/install.sh
./scripts/install.sh
```

### CLI Scan Modes

```bash
swift run pCosmos --scan
swift run pCosmos --scan --udp
```

---

## 🏗️ Structure

- `Sources/pCosmos/App/` — `AppState` & `AppDelegate` (main window, status bar popover, notifications)
- `Sources/pCosmos/Models/` — `KnownPorts`, `ProcessPortInfo`, `ServiceCategory`, `TrackedProcessSession`
- `Sources/pCosmos/Services/` — `PortScannerService`, `ProcessTrackerService`, `ProcessHistoryTracker`, `ProcessControlService`
- `Sources/pCosmos/Theme/` — `CosmosTheme` brand & state palette tokens
- `Sources/pCosmos/Views/` — `DashboardView`, `AppLogoView`, `ProcessDetailView`, `MenuBarPopupView`, `TrackersView`, `PerformanceChartView`, `SettingsView`
- `Tests/pCosmosTests/` — `XCTest` unit tests (`PortScannerTests`)
