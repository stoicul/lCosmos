//! Builds the process list. Local and remote machines both end up here, so the interface is the same for both.

use crate::classify::*;
use serde::Serialize;
use std::collections::{HashMap, HashSet, VecDeque};
use std::time::Instant;

/// One process as reported by the operating system, before any naming or grouping.
#[derive(Debug, Clone, Default)]
pub struct RawProc {
    pub pid: u32,
    pub ppid: u32,
    pub name: String,
    pub cmd: String,
    pub exe: String,
    pub cwd: String,
    /// CPU time used since the process started, in 100 ns units.
    pub cpu_time: u64,
    /// Share of the whole machine since the last scan, 0 to 100, like Task Manager. Set by `CpuMeter`.
    pub cpu: f32,
    pub memory: u64,
    /// Unix seconds. Together with the PID this identifies a process even after PIDs are reused.
    pub start_time: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct PortProcess {
    pub id: String,
    pub port: u16,
    pub pid: u32,
    pub ppid: u32,
    pub start_time: u64,
    /// The port accepts connections from other machines, not only from the machine itself.
    pub public: bool,
    pub process_name: String,
    pub service_name: String,
    pub category: String,
    pub description: String,
    pub cpu: f32,
    pub memory: u64,
    pub cwd: String,
    pub cmd: String,
    pub exe_path: String,
    pub avg_cpu: Option<f64>,
    pub avg_memory: Option<u64>,
    pub peak_cpu: Option<f64>,
    pub peak_memory: Option<u64>,
    pub composite_score: Option<f64>,
    pub sample_count: Option<usize>,
    pub subprocess_role: String,
    pub app_group: String,
    /// Started with PCOSMOS_TRACK=1 or --track-cosmos.
    pub auto_track: bool,
}

#[derive(Debug, Clone, Default, Serialize)]
pub struct HostInfo {
    pub hostname: String,
    pub os: String,
    pub cores: usize,
    pub cpu: f32,
    pub total_memory: u64,
    pub used_memory: u64,
    pub uptime_secs: u64,
    /// Unknown for the local machine.
    pub elevated: Option<bool>,
}

#[derive(Debug, Clone, Serialize)]
pub struct ScanResult {
    pub host: HostInfo,
    pub processes: Vec<PortProcess>,
}

#[derive(Debug, Clone, Serialize)]
pub struct ChartPoint {
    pub cpu: f32,
    pub memory: u64,
    pub seconds_ago: f64,
}

#[derive(Debug, Clone, Default)]
pub struct ScanOptions {
    pub window_secs: u64,
    /// Also list background processes that have no sockets and match no known app.
    pub include_all: bool,
    /// Always list these, so tracked processes never drop out of view.
    pub include_pids: HashSet<u32>,
    /// Marked for tracking through an environment variable.
    pub auto_track_pids: HashSet<u32>,
}

// ─── CPU ───────────────────────────────────────────────

/// Windows only reports CPU time used so far, so usage is the difference between two scans.
#[derive(Default)]
pub struct CpuMeter {
    ticks: u64,
    idle: u64,
    times: HashMap<(u32, u64), u64>,
}

impl CpuMeter {
    /// Whether an earlier scan exists to compare with.
    pub fn is_primed(&self) -> bool { self.ticks > 0 }

