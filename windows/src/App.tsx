import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { invoke } from '@tauri-apps/api/core';
import { AlertTriangle, PlugZap, RotateCw, Search, Star, X } from 'lucide-react';
import { AppLogo } from './components/AppLogo';
import { ConfirmDialog, type ConfirmRequest } from './components/ConfirmDialog';
import { ConnectDialog } from './components/ConnectDialog';
import { ContextMenu, type ContextMenuState } from './components/ContextMenu';
import { HostBar } from './components/HostBar';
import { HostSwitcher } from './components/HostSwitcher';
import { ProcessList, type SortKey } from './components/ProcessList';
import { ProcessDetail } from './components/ProcessDetail';
import { Sidebar, type Filters } from './components/Sidebar';
import { TrackersView } from './components/TrackersView';
import { CATEGORIES } from './lib/categories';
import { fmtBytes } from './lib/format';
import { usePersistent } from './lib/persist';
import {
  byPid, isSame, keyOf, LOCAL, toError,
  type HostInfo, type HostProfile, type KillMode, type LinkState, type PortProcess, type RemoteError, type ScanResult, type TrackedSession,
} from './lib/types';

const DEFAULT_FILTERS: Filters = { hideSystem: true, showAll: false, showHidden: false, alerts: true, alertCpu: 50, alertMemoryGb: 1.5 };
/** Errors after which the connection still works. */
const PASSING = ['request', 'timeout', 'invalid'];

const without = (links: Record<string, LinkState>, id: string) =>
  Object.fromEntries(Object.entries(links).filter(([key]) => key !== id));
const score = (p: PortProcess) => p.composite_score ?? 0;
const top10 = (list: PortProcess[]) => byPid(list).sort((a, b) => score(b) - score(a)).slice(0, 10);

/** Brings tracked sessions up to date with a scan and picks up processes that asked to be tracked. */
function updateSessions(sessions: TrackedSession[], processes: PortProcess[]): TrackedSession[] {
  const now = Date.now();
  const next = sessions.map(s => {
    if (s.ended) return s;
    const p = processes.find(x => isSame(x, s));
    if (!p) return { ...s, ended: { at: now, reason: 'exited' as const } };
    return { ...s, cpu: p.cpu, memory: p.memory, peakCpu: Math.max(s.peakCpu, p.cpu), peakMemory: Math.max(s.peakMemory, p.memory) };
  });
  const fresh = byPid(processes).filter(p => p.auto_track && !sessions.some(s => isSame(s, p)));
  return [...fresh.map(newSession), ...next];
}

function newSession(p: PortProcess): TrackedSession {
  return { pid: p.pid, start_time: p.start_time, name: p.process_name, since: Date.now(), cpu: p.cpu, memory: p.memory, peakCpu: p.cpu, peakMemory: p.memory };
}

