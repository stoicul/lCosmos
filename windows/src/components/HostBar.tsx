import type { HostInfo } from '../lib/types';
import { fmtBytes, fmtDuration } from '../lib/format';

function Meter({ label, value, text }: { label: string; value: number; text: string }) {
  const color = value >= 90 ? 'bg-red-400' : value >= 70 ? 'bg-amber-400' : 'bg-teal-400';
  return (
    <div className="w-[150px] shrink-0" title={`${label}: ${text}`}>
      <div className="flex justify-between text-[11px]">
        <span className="text-zinc-400">{label}</span>
        <span className="font-mono text-zinc-200">{text}</span>
      </div>
      <div className="h-1 mt-1 rounded-full bg-white/[0.08] overflow-hidden">
        <div className={`h-full rounded-full transition-[width] duration-500 ${color}`} style={{ width: `${Math.min(100, value)}%` }} />
      </div>
    </div>
  );
}

export function HostBar({ host, remote }: { host: HostInfo | null; remote: boolean }) {
  if (!host) return <div className="h-9 flex items-center text-xs text-zinc-500">Reading processes…</div>;
  const mem = host.total_memory ? (host.used_memory / host.total_memory) * 100 : 0;
  return (
    <div className="flex items-center gap-5 min-w-0 flex-1">
      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-2">
          <h1 className="text-sm font-bold text-white truncate select-text">{host.hostname}</h1>
          <span className={`text-[10px] px-1.5 py-0.5 rounded font-semibold ${remote ? 'bg-violet-500/20 text-violet-200' : 'bg-teal-500/15 text-teal-200'}`}>
            {remote ? 'REMOTE' : 'LOCAL'}
          </span>
        </div>
        <p className="text-[11px] text-zinc-400 truncate">{host.os} · {host.cores} cores · up {fmtDuration(host.uptime_secs)}</p>
      </div>
      <Meter label="CPU" value={host.cpu} text={`${host.cpu.toFixed(0)}%`} />
      <Meter label="Memory" value={mem} text={`${fmtBytes(host.used_memory).replace(/\.\d+/, '')} / ${fmtBytes(host.total_memory).replace(/\.\d+/, '')}`} />
    </div>
  );
}
