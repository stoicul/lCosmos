mod classify;
mod remote;
mod scan;
mod snapshot;

use remote::{HostKey, Profile, RemoteError, Session};
use scan::{build_list, ChartPoint, CpuMeter, HistoryTracker, HostInfo, ScanOptions, ScanResult};
use std::collections::{HashMap, HashSet};
use std::process::Command;
use std::sync::{Arc, Mutex};
use sysinfo::{ProcessRefreshKind, ProcessesToUpdate, System, UpdateKind};
use tauri::{AppHandle, Manager};

#[cfg(windows)]
use std::os::windows::process::CommandExt;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x08000000;

/// The target name of this PC. Any other target is the id of a connected remote machine.
const LOCAL: &str = "local";

type CmdResult<T> = Result<T, RemoteError>;

fn silent_cmd(program: &str) -> Command {
    let mut cmd = Command::new(program);
    #[cfg(windows)]
    cmd.creation_flags(CREATE_NO_WINDOW);
    cmd
}

fn fail(message: impl Into<String>) -> RemoteError {
    RemoteError { kind: "request", message: message.into() }
}

// ─── State ─────────────────────────────────────────────

struct Local {
    system: System,
    meter: CpuMeter,
    history: HistoryTracker,
}

struct AppState {
    local: Mutex<Local>,
    remotes: Mutex<HashMap<String, Arc<Mutex<Session>>>>,
    /// Passwords typed in this run, so a dropped connection can be reopened. Never written to disk.
    secrets: Mutex<HashMap<String, String>>,
    /// Server keys that were shown to the person and wait for their answer.
    pending_keys: Mutex<HashMap<String, HostKey>>,
}

impl AppState {
    fn remote(&self, target: &str) -> CmdResult<Arc<Mutex<Session>>> {
        self.remotes.lock().unwrap().get(target).cloned()
            .ok_or(RemoteError { kind: "lost", message: "Not connected to this machine.".into() })
    }

    /// Runs `f` on a session and drops the session if its connection turns out to be gone.
    fn with_remote<T>(&self, target: &str, f: impl FnOnce(&mut Session) -> CmdResult<T>) -> CmdResult<T> {
        let session = self.remote(target)?;
        let result = f(&mut session.lock().unwrap());
        // A failed request leaves the connection usable. Anything else means it closed.
        if result.as_ref().is_err_and(|e| !matches!(e.kind, "request" | "timeout" | "invalid")) {
            self.remotes.lock().unwrap().remove(target);
        }
        result
    }
}

/// Scans take from tens of milliseconds to seconds, so they stay off the thread that draws the window.
async fn background<T: Send + 'static>(app: AppHandle, f: impl FnOnce(&AppState) -> CmdResult<T> + Send + 'static) -> CmdResult<T> {
    tauri::async_runtime::spawn_blocking(move || f(&app.state::<AppState>()))
        .await
        .map_err(|e| fail(e.to_string()))?
}

// ─── Local machine ─────────────────────────────────────

fn wants_tracking(env: &[std::ffi::OsString]) -> bool {
    env.iter().any(|v| {
        let v = v.to_string_lossy();
        v == "PCOSMOS_TRACK=1" || v == "LOCAL_COSMOS_TRACK=1"
    })
}

/// A clock in 100 ns units.
fn ticks() -> u64 {
    std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| (d.as_nanos() / 100) as u64)
}

fn scan_local(local: &mut Local, mut opts: ScanOptions) -> CmdResult<ScanResult> {
    let cores = std::thread::available_parallelism().map_or(1, |n| n.get());
    if !local.meter.is_primed() {
        let (mut procs, idle) = snapshot::processes().map_err(fail)?;
        local.meter.measure(ticks(), idle, cores, &mut procs);
        std::thread::sleep(std::time::Duration::from_millis(300));
    }
    let (mut procs, idle) = snapshot::processes().map_err(fail)?;
    let cpu = local.meter.measure(ticks(), idle, cores, &mut procs);

    // sysinfo adds what the snapshot lacks: command line, paths and environment, where this user may read them.
    let sys = &mut local.system;
    sys.refresh_memory();
    sys.refresh_processes_specifics(ProcessesToUpdate::All, true, ProcessRefreshKind::nothing()
        .with_exe(UpdateKind::OnlyIfNotSet).with_cmd(UpdateKind::OnlyIfNotSet)
        .with_cwd(UpdateKind::OnlyIfNotSet).with_environ(UpdateKind::OnlyIfNotSet));
    for raw in &mut procs {
        let Some(p) = sys.process(sysinfo::Pid::from_u32(raw.pid)) else { continue };
        if wants_tracking(p.environ()) { opts.auto_track_pids.insert(raw.pid); }
        raw.cmd = p.cmd().iter().map(|s| s.to_string_lossy()).collect::<Vec<_>>().join(" ");
        raw.exe = p.exe().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();
        raw.cwd = p.cwd().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();
    }

    let netstat = silent_cmd("netstat").arg("-ano").output().map_err(|e| fail(format!("Could not run netstat: {e}")))?;
    let host = HostInfo {
        hostname: System::host_name().unwrap_or_else(|| "This PC".into()),
        os: System::long_os_version().unwrap_or_else(|| "Windows".into()),
        cores,
        cpu,
        total_memory: sys.total_memory(),
        used_memory: sys.used_memory(),
        uptime_secs: System::uptime(),
        elevated: None,
    };
    let processes = build_list(&procs, &String::from_utf8_lossy(&netstat.stdout), &mut local.history, cores, &opts);
    Ok(ScanResult { host, processes })
}

