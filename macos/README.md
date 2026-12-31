# 🪐 pCosmos — Native macOS Port & Process Inspector

**pCosmos for macOS** is a native Swift & SwiftUI app with a dashboard and a menu bar popover. See what runs and listens, follow CPU and memory, and stop runaway processes, on this Mac or on a remote Windows server.

---

## 🌟 Highlights

- **Remote servers**: Switch between this Mac and Windows servers over SSH, with the same interface. Remote ports open in your browser through a tunnel. Nothing is installed on the server.
- **All processes, by app**: Listening ports, apps with network activity and, on request, every background process. The processes of one app collect in a single row.
- **Project names**: Uses the working folder to show `shop/apps/web` rather than another `node`.
- **CPU and memory that match Activity Monitor**: CPU is measured between scans, and 100% is one busy core. (The Windows edition follows Task Manager, where 100% is the whole machine.)
- **Process Trackers**: Charts and history for a process until it exits. Attach any PID, or start a program with `PCOSMOS_TRACK=1` or `--track-cosmos`. macOS hides the environment of its own tools, so use the option for those.
- **Top 10 Consumers and alerts**: Rankings over 5 minutes to 2 hours, and notifications when a process passes your CPU or memory limit.
- **Careful stopping**: Ask to quit, stop, or stop with everything it started. pCosmos asks first, and refuses when the PID has gone to another process.

---

## 🛰️ Connecting to a Windows server

The server needs the **OpenSSH Server** optional feature of Windows, and nothing else. Open the switcher at the top of the sidebar and choose **Connect to a server…**.

- Sign in with your SSH keys or agent, a key file, or a password. Aliases from `~/.ssh/config` work as the host.
- On the first connection, pCosmos shows the server's key fingerprint and adds it to `~/.ssh/known_hosts` once you confirm it.
- Passwords stay in memory until you disconnect. They are never saved.
- Sign in as an administrator to see and stop every process.

WinRM is only in the Windows edition, because it relies on Windows' own client.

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

## 🧪 Tests

`swift test` runs the unit tests. One test needs `PCOSMOS_TEST_SLEEPER`, a small program to track, and the ones over SSH need a server. [The workflow](../.github/workflows/macos.yml) sets both up on GitHub's Mac machines, and keeps a ready-made `pCosmos.app` and pictures of the interface with every run. In place of a Windows server, `Tests/remote` has a script that speaks the same protocol.

---

## 🏗️ Structure

- `Sources/pCosmos/App/`: `AppState` (machines, lists, actions) and `AppDelegate` (window, menus, menu bar popover, notifications)
- `Sources/pCosmos/Models/`: processes, machines, server profiles, categories, known ports, tracked sessions
- `Sources/pCosmos/Services/`: `LocalMachine` (ps, lsof and the kernel), `ProcessListBuilder` and `Classifier` (shared by local and remote), `ProcessTrackerService`
- `Sources/pCosmos/Remote/`: `RemoteMachine` (the SSH session and tunnels), `SSH` (host keys, errors), `Askpass` (passwords), `AgentScript` (copy of the Windows edition's `agent.ps1`)
- `Sources/pCosmos/Views/`: dashboard, connect sheet, trackers, menu bar, settings
