import { useEffect, useRef } from 'react';
import {
  Activity,
  Globe,
  Copy,
  Folder,
  Search,
  Star,
  EyeOff,
  Shield,
  Zap,
  XCircle,
  Terminal,
  Link
} from 'lucide-react';
import type { KillMode, PortProcess } from '../lib/types';

export interface ContextMenuState {
  x: number;
  y: number;
  proc: PortProcess;
}

interface Props {
  state: ContextMenuState;
  onClose: () => void;
  isTracked: boolean;
  /** Set when the process runs on another machine. */
  remote?: { host: string; tunnel: boolean };
  onToggleTrack: (proc: PortProcess) => void;
  isFav: boolean;
  onToggleFav: (proc: PortProcess) => void;
  onHideToggle: (proc: PortProcess) => void;
  onKill: (proc: PortProcess, mode: KillMode) => void;
  onOpenBrowser: (proc: PortProcess) => void;
  onRevealExplorer: (path: string) => void;
  onSearchOnline: (proc: PortProcess) => void;
  onFlashStatus: (msg: string) => void;
}

export function ContextMenu({
  state,
  onClose,
  isTracked,
  remote,
  onToggleTrack,
  isFav,
  onToggleFav,
  onHideToggle,
  onKill,
  onOpenBrowser,
  onRevealExplorer,
  onSearchOnline,
  onFlashStatus,
}: Props) {
  const menuRef = useRef<HTMLDivElement>(null);
  const { proc } = state;

  useEffect(() => {
    const handleOutside = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        onClose();
      }
    };
    const handleEsc = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };

    window.addEventListener('mousedown', handleOutside);
    window.addEventListener('keydown', handleEsc);
    return () => {
      window.removeEventListener('mousedown', handleOutside);
      window.removeEventListener('keydown', handleEsc);
    };
  }, [onClose]);

  const copy = (text: string, label: string) => {
    navigator.clipboard.writeText(text);
    onFlashStatus(`Copied ${label} to clipboard`);
    onClose();
  };

  // Clamp coordinates within screen viewport
  const menuWidth = 240;
  const menuHeight = 430;
  const x = Math.max(10, Math.min(state.x, window.innerWidth - menuWidth - 10));
  const y = Math.max(10, Math.min(state.y, window.innerHeight - menuHeight - 10));

  return (
    <div
      ref={menuRef}
      style={{ left: x, top: y }}
      className="fixed z-50 w-60 rounded-xl bg-[#141824] border border-white/[0.12] shadow-2xl p-1.5 text-xs text-zinc-200 select-none backdrop-blur-md"
    >
      {/* Target Title Header */}
      <div className="px-2.5 py-1.5 border-b border-white/[0.06] mb-1">
        <div className="font-bold text-white truncate">{proc.process_name}</div>
        <div className="text-[10px] text-zinc-400 font-mono">
          {proc.port > 0 ? `Port :${proc.port} • ` : 'Application Process • '}PID {proc.pid}
        </div>
      </div>

      {/* Primary Tracking Action */}
      <button
        onClick={() => {
          onToggleTrack(proc);
          onClose();
        }}
        className={`w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left transition-colors font-semibold ${
          isTracked
            ? 'text-emerald-400 hover:bg-emerald-500/10'
            : 'text-teal-400 hover:bg-teal-500/10'
        }`}
      >
        <Activity size={14} className={isTracked ? 'text-emerald-400 animate-pulse' : 'text-teal-400'} />
        <span>{isTracked ? 'Stop Tracking' : 'Track Process'}</span>
      </button>

      <div className="my-1 border-t border-white/[0.06]" />

      {/* Quick Launch & Explorer */}
      {proc.port > 0 && (
        <button
          onClick={() => {
            onOpenBrowser(proc);
            onClose();
          }}
          className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-200 transition-colors"
        >
          <Globe size={14} className="text-cyan-400" />
          <span>{remote?.tunnel ? 'Open Through Tunnel' : 'Open in Browser'}</span>
        </button>
      )}

      {proc.cwd && !remote && (
        <button
          onClick={() => {
            onRevealExplorer(proc.cwd);
            onClose();
          }}
          className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-200 transition-colors"
        >
          <Folder size={14} className="text-amber-400" />
          <span>Reveal in File Explorer</span>
        </button>
      )}

      {/* Copy Actions */}
      {proc.port > 0 ? (
        <>
          <button
            onClick={() => copy(`http://${remote?.host ?? 'localhost'}:${proc.port}`, 'URL')}
            className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
          >
            <Link size={14} className="text-zinc-400" />
            <span>Copy URL</span>
          </button>

          <button
            onClick={() => copy(proc.port.toString(), 'Port')}
            className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
          >
            <Copy size={14} className="text-zinc-400" />
            <span>Copy Port Number</span>
          </button>
        </>
      ) : (
        <button
          onClick={() => copy(proc.pid.toString(), 'PID')}
          className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
        >
          <Copy size={14} className="text-zinc-400" />
          <span>Copy Process PID</span>
        </button>
      )}

      {proc.cmd && (
        <button
          onClick={() => copy(proc.cmd, 'Command Line')}
          className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
        >
          <Terminal size={14} className="text-zinc-400" />
          <span>Copy Command Line</span>
        </button>
      )}

      <div className="my-1 border-t border-white/[0.06]" />

      {/* Organization Toggles */}
      <button
        onClick={() => {
          onToggleFav(proc);
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
      >
        <Star size={14} className={isFav ? 'text-amber-400 fill-amber-400' : 'text-zinc-400'} />
        <span>{isFav ? 'Remove from Favorites' : 'Add to Favorites'}</span>
      </button>

      <button
        onClick={() => {
          onSearchOnline(proc);
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
      >
        <Search size={14} className="text-zinc-400" />
        <span>Search Process Online</span>
      </button>

      <button
        onClick={() => {
          onHideToggle(proc);
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
      >
        <EyeOff size={14} className="text-zinc-400" />
        <span>{proc.port > 0 ? 'Hide This Port' : 'Hide This App'}</span>
      </button>

      <div className="my-1 border-t border-white/[0.06]" />

      {/* Process Lifecycle & Kill */}
      <button
        onClick={() => {
          onKill(proc, 'graceful');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-amber-500/10 text-amber-400 transition-colors"
      >
        <Shield size={14} />
        <span>Ask to Close</span>
      </button>

      <button
        onClick={() => {
          onKill(proc, 'force');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-red-500/10 text-red-400 transition-colors"
      >
        <Zap size={14} />
        <span>Force Stop</span>
      </button>

      <button
        onClick={() => {
          onKill(proc, 'tree');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-red-600/20 text-red-300 font-semibold transition-colors"
      >
        <XCircle size={14} className="text-red-400" />
        <span>Force Stop With Children</span>
      </button>
    </div>
  );
}