export default function App() {
  // ─── Machines ──────────────────────────────────────────
  const [hosts, setHosts] = usePersistent<HostProfile[]>('hosts', []);
  const [target, setTarget] = useState(LOCAL);
  const [links, setLinks] = useState<Record<string, LinkState>>({});
  const [connecting, setConnecting] = useState<{ profile: HostProfile | null; error?: RemoteError } | null>(null);
  const [localName, setLocalName] = useState('');
  const remoteHost = hosts.find(h => h.id === target);
  const machine = remoteHost ? remoteHost.name || remoteHost.host : localName || 'this PC';
  const remote = remoteHost && { host: remoteHost.host, tunnel: remoteHost.kind === 'ssh' };

  // ─── Data of the current machine ───────────────────────
  const [scan, setScan] = useState<{ target: string; result: ScanResult } | null>(null);
  const [scanError, setScanError] = useState<{ target: string; error: RemoteError } | null>(null);
  const [loading, setLoading] = useState(false);
  const result = scan?.target === target ? scan.result : null;
  const processes = useMemo(() => result?.processes ?? [], [result]);
  const error = scanError?.target === target ? scanError.error : null;

  const [favorites, setFavorites] = usePersistent<string[]>(`favorites:${target}`, []);
  const [hidden, setHidden] = usePersistent<string[]>(`hidden:${target}`, []);
  const [sessions, setSessions] = usePersistent<TrackedSession[]>(`tracked:${target}`, []);

  // ─── View ──────────────────────────────────────────────
  const [grouped, setGrouped] = usePersistent('group_by_app', true);
  const [savedFilters, setFilters] = usePersistent<Filters>('filters', DEFAULT_FILTERS);
  const filters = useMemo(() => ({ ...DEFAULT_FILTERS, ...savedFilters }), [savedFilters]);
  const [cadence, setCadence] = usePersistent('cadence', 3);
  const [sort, setSort] = usePersistent<SortKey>('sort', 'port');
  const [windowMinutes, setWindowMinutes] = usePersistent('window_minutes', 60);
  const [category, setCategory] = useState('all');
  const [query, setQuery] = useState('');
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [frozenTop, setFrozenTop] = useState<string[] | null>(null);
  const [mutedAlerts, setMutedAlerts] = useState<string[]>([]);
  const [menu, setMenu] = useState<ContextMenuState | null>(null);
  const [confirm, setConfirm] = useState<ConfirmRequest | null>(null);
  const [toast, setToast] = useState<{ text: string; bad: boolean } | null>(null);
  const searchRef = useRef<HTMLInputElement>(null);

  const toastTimer = useRef(0);
  const flash = useCallback((text: string, bad = false) => {
    window.clearTimeout(toastTimer.current);
    setToast({ text, bad });
    toastTimer.current = window.setTimeout(() => setToast(null), bad ? 7000 : 3500);
  }, []);

  // ─── Scanning ──────────────────────────────────────────
  const targetRef = useRef(target);
  const sessionsRef = useRef(sessions);
  useEffect(() => { targetRef.current = target; sessionsRef.current = sessions; });
  const busy = useRef(new Set<string>());

  const refresh = useCallback(async () => {
    if (busy.current.has(target)) return;
    busy.current.add(target);
    setLoading(true);
    try {
      const includePids = sessionsRef.current.filter(s => !s.ended).map(s => s.pid);
      const next = await invoke<ScanResult>('scan', { target, windowMinutes, includeAll: filters.showAll, includePids });
      if (target === LOCAL) setLocalName(next.host.hostname);
      if (targetRef.current !== target) return;
      setScan({ target, result: next });
      setScanError(null);
      const updated = updateSessions(sessionsRef.current, next.processes);
      const exited = updated.find(s => s.ended?.reason === 'exited' && sessionsRef.current.some(o => isSame(o, s) && !o.ended));
      if (exited) flash(`${exited.name} (PID ${exited.pid}) has exited`, true);
      if (updated.length) setSessions(updated);
    } catch (e) {
      const err = toError(e);
      setScanError({ target, error: err });
      if (target !== LOCAL && !PASSING.includes(err.kind)) setLinks(l => (l[target] ? { ...l, [target]: 'lost' } : l));
    } finally {
      busy.current.delete(target);
      setLoading(false);
    }
  }, [target, windowMinutes, filters.showAll, flash, setSessions]);

  const live = target === LOCAL || links[target] === 'connected';
  useEffect(() => {
    if (!live) return;
    // eslint-disable-next-line react-hooks/set-state-in-effect
    refresh();
    if (cadence <= 0) return;
    const id = setInterval(refresh, cadence * 1000);
    return () => clearInterval(id);
  }, [refresh, cadence, live]);

  // ─── Switching machines ────────────────────────────────
  const switchTo = useCallback((id: string) => {
    setTarget(id);
    setSelectedId(null);
    setMenu(null);
    setConfirm(null);
    setFrozenTop(null);
    setScanError(null);
  }, []);

  const connect = useCallback(async (h: HostProfile) => {
    setLinks(l => ({ ...l, [h.id]: 'connecting' }));
    try {
      await invoke<HostInfo>('connect_host', { profile: h, secret: null });
      setLinks(l => ({ ...l, [h.id]: 'connected' }));
      switchTo(h.id);
    } catch (e) {
      setLinks(l => without(l, h.id));
      setConnecting({ profile: h, error: toError(e) });
    }
  }, [switchTo]);

  const selectHost = (id: string) => {
    const h = hosts.find(x => x.id === id);
    if (!h || links[id] === 'connected') switchTo(id);
    else if (links[id] !== 'connecting') connect(h);
  };

  const disconnect = (h: HostProfile) => {
    invoke('disconnect_host', { id: h.id }).catch(() => {});
    setLinks(l => without(l, h.id));
    if (target === h.id) switchTo(LOCAL);
  };

  const removeHost = (h: HostProfile) => setConfirm({
    title: 'Remove this server?',
    body: `${h.name || h.host} disappears from your list, with its favorites and tracked processes. Nothing changes on the server.`,
    machine: h.name || h.host,
    remote: true,
    action: 'Remove',
    run: () => {
      disconnect(h);
      setHosts(list => list.filter(x => x.id !== h.id));
      for (const part of ['favorites', 'hidden', 'tracked']) localStorage.removeItem(`pcosmos_${part}:${h.id}`);
    },
  });

  // ─── Actions ───────────────────────────────────────────
  const copy = (text: string, label: string) => {
    navigator.clipboard.writeText(text).then(() => flash(`Copied ${label}`), () => flash('Could not copy', true));
  };

  const openUrl = (url: string) => invoke('open_in_browser', { url }).catch(e => flash(toError(e).message, true));

  const openPort = async (p: PortProcess) => {
    const scheme = [443, 8443, 9443, 5986].includes(p.port) ? 'https' : 'http';
    if (!remote) return openUrl(`${scheme}://localhost:${p.port}`);
    if (!remote.tunnel) {
      if (p.public) return openUrl(`${scheme}://${remote.host}:${p.port}`);
      return flash(`Port ${p.port} only accepts connections from ${machine} itself. Connect with SSH to open it through a tunnel.`, true);
    }
    flash(`Opening a tunnel to port ${p.port}…`);
    try {
      const local = await invoke<number>('open_tunnel', { target, port: p.port });
      flash(`Port ${p.port} on ${machine} is now at localhost:${local}`);
      openUrl(`${scheme}://localhost:${local}`);
    } catch (e) {
      flash(toError(e).message, true);
    }
  };

  const stopAll = async (list: PortProcess[], mode: KillMode, label: string) => {
    const results = await Promise.allSettled(list.map(p => invoke('kill_process', { target, pid: p.pid, startTime: p.start_time, mode })));
    const failed = results.filter(r => r.status === 'rejected').map(r => toError(r.reason).message);
    // Stopping a parent takes its children along, so "already exited" is a success here.
    const real = failed.filter(m => list.length === 1 || !m.includes('already exited'));
    if (real.length) flash(list.length === 1 ? real[0] : `${real.length} of ${list.length} processes could not be stopped. ${real[0]}`, true);
    else flash(mode === 'graceful' ? `Asked ${label} to close` : `Stopped ${label}`);
    setTimeout(refresh, 500);
  };

  const systemWarning = (list: PortProcess[]) =>
    list.some(p => p.category === 'system') ? 'This is part of Windows. Stopping it can crash or restart the machine, or cut off your connection to it.' : undefined;

  const askKill = (p: PortProcess, mode: KillMode) => setConfirm({
    title: mode === 'graceful' ? `Ask ${p.process_name} to close?` : `Stop ${p.process_name}?`,
    body: {
      graceful: `PID ${p.pid} gets a request to close and can save its work first. Programs without a window usually ignore it.`,
      force: `PID ${p.pid} ends immediately. Unsaved work in it is lost.`,
      tree: `PID ${p.pid} and every process it started end immediately. Unsaved work in them is lost.`,
    }[mode],
    machine,
    remote: !!remote,
    warning: systemWarning([p]),
    action: mode === 'graceful' ? 'Ask to close' : 'Stop',
    run: () => stopAll([p], mode, p.process_name),
  });

  const askKillGroup = (list: PortProcess[], name: string) => {
    const unique = byPid(list);
    setConfirm({
      title: `Stop all of ${name}?`,
      body: `${unique.length === 1 ? 'One process' : `${unique.length} processes`} and everything they started end immediately. Unsaved work in them is lost.`,
      machine,
      remote: !!remote,
      warning: systemWarning(unique),
      action: 'Stop all',
      run: () => stopAll(unique, 'tree', name),
    });
  };

  const isTracked = useCallback((p: PortProcess) => sessions.some(s => !s.ended && isSame(s, p)), [sessions]);
  const stopTracking = (s: { pid: number; start_time: number }) =>
    setSessions(list => list.map(x => (isSame(x, s) && !x.ended ? { ...x, ended: { at: Date.now(), reason: 'stopped' as const } } : x)));
  const toggleTrack = (p: PortProcess) => {
    if (isTracked(p)) { stopTracking(p); flash(`Stopped tracking ${p.process_name}`); }
    else { setSessions(list => [newSession(p), ...list.filter(s => !isSame(s, p))]); flash(`Tracking ${p.process_name}`); }
  };
  const trackPid = async (pid: number) => {
    try {
      const { processes: found } = await invoke<ScanResult>('scan', { target, windowMinutes, includeAll: filters.showAll, includePids: [pid] });
      const p = found.find(x => x.pid === pid);
      if (!p) flash(`No process with PID ${pid} on ${machine}`, true);
      else if (!isTracked(p)) toggleTrack(p);
    } catch (e) {
      flash(toError(e).message, true);
    }
  };

  const toggleIn = (list: string[], key: string) => (list.includes(key) ? list.filter(k => k !== key) : [...list, key]);
  const labelOf = (p: PortProcess) => (p.port > 0 ? `port ${p.port}` : p.process_name);
  const toggleFavorite = (p: PortProcess) => {
    flash(favorites.includes(keyOf(p)) ? `Removed ${labelOf(p)} from favorites` : `Added ${labelOf(p)} to favorites`);
    setFavorites(list => toggleIn(list, keyOf(p)));
  };
  const toggleHidden = (p: PortProcess) => {
    flash(hidden.includes(keyOf(p)) ? `${labelOf(p)} is shown again` : `${labelOf(p)} is hidden`);
    setHidden(list => toggleIn(list, keyOf(p)));
  };

  // ─── Filtering ─────────────────────────────────────────
  const visible = useMemo(
    () => (filters.showHidden ? processes : processes.filter(p => !hidden.includes(keyOf(p)))),
    [processes, hidden, filters.showHidden],
  );
  const base = useMemo(() => (filters.hideSystem ? visible.filter(p => p.category !== 'system') : visible), [visible, filters.hideSystem]);

  const counts = useMemo(() => {
    const c: Record<string, number> = {
      all: base.length,
      favorites: visible.filter(p => favorites.includes(keyOf(p))).length,
      trackers: sessions.filter(s => !s.ended).length,
    };
    for (const p of visible) c[p.category] = (c[p.category] ?? 0) + 1;
    return c;
  }, [base, visible, favorites, sessions]);

  const shown = useMemo(() => {
    let list = base;
    if (category === 'favorites') list = visible.filter(p => favorites.includes(keyOf(p)));
    else if (category === 'topConsumers') list = frozenTop ? frozenTop.flatMap(id => processes.find(p => p.id === id) ?? []) : top10(base);
    // Picking System & OS shows it even while system processes are left out elsewhere.
    else if (category !== 'all') list = visible.filter(p => p.category === category);
    const q = query.trim().toLowerCase();
    if (!q) return list;
    return list.filter(p =>
      [p.port || '', p.pid, p.process_name, p.service_name, p.cmd, p.exe_path, p.subprocess_role, p.app_group].some(v => String(v).toLowerCase().includes(q)));
  }, [base, visible, processes, category, favorites, frozenTop, query]);

  const selected = processes.find(p => p.id === selectedId) ?? null;
  const shownMemory = useMemo(() => byPid(shown).reduce((n, p) => n + p.memory, 0), [shown]);

  const alert = useMemo(() => {
    if (!filters.alerts) return null;
    return byPid(base)
      .filter(p => (p.cpu >= filters.alertCpu || p.memory >= filters.alertMemoryGb * 1073741824) && !mutedAlerts.includes(`${target}:${p.pid}:${p.start_time}`))
      .sort((a, b) => b.cpu - a.cpu || b.memory - a.memory)[0] ?? null;
  }, [base, filters, mutedAlerts, target]);

  // ─── Keyboard ──────────────────────────────────────────
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const ctrl = e.ctrlKey || e.metaKey;
      if (e.key === 'Escape') {
        if (menu) setMenu(null);
        else if (document.activeElement === searchRef.current && query) setQuery('');
        else setSelectedId(null);
      } else if (ctrl && e.key.toLowerCase() === 'f') {
        e.preventDefault();
        searchRef.current?.focus();
        searchRef.current?.select();
      } else if (e.key === 'F5' || (ctrl && e.key.toLowerCase() === 'r')) {
        e.preventDefault();
        refresh();
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [menu, query, refresh]);

  const lost = !!remoteHost && links[target] !== 'connected';
  const meta = CATEGORIES[category];

  return (
    <div className="flex h-screen w-screen overflow-hidden bg-[#0f1219]">
      <Sidebar
        category={category}
        counts={counts}
        hiddenCount={hidden.length}
        grouped={grouped}
        filters={filters}
        onCategory={setCategory}
        onGrouped={setGrouped}
        onFilters={patch => setFilters(f => ({ ...DEFAULT_FILTERS, ...f, ...patch }))}
        switcher={
          <HostSwitcher
            hosts={hosts}
            target={target}
            links={links}
            localName={localName}
            onSelect={selectHost}
            onAdd={() => setConnecting({ profile: null })}
            onEdit={h => setConnecting({ profile: h })}
            onDisconnect={disconnect}
            onRemove={removeHost}
          />
        }
      />

      <main className="flex-1 flex flex-col min-w-0 h-full">
        <header className={`px-6 py-3 border-b flex items-center select-none ${remote ? 'border-violet-500/40 bg-violet-500/[0.07]' : 'border-white/[0.06] bg-[#10141e]'}`}>
          <HostBar host={result?.host ?? null} remote={!!remote} />
        </header>

        {result?.host.elevated === false && remote && (
          <p className="px-6 py-1.5 text-[11px] text-zinc-400 border-b border-white/[0.06]">
            Signed in without administrator rights, so some command lines are missing and other users' processes can't be stopped.
          </p>
        )}

        {error && (
          <div role="alert" className="px-6 py-2.5 bg-red-500/10 border-b border-red-500/30 flex items-center gap-3 text-xs">
            <PlugZap size={15} className="text-red-300 shrink-0" />
            <span className="flex-1 text-red-100 select-text">{error.message}{lost && result && ' The list below is the last one received.'}</span>
            {lost && (
              <>
                <button onClick={() => connect(remoteHost)} disabled={links[target] === 'connecting'} className="btn-danger">{links[target] === 'connecting' ? 'Reconnecting…' : 'Reconnect'}</button>
                <button onClick={() => switchTo(LOCAL)} className="btn-quiet">Back to this PC</button>
              </>
            )}
          </div>
        )}

        {alert && !error && (
          <div className="px-6 py-2 bg-amber-500/10 border-b border-amber-500/30 flex items-center gap-3 text-xs">
            <AlertTriangle size={15} className="text-amber-300 shrink-0" />
            <span className="flex-1 truncate text-zinc-200"><b className="text-amber-200">{alert.process_name}</b> (PID {alert.pid}) is using {alert.cpu.toFixed(0)}% CPU and {fmtBytes(alert.memory)}</span>
            <button onClick={() => setSelectedId(alert.id)} className="btn-warning">Show</button>
            <button onClick={() => setMutedAlerts(m => [...m, `${target}:${alert.pid}:${alert.start_time}`])} className="icon-btn" title="Don't warn about this process again" aria-label="Dismiss warning"><X size={14} /></button>
          </div>
        )}

        {category === 'trackers' ? (
          <TrackersView
            processes={processes}
            sessions={sessions}
            remote={!!remote}
            onTrackPid={trackPid}
            onStop={stopTracking}
            onRemove={s => setSessions(list => list.filter(x => !isSame(x, s)))}
            onClearEnded={() => setSessions(list => list.filter(s => !s.ended))}
            onSelectProcess={p => setSelectedId(p.id)}
          />
        ) : (
          <>
            <div className="px-6 py-2.5 border-b border-white/[0.04] flex items-center gap-3 select-none">
              <div className="flex-1 relative">
                <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-zinc-500" />
                <input
                  ref={searchRef}
                  type="text"
                  aria-label="Search processes"
                  placeholder={`Search ${category === 'all' ? 'by port, name, PID or command' : meta.label} (Ctrl+F)`}
                  value={query}
                  onChange={e => setQuery(e.target.value)}
                  className="input !pl-9 !pr-8"
                />
                {query && <button onClick={() => setQuery('')} aria-label="Clear search" className="absolute right-2.5 top-1/2 -translate-y-1/2 text-zinc-500 hover:text-zinc-200"><X size={14} /></button>}
              </div>
              {category !== 'topConsumers' && (
                <label className="flex items-center gap-1.5 text-xs text-zinc-400">Sort
                  <select className="select" value={sort} onChange={e => setSort(e.target.value as SortKey)}>
                    <option value="port">Port</option>
                    <option value="cpu">CPU</option>
                    <option value="memory">Memory</option>
                    <option value="name">Name</option>
                  </select>
                </label>
              )}
              <label className="flex items-center gap-1.5 text-xs text-zinc-400">Refresh
                <select className="select" value={cadence} onChange={e => setCadence(Number(e.target.value))}>
                  {[2, 3, 5, 10].map(n => <option key={n} value={n}>every {n}s</option>)}
                  <option value={0}>manually</option>
                </select>
              </label>
              <button onClick={refresh} disabled={!live} className="icon-btn" title="Refresh now (F5)" aria-label="Refresh now"><RotateCw size={15} className={loading ? 'animate-spin text-teal-300' : ''} /></button>
            </div>

            {category === 'topConsumers' && (
              <div className="px-6 py-2 border-b border-white/[0.04] flex items-center gap-4 text-xs text-zinc-400 select-none">
                <span className="flex-1" title="Average memory in MB, plus 25 for each 1% of one core used on average, plus a share of the peaks">Ranked by average and peak CPU and memory.</span>
                <label className="flex items-center gap-1.5">Over the last
                  <select className="select" value={windowMinutes} onChange={e => setWindowMinutes(Number(e.target.value))}>
                    <option value={5}>5 minutes</option>
                    <option value={15}>15 minutes</option>
                    <option value={30}>30 minutes</option>
                    <option value={60}>hour</option>
                    <option value={120}>2 hours</option>
                  </select>
                </label>
                <label className="flex items-center gap-1.5 cursor-pointer text-zinc-300">
                  <input type="checkbox" className="checkbox" checked={!!frozenTop} onChange={e => setFrozenTop(e.target.checked ? top10(base).map(p => p.id) : null)} />
                  Hold this ranking
                </label>
              </div>
            )}

            {shown.length > 0 ? (
              <ProcessList
                key={target}
                processes={shown}
                ranked={category === 'topConsumers'}
                grouped={grouped}
                sort={sort}
                selectedId={selectedId}
                favorites={favorites}
                isTracked={isTracked}
                onSelect={p => setSelectedId(id => (id === p.id ? null : p.id))}
                onMenu={(proc, x, y) => setMenu({ proc, x, y })}
                onToggleFavorite={toggleFavorite}
                onToggleTrack={toggleTrack}
                onOpenPort={openPort}
                onKill={p => askKill(p, 'tree')}
                onKillGroup={askKillGroup}
                onCopy={copy}
              />
            ) : (
              <div className="flex-1 flex flex-col items-center justify-center text-center px-6">
                {!result ? (
                  <><AppLogo size={56} /><p className="text-sm text-zinc-300 mt-4">{error ? 'Nothing to show yet' : `Reading the processes on ${machine}…`}</p></>
                ) : category === 'favorites' && !query ? (
                  <><Star size={36} className="text-amber-400/50" /><p className="text-sm text-zinc-300 mt-3">No favorites on this machine</p><p className="text-xs text-zinc-500 mt-1">Use the star on any row to keep it here.</p></>
                ) : (
                  <><AppLogo size={56} /><p className="text-sm text-zinc-300 mt-4">{query ? `Nothing matches “${query}”` : 'Nothing in this category'}</p>
                    {query && <button onClick={() => setQuery('')} className="btn-primary mt-3">Clear search</button>}</>
                )}
              </div>
            )}

            <footer className="px-6 py-1.5 border-t border-white/[0.06] text-[11px] text-zinc-400 flex justify-between select-none">
              <span>{byPid(shown).length} processes, {shown.filter(p => p.port > 0).length} listening ports</span>
              <span>{fmtBytes(shownMemory)} in use by these</span>
            </footer>
          </>
        )}
      </main>

      {selected && (
        <ProcessDetail
          proc={selected}
          target={target}
          remote={remote}
          onClose={() => setSelectedId(null)}
          onKill={askKill}
          onOpenPort={openPort}
          onHideToggle={toggleHidden}
          isPortHidden={hidden.includes(keyOf(selected))}
          categoryColor={(CATEGORIES[selected.category] ?? CATEGORIES.other).color}
          isTracked={isTracked(selected)}
          onToggleTrack={toggleTrack}
        />
      )}

      {menu && (
        <ContextMenu
          state={menu}
          remote={remote}
          onClose={() => setMenu(null)}
          isTracked={isTracked(menu.proc)}
          onToggleTrack={toggleTrack}
          isFav={favorites.includes(keyOf(menu.proc))}
          onToggleFav={toggleFavorite}
          onHideToggle={toggleHidden}
          onKill={askKill}
          onOpenBrowser={openPort}
          onRevealExplorer={path => invoke('open_in_explorer', { path }).catch(e => flash(toError(e).message, true))}
          onSearchOnline={p => openUrl(`https://www.google.com/search?q=${encodeURIComponent(`${p.process_name} ${p.service_name}`)}`)}
          onFlashStatus={flash}
        />
      )}

      {confirm && <ConfirmDialog request={confirm} onClose={() => setConfirm(null)} />}
      {connecting && (
        <ConnectDialog
          profile={connecting.profile}
          error={connecting.error}
          onClose={() => setConnecting(null)}
          onConnected={h => {
            setHosts(list => (list.some(x => x.id === h.id) ? list.map(x => (x.id === h.id ? h : x)) : [...list, h]));
            setLinks(l => ({ ...l, [h.id]: 'connected' }));
            setConnecting(null);
            switchTo(h.id);
          }}
        />
      )}

      {toast && (
        <div role="status" className={`fixed bottom-10 left-1/2 -translate-x-1/2 z-50 max-w-[70vw] px-4 py-2 rounded-lg border shadow-2xl text-xs select-text ${toast.bad ? 'bg-[#2a1a1f] border-red-500/40 text-red-100' : 'bg-[#14231f] border-teal-500/40 text-teal-50'}`}>
          {toast.text}
        </div>
      )}
    </div>
  );
}