    /// Fills in `cpu` for each process and returns the usage of the whole machine. `ticks` is a clock in 100 ns units.
    pub fn measure(&mut self, ticks: u64, idle: u64, cores: usize, procs: &mut [RawProc]) -> f32 {
        let available = if self.is_primed() { ticks.saturating_sub(self.ticks) as f64 * cores.max(1) as f64 } else { 0.0 };
        let share = |used: u64| if available > 0.0 { (used as f64 / available * 100.0).clamp(0.0, 100.0) as f32 } else { 0.0 };
        for p in procs.iter_mut() {
            // A process that started since the last scan used all of its time in between.
            let before = self.times.get(&(p.pid, p.start_time)).copied().unwrap_or(0);
            p.cpu = share(p.cpu_time.saturating_sub(before));
        }
        let machine = if available > 0.0 { 100.0 - share(idle.saturating_sub(self.idle)) } else { 0.0 };
        self.times = procs.iter().map(|p| ((p.pid, p.start_time), p.cpu_time)).collect();
        (self.ticks, self.idle) = (ticks, idle);
        machine
    }
}

// ─── History ───────────────────────────────────────────

const HISTORY_SECS: u64 = 7200;

struct MetricSample {
    at: Instant,
    cpu: f32,
    memory: u64,
}

#[derive(Default)]
struct ProcHistory {
    start_time: u64,
    samples: VecDeque<MetricSample>,
}

#[derive(Default)]
pub struct HistoryTracker {
    procs: HashMap<u32, ProcHistory>,
}

struct Metrics {
    avg_cpu: f64,
    avg_memory: u64,
    peak_cpu: f64,
    peak_memory: u64,
    score: f64,
    count: usize,
}

impl HistoryTracker {
    fn record(&mut self, p: &RawProc) {
        let entry = self.procs.entry(p.pid).or_default();
        if entry.start_time != p.start_time {
            *entry = ProcHistory { start_time: p.start_time, samples: VecDeque::new() };
        }
        let now = Instant::now();
        entry.samples.push_back(MetricSample { at: now, cpu: p.cpu, memory: p.memory });
        while entry.samples.front().is_some_and(|s| now.duration_since(s.at).as_secs() > HISTORY_SECS) {
            entry.samples.pop_front();
        }
    }

    fn metrics(&self, pid: u32, window_secs: u64, cores: usize) -> Option<Metrics> {
        let now = Instant::now();
        let (mut count, mut cpu, mut mem, mut peak_cpu, mut peak_memory) = (0usize, 0f64, 0f64, 0f64, 0u64);
        for s in &self.procs.get(&pid)?.samples {
            if now.duration_since(s.at).as_secs() > window_secs { continue; }
            count += 1;
            cpu += s.cpu as f64;
            mem += s.memory as f64;
            peak_cpu = peak_cpu.max(s.cpu as f64);
            peak_memory = peak_memory.max(s.memory);
        }
        if count == 0 { return None; }
        let (avg_cpu, avg_memory) = (cpu / count as f64, (mem / count as f64) as u64);
        // The ranking weighs one busy core as heavily as 2.5 GB of memory, whatever the size of the machine.
        let cores = cores.max(1) as f64;
        let mb = |b: u64| b as f64 / 1_048_576.0;
        let score = mb(avg_memory) + avg_cpu * cores * 25.0 + mb(peak_memory) * 0.2 + peak_cpu * cores * 5.0;
        Some(Metrics { avg_cpu, avg_memory, peak_cpu, peak_memory, score, count })
    }

