import { useMemo, useState } from 'react';
import { Activity, ChevronDown, ChevronRight, Globe, Layers, MoreHorizontal, Star, X } from 'lucide-react';
import { CATEGORIES, DEFAULT_ROLE, roleStyle } from '../lib/categories';
import { fmtBytes } from '../lib/format';
import { byPid, keyOf, type PortProcess } from '../lib/types';

export type SortKey = 'port' | 'cpu' | 'memory' | 'name';

const compare: Record<Exclude<SortKey, 'port'>, (a: PortProcess, b: PortProcess) => number> = {
  cpu: (a, b) => b.cpu - a.cpu,
  memory: (a, b) => b.memory - a.memory,
  name: (a, b) => a.process_name.localeCompare(b.process_name),
};

const sum = (list: PortProcess[], f: (p: PortProcess) => number) => byPid(list).reduce((n, p) => n + f(p), 0);

interface Props {
  processes: PortProcess[];
  ranked: boolean;
  grouped: boolean;
  sort: SortKey;
  selectedId: string | null;
  favorites: string[];
  isTracked: (p: PortProcess) => boolean;
  onSelect: (p: PortProcess) => void;
  onMenu: (p: PortProcess, x: number, y: number) => void;
  onToggleFavorite: (p: PortProcess) => void;
  onToggleTrack: (p: PortProcess) => void;
  onOpenPort: (p: PortProcess) => void;
  onKill: (p: PortProcess) => void;
  onKillGroup: (list: PortProcess[], name: string) => void;
  onCopy: (text: string, label: string) => void;
}

