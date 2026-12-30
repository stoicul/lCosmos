import { useState, useEffect } from 'react';
import { invoke } from '@tauri-apps/api/core';
import { X, Globe, Copy, Folder, Shield, Zap, Search, EyeOff, Check, Activity, Link as LinkIcon } from 'lucide-react';
import { PerformanceChart, type ChartPoint } from './PerformanceChart';
import { fmtBytes, fmtDuration } from '../lib/format';
import { DEFAULT_ROLE } from '../lib/categories';
import type { KillMode, PortProcess } from '../lib/types';

interface Props {
  proc: PortProcess;
  target: string;
  /** Set when the process runs on another machine. */
  remote?: { host: string; tunnel: boolean };
  onOpenPort: (proc: PortProcess) => void;
  onClose: () => void;
  onKill: (proc: PortProcess, mode: KillMode) => void;
  onHideToggle: (proc: PortProcess) => void;
  isPortHidden: boolean;
  categoryColor: string;
  isTracked: boolean;
  onToggleTrack: (proc: PortProcess) => void;
}

export function ProcessDetail({
  proc,
  target,
  remote,
  onOpenPort,
  onClose,
  onKill,
  onHideToggle,
  isPortHidden,
  categoryColor,
  isTracked,
  onToggleTrack,
}: Props) {
  const [copied, setCopied] = useState<string | null>(null);
  const [chartData, setChartData] = useState<ChartPoint[]>([]);

  // A new `proc` object arrives with every scan, which is exactly when there is a new sample.
  useEffect(() => {
    let current = true;
    invoke<ChartPoint[]>('get_chart_data', { target, pid: proc.pid, windowSecs: 600 })
      .then(points => { if (current) setChartData(points); })
      .catch(() => { /* the scan itself reports connection problems */ });
    return () => { current = false; };
  }, [target, proc]);

  const url = `http://${remote?.host ?? 'localhost'}:${proc.port}`;

  const copyText = (text: string, key: string) => {
    navigator.clipboard.writeText(text);
    setCopied(key);
    setTimeout(() => setCopied(null), 2000);
  };

  const handleRevealExplorer = () => {
    if (proc.cwd) invoke('open_in_explorer', { path: proc.cwd });
  };

  const handleSearchOnline = () => {
    const term = encodeURIComponent(`${proc.process_name} ${proc.service_name}${proc.port ? ` port ${proc.port}` : ''}`);
    invoke('open_in_browser', { url: `https://www.google.com/search?q=${term}` });
  };

  return (
    <div className="w-[370px] min-w-[370px] border-l border-white/[0.08] bg-[#12161f] flex flex-col h-full overflow-y-auto z-10 shadow-2xl">
      {/* Header */}
      <div className="flex items-center justify-between px-5 pt-5 pb-3">
        <div className="flex items-center gap-3">
          {proc.port > 0 ? (
            <button
              onClick={() => copyText(proc.port.toString(), 'port')}
              className="font-mono text-xl font-bold px-2.5 py-0.5 rounded-lg transition-all hover:scale-105 active:scale-95 flex items-center gap-1.5 cursor-pointer group"
              style={{ color: categoryColor, background: categoryColor + '18', border: `1px solid ${categoryColor}30` }}
              title="Click to copy port"
            >
              <span>:{proc.port}</span>
              {copied === 'port' ? (
                <Check size={13} className="text-emerald-400" />
              ) : (
                <Copy size={11} className="opacity-40 group-hover:opacity-100 transition-opacity" />
              )}
            </button>
          ) : (
            <button
              onClick={() => copyText(proc.pid.toString(), 'pid')}
              className="font-mono text-sm font-bold px-2.5 py-1 rounded-lg transition-all hover:scale-105 active:scale-95 flex items-center gap-1.5 cursor-pointer group"
              style={{ color: categoryColor, background: categoryColor + '18', border: `1px solid ${categoryColor}30` }}
              title="Click to copy PID"
            >
              <span>APP</span>
              {copied === 'pid' ? (
                <Check size={13} className="text-emerald-400" />
              ) : (
                <Copy size={11} className="opacity-40 group-hover:opacity-100 transition-opacity" />
              )}
            </button>
          )}
          <span className="text-xs font-semibold uppercase tracking-wider text-zinc-400">
            {proc.port > 0 ? 'TCP port' : 'Process'}
          </span>
        </div>
        <div className="flex items-center gap-1.5">
          {proc.port > 0 && (
            <button
              onClick={() => onOpenPort(proc)}
              className="p-1.5 rounded-lg bg-white/[0.04] hover:bg-white/[0.08] text-zinc-400 hover:text-white transition-colors cursor-pointer"
              title={remote?.tunnel ? 'Open through tunnel' : 'Open in browser'}
            >
              <Globe size={15} />
            </button>
          )}
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg bg-white/[0.04] hover:bg-white/[0.08] text-zinc-400 hover:text-white transition-colors cursor-pointer"
            title="Close (Esc)"
          >
            <X size={15} />
          </button>
        </div>
      </div>

      {/* Title & Service Details */}
      <div className="px-5 pb-3">
        <h2 className="text-lg font-bold text-white tracking-tight leading-snug select-text">{proc.process_name}</h2>
        <div className="flex items-center gap-2 mt-1 select-text">
          <span className="text-sm font-semibold" style={{ color: categoryColor }}>
            {proc.service_name}
          </span>
          <span className="text-zinc-600">•</span>
          <span className="text-xs text-zinc-400">{proc.description}</span>
        </div>
        {/* Subprocess Role & Application Group Tags */}
        <div className="flex items-center gap-1.5 flex-wrap mt-2 select-text">
          {proc.subprocess_role !== DEFAULT_ROLE && (
            <button
              onClick={() => copyText(proc.subprocess_role || '', 'role')}
              className="text-[11px] px-2 py-0.5 rounded-md font-medium bg-teal-500/15 text-teal-300 border border-teal-500/30 flex items-center gap-1 hover:border-teal-400/50 cursor-pointer transition-colors"
              title="Click to copy role"
            >
              <span>{proc.subprocess_role}</span>
              {copied === 'role' ? <Check size={10} className="text-emerald-400" /> : null}
            </button>
          )}
          {proc.app_group && proc.app_group !== proc.service_name && (
            <span className="text-[11px] px-2 py-0.5 rounded-md font-medium bg-zinc-800 text-zinc-300 border border-white/[0.08]">
              App: {proc.app_group}
            </span>
          )}
        </div>
      </div>

      {/* Prominent Track Performance Button */}
      <div className="px-5 pb-2">
          <button
            onClick={() => onToggleTrack(proc)}
            className={`w-full py-2 px-3 text-xs font-semibold rounded-xl border transition-all flex items-center justify-center gap-2 cursor-pointer ${
              isTracked
                ? 'bg-emerald-500/15 border-emerald-500/40 text-emerald-300 hover:bg-red-500/15 hover:border-red-500/40 hover:text-red-300 group shadow-lg shadow-emerald-950/40'
                : 'bg-teal-600/20 border-teal-500/35 text-teal-300 hover:bg-teal-600/30 hover:text-white shadow-lg shadow-teal-950/30'
            }`}
          >
            {isTracked ? (
              <>
                <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse group-hover:bg-red-400" />
                <span className="group-hover:hidden">Tracking</span>
                <span className="hidden group-hover:inline">Stop tracking</span>
              </>
            ) : (
              <>
                <Activity size={14} className="text-teal-400" />
                <span>Track this process</span>
              </>
            )}
          </button>
      </div>

      {/* Key Metric Grid with 1-Click Copy */}
      <div className="grid grid-cols-2 gap-2 px-5 py-2">
        <div
          onClick={() => copyText(proc.pid.toString(), 'pid')}
          className="detail-card cursor-pointer hover:border-white/[0.15] group transition-all"
          title="Click to copy PID"
        >
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-500 mb-0.5">
            <span>PID</span>
            {copied === 'pid' ? <Check size={11} className="text-emerald-400" /> : <Copy size={10} className="opacity-0 group-hover:opacity-70 text-zinc-400" />}
          </div>
          <div className="text-sm font-mono font-medium text-zinc-200 select-all">{proc.pid}</div>
        </div>

        <div
          onClick={() => copyText(proc.port.toString(), 'port')}
          className="detail-card cursor-pointer hover:border-white/[0.15] group transition-all"
          title="Click to copy Port"
        >
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-500 mb-0.5">
            <span>Port</span>
            {copied === 'port' ? <Check size={11} className="text-emerald-400" /> : <Copy size={10} className="opacity-0 group-hover:opacity-70 text-zinc-400" />}
          </div>
          <div className="text-sm font-mono font-medium text-zinc-200 select-all">{proc.port || 'None'}</div>
        </div>

        <div
          onClick={() => copyText(fmtBytes(proc.memory), 'mem')}
          className="detail-card cursor-pointer hover:border-white/[0.15] group transition-all"
          title="Click to copy Memory"
        >
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-500 mb-0.5">
            <span>Memory</span>
            {copied === 'mem' ? <Check size={11} className="text-emerald-400" /> : <Copy size={10} className="opacity-0 group-hover:opacity-70 text-zinc-400" />}
          </div>
          <div className="text-sm font-mono font-medium text-zinc-200 select-all">{fmtBytes(proc.memory)}</div>
        </div>

        <div
          onClick={() => copyText(`${proc.cpu.toFixed(1)}%`, 'cpu')}
          className="detail-card cursor-pointer hover:border-white/[0.15] group transition-all"
          title="Click to copy CPU %"
        >
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-500 mb-0.5">
            <span>CPU</span>
            {copied === 'cpu' ? <Check size={11} className="text-emerald-400" /> : <Copy size={10} className="opacity-0 group-hover:opacity-70 text-zinc-400" />}
          </div>
          <div className="text-sm font-mono font-medium text-zinc-200 select-all">{proc.cpu.toFixed(1)}%</div>
        </div>
      </div>

      {/* Localhost Address or Application Process Box */}
      <div className="px-5 py-2">
        {proc.port > 0 ? (
          <>
            <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-1">
              <span>{remote ? 'Remote Endpoint' : 'Local Endpoint'}</span>
              <button
                onClick={() => copyText(url, 'endpoint')}
                className="text-teal-400 hover:text-teal-300 flex items-center gap-1 text-[10px] normal-case cursor-pointer"
              >
                {copied === 'endpoint' ? <Check size={11} className="text-emerald-400" /> : <Copy size={11} />} Copy URL
              </button>
            </div>
            <div
              onClick={() => copyText(url, 'endpoint')}
              className="bg-white/[0.03] border border-white/[0.06] hover:border-white/[0.12] rounded-lg p-2.5 flex items-center justify-between gap-2 cursor-pointer transition-colors group"
              title="Click to copy URL"
            >
              <div className="flex items-center gap-2 truncate">
                <LinkIcon size={12} className="text-teal-400 shrink-0" />
                <code className="text-[11px] text-teal-300 font-mono select-all truncate">{url}</code>
              </div>
              <span className={`text-[10px] shrink-0 ${proc.public ? 'text-amber-300' : 'text-zinc-400'}`} title={proc.public ? 'Listens on a network address. A firewall may still block it.' : 'Only programs on the same machine can connect.'}>
                {proc.public ? 'Open to network' : 'Same machine only'}
              </span>
            </div>
          </>
        ) : (
          <>
            <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-1">
              <span>Process Identifier</span>
              <button
                onClick={() => copyText(proc.pid.toString(), 'pid_box')}
                className="text-teal-400 hover:text-teal-300 flex items-center gap-1 text-[10px] normal-case cursor-pointer"
              >
                {copied === 'pid_box' ? <Check size={11} className="text-emerald-400" /> : <Copy size={11} />} Copy PID
              </button>
            </div>
            <div
              onClick={() => copyText(proc.pid.toString(), 'pid_box')}
              className="bg-white/[0.03] border border-white/[0.06] hover:border-white/[0.12] rounded-lg p-2.5 flex items-center justify-between gap-2 cursor-pointer transition-colors group"
              title="Click to copy PID"
            >
              <div className="flex items-center gap-2 truncate">
                <span className="w-2 h-2 rounded-full bg-teal-400 shrink-0" />
                <code className="text-[11px] text-teal-300 font-mono select-all truncate">PID {proc.pid}{proc.ppid > 0 && ` • started by ${proc.ppid}`}</code>
              </div>
              {proc.start_time > 0 && (
                <span className="text-[10px] text-zinc-400 shrink-0">up {fmtDuration(Date.now() / 1000 - proc.start_time)}</span>
              )}
            </div>
          </>
        )}
      </div>

      {/* Real-time Vector Chart */}
      <div className="px-5 py-2">
        <div className="text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-2 flex items-center justify-between">
          <span>Resource Usage</span>
        </div>
        <PerformanceChart points={chartData} />
      </div>

      {/* Rolling Consumption Profile (if samples exist) */}
      {(proc.avg_cpu != null || proc.avg_memory != null) && (
        <div className="px-5 py-2">
          <div className="p-3 rounded-lg border border-amber-500/20 bg-amber-500/[0.04]">
            <div className="text-[10px] uppercase font-semibold tracking-wider text-amber-400 mb-2 flex items-center gap-1.5">
              <span>Average and Peak</span>
              {proc.sample_count != null && (
                <span className="text-zinc-500 font-normal">({proc.sample_count} samples)</span>
              )}
            </div>
            <div className="grid grid-cols-2 gap-2 text-xs">
              <div onClick={() => copyText(fmtBytes(proc.avg_memory), 'avg_mem')} className="cursor-pointer">
                <span className="text-zinc-500 text-[10px] block">Avg Memory</span>
                <span className="font-mono text-zinc-200 select-all">{fmtBytes(proc.avg_memory)}</span>
              </div>
              <div onClick={() => copyText(`${proc.avg_cpu?.toFixed(1)}%`, 'avg_cpu')} className="cursor-pointer">
                <span className="text-zinc-500 text-[10px] block">Avg CPU</span>
                <span className="font-mono text-zinc-200 select-all">{(proc.avg_cpu ?? 0).toFixed(1)}%</span>
              </div>
              <div onClick={() => copyText(fmtBytes(proc.peak_memory), 'pk_mem')} className="cursor-pointer">
                <span className="text-zinc-500 text-[10px] block">Peak Memory</span>
                <span className="font-mono text-zinc-200 select-all">{fmtBytes(proc.peak_memory)}</span>
              </div>
              <div onClick={() => copyText(`${proc.peak_cpu?.toFixed(1)}%`, 'pk_cpu')} className="cursor-pointer">
                <span className="text-zinc-500 text-[10px] block">Peak CPU</span>
                <span className="font-mono text-zinc-200 select-all">{(proc.peak_cpu ?? 0).toFixed(1)}%</span>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Working Directory */}
      {proc.cwd && (
        <div className="px-5 py-2">
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-1">
            <span>Working Directory</span>
            <button onClick={handleRevealExplorer} className="text-teal-400 hover:text-teal-300 flex items-center gap-1 text-[10px] normal-case cursor-pointer">
              <Folder size={11} /> Reveal in Explorer
            </button>
          </div>
          <div
            onClick={() => copyText(proc.cwd, 'cwd')}
            className="bg-white/[0.03] border border-white/[0.06] hover:border-white/[0.12] rounded-lg p-2.5 flex items-start justify-between gap-2 cursor-pointer transition-colors group"
            title="Click to copy path"
          >
            <code className="text-[11px] text-zinc-300 break-all font-mono leading-relaxed select-all">{proc.cwd}</code>
            <button className="text-zinc-500 hover:text-zinc-300 shrink-0 p-1">
              {copied === 'cwd' ? <Check size={13} className="text-emerald-400" /> : <Copy size={13} className="opacity-40 group-hover:opacity-100" />}
            </button>
          </div>
        </div>
      )}

      {/* Command Line */}
      {proc.cmd && (
        <div className="px-5 py-2">
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-1">
            <span>Command Line Execution</span>
            <button onClick={() => copyText(proc.cmd, 'cmd')} className="text-zinc-400 hover:text-zinc-200 flex items-center gap-1 text-[10px] normal-case cursor-pointer">
              {copied === 'cmd' ? <Check size={11} className="text-emerald-400" /> : <Copy size={11} />} Copy
            </button>
          </div>
          <div
            onClick={() => copyText(proc.cmd, 'cmd')}
            className="bg-white/[0.03] border border-white/[0.06] hover:border-white/[0.12] rounded-lg p-2.5 max-h-24 overflow-y-auto cursor-pointer transition-colors"
            title="Click to copy command"
          >
            <code className="text-[11px] text-zinc-400 break-all font-mono leading-relaxed select-all">{proc.cmd}</code>
          </div>
        </div>
      )}

      {/* Executable Path */}
      {proc.exe_path && (
        <div className="px-5 py-2">
          <div className="flex items-center justify-between text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-1">
            <span>Binary Path</span>
            <button onClick={() => copyText(proc.exe_path, 'exe')} className="text-zinc-400 hover:text-zinc-200 flex items-center gap-1 text-[10px] normal-case cursor-pointer">
              {copied === 'exe' ? <Check size={11} className="text-emerald-400" /> : <Copy size={11} />} Copy
            </button>
          </div>
          <div
            onClick={() => copyText(proc.exe_path, 'exe')}
            className="bg-white/[0.03] border border-white/[0.06] hover:border-white/[0.12] rounded-lg p-2.5 cursor-pointer transition-colors"
            title="Click to copy binary path"
          >
            <code className="text-[11px] text-zinc-400 break-all font-mono leading-relaxed select-all">{proc.exe_path}</code>
          </div>
        </div>
      )}

      {/* Process Control Action Bar */}
      <div className="px-5 py-4 mt-auto border-t border-white/[0.08] bg-[#0d1017]">
        <div className="text-[10px] uppercase font-semibold tracking-wider text-zinc-400 mb-2.5">Stop Process</div>
        <div className="flex flex-col gap-2">
          <div className="flex gap-2">
            <button
              onClick={() => onKill(proc, 'graceful')}
              className="btn-warning flex-1 flex items-center justify-center gap-1.5 cursor-pointer"
            >
              <Shield size={13} /> Ask to Close
            </button>
            <button
              onClick={() => onKill(proc, 'force')}
              className="btn-danger flex-1 flex items-center justify-center gap-1.5 cursor-pointer"
            >
              <Zap size={13} /> Force Stop
            </button>
          </div>
          <button
            onClick={() => onKill(proc, 'tree')}
            className="w-full py-2 px-3 text-xs font-semibold rounded-lg bg-red-600/20 text-red-300 border border-red-500/30 hover:bg-red-600/30 transition-all flex items-center justify-center gap-1.5 cursor-pointer"
          >
            Force Stop With Children
          </button>
          <div className="flex gap-2 mt-1">
            <button
              onClick={handleSearchOnline}
              className="flex-1 py-1.5 px-2 text-xs rounded-lg bg-white/[0.04] text-zinc-400 hover:text-zinc-200 hover:bg-white/[0.08] transition-all flex items-center justify-center gap-1 cursor-pointer"
            >
              <Search size={12} /> Search Online
            </button>
              <button
                onClick={() => onHideToggle(proc)}
                className="flex-1 py-1.5 px-2 text-xs rounded-lg bg-white/[0.04] text-zinc-400 hover:text-zinc-200 hover:bg-white/[0.08] transition-all flex items-center justify-center gap-1 cursor-pointer"
              >
                <EyeOff size={12} /> {isPortHidden ? (proc.port > 0 ? 'Unhide Port' : 'Unhide App') : (proc.port > 0 ? 'Hide Port' : 'Hide App')}
              </button>
          </div>
        </div>
      </div>
    </div>
  );
}
