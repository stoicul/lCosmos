import { useState, type FormEvent } from 'react';
import { Activity, Plus, Terminal, X } from 'lucide-react';
import { Dialog } from './Dialog';
import { fmtBytes, fmtDuration } from '../lib/format';
import { isSame, type PortProcess, type TrackedSession } from '../lib/types';

interface Props {
  processes: PortProcess[];
  sessions: TrackedSession[];
  remote: boolean;
  onTrackPid: (pid: number) => void;
  onStop: (s: TrackedSession) => void;
  onRemove: (s: TrackedSession) => void;
  onClearEnded: () => void;
  onSelectProcess: (p: PortProcess) => void;
}

export function TrackersView({ processes, sessions, remote, onTrackPid, onStop, onRemove, onClearEnded, onSelectProcess }: Props) {
  const [showDialog, setShowDialog] = useState(false);
  const [pid, setPid] = useState('');
  const active = sessions.filter(s => !s.ended);
  const ended = sessions.filter(s => s.ended);

  const submit = (e: FormEvent) => {
    e.preventDefault();
    onTrackPid(Number(pid));
    setPid('');
    setShowDialog(false);
  };

  const card = (s: TrackedSession) => {
    const live = s.ended ? undefined : processes.find(p => isSame(p, s));
    return (
      <div key={`${s.pid}:${s.start_time}`} className={`relative rounded-xl border border-white/[0.08] bg-white/[0.02] ${live ? 'hover:bg-white/[0.05]' : ''} ${s.ended ? 'opacity-75' : ''}`}>
        <button disabled={!live} onClick={() => live && onSelectProcess(live)} className="w-full p-4 text-left">
          <span className="flex items-center gap-2 pr-6">
            <span className="text-sm font-semibold text-white truncate">{s.name}</span>
            <span className={`text-[10px] px-1.5 py-0.5 rounded font-semibold shrink-0 ${!s.ended ? 'bg-emerald-500/15 text-emerald-300' : s.ended.reason === 'exited' ? 'bg-red-500/15 text-red-300' : 'bg-zinc-700/50 text-zinc-300'}`}>
              {!s.ended ? 'LIVE' : s.ended.reason === 'exited' ? 'EXITED' : 'STOPPED'}
            </span>
          </span>
          <span className="block text-[11px] text-zinc-400 mt-1">
            PID {s.pid}{live && live.port > 0 ? ` · port ${live.port}` : ''} · {s.ended
              ? `tracked for ${fmtDuration((s.ended.at - s.since) / 1000)}, ended ${new Date(s.ended.at).toLocaleTimeString()}`
              : `tracked for ${fmtDuration((Date.now() - s.since) / 1000)}`}
          </span>
          <span className="grid grid-cols-2 gap-2 mt-3 pt-3 border-t border-white/[0.06] text-xs">
            <span><span className="font-mono text-amber-300">{s.cpu.toFixed(1)}%</span> <span className="text-zinc-500">CPU, peak {s.peakCpu.toFixed(1)}%</span></span>
            <span><span className="font-mono text-blue-300">{fmtBytes(s.memory)}</span> <span className="text-zinc-500">peak {fmtBytes(s.peakMemory)}</span></span>
          </span>
        </button>
        <button onClick={() => (s.ended ? onRemove(s) : onStop(s))} className="icon-btn absolute top-3 right-3" title={s.ended ? 'Remove from list' : 'Stop tracking'} aria-label={s.ended ? `Remove ${s.name}` : `Stop tracking ${s.name}`}>
          <X size={14} />
        </button>
      </div>
    );
  };

  return (
    <div className="flex-1 overflow-y-auto p-6 space-y-6">
      <div className="flex items-start justify-between gap-4">
        <p className="text-xs text-zinc-400 max-w-xl">
          Tracked processes stay in view even when they are idle, and pCosmos tells you when one exits.
        </p>
        <button onClick={() => setShowDialog(true)} className="btn-primary flex items-center gap-1.5 shrink-0"><Plus size={14} /> Track a PID</button>
      </div>

      {!remote && (
        <div className="p-4 rounded-xl border border-teal-500/20 bg-teal-500/[0.05] flex items-start gap-3 text-xs">
          <Terminal size={16} className="text-teal-300 mt-0.5 shrink-0" />
          <p className="text-zinc-400 leading-relaxed">
            To track something automatically, start it with the environment variable{' '}
            <code className="text-teal-200 bg-teal-500/15 px-1.5 py-0.5 rounded font-mono select-all">PCOSMOS_TRACK=1</code> or add{' '}
            <code className="text-teal-200 bg-teal-500/15 px-1.5 py-0.5 rounded font-mono select-all">--track-cosmos</code> to its command line.
          </p>
        </div>
      )}

      {sessions.length === 0 && (
        <div className="flex flex-col items-center py-16 text-center">
          <Activity size={32} className="mb-3 text-zinc-600" />
          <div className="text-sm font-medium text-zinc-300">Nothing is being tracked</div>
          <p className="text-xs text-zinc-500 mt-1">Right-click any process and choose Track, or enter a PID.</p>
        </div>
      )}
      {active.length > 0 && (
        <section>
          <h2 className="section-title mb-2">Live ({active.length})</h2>
          <div className="grid grid-cols-2 gap-3">{active.map(card)}</div>
        </section>
      )}
      {ended.length > 0 && (
        <section>
          <div className="flex items-center justify-between mb-2">
            <h2 className="section-title">Ended ({ended.length})</h2>
            <button onClick={onClearEnded} className="text-xs text-zinc-400 hover:text-white">Clear</button>
          </div>
          <div className="grid grid-cols-2 gap-3">{ended.map(card)}</div>
        </section>
      )}

      {showDialog && (
        <Dialog title="Track a process by PID" onClose={() => setShowDialog(false)} width="w-80">
          <form onSubmit={submit}>
            <input className="input font-mono" type="number" min={1} required autoFocus placeholder="e.g. 14200" aria-label="PID" value={pid} onChange={e => setPid(e.target.value)} />
            <div className="flex justify-end gap-2 mt-4">
              <button type="button" onClick={() => setShowDialog(false)} className="btn-quiet">Cancel</button>
              <button type="submit" className="btn-solid">Track</button>
            </div>
          </form>
        </Dialog>
      )}
    </div>
  );
}