fn kill_local(pid: u32, start_time: u64, mode: &str) -> CmdResult<()> {
    let (procs, _) = snapshot::processes().map_err(fail)?;
    let p = procs.iter().find(|p| p.pid == pid).ok_or_else(|| fail(format!("PID {pid} has already exited.")))?;
    if start_time > 0 && p.start_time.abs_diff(start_time) > 1 {
        return Err(fail(format!("PID {pid} now belongs to a different process, so it was left alone.")));
    }
    let pid = pid.to_string();
    let args: &[&str] = match mode {
        "graceful" => &["/PID", &pid],
        "tree" => &["/T", "/F", "/PID", &pid],
        _ => &["/F", "/PID", &pid],
    };
    let out = silent_cmd("taskkill").args(args).output().map_err(|e| fail(e.to_string()))?;
    if out.status.success() { return Ok(()); }
    let text = String::from_utf8_lossy(&out.stderr).split_whitespace().collect::<Vec<_>>().join(" ");
    Err(fail(if text.is_empty() { "The process could not be stopped.".into() } else { text }))
}

// ─── Commands ──────────────────────────────────────────

#[tauri::command]
async fn scan(app: AppHandle, target: String, window_minutes: u64, include_all: bool, include_pids: Vec<u32>) -> CmdResult<ScanResult> {
    background(app, move |st| {
        let opts = ScanOptions {
            window_secs: window_minutes * 60,
            include_all,
            include_pids: include_pids.into_iter().collect(),
            auto_track_pids: HashSet::new(),
        };
        if target == LOCAL { scan_local(&mut st.local.lock().unwrap(), opts) }
        else { st.with_remote(&target, |s| s.scan(&opts)) }
    }).await
}

#[tauri::command]
async fn get_chart_data(app: AppHandle, target: String, pid: u32, window_secs: u64) -> CmdResult<Vec<ChartPoint>> {
    background(app, move |st| {
        if target == LOCAL { Ok(st.local.lock().unwrap().history.chart(pid, window_secs)) }
        else { st.with_remote(&target, |s| Ok(s.chart(pid, window_secs))) }
    }).await
}

#[tauri::command]
async fn kill_process(app: AppHandle, target: String, pid: u32, start_time: u64, mode: String) -> CmdResult<()> {
    background(app, move |st| {
        if target == LOCAL { kill_local(pid, start_time, &mode) }
        else { st.with_remote(&target, |s| s.kill(pid, start_time, &mode)) }
    }).await
}

#[tauri::command]
async fn connect_host(app: AppHandle, profile: Profile, secret: Option<String>) -> CmdResult<HostInfo> {
    background(app, move |st| {
        let secret = secret.filter(|s| !s.is_empty()).or_else(|| st.secrets.lock().unwrap().get(&profile.id).cloned());
        let id = profile.id.clone();
        let session = Session::connect(profile, secret.clone()).inspect_err(|e| {
            if e.kind == "auth" { st.secrets.lock().unwrap().remove(&id); }
        })?;
        let host = session.host().clone();
        if let Some(s) = secret { st.secrets.lock().unwrap().insert(id.clone(), s); }
        st.remotes.lock().unwrap().insert(id, Arc::new(Mutex::new(session)));
        Ok(host)
    }).await
}

#[tauri::command]
async fn disconnect_host(app: AppHandle, id: String) -> CmdResult<()> {
    background(app, move |st| {
        st.secrets.lock().unwrap().remove(&id);
        let session = st.remotes.lock().unwrap().remove(&id);
        drop(session);
        Ok(())
    }).await
}

#[tauri::command]
async fn fetch_host_key(app: AppHandle, profile: Profile) -> CmdResult<HostKey> {
    background(app, move |st| {
        let key = remote::fetch_host_key(&profile)?;
        st.pending_keys.lock().unwrap().insert(profile.id, key.clone());
        Ok(key)
    }).await
}

