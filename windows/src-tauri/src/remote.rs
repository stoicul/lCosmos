//! Connections to remote Windows machines.
//!
//! A connection is one child process that stays open: `ssh` running PowerShell on the server, or a local
//! PowerShell holding a WinRM session. Requests go in as lines on stdin and replies come back as lines of
//! JSON, so nothing has to be installed on the server and no extra port is opened there.

use crate::scan::{build_list, ChartPoint, CpuMeter, HistoryTracker, HostInfo, RawProc, ScanOptions, ScanResult};
use crate::silent_cmd;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::io::{BufRead, BufReader, Read, Write};
use std::net::{Ipv4Addr, SocketAddr, TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::mpsc::{channel, Receiver, RecvTimeoutError};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

const AGENT: &str = include_str!("agent.ps1");
const WINRM: &str = include_str!("winrm.ps1");
const MARK: &str = "@@PCOSMOS@@";
pub const ASKPASS_ENV: &str = "PCOSMOS_ASKPASS";
pub const SECRET_ENV: &str = "PCOSMOS_SECRET";

#[derive(Debug, Clone, Deserialize)]
pub struct Profile {
    pub id: String,
    /// "ssh" or "winrm"
    pub kind: String,
    pub host: String,
    #[serde(default)]
    pub user: String,
    pub port: Option<u16>,
    #[serde(default)]
    pub key_file: String,
    /// WinRM over HTTPS
    #[serde(default)]
    pub https: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct RemoteError {
    pub kind: &'static str,
    pub message: String,
}

pub type Result<T> = std::result::Result<T, RemoteError>;

fn err<T>(kind: &'static str, message: impl Into<String>) -> Result<T> {
    Err(RemoteError { kind, message: message.into() })
}

impl From<std::io::Error> for RemoteError {
    fn from(e: std::io::Error) -> Self {
        RemoteError { kind: "other", message: e.to_string() }
    }
}

impl Profile {
    /// Host and user end up as arguments of `ssh`, so anything that could be read as an option is refused.
    pub fn validate(&self) -> Result<()> {
        let host_ok = !self.host.is_empty()
            && !self.host.starts_with('-')
            && self.host.chars().all(|c| c.is_ascii_alphanumeric() || "._:-".contains(c));
        if !host_ok {
            return err("invalid", "Enter a host name, an IP address or an SSH alias, without spaces.");
        }
        if self.user.starts_with('-') || self.user.chars().any(|c| c.is_control() || "\"'`$;&|<>".contains(c)) {
            return err("invalid", "The user name contains characters that are not allowed.");
        }
        if !matches!(self.kind.as_str(), "ssh" | "winrm") {
            return err("invalid", "Unknown connection type.");
        }
        if !self.key_file.is_empty() && !Path::new(&self.key_file).is_file() {
            return err("invalid", format!("Key file not found: {}", self.key_file));
        }
        Ok(())
    }

    fn ssh(&self, secret: Option<&str>, extra: &[String], remote_command: &str) -> Command {
        let mut cmd = silent_cmd(&openssh("ssh"));
        cmd.arg("-T");
        let mut opt = |o: &str| { cmd.args(["-o", o]); };
        opt("ConnectTimeout=10");
        opt("ServerAliveInterval=15");
        opt("ServerAliveCountMax=3");
        match secret {
            // ssh asks this same executable for the password; see `main.rs`.
            Some(_) => { opt("BatchMode=no"); opt("NumberOfPasswordPrompts=1"); }
            None => opt("BatchMode=yes"),
        }
        if let (Some(s), Ok(exe)) = (secret, std::env::current_exe()) {
            cmd.env("SSH_ASKPASS", exe).env("SSH_ASKPASS_REQUIRE", "force").env("DISPLAY", "pcosmos");
            cmd.env(ASKPASS_ENV, "1").env(SECRET_ENV, s);
        }
        #[cfg(debug_assertions)] // keeps test runs away from the real known_hosts file
        if let (Ok(f), false) = (std::env::var("PCOSMOS_TEST_KNOWN_HOSTS"), extra.iter().any(|a| a.starts_with("UserKnownHostsFile"))) {
            cmd.args(["-o", &format!("UserKnownHostsFile={f}")]);
        }
        cmd.args(extra);
        if !extra.iter().any(|a| a.starts_with("StrictHostKeyChecking")) {
            cmd.args(["-o", "StrictHostKeyChecking=yes"]);
        }
        if let Some(p) = self.port { cmd.args(["-p", &p.to_string()]); }
        if !self.user.is_empty() { cmd.args(["-l", &self.user]); }
        if !self.key_file.is_empty() { cmd.args(["-i", &self.key_file, "-o", "IdentitiesOnly=yes"]); }
        cmd.args(["--", &self.host, remote_command]);
        cmd
    }

    fn winrm(&self, secret: Option<&str>) -> Command {
        let mut cmd = silent_cmd("powershell.exe");
        cmd.args(["-NoProfile", "-NonInteractive", "-Command", "-"]);
        cmd.env("PCOSMOS_HOST", &self.host).env("PCOSMOS_AGENT", AGENT);
        if let Some(p) = self.port { cmd.env("PCOSMOS_PORT", p.to_string()); }
        if self.https { cmd.env("PCOSMOS_HTTPS", "1"); }
        if !self.user.is_empty() { cmd.env("PCOSMOS_USER", &self.user); }
        if let Some(s) = secret { cmd.env(SECRET_ENV, s); }
        cmd
    }
}

/// Windows' own OpenSSH, because that is the one that talks to the Windows ssh-agent service.
fn openssh(tool: &str) -> String {
    let root = std::env::var("SystemRoot").unwrap_or_else(|_| r"C:\Windows".into());
    let path = format!(r"{root}\System32\OpenSSH\{tool}.exe");
    if Path::new(&path).is_file() { path } else { tool.into() }
}

/// Collects a child's stderr in the background, keeping the end of it.
fn collect_stderr(child: &mut Child) -> Arc<Mutex<String>> {
    let buf = Arc::new(Mutex::new(String::new()));
    if let Some(mut pipe) = child.stderr.take() {
        let buf = buf.clone();
        std::thread::spawn(move || {
            let mut chunk = [0u8; 1024];
            while let Ok(n @ 1..) = pipe.read(&mut chunk) {
                let mut b = buf.lock().unwrap();
                b.push_str(&String::from_utf8_lossy(&chunk[..n]));
                if b.len() > 16_384 {
                    let tail: String = b.chars().rev().take(4096).collect();
                    *b = tail.chars().rev().collect();
                }
            }
        });
    }
    buf
}

/// Turns what ssh or PowerShell printed into something a person can act on.
fn explain(profile: &Profile, stderr: &str) -> RemoteError {
    let s = stderr.to_lowercase();
    let host = &profile.host;
    let detail = stderr.lines().map(str::trim).filter(|l| !l.is_empty() && !l.starts_with("**")).last().unwrap_or("").to_string();
    let has = |needles: &[&str]| needles.iter().any(|n| s.contains(n));
    let (kind, message) = if has(&["identification has changed"]) {
        ("hostkey_changed", format!("The identity of {host} has changed since you last connected. If the server was not reinstalled, someone may be intercepting the connection. Check with whoever runs it, then remove the old entry with: ssh-keygen -R {host}"))
    } else if has(&["host key verification failed", "host key is known"]) {
        ("hostkey", format!("{host} is not in your list of known servers yet."))
    } else if has(&["bad permissions", "unprotected private key"]) {
        ("auth", format!("Windows ignored the key file {} because other accounts on this PC can read it. Limit its permissions to your own account and try again.", profile.key_file))
    } else if has(&["trustedhosts"]) {
        ("auth", format!("Windows does not trust {host} for WinRM yet. Add it to TrustedHosts from an administrator PowerShell, or connect with HTTPS or SSH instead."))
    } else if has(&["permission denied", "access is denied", "user name or password is incorrect", "logon failure", "too many authentication failures"]) {
        ("auth", format!("{host} refused the sign-in. Check the user name, and the password or key."))
    } else if has(&["could not resolve", "connection refused", "timed out", "no route to host", "network is unreachable", "cannot find the computer", "winrm cannot complete the operation", "cannot connect to the destination"]) {
        ("unreachable", format!("Could not reach {host}. {detail}"))
    } else if has(&["not recognized", "not found", "no such file"]) && has(&["powershell"]) {
        ("not_windows", format!("Signed in to {host}, but it has no Windows PowerShell. Only Windows machines are supported for now."))
    } else if detail.is_empty() {
        ("lost", format!("The connection to {host} was closed."))
    } else {
        ("lost", format!("The connection to {host} was closed. {detail}"))
    };
    RemoteError { kind, message }
}

struct Tunnel {
    local_port: u16,
    child: Child,
}

impl Drop for Tunnel {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

pub struct Session {
    profile: Profile,
    secret: Option<String>,
    child: Child,
    stdin: ChildStdin,
    replies: Receiver<Value>,
    stderr: Arc<Mutex<String>>,
    next_id: u64,
    host: HostInfo,
    boot: u64,
    meter: CpuMeter,
    history: HistoryTracker,
    tunnels: HashMap<u16, Tunnel>,
}

impl Drop for Session {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

impl Session {
    pub fn connect(profile: Profile, secret: Option<String>) -> Result<Self> {
        profile.validate()?;
        let (command, script) = if profile.kind == "ssh" {
            (profile.ssh(secret.as_deref(), &[], "powershell.exe -NoProfile -NonInteractive -Command -"), AGENT)
        } else {
            (profile.winrm(secret.as_deref()), WINRM)
        };
        Self::start(profile, secret, command, script)
    }

    fn start(profile: Profile, secret: Option<String>, mut command: Command, script: &str) -> Result<Self> {
        let mut child = command.stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn()
            .map_err(|e| RemoteError { kind: "other", message: format!("Could not start the connection: {e}") })?;
        let stderr = collect_stderr(&mut child);
        let stdout = child.stdout.take().expect("piped");
        let mut stdin = child.stdin.take().expect("piped");
        let (tx, replies) = channel();
        std::thread::spawn(move || {
            // Bytes, not str: a login banner may be in any encoding. Lines without the mark are not ours.
            for line in BufReader::new(stdout).split(b'\n').map_while(std::result::Result::ok) {
                let line = String::from_utf8_lossy(&line);
                let Some((_, body)) = line.split_once(MARK) else { continue };
                if let Ok(v) = serde_json::from_str(body.trim()) {
                    if tx.send(v).is_err() { break; }
                }
            }
        });
        // If this fails the process has already exited, and the first request reports why.
        let _ = stdin.write_all(script.replace("\r\n", "\n").as_bytes());

        let mut s = Session {
            profile, secret, child, stdin, replies, stderr, next_id: 0,
            host: HostInfo::default(), boot: 0, meter: CpuMeter::default(),
            history: HistoryTracker::default(), tunnels: HashMap::new(),
        };
        let hello = s.request(json!({ "op": "hello" }), Duration::from_secs(45))?;
        s.host.hostname = hello["hostname"].as_str().unwrap_or(&s.profile.host).into();
        s.host.os = hello["os"].as_str().unwrap_or("Windows").into();
        s.host.cores = hello["cores"].as_u64().unwrap_or(1).max(1) as usize;
        s.host.elevated = hello["elevated"].as_bool();
        s.boot = hello["boot"].as_u64().unwrap_or(0);
        Ok(s)
    }

    pub fn host(&self) -> &HostInfo { &self.host }

    fn closed(&mut self) -> RemoteError {
        // Give the last words on stderr a moment to arrive.
        std::thread::sleep(Duration::from_millis(250));
        explain(&self.profile, &self.stderr.lock().unwrap())
    }

    fn request(&mut self, mut body: Value, timeout: Duration) -> Result<Value> {
        self.next_id += 1;
        let id = self.next_id;
        body["id"] = json!(id);
        // Requests hold only numbers and fixed words, so there is nothing to escape inside the quotes.
        let line = format!("Invoke-PCosmos '{body}'\n");
        if self.stdin.write_all(line.as_bytes()).and_then(|_| self.stdin.flush()).is_err() {
            return Err(self.closed());
        }
        let deadline = Instant::now() + timeout;
        loop {
            match self.replies.recv_timeout(deadline.saturating_duration_since(Instant::now())) {
                Ok(v) if v["id"].as_u64() == Some(id) => {
                    if let Some(e) = v["error"].as_str() { return err("request", e); }
                    return Ok(v["data"].clone());
                }
                Ok(_) => continue, // a late reply to a request that timed out
                Err(RecvTimeoutError::Timeout) => {
                    return err("timeout", format!("{} did not answer within {} seconds.", self.profile.host, timeout.as_secs()));
                }
                Err(RecvTimeoutError::Disconnected) => return Err(self.closed()),
            }
        }
    }

    fn read_processes(&mut self) -> Result<(Value, Vec<RawProc>)> {
        let data = self.request(json!({ "op": "scan" }), Duration::from_secs(30))?;
        let mut procs: Vec<RawProc> = data["procs"].as_array().into_iter().flatten().map(|row| {
            let num = |i: usize| row[i].as_u64().unwrap_or(0);
            let text = |i: usize| row[i].as_str().unwrap_or("").to_string();
            RawProc {
                pid: num(0) as u32,
                ppid: num(1) as u32,
                name: text(2), cmd: text(3), exe: text(4),
                cwd: String::new(), // Windows does not expose another process's folder through WMI
                cpu_time: num(5),
                memory: num(6),
                start_time: num(7),
                cpu: 0.0,
            }
        }).collect();
        let (ticks, idle) = (data["ticks"].as_u64().unwrap_or(0), data["idle"].as_u64().unwrap_or(0));
        self.host.cpu = self.meter.measure(ticks, idle, self.host.cores, &mut procs);
        Ok((data, procs))
    }

    pub fn scan(&mut self, opts: &ScanOptions) -> Result<ScanResult> {
        if !self.meter.is_primed() {
            self.read_processes()?;
            std::thread::sleep(Duration::from_millis(300));
        }
        let (data, procs) = self.read_processes()?;

        let (total, free) = (data["total_kb"].as_u64().unwrap_or(0) * 1024, data["free_kb"].as_u64().unwrap_or(0) * 1024);
        self.host.total_memory = total;
        self.host.used_memory = total.saturating_sub(free);
        // .NET ticks count from year 1; 62135596800 is the Unix epoch in those seconds.
        self.host.uptime_secs = (data["ticks"].as_u64().unwrap_or(0) / 10_000_000).saturating_sub(62_135_596_800).saturating_sub(self.boot);

        let processes = build_list(&procs, data["netstat"].as_str().unwrap_or(""), &mut self.history, self.host.cores, opts);
        Ok(ScanResult { host: self.host.clone(), processes })
    }

    pub fn chart(&self, pid: u32, window_secs: u64) -> Vec<ChartPoint> {
        self.history.chart(pid, window_secs)
    }

    pub fn kill(&mut self, pid: u32, start_time: u64, mode: &str) -> Result<()> {
        if !matches!(mode, "graceful" | "force" | "tree") { return err("invalid", "Unknown way to stop a process."); }
        let r = self.request(json!({ "op": "kill", "pid": pid, "start": start_time, "mode": mode }), Duration::from_secs(30))?;
        if r["code"].as_i64() == Some(0) { return Ok(()); }
        err("request", r["text"].as_str().filter(|t| !t.is_empty()).unwrap_or("The process could not be stopped."))
    }

    /// Makes a port of the server available on this PC and returns the local port.
    pub fn open_tunnel(&mut self, port: u16) -> Result<u16> {
        if self.profile.kind != "ssh" {
            return err("invalid", "Tunnels need an SSH connection.");
        }
        if let Some(t) = self.tunnels.get_mut(&port) {
            if matches!(t.child.try_wait(), Ok(None)) { return Ok(t.local_port); }
            self.tunnels.remove(&port);
        }
        // The same number keeps links and sign-in redirects working. Take any free one if it is in use here.
        let bind = |p: u16| TcpListener::bind((Ipv4Addr::LOCALHOST, p)).and_then(|l| l.local_addr()).map(|a| a.port());
        let in_use = TcpStream::connect_timeout(&SocketAddr::from((Ipv4Addr::LOCALHOST, port)), Duration::from_millis(300)).is_ok();
        let local_port = if in_use { bind(0)? } else { bind(port).or_else(|_| bind(0))? };

        let extra: Vec<String> = ["-o", "ExitOnForwardFailure=yes", "-L"].iter().map(|s| s.to_string())
            .chain([format!("127.0.0.1:{local_port}:localhost:{port}")]).collect();
        // findstr waits on stdin, so the tunnel closes with this app even if the app crashes.
        let mut child = self.profile.ssh(self.secret.as_deref(), &extra, "findstr.exe pcosmos-tunnel")
            .stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::piped()).spawn()?;
        let stderr = collect_stderr(&mut child);
        let mut tunnel = Tunnel { local_port, child };
        let deadline = Instant::now() + Duration::from_secs(15);
        while Instant::now() < deadline {
            if !matches!(tunnel.child.try_wait(), Ok(None)) {
                std::thread::sleep(Duration::from_millis(250));
                return Err(explain(&self.profile, &stderr.lock().unwrap()));
            }
            if TcpStream::connect_timeout(&SocketAddr::from((Ipv4Addr::LOCALHOST, local_port)), Duration::from_millis(300)).is_ok() {
                self.tunnels.insert(port, tunnel);
                return Ok(local_port);
            }
            std::thread::sleep(Duration::from_millis(150));
        }
        err("timeout", "The tunnel did not open in time.")
    }
}

// ─── Host keys ─────────────────────────────────────────

#[derive(Debug, Clone, Serialize)]
pub struct HostKey {
    pub fingerprint: String,
    #[serde(skip)]
    pub known_hosts: String,
}

/// Asks a server for its key without signing in, so the person can check it before trusting it.
pub fn fetch_host_key(profile: &Profile) -> Result<HostKey> {
    profile.validate()?;
    let stamp = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
    let file = std::env::temp_dir().join(format!("pcosmos-{}-{stamp}.known_hosts", std::process::id()));
    let result = fetch_host_key_into(profile, &file);
    let _ = std::fs::remove_file(&file);
    result
}

fn fetch_host_key_into(profile: &Profile, file: &Path) -> Result<HostKey> {
    let extra: Vec<String> = [
        "-o", "StrictHostKeyChecking=accept-new",
        "-o", &format!("UserKnownHostsFile=\"{}\"", file.display().to_string().replace('\\', "/")),
        "-o", "PreferredAuthentications=none",
    ].iter().map(|s| s.to_string()).collect();
    let out = profile.ssh(None, &extra, "exit").stdin(Stdio::null()).output()?;
    let known_hosts = std::fs::read_to_string(file).unwrap_or_default();
    if known_hosts.trim().is_empty() {
        return Err(explain(profile, &String::from_utf8_lossy(&out.stderr)));
    }
    let listing = silent_cmd(&openssh("ssh-keygen")).arg("-lf").arg(file).output()?;
    // "256 SHA256:abc... host (ED25519)"
    let listing = String::from_utf8_lossy(&listing.stdout).into_owned();
    let words: Vec<&str> = listing.lines().next().unwrap_or("").split_whitespace().collect();
    match (words.get(1), words.last()) {
        (Some(hash), Some(kind)) => Ok(HostKey { fingerprint: format!("{hash} {kind}"), known_hosts }),
        _ => err("other", "Could not read the server's key."),
    }
}

/// Records a key the person has confirmed, exactly as it was shown to them.
pub fn trust_host_key(key: &HostKey) -> Result<()> {
    #[cfg(debug_assertions)]
    if let Ok(f) = std::env::var("PCOSMOS_TEST_KNOWN_HOSTS") {
        return append_known_hosts(Path::new(&f), &key.known_hosts);
    }
    let home = std::env::var_os("USERPROFILE").map(PathBuf::from)
        .ok_or(RemoteError { kind: "other", message: "Could not find your user folder.".into() })?;
    let dir = home.join(".ssh");
    std::fs::create_dir_all(&dir)?;
    append_known_hosts(&dir.join("known_hosts"), &key.known_hosts)
}

fn append_known_hosts(path: &Path, lines: &str) -> Result<()> {
    let ends_clean = std::fs::read(path).map_or(true, |b| b.is_empty() || b.ends_with(b"\n"));
    let mut f = std::fs::OpenOptions::new().create(true).append(true).open(path)?;
    if !ends_clean { f.write_all(b"\n")?; }
    writeln!(f, "{}", lines.trim())?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn profile(host: &str) -> Profile {
        Profile { id: "t".into(), kind: "ssh".into(), host: host.into(), user: String::new(), port: None, key_file: String::new(), https: false }
    }

    /// Runs the real collector in a local PowerShell, without a network in between.
    fn local_session() -> Session {
        let mut cmd = silent_cmd("powershell.exe");
        cmd.args(["-NoProfile", "-NonInteractive", "-Command", "-"]);
        Session::start(profile("localhost"), None, cmd, AGENT).expect("collector starts")
    }

    #[test]
    fn refuses_hosts_that_look_like_options() {
        for bad in ["", "-oProxyCommand=calc", "a b", "a;b", "$(x)"] {
            assert!(profile(bad).validate().is_err(), "{bad}");
        }
        for good in ["srv01", "10.0.0.5", "srv.example.com", "fe80::1"] {
            assert!(profile(good).validate().is_ok(), "{good}");
        }
    }

    #[test]
    fn explains_common_failures() {
        let kind = |s: &str| explain(&profile("srv"), s).kind;
        assert_eq!(kind("Host key verification failed."), "hostkey");
        assert_eq!(kind("@ WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED! @\nHost key verification failed."), "hostkey_changed");
        assert!(explain(&profile("srv"), "Load key: bad permissions\na@srv: Permission denied (publickey).").message.contains("key file"));
        assert_eq!(kind("a@srv: Permission denied (publickey,password)."), "auth");
        assert_eq!(kind("ssh: connect to host srv port 22: Connection refused"), "unreachable");
        assert_eq!(kind("bash: powershell.exe: command not found"), "not_windows");
        assert_eq!(kind(""), "lost");
    }

    #[test]
    fn collector_scans_and_stops_processes() {
        let mut s = local_session();
        assert!(!s.host.hostname.is_empty() && s.host.os.contains("Windows"));
        let opts = ScanOptions { window_secs: 3600, include_all: true, ..Default::default() };
        assert!(s.scan(&opts).unwrap().processes.len() > 20);

        let mut victim = silent_cmd("ping.exe").args(["-n", "60", "127.0.0.1"]).stdout(Stdio::null()).spawn().unwrap();
        let scan = s.scan(&opts).unwrap();
        assert!(scan.host.cpu > 0.0 && scan.host.cpu <= 100.0, "cpu {}", scan.host.cpu);
        assert!(scan.host.used_memory > 0 && scan.host.uptime_secs > 0);
        let p = scan.processes.iter().find(|p| p.pid == victim.id()).expect("child is listed");
        assert!(p.cmd.contains("127.0.0.1") && p.memory > 0);

        // A different start time means the PID was reused: it must not be stopped.
        assert!(s.kill(p.pid, p.start_time - 100, "force").is_err());
        assert!(victim.try_wait().unwrap().is_none());
        s.kill(p.pid, p.start_time, "force").unwrap();
        victim.wait().unwrap();
        assert!(s.kill(p.pid, p.start_time, "force").is_err());
    }

    #[test]
    fn known_hosts_lines_stay_separate() {
        let f = std::env::temp_dir().join(format!("pcosmos-test-{}", std::process::id()));
        std::fs::write(&f, "old key").unwrap();
        append_known_hosts(&f, "new key\n").unwrap();
        let text = std::fs::read_to_string(&f).unwrap();
        std::fs::remove_file(&f).unwrap();
        assert_eq!(text, "old key\nnew key\n");
    }

    #[test]
    fn winrm_reports_a_machine_that_does_not_answer() {
        // Port 1 is closed, so this covers the relay script up to the connection attempt.
        let p = Profile { kind: "winrm".into(), port: Some(1), ..profile("127.0.0.1") };
        let e = Session::connect(p, None).err().unwrap();
        assert_eq!(e.kind, "unreachable", "{}", e.message);
    }

    /// End to end over a real SSH server. Set PCOSMOS_TEST_SSH to "user@host:port;key file".
    #[test]
    #[ignore = "needs an SSH server"]
    fn works_over_ssh() {
        let spec = std::env::var("PCOSMOS_TEST_SSH").expect("PCOSMOS_TEST_SSH");
        let (dest, key) = spec.split_once(';').unwrap();
        let (user, rest) = dest.split_once('@').unwrap();
        let (host, port) = rest.split_once(':').unwrap();
        let p = Profile { user: user.into(), port: port.parse().ok(), key_file: key.into(), ..profile(host) };

        // First contact: refused until the key is confirmed, then accepted.
        let known = PathBuf::from(std::env::var("PCOSMOS_TEST_KNOWN_HOSTS").expect("PCOSMOS_TEST_KNOWN_HOSTS"));
        let _ = std::fs::remove_file(&known);
        assert_eq!(Session::connect(p.clone(), None).err().unwrap().kind, "hostkey");
        let key = fetch_host_key(&p).map_err(|e| e.message).unwrap();
        println!("server key {}", key.fingerprint);
        append_known_hosts(&known, &key.known_hosts).unwrap();
        let wrong_user = Profile { user: "nobody-here".into(), ..p.clone() };
        assert_eq!(Session::connect(wrong_user, None).err().unwrap().kind, "auth");

        let mut s = Session::connect(p, None).map_err(|e| e.message).unwrap();
        let opts = ScanOptions { window_secs: 3600, ..Default::default() };
        let t = Instant::now();
        let scan = s.scan(&opts).unwrap();
        println!("{} | {} | {} rows in {:?}", scan.host.hostname, scan.host.os, scan.processes.len(), t.elapsed());
        assert!(!scan.processes.is_empty());

        // Something only the "server" listens on, reached through a tunnel.
        let web = TcpListener::bind("127.0.0.1:0").unwrap();
        let port = web.local_addr().unwrap().port();
        std::thread::spawn(move || for c in web.incoming().flatten() { let _ = (&c).write_all(b"hello"); });
        let local = s.open_tunnel(port).map_err(|e| e.message).unwrap();
        assert_ne!(local, port);
        let mut got = String::new();
        TcpStream::connect(("127.0.0.1", local)).unwrap().read_to_string(&mut got).unwrap();
        assert_eq!(got, "hello");
    }
}
