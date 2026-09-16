import { useState } from 'react';
import { Activity, Plus, Terminal } from 'lucide-react';
import type { PortProcess } from './ProcessDetail';

interface Props {
  processes: PortProcess[];
  trackedPids: number[];
  onToggleTrack: (pid: number) => void;
  onSelectProcess: (p: PortProcess) => void;
}

export function TrackersView({ processes, trackedPids, onToggleTrack, onSelectProcess }: Props) {
  const [customPid, setCustomPid] = useState('');
  const [showModal, setShowModal] = useState(false);

  const handleTrack = () => {
    const pidNum = parseInt(customPid, 10);
    if (!isNaN(pidNum) && pidNum > 0 && !trackedPids.includes(pidNum)) {
      onToggleTrack(pidNum);
      setCustomPid('');
      setShowModal(false);
    }
  };

  const trackedList = processes.filter(p => trackedPids.includes(p.pid) || p.cpu > 5.0 || p.memory > 500 * 1024 * 1024);

  return (
    <div className="flex-1 flex flex-col h-full bg-[#0f1219] overflow-y-auto">
      {/* Header */}
      <div className="flex items-center justify-between px-6 py-4 border-b border-white/[0.06]">
        <div className="flex items-center gap-3">
          <div className="p-2 rounded-lg bg-blue-500/10 text-blue-400">
            <Activity size={20} />
          </div>
          <div>
            <h1 className="text-base font-bold text-white tracking-tight">Process Trackers & Performance Profiler</h1>
            <p className="text-xs text-zinc-400 mt-0.5">High-resolution 1-second interval vector telemetry and crash diagnostics</p>
          </div>
        </div>
        <button
          onClick={() => setShowModal(true)}
          className="btn-primary flex items-center gap-1.5 px-3 py-1.5 font-semibold text-xs"
        >
          <Plus size={14} /> Track Process PID
        </button>
      </div>

      {/* Auto-Track Instructions Banner */}
      <div className="m-6 p-4 rounded-xl border border-blue-500/20 bg-blue-500/[0.04] flex items-start gap-3">
        <Terminal size={18} className="text-blue-400 mt-0.5 shrink-0" />
        <div className="text-xs space-y-1">
          <div className="font-semibold text-blue-300">Automatic Command Line Profiling</div>
          <p className="text-zinc-400">
            Launch any development script or daemon with <code className="text-blue-200 bg-blue-500/20 px-1.5 py-0.5 rounded font-mono">LOCAL_COSMOS_TRACK=1 &lt;cmd&gt;</code> or <code className="text-blue-200 bg-blue-500/20 px-1.5 py-0.5 rounded font-mono">--track-cosmos</code> to profile it automatically.
          </p>
        </div>
      </div>

      {/* Active Tracked Sessions */}
      <div className="px-6 flex-1">
        <div className="text-xs uppercase font-bold tracking-wider text-zinc-400 mb-3 flex items-center gap-2">
          <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
          Active Profiling Sessions ({trackedList.length})
        </div>

        {trackedList.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-zinc-600 border border-white/[0.04] rounded-xl">
            <Activity size={36} className="mb-2 opacity-40" />
            <div className="text-sm font-medium text-zinc-400">No active process sessions currently tracked</div>
            <p className="text-xs text-zinc-500 mt-1">Click "+ Track Process PID" or select any listening port to profile it.</p>
          </div>
        ) : (
          <div className="grid grid-cols-2 gap-3 pb-6">
            {trackedList.map(p => (
              <div
                key={p.id}
                onClick={() => onSelectProcess(p)}
                className="p-4 rounded-xl border border-white/[0.08] bg-white/[0.02] hover:bg-white/[0.05] cursor-pointer transition-all flex flex-col justify-between"
              >
                <div>
                  <div className="flex items-center justify-between">
                    <span className="font-mono text-sm font-bold text-blue-400">:{p.port}</span>
                    <span className="text-[10px] px-2 py-0.5 rounded-full font-medium bg-emerald-500/10 text-emerald-400">
                      LIVE STREAM
                    </span>
                  </div>
                  <h3 className="text-sm font-semibold text-white mt-1.5 truncate">{p.process_name}</h3>
                  <p className="text-xs text-zinc-400 truncate">{p.service_name}</p>
                </div>
                <div className="flex items-center justify-between mt-4 pt-3 border-t border-white/[0.04] text-xs font-mono">
                  <span className="text-zinc-400">PID {p.pid}</span>
                  <div className="flex gap-3">
                    <span className="text-amber-400">{p.cpu.toFixed(1)}% CPU</span>
                    <span className="text-blue-400">{(p.memory / 1048576).toFixed(1)} MB</span>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Track Modal */}
      {showModal && (
        <div className="fixed inset-0 bg-black/60 backdrop-blur-sm flex items-center justify-center z-50 animate-in fade-in duration-150">
          <div className="bg-[#181c27] border border-white/[0.1] rounded-xl p-5 w-80 shadow-2xl">
            <h3 className="text-sm font-bold text-white mb-2">Track Process by PID</h3>
            <p className="text-xs text-zinc-400 mb-4">Enter the system Process ID (PID) you want to continuously profile:</p>
            <input
              type="number"
              placeholder="e.g. 14200"
              value={customPid}
              onChange={e => setCustomPid(e.target.value)}
              className="w-full bg-white/[0.05] border border-white/[0.1] rounded-lg px-3 py-2 text-sm text-white font-mono focus:outline-none focus:border-blue-500 mb-4"
              autoFocus
            />
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowModal(false)} className="px-3 py-1.5 text-xs rounded-lg text-zinc-400 hover:text-white">
                Cancel
              </button>
              <button onClick={handleTrack} className="btn-primary px-3 py-1.5 text-xs font-semibold">
                Start Tracking
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