#[tauri::command]
async fn trust_host_key(app: AppHandle, id: String) -> CmdResult<()> {
    background(app, move |st| {
        let key = st.pending_keys.lock().unwrap().remove(&id).ok_or_else(|| fail("Check the server's key again first."))?;
        remote::trust_host_key(&key)
    }).await
}

/// Makes a remote port reachable at localhost on this PC and returns the local port.
#[tauri::command]
async fn open_tunnel(app: AppHandle, target: String, port: u16) -> CmdResult<u16> {
    background(app, move |st| {
        let session = st.remote(&target)?;
        // Not `with_remote`: a tunnel that fails says nothing about the main connection.
        let result = session.lock().unwrap().open_tunnel(port);
        result
    }).await
}

#[tauri::command]
fn open_in_explorer(path: String) -> CmdResult<()> {
    // Explorer runs files it is given, so only folders are passed on.
    if !std::path::Path::new(&path).is_dir() { return Err(fail(format!("Folder not found: {path}"))); }
    silent_cmd("explorer").arg(&path).spawn().map(|_| ()).map_err(|e| fail(e.to_string()))
}

#[tauri::command]
fn open_in_browser(url: String) -> CmdResult<()> {
    let ok = (url.starts_with("http://") || url.starts_with("https://")) && !url.chars().any(|c| c.is_whitespace() || c.is_control() || c == '"');
    if !ok { return Err(fail("Only web addresses can be opened.")); }
    silent_cmd("rundll32").args(["url.dll,FileProtocolHandler", &url]).spawn().map(|_| ()).map_err(|e| fail(e.to_string()))
}

// ─── Entry Points ──────────────────────────────────────

/// When ssh runs this executable to ask for a password, prints it and returns true.
pub fn answer_askpass() -> bool {
    if std::env::var_os(remote::ASKPASS_ENV).is_none() { return false; }
    println!("{}", std::env::var(remote::SECRET_ENV).unwrap_or_default());
    true
}

/// Carries favorites and settings over from LocalCosmos, the app's name before pCosmos.
/// The web view keeps them in a folder named after the app identifier, so they are copied once.
fn migrate_from_localcosmos(new_identifier: &str) {
    let Some(base) = std::env::var_os("LOCALAPPDATA").map(std::path::PathBuf::from) else { return };
    let storage = |id: &str| base.join(id).join("EBWebView").join("Default").join("Local Storage").join("leveldb");
    let new = storage(new_identifier);
    if base.join(new_identifier).join("EBWebView").exists() { return; }
    let Some(old) = ["com.localcosmos.windows", "com.localcosmos.app"].iter().map(|id| storage(id)).find(|p| p.is_dir()) else { return };
    if std::fs::create_dir_all(&new).is_err() { return; }
    for file in std::fs::read_dir(old).into_iter().flatten().flatten() {
        if file.file_name() != "LOCK" {
            let _ = std::fs::copy(file.path(), new.join(file.file_name()));
        }
    }
}

fn show_main_window(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.show();
        let _ = window.unminimize();
        let _ = window.set_focus();
    }
}

fn build_tray(app: &tauri::App) -> tauri::Result<()> {
    use tauri::menu::{Menu, MenuItem};
    use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
    let Some(icon) = app.default_window_icon() else { return Ok(()) };
    let menu = Menu::with_items(app, &[
        &MenuItem::with_id(app, "show", "Open pCosmos", true, None::<&str>)?,
        &MenuItem::with_id(app, "quit", "Quit", true, None::<&str>)?,
    ])?;
    TrayIconBuilder::new()
        .icon(icon.clone())
        .tooltip("pCosmos: Process & Port Inspector")
        .menu(&menu)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id.as_ref() {
            "show" => show_main_window(app),
            "quit" => app.exit(0),
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } = event {
                show_main_window(tray.app_handle());
            }
        })
        .build(app)?;
    Ok(())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let context = tauri::generate_context!();
    migrate_from_localcosmos(&context.config().identifier);
    tauri::Builder::default()
        .manage(AppState {
            local: Mutex::new(Local { system: System::new(), meter: CpuMeter::default(), history: HistoryTracker::default() }),
            remotes: Mutex::default(),
            secrets: Mutex::default(),
            pending_keys: Mutex::default(),
        })
        .setup(|app| {
            // The window works without a tray icon, so a failure here is not fatal.
            let _ = build_tray(app);
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            scan, get_chart_data, kill_process,
            connect_host, disconnect_host, fetch_host_key, trust_host_key, open_tunnel,
            open_in_explorer, open_in_browser
        ])
        .build(context)
        .expect("error while building pCosmos")
        .run(|app, event| {
            // Close remote sessions and tunnels with the app.
            if let tauri::RunEvent::Exit = event {
                app.state::<AppState>().remotes.lock().unwrap().clear();
            }
        });
}