    pub fn chart(&self, pid: u32, window_secs: u64) -> Vec<ChartPoint> {
        let Some(h) = self.procs.get(&pid) else { return Vec::new() };
        let now = Instant::now();
        h.samples.iter()
            .map(|s| ChartPoint { cpu: s.cpu, memory: s.memory, seconds_ago: now.duration_since(s.at).as_secs_f64() })
            .filter(|p| p.seconds_ago <= window_secs as f64)
            .collect()
    }
}

// ─── Sockets ───────────────────────────────────────────

#[derive(Default)]
struct Sockets {
    /// (pid, port) to whether the port is reachable from other machines.
    listening: HashMap<(u32, u16), bool>,
    pids: HashSet<u32>,
}

fn parse_netstat(text: &str) -> Sockets {
    let mut out = Sockets::default();
    for line in text.lines() {
        let parts: Vec<&str> = line.split_whitespace().collect();
        let tcp = parts.first().is_some_and(|p| p.eq_ignore_ascii_case("TCP"));
        let udp = parts.first().is_some_and(|p| p.eq_ignore_ascii_case("UDP"));
        if parts.len() < 4 || !(tcp || udp) { continue; }
        let Some((addr, port)) = parts[1].rsplit_once(':') else { continue };
        let (Ok(port), Some(Ok(pid))) = (port.parse::<u16>(), parts.last().map(|p| p.parse::<u32>())) else { continue };
        if pid == 0 { continue; }
        out.pids.insert(pid);
        // A listening socket has no peer, so its remote port is 0. The state column
        // can't be used because Windows translates it ("LISTENING", "ABHÖREN", ...).
        if tcp && parts[2].ends_with(":0") {
            let public = !(addr.starts_with("127.") || addr == "[::1]");
            *out.listening.entry((pid, port)).or_insert(false) |= public;
        }
    }
    out
}

// ─── List ──────────────────────────────────────────────

pub fn build_list(procs: &[RawProc], netstat: &str, history: &mut HistoryTracker, cores: usize, opts: &ScanOptions) -> Vec<PortProcess> {
    let sockets = parse_netstat(netstat);
    let mut ports: HashMap<u32, Vec<(u16, bool)>> = HashMap::new();
    for (&(pid, port), &public) in &sockets.listening {
        ports.entry(pid).or_default().push((port, public));
    }

    let mut out = Vec::new();
    let mut shown: HashSet<u32> = HashSet::new();
    for p in procs {
        if p.pid == 0 { continue; }
        let listening = ports.remove(&p.pid).unwrap_or_default();
        let has_sockets = sockets.pids.contains(&p.pid);
        let by_name = match_service_by_name(&p.name, &p.cmd);
        let auto_track = opts.auto_track_pids.contains(&p.pid) || p.cmd.contains("--track-cosmos");
        let forced = opts.include_all || auto_track || opts.include_pids.contains(&p.pid);

        if listening.is_empty() && !forced {
            let keep = match by_name {
                Some((_, "system", _)) => has_sockets,
                Some(_) => true,
                None => has_sockets || match_runtime(&p.name).is_some(),
            };
            if !keep { continue; }
        }

        history.record(p);
        shown.insert(p.pid);
        let entries = if listening.is_empty() { vec![(0, false)] } else { listening };
        for (port, public) in entries {
            let fallback = if port > 0 {
                ("Unknown Service", "other", "Unrecognized service")
            } else if has_sockets {
                ("Network Client", "other", "Active network application")
            } else {
                ("Background Process", "other", "No network activity")
            };
            let (svc, cat, desc) = by_name
                .or_else(|| if port > 0 { get_known_port(port).map(|(s, c, _)| (s, c, "Guessed from the port number")) } else { None })
                .or_else(|| match_runtime(&p.name))
                .unwrap_or(fallback);
            let project = if p.cwd.is_empty() && is_generic_service(svc) { derive_project_folder(&script_folder(&p.cmd)) } else { derive_project_folder(&p.cwd) };
            let m = history.metrics(p.pid, opts.window_secs, cores);
            let m = m.as_ref();
            // Unnamed processes group by executable rather than under one shared label.
            let group_label = if port == 0 && fallback.0 == svc { "Unknown Service" } else { svc };
            out.push(PortProcess {
                id: format!("{}:{}", p.pid, port),
                port,
                pid: p.pid,
                ppid: p.ppid,
                start_time: p.start_time,
                public,
                process_name: if !project.is_empty() && is_generic_service(svc) { project.clone() } else { p.name.clone() },
                service_name: svc.into(),
                category: cat.into(),
                description: desc.into(),
                cpu: p.cpu,
                memory: p.memory,
                cwd: p.cwd.clone(),
                cmd: p.cmd.clone(),
                exe_path: p.exe.clone(),
                avg_cpu: m.map(|m| m.avg_cpu),
                avg_memory: m.map(|m| m.avg_memory),
                peak_cpu: m.map(|m| m.peak_cpu),
                peak_memory: m.map(|m| m.peak_memory),
                composite_score: m.map(|m| m.score),
                sample_count: m.map(|m| m.count),
                subprocess_role: derive_subprocess_role(&p.name, &p.cmd),
                app_group: derive_app_group(&p.name, group_label, &project),
                auto_track,
            });
        }
    }
    history.procs.retain(|pid, _| shown.contains(pid));

    // Listening ports first, by number, then everything else by memory.
    out.sort_by(|a, b| match (a.port > 0, b.port > 0) {
        (true, true) => (a.port, a.pid).cmp(&(b.port, b.pid)),
        (true, false) => std::cmp::Ordering::Less,
        (false, true) => std::cmp::Ordering::Greater,
        (false, false) => b.memory.cmp(&a.memory).then(a.pid.cmp(&b.pid)),
    });
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    const NETSTAT: &str = "
Active Connections

  Proto  Local Address          Foreign Address        State           PID
  TCP    0.0.0.0:3000           0.0.0.0:0              LISTENING       10
  TCP    [::]:3000              [::]:0                 LISTENING       10
  TCP    127.0.0.1:5432         0.0.0.0:0              ABHÖREN         20
  TCP    10.0.0.5:50100         1.2.3.4:443            ESTABLISHED     30
  UDP    0.0.0.0:5353           *:*                                    40
";

    fn proc(pid: u32, name: &str) -> RawProc {
        RawProc { pid, name: name.into(), start_time: 1, cpu: 1.0, memory: 1 << 20, ..Default::default() }
    }

    fn opts() -> ScanOptions {
        ScanOptions { window_secs: 3600, ..Default::default() }
    }

    #[test]
    fn finds_listeners_in_any_language_and_merges_ip_versions() {
        let s = parse_netstat(NETSTAT);
        assert_eq!(s.listening.len(), 2);
        assert_eq!(s.listening[&(10, 3000)], true);
        assert_eq!(s.listening[&(20, 5432)], false);
        assert_eq!(s.pids.len(), 4);
    }

    #[test]
    fn cpu_is_a_share_of_the_whole_machine() {
        let mut m = CpuMeter::default();
        let mut p = [proc(1, "a")];
        p[0].cpu_time = 500;
        assert_eq!(m.measure(1000, 100, 4, &mut p), 0.0); // nothing to compare with yet
        assert_eq!(p[0].cpu, 0.0);
        p[0].cpu_time = 1500; // one of four cores, for the whole time
        assert_eq!(m.measure(2000, 3100, 4, &mut p), 25.0);
        assert_eq!(p[0].cpu, 25.0);
    }

    #[test]
    fn lists_quiet_processes_only_on_request() {
        let procs = [proc(10, "node.exe"), proc(30, "thing.exe"), proc(50, "quiet.exe")];
        let ids = |o: &ScanOptions| -> Vec<u32> {
            build_list(&procs, NETSTAT, &mut HistoryTracker::default(), 4, o).iter().map(|p| p.pid).collect()
        };
        assert_eq!(ids(&opts()), [10, 30]);
        assert_eq!(ids(&ScanOptions { include_all: true, ..opts() }), [10, 30, 50]);
        assert_eq!(ids(&ScanOptions { include_pids: [50].into(), ..opts() }), [10, 30, 50]);
    }

    #[test]
    fn records_one_sample_per_scan_and_resets_when_a_pid_is_reused() {
        let mut h = HistoryTracker::default();
        let two_ports = "TCP 0.0.0.0:1 0.0.0.0:0 LISTENING 10\nTCP 0.0.0.0:2 0.0.0.0:0 LISTENING 10";
        let mut p = proc(10, "node.exe");
        build_list(&[p.clone()], two_ports, &mut h, 4, &opts());
        let list = build_list(&[p.clone()], two_ports, &mut h, 4, &opts());
        assert_eq!(list.len(), 2);
        assert_eq!(list[0].sample_count, Some(2));
        p.start_time = 99;
        assert_eq!(build_list(&[p], two_ports, &mut h, 4, &opts())[0].sample_count, Some(1));
    }
}
