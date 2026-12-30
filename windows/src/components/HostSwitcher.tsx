import { useEffect, useRef, useState } from 'react';
import { Check, ChevronsUpDown, Loader2, Monitor, Pencil, Plus, Server, Trash2, Unplug } from 'lucide-react';
import { LOCAL, type HostProfile, type LinkState } from '../lib/types';

interface Props {
  hosts: HostProfile[];
  target: string;
  links: Record<string, LinkState>;
  localName: string;
  onSelect: (id: string) => void;
  onAdd: () => void;
  onEdit: (h: HostProfile) => void;
  onDisconnect: (h: HostProfile) => void;
  onRemove: (h: HostProfile) => void;
}

const DOT: Record<LinkState, string> = { connected: 'bg-emerald-400', connecting: 'bg-amber-400 animate-pulse', lost: 'bg-red-400' };

export function HostSwitcher({ hosts, target, links, localName, onSelect, onAdd, onEdit, onDisconnect, onRemove }: Props) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const current = hosts.find(h => h.id === target);

  useEffect(() => {
    if (!open) return;
    const outside = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    const esc = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.stopPropagation(); setOpen(false); } };
    window.addEventListener('mousedown', outside);
    window.addEventListener('keydown', esc, true);
    return () => {
      window.removeEventListener('mousedown', outside);
      window.removeEventListener('keydown', esc, true);
    };
  }, [open]);

  const pick = (fn: () => void) => () => { setOpen(false); fn(); };

  return (
    <div ref={ref} className="relative px-3 pb-3">
      <button
        onClick={() => setOpen(o => !o)}
        aria-haspopup="true"
        aria-expanded={open}
        title="Switch between this PC and your servers"
        className={`w-full flex items-center gap-2.5 px-2.5 py-2 rounded-lg border text-left transition-colors ${current ? 'border-violet-500/40 bg-violet-500/10 hover:bg-violet-500/15' : 'border-white/[0.1] bg-white/[0.04] hover:bg-white/[0.07]'}`}
      >
        {current ? <Server size={16} className="text-violet-300 shrink-0" /> : <Monitor size={16} className="text-teal-300 shrink-0" />}
        <span className="flex-1 min-w-0">
          <span className="block text-xs font-semibold text-white truncate">{current ? current.name || current.host : 'This PC'}</span>
          <span className="block text-[11px] text-zinc-400 truncate">{current ? `${current.kind === 'ssh' ? 'SSH' : 'WinRM'} · ${current.host}` : localName}</span>
        </span>
        <ChevronsUpDown size={14} className="text-zinc-500 shrink-0" />
      </button>

      {open && (
        <div className="absolute left-3 top-full -mt-2 w-[270px] z-40 rounded-xl bg-[#171c29] border border-white/[0.12] shadow-2xl p-1.5 text-xs">
          <button onClick={pick(() => onSelect(LOCAL))} className="menu-item">
            <Monitor size={14} className="text-teal-300" />
            <span className="flex-1 font-medium">This PC</span>
            {target === LOCAL && <Check size={14} className="text-teal-300" />}
          </button>
          {hosts.map(h => {
            const state = links[h.id];
            return (
              <div key={h.id} className="flex items-center rounded-lg hover:bg-white/[0.06] group">
                <button onClick={pick(() => onSelect(h.id))} className="menu-item flex-1 min-w-0 hover:!bg-transparent">
                  {state === 'connecting' ? <Loader2 size={14} className="animate-spin text-amber-300 shrink-0" /> : <Server size={14} className="text-violet-300 shrink-0" />}
                  <span className="flex-1 min-w-0">
                    <span className="block font-medium truncate">{h.name || h.host}</span>
                    <span className="block text-[11px] text-zinc-500 truncate">{h.user ? `${h.user}@` : ''}{h.host}</span>
                  </span>
                  {state && <span className={`w-1.5 h-1.5 rounded-full shrink-0 ${DOT[state]}`} title={state} />}
                  {target === h.id && <Check size={14} className="text-violet-300 shrink-0" />}
                </button>
                <div className="flex pr-1">
                  {state === 'connected' && <button onClick={pick(() => onDisconnect(h))} className="icon-btn" title="Disconnect" aria-label={`Disconnect ${h.name || h.host}`}><Unplug size={13} /></button>}
                  <button onClick={pick(() => onEdit(h))} className="icon-btn" title="Edit" aria-label={`Edit ${h.name || h.host}`}><Pencil size={13} /></button>
                  <button onClick={pick(() => onRemove(h))} className="icon-btn hover:!text-red-300" title="Remove from list" aria-label={`Remove ${h.name || h.host}`}><Trash2 size={13} /></button>
                </div>
              </div>
            );
          })}
          <div className="my-1 border-t border-white/[0.08]" />
          <button onClick={pick(onAdd)} className="menu-item text-teal-300"><Plus size={14} /> Connect to a server…</button>
        </div>
      )}
    </div>
  );
}
