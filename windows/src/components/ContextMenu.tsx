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
import type { PortProcess } from './ProcessDetail';

export interface ContextMenuState {
  x: number;
  y: number;
  proc: PortProcess;
}

interface Props {
  state: ContextMenuState;
  onClose: () => void;
  isTracked: boolean;
  onToggleTrack: (pid: number) => void;
  isFav: boolean;
  onToggleFav: (proc: PortProcess) => void;
  onHideToggle: (proc: PortProcess) => void;
  onKill: (pid: number, mode: 'graceful' | 'force' | 'tree') => void;
  onOpenBrowser: (port: number) => void;
  onRevealExplorer: (path: string) => void;
  onSearchOnline: (proc: PortProcess) => void;
  onFlashStatus: (msg: string) => void;
}

export function ContextMenu({
  state,
  onClose,
  isTracked,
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
  const menuHeight = 360;
  const x = Math.min(state.x, window.innerWidth - menuWidth - 10);
  const y = Math.min(state.y, window.innerHeight - menuHeight - 10);

  return (
    <div
      ref={menuRef}
      style={{ left: x, top: y }}
      className="fixed z-50 w-60 rounded-xl bg-[#141824] border border-white/[0.12] shadow-2xl p-1.5 text-xs text-zinc-200 select-none backdrop-blur-md animate-in fade-in zoom-in-95 duration-100"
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
          onToggleTrack(proc.pid);
          onClose();
        }}
        className={`w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left transition-colors font-semibold ${
          isTracked
            ? 'text-emerald-400 hover:bg-emerald-500/10'
            : 'text-blue-400 hover:bg-blue-500/10'
        }`}
      >
        <Activity size={14} className={isTracked ? 'text-emerald-400 animate-pulse' : 'text-blue-400'} />
        <span>{isTracked ? 'Stop Tracking Process' : 'Start Tracking Telemetry'}</span>
      </button>

      <div className="my-1 border-t border-white/[0.06]" />

      {/* Quick Launch & Explorer */}
      {proc.port > 0 && (
        <button
          onClick={() => {
            onOpenBrowser(proc.port);
            onClose();
          }}
          className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-200 transition-colors"
        >
          <Globe size={14} className="text-cyan-400" />
          <span>Open in Browser</span>
        </button>
      )}

      {proc.cwd && (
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
            onClick={() => copy(`http://localhost:${proc.port}`, 'Local URL')}
            className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-white/[0.06] text-zinc-300 transition-colors"
          >
            <Link size={14} className="text-zinc-400" />
            <span>Copy Localhost URL</span>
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
        <span>{proc.port > 0 ? 'Hide Port from View' : 'Hide Process from View'}</span>
      </button>

      <div className="my-1 border-t border-white/[0.06]" />

      {/* Process Lifecycle & Kill */}
      <button
        onClick={() => {
          onKill(proc.pid, 'graceful');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-amber-500/10 text-amber-400 transition-colors"
      >
        <Shield size={14} />
        <span>Graceful Stop (SIGTERM)</span>
      </button>

      <button
        onClick={() => {
          onKill(proc.pid, 'force');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-red-500/10 text-red-400 transition-colors"
      >
        <Zap size={14} />
        <span>Force Kill (SIGKILL)</span>
      </button>

      <button
        onClick={() => {
          onKill(proc.pid, 'tree');
          onClose();
        }}
        className="w-full flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-left hover:bg-red-600/20 text-red-300 font-semibold transition-colors"
      >
        <XCircle size={14} className="text-red-400" />
        <span>Kill Process Tree</span>
      </button>
    </div>
  );
}