export function ProcessList(props: Props) {
  const { processes, ranked, grouped, sort, selectedId, favorites, isTracked } = props;
  const [expanded, setExpanded] = useState<Record<string, boolean>>({});

  const categories = useMemo(() => {
    if (ranked) return [{ key: 'topConsumers', items: processes, groups: null }];
    const sorted = sort === 'port' ? processes : [...processes].sort(compare[sort]);
    const cats = new Map<string, PortProcess[]>();
    for (const p of sorted) cats.set(p.category, [...(cats.get(p.category) ?? []), p]);
    return [...cats].map(([key, items]) => {
      if (!grouped) return { key, items, groups: null };
      const map = new Map<string, PortProcess[]>();
      for (const p of items) {
        const g = p.app_group || p.process_name;
        const list = map.get(g);
        if (list) list.push(p); else map.set(g, [p]);
      }
      const groups = [...map];
      if (sort === 'cpu') groups.sort((a, b) => sum(b[1], p => p.cpu) - sum(a[1], p => p.cpu));
      if (sort === 'memory') groups.sort((a, b) => sum(b[1], p => p.memory) - sum(a[1], p => p.memory));
      if (sort === 'name') groups.sort((a, b) => a[0].localeCompare(b[0]));
      return { key, items, groups };
    });
  }, [processes, ranked, grouped, sort]);

  const groupKeys = categories.flatMap(c => (c.groups ?? []).filter(([, l]) => l.length > 1).map(([name]) => `${c.key}:${name}`));
  const anyOpen = groupKeys.some(k => expanded[k]);

  const row = (p: PortProcess, color: string, rank?: number) => {
    const fav = favorites.includes(keyOf(p));
    const tracked = isTracked(p);
    return (
      <div
        key={p.id}
        onClick={() => props.onSelect(p)}
        onContextMenu={e => { e.preventDefault(); props.onMenu(p, e.clientX, e.clientY); }}
        className={`port-row group ${selectedId === p.id ? 'selected' : ''}`}
      >
        {rank !== undefined && <span className="w-6 text-center font-bold font-mono text-xs text-red-300">{rank}</span>}
        <button
          onClick={e => {
            e.stopPropagation();
            if (p.port > 0) props.onCopy(String(p.port), `port ${p.port}`); else props.onCopy(String(p.pid), `PID ${p.pid}`);
          }}
          className="w-[64px] shrink-0 font-mono text-xs font-bold py-0.5 rounded border text-center transition-colors hover:brightness-125"
          style={{ color, background: color + '15', borderColor: color + '30' }}
          title={p.port > 0 ? 'Listening port. Click to copy.' : 'Not listening on a port. Click to copy the PID.'}
        >
          {p.port > 0 ? p.port : 'APP'}
        </button>

        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 min-w-0">
            <button onClick={e => { e.stopPropagation(); props.onSelect(p); }} className="text-xs font-semibold text-zinc-100 truncate text-left shrink-0 max-w-[60%]">{p.process_name}</button>
            <span className="tag truncate min-w-[40px]" style={{ color, background: color + '18' }}>{p.service_name}</span>
            {p.subprocess_role !== DEFAULT_ROLE && <span className={`tag border truncate min-w-0 ${roleStyle(p.subprocess_role)}`} title={p.subprocess_role}>{p.subprocess_role}</span>}
            {p.port > 0 && p.public && <span className="tag shrink-0 text-amber-200 bg-amber-500/10" title="Listens on a network address, so other machines may be able to connect">Network</span>}
            {tracked && <span className="tag shrink-0 bg-emerald-500/15 text-emerald-300">Tracking</span>}
            {fav && <Star size={12} className="text-amber-400 fill-amber-400 shrink-0" aria-label="Favorite" />}
          </div>
          <div className="mt-0.5 text-[11px] text-zinc-500 font-mono truncate">PID {p.pid}{p.cmd && ` · ${p.cmd}`}</div>
        </div>

        <div className="hidden group-hover:flex group-focus-within:flex items-center shrink-0">
          <button onClick={e => { e.stopPropagation(); props.onToggleTrack(p); }} className="icon-btn" title={tracked ? 'Stop tracking' : 'Track'} aria-label={tracked ? 'Stop tracking' : 'Track'}><Activity size={14} className={tracked ? 'text-emerald-400' : ''} /></button>
          <button onClick={e => { e.stopPropagation(); props.onToggleFavorite(p); }} className="icon-btn" title={fav ? 'Remove from favorites' : 'Add to favorites'} aria-label={fav ? 'Remove from favorites' : 'Add to favorites'}><Star size={14} className={fav ? 'text-amber-400 fill-amber-400' : ''} /></button>
          {p.port > 0 && <button onClick={e => { e.stopPropagation(); props.onOpenPort(p); }} className="icon-btn" title="Open in browser" aria-label="Open in browser"><Globe size={14} /></button>}
          <button onClick={e => { e.stopPropagation(); const r = e.currentTarget.getBoundingClientRect(); props.onMenu(p, r.left, r.bottom); }} className="icon-btn" title="More actions" aria-label="More actions"><MoreHorizontal size={14} /></button>
          <button onClick={e => { e.stopPropagation(); props.onKill(p); }} className="icon-btn hover:!bg-red-500/20 hover:!text-red-300" title="Stop process…" aria-label="Stop process"><X size={14} /></button>
        </div>

        <span className={`w-[56px] text-right font-mono text-xs shrink-0 ${p.cpu >= 25 ? 'text-red-300' : p.cpu >= 1 ? 'text-amber-300' : 'text-zinc-500'}`}>{p.cpu.toFixed(1)}%</span>
        <span className="w-[72px] text-right font-mono text-xs text-zinc-300 shrink-0">{fmtBytes(p.memory)}</span>
      </div>
    );
  };

  return (
    <div className="flex-1 overflow-y-auto px-4 pb-4">
      <div className="sticky top-0 z-10 flex items-center gap-3 px-3 py-2 bg-[#0f1219] text-[11px] font-semibold text-zinc-400 border-b border-white/[0.06]">
        {ranked && <span className="w-6 text-center">#</span>}
        <span className="w-[64px]">Port</span>
        <span className="flex-1">Process</span>
        {groupKeys.length > 0 && (
          <button onClick={() => setExpanded(anyOpen ? {} : Object.fromEntries(groupKeys.map(k => [k, true])))} className="font-normal hover:text-white">
            {anyOpen ? 'Collapse all' : 'Expand all'}
          </button>
        )}
        <span className="w-[56px] text-right">CPU</span>
        <span className="w-[72px] text-right">Memory</span>
      </div>

      {categories.map(({ key, items, groups }) => {
        const { label, color, icon: Icon } = CATEGORIES[key] ?? CATEGORIES.other;
        return (
          <section key={key} className="mt-3">
            {!ranked && (
              <h2 className="flex items-center gap-2 px-3 py-1 text-xs font-semibold text-zinc-300">
                <Icon size={14} style={{ color }} /> {label} <span className="text-zinc-500 font-normal">{items.length}</span>
              </h2>
            )}
            <div className="space-y-0.5">
              {!groups ? items.map((p, i) => row(p, ranked ? (CATEGORIES[p.category] ?? CATEGORIES.other).color : color, ranked ? i + 1 : undefined)) : groups.map(([name, list]) => {
                if (list.length === 1) return row(list[0], color);
                const id = `${key}:${name}`;
                const open = !!expanded[id];
                const ports = [...new Set(list.map(p => p.port))].filter(n => n > 0);
                const count = byPid(list).length;
                const cpu = sum(list, p => p.cpu);
                return (
                  <div key={id} className={open ? 'rounded-lg bg-white/[0.02] ring-1 ring-white/[0.06]' : ''}>
                    <div onClick={() => setExpanded(e => ({ ...e, [id]: !open }))} className="port-row group">
                      <button aria-expanded={open} aria-label={`${open ? 'Collapse' : 'Expand'} ${name}`} className="w-[64px] shrink-0 flex items-center justify-center gap-1.5 text-zinc-400">
                        {open ? <ChevronDown size={15} /> : <ChevronRight size={15} />}<Layers size={15} style={{ color }} />
                      </button>
                      <span className="flex-1 min-w-0 flex items-center gap-2">
                        <span className="text-xs font-semibold text-white truncate">{name}</span>
                        <span className="text-[11px] text-zinc-400 shrink-0">{count === 1 ? '1 process' : `${count} processes`}</span>
                        {ports.length > 0 && <span className="text-[11px] font-mono text-zinc-400 truncate" title={ports.join(', ')}>ports {ports.join(', ')}</span>}
                        {list.some(isTracked) && <span className="tag shrink-0 bg-emerald-500/15 text-emerald-300">Tracking</span>}
                      </span>
                      <button onClick={e => { e.stopPropagation(); props.onKillGroup(list, name); }} className="icon-btn opacity-0 group-hover:opacity-100 focus-visible:opacity-100 hover:!bg-red-500/20 hover:!text-red-300" title={`Stop all of ${name}…`} aria-label={`Stop all of ${name}`}><X size={14} /></button>
                      <span className={`w-[56px] text-right font-mono text-xs shrink-0 ${cpu >= 25 ? 'text-red-300' : cpu >= 1 ? 'text-amber-300' : 'text-zinc-500'}`}>{cpu.toFixed(1)}%</span>
                      <span className="w-[72px] text-right font-mono text-xs text-zinc-300 shrink-0">{fmtBytes(sum(list, p => p.memory))}</span>
                    </div>
                    {open && <div className="ml-4 pl-1 border-l border-white/[0.08] space-y-0.5 pb-1">{list.map(p => row(p, color))}</div>}
                  </div>
                );
              })}
            </div>
          </section>
        );
      })}
    </div>
  );
}
