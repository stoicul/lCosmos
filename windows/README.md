# 🪟 LocalCosmos — Windows Edition

Native Windows port and process inspector built with **Tauri 2 (WebView2)**, **React 19 + TypeScript + Tailwind CSS**, and a **Rust** backend (`src-tauri/`) powered by `sysinfo` and `netstat`.

## Quick Commands

```powershell
# Install frontend dependencies
npm ci

# Lint frontend
npm run lint

# Typecheck & build frontend bundle
npm run build

# Run the desktop app in development mode
npm run tauri dev

# Build release executable and MSI / NSIS installers
npm run tauri build
```

For the platform overview and macOS edition, see [../README.md](../README.md).
