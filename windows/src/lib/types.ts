export interface PortProcess {
  id: string;
  /** 0 when the process is not listening on a port. */
  port: number;
  pid: number;
  ppid: number;
  /** Unix seconds. With the PID, this identifies a process even after PIDs are reused. */
  start_time: number;
  /** The port accepts connections from other machines. */
  public: boolean;
  process_name: string;
  service_name: string;
  category: string;
  description: string;
  cpu: number;
  memory: number;
  cwd: string;
  cmd: string;
  exe_path: string;
  avg_cpu: number | null;
  avg_memory: number | null;
  peak_cpu: number | null;
  peak_memory: number | null;
  composite_score: number | null;
  sample_count: number | null;
  subprocess_role: string;
  app_group: string;
  auto_track: boolean;
}

export interface HostInfo {
  hostname: string;
  os: string;
  cores: number;
  cpu: number;
  total_memory: number;
  used_memory: number;
  uptime_secs: number;
  elevated: boolean | null;
}

export interface ScanResult {
  host: HostInfo;
  processes: PortProcess[];
}

export interface HostProfile {
  id: string;
  name: string;
  kind: 'ssh' | 'winrm';
  host: string;
  user: string;
  port: number | null;
  key_file: string;
  https: boolean;
}

/** What every failed command returns. */
export interface RemoteError {
  kind: string;
  message: string;
}

export interface TrackedSession {
  pid: number;
  start_time: number;
  name: string;
  since: number;
  cpu: number;
  memory: number;
  peakCpu: number;
  peakMemory: number;
  ended?: { at: number; reason: 'exited' | 'stopped' };
}

export type KillMode = 'graceful' | 'force' | 'tree';
export type LinkState = 'connecting' | 'connected' | 'lost';

export const LOCAL = 'local';

export function toError(e: unknown): RemoteError {
  if (e && typeof e === 'object' && 'message' in e) {
    return { kind: 'kind' in e ? String(e.kind) : 'other', message: String(e.message) };
  }
  return { kind: 'other', message: String(e) };
}

/** Favorites and hidden entries follow the port, or the name when there is no port. PIDs change on every start. */
export const keyOf = (p: PortProcess) => (p.port > 0 ? `port:${p.port}` : `app:${p.process_name}`);

/** One entry per process, because a process with several ports has several rows. */
export const byPid = (list: PortProcess[]) => [...new Map(list.map(p => [p.pid, p])).values()];

export const isSame = (a: { pid: number; start_time: number }, b: { pid: number; start_time: number }) =>
  a.pid === b.pid && a.start_time === b.start_time;
