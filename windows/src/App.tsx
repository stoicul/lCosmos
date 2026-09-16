import React, { useState, useEffect, useMemo, useCallback, useRef } from 'react';
import { invoke } from '@tauri-apps/api/core';
import {
  Grid,
  Activity,
  Flame,
  Brain,
  Globe,
  Server,
  Database,
  Box,
  Link,
  Cpu,
  MoreHorizontal,
  Search,
  RotateCw,
  Star,
  AlertTriangle,
  X,
  Code2,
  Compass,
  ChevronDown,
  ChevronRight,
  Layers,
  Gamepad2,
  AppWindow
} from 'lucide-react';
import './index.css';
import { AppLogo } from './components/AppLogo';
import { ProcessDetail, type PortProcess } from './components/ProcessDetail';
import { TrackersView } from './components/TrackersView';
import { ContextMenu, type ContextMenuState } from './components/ContextMenu';

interface CategoryMeta {
  label: string;
  icon: any;
  color: string;
}

const CATEGORIES: Record<string, CategoryMeta> = {
  all:          { label: 'All',                   icon: Grid,            color: '#A1A1AA' },
  favorites:    { label: 'Favorites',             icon: Star,            color: '#F59E0B' },
  trackers:     { label: 'Process Trackers',      icon: Activity,        color: '#2563EB' },
  topConsumers: { label: 'Top 10 Consumers',      icon: Flame,           color: '#EF4444' },
  ai:           { label: 'AI & Machine Learning', icon: Brain,           color: '#EC4899' },
  ide:          { label: 'IDEs & Editors',        icon: Code2,           color: '#818CF8' },
  browser:      { label: 'Web Browsers',          icon: Compass,         color: '#0EA5E9' },
  games:        { label: 'Games & Gaming',        icon: Gamepad2,        color: '#F43F5E' },
  productivity: { label: 'Productivity & Apps',   icon: AppWindow,       color: '#A855F7' },
  web:          { label: 'Frontend & Web',        icon: Globe,           color: '#06B6D4' },
  backend:      { label: 'Backend & API',         icon: Server,          color: '#10B981' },
  database:     { label: 'Database & Vector',     icon: Database,        color: '#8B5CF6' },
  container:    { label: 'Containers & VMs',      icon: Box,             color: '#3B82F6' },
  tunnel:       { label: 'Tunnels & Proxies',     icon: Link,            color: '#F97316' },
  system:       { label: 'System & OS',           icon: Cpu,             color: '#6B7280' },
  other:        { label: 'Other Services',        icon: MoreHorizontal,  color: '#6366F1' },
};

function getSubprocessBadgeStyle(role?: string): { bg: string; text: string; border: string } {
  if (!role) return { bg: 'bg-zinc-800/80', text: 'text-zinc-400', border: 'border-zinc-700/50' };
  const r = role.toLowerCase();
  if (r.includes('renderer')) {
    return { bg: 'bg-purple-500/15', text: 'text-purple-300', border: 'border-purple-500/30' };
  }
  if (r.includes('gpu')) {
    return { bg: 'bg-amber-500/15', text: 'text-amber-300', border: 'border-amber-500/30' };
  }
  if (r.includes('network')) {
    return { bg: 'bg-sky-500/15', text: 'text-sky-300', border: 'border-sky-500/30' };
  }
  if (r.includes('extension')) {
    return { bg: 'bg-indigo-500/15', text: 'text-indigo-300', border: 'border-indigo-500/30' };
  }
  if (r.includes('language server') || r.includes('lsp')) {
    return { bg: 'bg-cyan-500/15', text: 'text-cyan-300', border: 'border-cyan-500/30' };
  }
  if (r.includes('audio') || r.includes('storage') || r.includes('utility')) {
    return { bg: 'bg-teal-500/15', text: 'text-teal-300', border: 'border-teal-500/30' };
  }
  if (r.includes('crashpad') || r.includes('crash')) {
    return { bg: 'bg-zinc-700/40', text: 'text-zinc-400', border: 'border-zinc-600/40' };
  }
  if (r.includes('script') || r.includes('python')) {
    return { bg: 'bg-emerald-500/15', text: 'text-emerald-300', border: 'border-emerald-500/30' };
  }
  return { bg: 'bg-blue-500/15', text: 'text-blue-300', border: 'border-blue-500/30' };
}

function fmtBytes(bytes: number): string {
  if (bytes < 1024) return bytes + ' B';
  if (bytes < 1048576) return (bytes / 1024).toFixed(1) + ' KB';
  if (bytes < 1073741824) return (bytes / 1048576).toFixed(1) + ' MB';
  return (bytes / 1073741824).toFixed(2) + ' GB';
}

export default function App() {
  const [processes, setProcesses] = useState<PortProcess[]>([]);
  const [selectedCategory, setSelectedCategory] = useState('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedProcess, setSelectedProcess] = useState<PortProcess | null>(null);

  // Settings & Toggles
  const [hideSystem, setHideSystem] = useState(true);
  const [showHiddenPorts, setShowHiddenPorts] = useState(false);
  const [hiddenPorts, setHiddenPorts] = useState<number[]>([]);

  // Group Subprocesses by Application Setting (Persisted)
  const [groupByApp, setGroupByApp] = useState<boolean>(() => {
    try {
      const saved = localStorage.getItem('localcosmos_group_by_app');
      return saved !== null ? JSON.parse(saved) : true;
    } catch { return true; }
  });

  const [expandedAppGroups, setExpandedAppGroups] = useState<Record<string, boolean>>({});

  useEffect(() => {
    try {
      localStorage.setItem('localcosmos_group_by_app', JSON.stringify(groupByApp));
    } catch {}
  }, [groupByApp]);
  
  // Persistent Favorites & Tracked PIDs
  const [favoritePorts, setFavoritePorts] = useState<number[]>(() => {
    try {
      const saved = localStorage.getItem('localcosmos_favorites');
      return saved ? JSON.parse(saved) : [];
    } catch { return []; }
  });

  const [trackedPids, setTrackedPids] = useState<number[]>(() => {
    try {
      const saved = localStorage.getItem('localcosmos_tracked');
      return saved ? JSON.parse(saved) : [];
    } catch { return []; }
  });

  useEffect(() => {
    try {
      localStorage.setItem('localcosmos_favorites', JSON.stringify(favoritePorts));
    } catch {}
  }, [favoritePorts]);

  useEffect(() => {
    try {
      localStorage.setItem('localcosmos_tracked', JSON.stringify(trackedPids));
    } catch {}
  }, [trackedPids]);

  const [autoRefreshInterval, setAutoRefreshInterval] = useState(3.0);
  const [isLoading, setIsLoading] = useState(false);
  const [statusMessage, setStatusMessage] = useState<string | null>(null);

  // Top Consumers settings
  const [historyWindowMinutes, setHistoryWindowMinutes] = useState(60);
  const [liveTopConsumers, setLiveTopConsumers] = useState(true);
  const [cachedTopConsumers, setCachedTopConsumers] = useState<PortProcess[]>([]);

  // High Usage Alerts
  const [enableAlerts, setEnableAlerts] = useState(true);
  const [activeAlert, setActiveAlert] = useState<{ msg: string; pid: number } | null>(null);

  // Context Menu state
  const [contextMenu, setContextMenu] = useState<ContextMenuState | null>(null);

  const fetchLock = useRef(false);

  // ─── Telemetry Fetching ────────────────────────────────
  const fetchData = useCallback(async (isManual = false) => {
    if (fetchLock.current) return;
    fetchLock.current = true;
    if (isManual) setIsLoading(true);
    try {
      const data = await invoke<PortProcess[]>('scan_ports', { windowMinutes: historyWindowMinutes });
      setProcesses(data);

      // Check resource alerts (>80% CPU or >1500MB)
      if (enableAlerts && data.length > 0) {
        const runaway = data.find(p => p.cpu > 80.0 || p.memory > 1500 * 1024 * 1024);
        if (runaway) {
          setActiveAlert({
            msg: `${runaway.process_name} (PID ${runaway.pid}) is using ${runaway.cpu.toFixed(1)}% CPU and ${fmtBytes(runaway.memory)} Memory`,
            pid: runaway.pid,
          });
        }
      }
    } catch (e) {
      console.error('Port scan error:', e);
    } finally {
      fetchLock.current = false;
      setIsLoading(false);
    }
  }, [historyWindowMinutes, enableAlerts]);

  // Auto-refresh interval timer
  useEffect(() => {
    fetchData();
    if (autoRefreshInterval <= 0) return;
    const intervalId = setInterval(() => fetchData(), autoRefreshInterval * 1000);
    return () => clearInterval(intervalId);
  }, [fetchData, autoRefreshInterval]);

  // Keep selected process updated with live metrics
  useEffect(() => {
    if (!selectedProcess) return;
    const current = processes.find(p => p.id === selectedProcess.id);
    if (current) setSelectedProcess(current);
  }, [processes]);

  // ─── Tracking Handler ──────────────────────────────────
  const handleToggleTrack = (pid: number) => {
    setTrackedPids(prev => {
      const exists = prev.includes(pid);
      const updated = exists ? prev.filter(p => p !== pid) : [...prev, pid];
      const proc = processes.find(p => p.pid === pid);
      const name = proc ? proc.process_name : `PID ${pid}`;
      flashStatus(exists ? `Stopped tracking ${name}` : `Started telemetry tracking for ${name}`);
      return updated;
    });
  };

  // ─── Filter Logic ──────────────────────────────────────
  const filteredProcesses = useMemo(() => {
    let list = processes;

    // Filter hidden ports / processes
    if (!showHiddenPorts) {
      list = list.filter(p => !hiddenPorts.includes(p.port > 0 ? p.port : -p.pid));
    }

    // Filter system daemons
    if (hideSystem) {
      list = list.filter(p => p.category !== 'system');
    }

    // Category filter
    if (selectedCategory === 'favorites') {
      list = list.filter(p => favoritePorts.includes(p.port > 0 ? p.port : -p.pid));
    } else if (selectedCategory === 'topConsumers') {
      if (!liveTopConsumers && cachedTopConsumers.length > 0) {
        list = cachedTopConsumers;
      } else {
        const sorted = [...list].sort((a, b) => (b.composite_score || 0) - (a.composite_score || 0));
        list = sorted.slice(0, 10);
      }
    } else if (selectedCategory !== 'all' && selectedCategory !== 'trackers') {
      list = list.filter(p => p.category === selectedCategory);
    }

    // Search query
    if (searchQuery.trim()) {
      const q = searchQuery.toLowerCase();
      list = list.filter(p =>
        p.port.toString().includes(q) ||
        p.process_name.toLowerCase().includes(q) ||
        p.service_name.toLowerCase().includes(q) ||
        p.pid.toString().includes(q) ||
        p.cmd.toLowerCase().includes(q) ||
        (p.subprocess_role && p.subprocess_role.toLowerCase().includes(q)) ||
        (p.app_group && p.app_group.toLowerCase().includes(q))
      );
    }

    return list;
  }, [processes, selectedCategory, searchQuery, hideSystem, showHiddenPorts, hiddenPorts, favoritePorts, liveTopConsumers, cachedTopConsumers]);

  // Recalculate Top Consumers snapshot
  const handleRecalculateSnapshot = () => {
    const list = hideSystem ? processes.filter(p => p.category !== 'system') : processes;
    const sorted = [...list].sort((a, b) => (b.composite_score || 0) - (a.composite_score || 0));
    setCachedTopConsumers(sorted.slice(0, 10));
    flashStatus('Top 10 ranking snapshot refreshed');
  };

  // ─── Category Counts ──────────────────────────────────
  const categoryCounts = useMemo(() => {
    const counts: Record<string, number> = { all: 0, favorites: 0, topConsumers: 10, trackers: trackedPids.length };
    const base = hideSystem ? processes.filter(p => p.category !== 'system') : processes;
    counts.all = base.length;
    counts.favorites = base.filter(p => favoritePorts.includes(p.port > 0 ? p.port : -p.pid)).length;
    counts.topConsumers = Math.min(10, base.length);
    for (const p of base) {
      counts[p.category] = (counts[p.category] || 0) + 1;
    }
    return counts;
  }, [processes, hideSystem, favoritePorts, trackedPids]);

  // ─── Group by Category ────────────────────────────────
  const groupedProcesses = useMemo(() => {
    if (selectedCategory === 'topConsumers') {
      return { topConsumers: filteredProcesses };
    }
    const groups: Record<string, PortProcess[]> = {};
    for (const p of filteredProcesses) {
      if (!groups[p.category]) groups[p.category] = [];
      groups[p.category].push(p);
    }
    return groups;
  }, [filteredProcesses, selectedCategory]);

  // ─── Action Handlers ──────────────────────────────────
  const flashStatus = (msg: string) => {
    setStatusMessage(msg);
    setTimeout(() => setStatusMessage(null), 3000);
  };

  const handleKill = async (pid: number, mode: 'graceful' | 'force' | 'tree') => {
    try {
      const cmd = mode === 'graceful' ? 'kill_process' : mode === 'force' ? 'kill_process_force' : 'kill_process_tree';
      const msg = await invoke<string>(cmd, { pid });
      flashStatus(msg);
      if (selectedProcess?.pid === pid) setSelectedProcess(null);
      setTimeout(() => fetchData(true), 400);
    } catch (e) {
      flashStatus('Error: ' + e);
    }
  };

  const handleKillAppGroup = async (groupPids: number[], groupName: string) => {
    const uniquePids = Array.from(new Set(groupPids));
    for (const pid of uniquePids) {
      await handleKill(pid, 'tree');
    }
    flashStatus(`Terminated ${uniquePids.length} process(es) in ${groupName}`);
  };

  const toggleFavorite = (procOrPort: PortProcess | number, e?: React.MouseEvent) => {
    if (e) e.stopPropagation();
    const key = typeof procOrPort === 'number' ? procOrPort : (procOrPort.port > 0 ? procOrPort.port : -procOrPort.pid);
    const label = typeof procOrPort === 'number'
      ? `port ${procOrPort}`
      : procOrPort.port > 0
      ? `port ${procOrPort.port}`
      : `${procOrPort.process_name} (PID ${procOrPort.pid})`;
    setFavoritePorts(prev => {
      const exists = prev.includes(key);
      flashStatus(exists ? `Removed ${label} from favorites` : `Added ${label} to favorites`);
      return exists ? prev.filter(p => p !== key) : [...prev, key];
    });
  };

  const toggleHide = (procOrPort: PortProcess | number) => {
    const key = typeof procOrPort === 'number' ? procOrPort : (procOrPort.port > 0 ? procOrPort.port : -procOrPort.pid);
    const label = typeof procOrPort === 'number'
      ? `port ${procOrPort}`
      : procOrPort.port > 0
      ? `port ${procOrPort.port}`
      : `${procOrPort.process_name} (PID ${procOrPort.pid})`;
    setHiddenPorts(prev => {
      const exists = prev.includes(key);
      flashStatus(`${label} ${exists ? 'unhidden' : 'hidden'}`);
      return exists ? prev.filter(p => p !== key) : [...prev, key];
    });
  };

  const handleOpenBrowser = (port: number) => {
    invoke('open_in_browser', { url: `http://localhost:${port}` });
  };

  const handleRevealExplorer = (path: string) => {
    if (path) invoke('open_in_explorer', { path });
  };

  const handleSearchOnline = (proc: PortProcess) => {
    const term = encodeURIComponent(`${proc.process_name} ${proc.service_name} port ${proc.port}`);
    invoke('open_in_browser', { url: `https://www.google.com/search?q=${term}` });
  };

  const totalMemoryUsage = useMemo(() => {
    const total = filteredProcesses.reduce((acc, p) => acc + p.memory, 0);
    return fmtBytes(total);
  }, [filteredProcesses]);

  // Keyboard shortcut: Esc to close inspector
  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setSelectedProcess(null);
        setContextMenu(null);
      }
    };
    window.addEventListener('keydown', handler);
    return () => window.removeEventListener('keydown', handler);
  }, []);

  const toggleAppGroup = (groupKey: string) => {
    setExpandedAppGroups(prev => ({
      ...prev,
      [groupKey]: !prev[groupKey]
    }));
  };

  const currentCatMeta = CATEGORIES[selectedCategory] || CATEGORIES.all;

  // ─── Render Single Process Row ────────────────────────
  const renderRow = (p: PortProcess, idx?: number, isChild = false, catColor?: string) => {
    const procKey = p.port > 0 ? p.port : -p.pid;
    const isFav = favoritePorts.includes(procKey);
    const isSelected = selectedProcess?.id === p.id;
    const isTracked = trackedPids.includes(p.pid);
    const color = catColor || CATEGORIES[p.category]?.color || '#6366F1';
    const roleStyle = getSubprocessBadgeStyle(p.subprocess_role);

    return (
      <div
        key={p.id}
        onClick={() => setSelectedProcess(isSelected ? null : p)}
        onContextMenu={(e) => {
          e.preventDefault();
          setContextMenu({ x: e.clientX, y: e.clientY, proc: p });
        }}
        className={`port-row group ${isSelected ? 'selected' : ''} ${isChild ? 'bg-white/[0.02] border-white/[0.04]' : ''}`}
      >
        {/* Top Consumers Rank Badge */}
        {selectedCategory === 'topConsumers' && idx !== undefined && (
          <div className="w-6 text-center font-bold font-mono text-xs text-red-400 select-none">
            #{idx + 1}
          </div>
        )}

        {/* Port or Application Badge (Click-to-Copy & Selectable) */}
        <div className="w-[74px] shrink-0">
          {p.port > 0 ? (
            <button
              onClick={(e) => {
                e.stopPropagation();
                navigator.clipboard.writeText(p.port.toString());
                flashStatus(`Copied port ${p.port} to clipboard`);
              }}
              className="font-mono text-xs font-bold px-2 py-0.5 rounded border inline-block text-center w-full truncate transition-all hover:scale-105 active:scale-95 cursor-pointer"
              style={{
                color: color,
                background: color + '15',
                borderColor: color + '30',
              }}
              title="Click to copy port number"
            >
              {p.port}
            </button>
          ) : (
            <button
              onClick={(e) => {
                e.stopPropagation();
                navigator.clipboard.writeText(p.pid.toString());
                flashStatus(`Copied PID ${p.pid} to clipboard`);
              }}
              className="font-mono text-[11px] font-bold px-2 py-0.5 rounded border inline-block text-center w-full truncate transition-all hover:scale-105 active:scale-95 cursor-pointer"
              style={{
                color: color,
                background: color + '12',
                borderColor: color + '28',
              }}
              title="Desktop Application Process (Click to copy PID)"
            >
              APP
            </button>
          )}
        </div>

        {/* Center Meta */}
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 flex-wrap">
            <span className="text-xs font-bold text-zinc-100 truncate select-text">{p.process_name}</span>
            <span
              className="text-[10px] px-1.5 py-0.2 rounded font-medium truncate select-text"
              style={{ color: color, background: color + '18' }}
            >
              {p.service_name}
            </span>

            {/* Differentiating Subprocess Role Tag */}
            {p.subprocess_role && (
              <span
                className={`text-[10px] px-1.5 py-0.2 rounded font-medium border truncate max-w-[260px] select-text ${roleStyle.bg} ${roleStyle.text} ${roleStyle.border}`}
                title={p.subprocess_role}
              >
                {p.subprocess_role}
              </span>
            )}

            {/* Vibrant Tracking Badge */}
            {isTracked && (
              <span className="text-[10px] px-1.5 py-0.2 rounded font-mono font-bold bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 flex items-center gap-1 shadow-sm shadow-emerald-950/40 select-none">
                <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
                TRACKING
              </span>
            )}
            {isFav && <Star size={12} className="text-amber-400 fill-amber-400 shrink-0" />}
          </div>
          <div className="flex items-center gap-3 mt-0.5 text-[11px] text-zinc-400 select-text">
            <span className="font-mono text-zinc-500">PID {p.pid}</span>
            <span className="font-mono">{fmtBytes(p.memory)}</span>
            <span className="font-mono text-amber-400/90">{p.cpu.toFixed(1)}% CPU</span>
            {selectedCategory === 'topConsumers' && p.composite_score != null && (
              <span className="text-red-400 font-mono text-[10px]">
                Score: {p.composite_score.toFixed(0)}
              </span>
            )}
          </div>
        </div>

        {/* Hover Quick Action Buttons */}
        <div className="flex items-center gap-1 shrink-0 opacity-0 group-hover:opacity-100 transition-opacity select-none">
          {/* Track / Untrack Quick Button */}
          <button
            onClick={(e) => {
              e.stopPropagation();
              handleToggleTrack(p.pid);
            }}
            className={`p-1.5 rounded-md transition-colors cursor-pointer ${
              isTracked
                ? 'bg-emerald-500/20 text-emerald-400 hover:bg-red-500/20 hover:text-red-300'
                : 'hover:bg-white/[0.08] text-zinc-500 hover:text-blue-400'
            }`}
            title={isTracked ? 'Stop Tracking Telemetry' : 'Start Tracking Telemetry & Crashes'}
          >
            <Activity size={13} className={isTracked ? 'animate-pulse' : ''} />
          </button>
          <button
            onClick={(e) => toggleFavorite(p, e)}
            className="p-1.5 rounded-md hover:bg-white/[0.08] text-zinc-500 hover:text-amber-400 cursor-pointer"
            title={isFav ? 'Remove Favorite' : 'Add to Favorites'}
          >
            <Star size={13} className={isFav ? 'text-amber-400 fill-amber-400' : ''} />
          </button>
          {p.port > 0 && (
            <button
              onClick={(e) => {
                e.stopPropagation();
                handleOpenBrowser(p.port);
              }}
              className="p-1.5 rounded-md hover:bg-white/[0.08] text-zinc-500 hover:text-zinc-200 cursor-pointer"
              title="Open in Browser"
            >
              <Globe size={13} />
            </button>
          )}
          {/* Context Menu Opener */}
          <button
            onClick={(e) => {
              e.stopPropagation();
              setContextMenu({ x: e.clientX, y: e.clientY, proc: p });
            }}
            className="p-1.5 rounded-md hover:bg-white/[0.08] text-zinc-500 hover:text-white cursor-pointer"
            title="Actions & Context Menu"
          >
            <MoreHorizontal size={13} />
          </button>
          <button
            onClick={(e) => {
              e.stopPropagation();
              handleKill(p.pid, 'tree');
            }}
            className="p-1.5 rounded-md hover:bg-red-500/20 text-zinc-500 hover:text-red-400 cursor-pointer"
            title="Kill Process Tree"
          >
            <X size={14} />
          </button>
        </div>
      </div>
    );
  };

  return (
    <div className="flex h-screen w-screen overflow-hidden" style={{ background: '#0F1219' }}>
      {/* ════════════════════════════════════════════════════
          1. SIDEBAR (Navigation & Categories)
         ════════════════════════════════════════════════════ */}
      <div className="w-[240px] min-w-[240px] border-r border-white/[0.08] bg-[#12161F] flex flex-col h-full z-20 select-none">
        {/* Brand Header */}
        <div className="px-4 pt-5 pb-3 flex items-center gap-2.5">
          <AppLogo size={30} />
          <div>
            <div className="text-sm font-bold text-white tracking-tight flex items-center gap-1.5">
              LocalCosmos
              <span className="text-[10px] px-1.5 py-0.2 rounded font-mono font-normal bg-blue-500/20 text-blue-300">WIN</span>
            </div>
            <div className="text-[10px] text-zinc-500 font-medium">Port & Process Inspector</div>
          </div>
        </div>

        {/* Scrollable Nav Items */}
        <div className="flex-1 overflow-y-auto px-2 pb-4 space-y-4">
          {/* Section: Tools & Views */}
          <div>
            <div className="text-[10px] uppercase font-bold tracking-widest text-zinc-500 px-3 pb-1">
              Tools & Views
            </div>
            {(['all', 'favorites', 'trackers', 'topConsumers'] as const).map(key => {
              const meta = CATEGORIES[key];
              const Icon = meta.icon;
              const isActive = selectedCategory === key;
              return (
                <div
                  key={key}
                  onClick={() => setSelectedCategory(key)}
                  className={`sidebar-item ${isActive ? 'active' : 'text-zinc-400'}`}
                >
                  <Icon size={16} style={{ color: isActive ? '#FFFFFF' : meta.color }} />
                  <span className="flex-1 truncate">{meta.label}</span>
                  {categoryCounts[key] !== undefined && (
                    <span className="badge bg-white/[0.06] text-zinc-400 font-mono">
                      {categoryCounts[key]}
                    </span>
                  )}
                </div>
              );
            })}
          </div>

          {/* Section: Service Categories */}
          <div>
            <div className="text-[10px] uppercase font-bold tracking-widest text-zinc-500 px-3 pb-1">
              Service Categories
            </div>
            {(['ai', 'ide', 'browser', 'games', 'productivity', 'web', 'backend', 'database', 'container', 'tunnel', 'system', 'other'] as const).map(key => {
              const meta = CATEGORIES[key];
              const Icon = meta.icon;
              const isActive = selectedCategory === key;
              const count = categoryCounts[key] || 0;
              return (
                <div
                  key={key}
                  onClick={() => setSelectedCategory(key)}
                  className={`sidebar-item ${isActive ? 'active' : 'text-zinc-400'}`}
                >
                  <Icon size={16} style={{ color: isActive ? '#FFFFFF' : meta.color }} />
                  <span className="flex-1 truncate">{meta.label}</span>
                  {count > 0 && (
                    <span
                      className="badge font-mono"
                      style={{ background: meta.color + '18', color: meta.color }}
                    >
                      {count}
                    </span>
                  )}
                </div>
              );
            })}
          </div>

          {/* Section: Filters & Display */}
          <div>
            <div className="text-[10px] uppercase font-bold tracking-widest text-zinc-500 px-3 pb-1">
              Filters & Display
            </div>
            <div className="space-y-1">
              <label className="sidebar-item text-zinc-400 cursor-pointer" title="Wrap all subprocesses of the same application into collapsible groups">
                <input
                  type="checkbox"
                  checked={groupByApp}
                  onChange={e => setGroupByApp(e.target.checked)}
                  className="rounded border-zinc-700 bg-zinc-800 text-blue-500 focus:ring-0 w-3.5 h-3.5"
                />
                <span className="text-xs font-medium">Wrap Subprocesses by App</span>
              </label>

              <label className="sidebar-item text-zinc-400 cursor-pointer">
                <input
                  type="checkbox"
                  checked={hideSystem}
                  onChange={e => setHideSystem(e.target.checked)}
                  className="rounded border-zinc-700 bg-zinc-800 text-blue-500 focus:ring-0 w-3.5 h-3.5"
                />
                <span className="text-xs">Hide System Daemons</span>
              </label>

              <label className="sidebar-item text-zinc-400 cursor-pointer">
                <input
                  type="checkbox"
                  checked={showHiddenPorts}
                  onChange={e => setShowHiddenPorts(e.target.checked)}
                  className="rounded border-zinc-700 bg-zinc-800 text-blue-500 focus:ring-0 w-3.5 h-3.5"
                />
                <span className="text-xs">Show Hidden Ports ({hiddenPorts.length})</span>
              </label>

              <label className="sidebar-item text-zinc-400 cursor-pointer">
                <input
                  type="checkbox"
                  checked={enableAlerts}
                  onChange={e => setEnableAlerts(e.target.checked)}
                  className="rounded border-zinc-700 bg-zinc-800 text-blue-500 focus:ring-0 w-3.5 h-3.5"
                />
                <span className="text-xs">High Usage Alerts</span>
              </label>
            </div>
          </div>
        </div>
      </div>

      {/* ════════════════════════════════════════════════════
          2. MAIN CONTENT AREA
         ════════════════════════════════════════════════════ */}
      <div className="flex-1 flex flex-col min-w-0 h-full overflow-hidden">
        {selectedCategory === 'trackers' ? (
          <TrackersView
            processes={processes}
            trackedPids={trackedPids}
            onToggleTrack={handleToggleTrack}
            onSelectProcess={p => setSelectedProcess(p)}
          />
        ) : (
          <>
            {/* Header Line 1: Brand & Category Title & Summary Pill */}
            <div className="px-6 pt-4 pb-2 border-b border-white/[0.06] bg-[#10141e]/70 backdrop-blur flex items-center justify-between select-none">
              <div className="flex items-center gap-3">
                <AppLogo size={24} />
                <div className="flex items-center gap-2">
                  <span className="text-sm font-bold text-white">LocalCosmos</span>
                  <span className="text-zinc-600 text-xs">•</span>
                  <span className="text-xs font-semibold" style={{ color: currentCatMeta.color }}>
                    {currentCatMeta.label}
                  </span>
                  <span className="text-zinc-600 text-xs">•</span>
                  <span className="text-xs text-zinc-500">Port & Process Inspector</span>
                </div>
              </div>
              <div className="flex items-center gap-2">
                {groupByApp && selectedCategory !== 'topConsumers' && (
                  <button
                    onClick={() => {
                      const allKeys: Record<string, boolean> = {};
                      const hasAnyExpanded = Object.values(expandedAppGroups).some(Boolean);
                      if (!hasAnyExpanded) {
                        for (const [catKey, items] of Object.entries(groupedProcesses)) {
                          for (const p of items) {
                            const gKey = p.app_group || p.process_name;
                            allKeys[`${catKey}:${gKey}`] = true;
                          }
                        }
                      }
                      setExpandedAppGroups(allKeys);
                    }}
                    className="text-[11px] px-2.5 py-0.5 rounded bg-white/[0.04] border border-white/[0.08] hover:bg-white/[0.08] text-zinc-400 hover:text-white transition-colors cursor-pointer select-none"
                    title={Object.values(expandedAppGroups).some(Boolean) ? 'Wrap all subprocesses' : 'Unwrap/expand all subprocesses'}
                  >
                    {Object.values(expandedAppGroups).some(Boolean) ? 'Wrap All' : 'Expand All'}
                  </button>
                )}
                <span className="badge bg-white/[0.05] text-zinc-400 border border-white/[0.06] font-mono select-text">
                  {filteredProcesses.length} active • {totalMemoryUsage}
                </span>
              </div>
            </div>

            {/* Header Line 2: Search Bar + Refresh Interval + Refresh Button */}
            <div className="px-6 py-2.5 border-b border-white/[0.04] bg-[#0d1017] flex items-center gap-3 select-none">
              {/* Search Bar */}
              <div className="flex-1 relative">
                <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-zinc-500" />
                <input
                  type="text"
                  placeholder="Search port, service name, PID, role, or command execution..."
                  value={searchQuery}
                  onChange={e => setSearchQuery(e.target.value)}
                  className="w-full bg-white/[0.04] border border-white/[0.08] rounded-lg pl-9 pr-8 py-1.5 text-xs text-zinc-200 placeholder-zinc-500 focus:outline-none focus:border-blue-500/50 transition-all font-sans"
                />
                {searchQuery && (
                  <button
                    onClick={() => setSearchQuery('')}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-zinc-500 hover:text-zinc-300 text-xs cursor-pointer"
                  >
                    ✕
                  </button>
                )}
              </div>

              {/* Refresh Interval Selector */}
              <div className="flex items-center gap-1 text-xs text-zinc-400 bg-white/[0.04] border border-white/[0.08] rounded-lg px-2.5 py-1">
                <span>Cadence:</span>
                <select
                  value={autoRefreshInterval}
                  onChange={e => setAutoRefreshInterval(parseFloat(e.target.value))}
                  className="bg-transparent text-white font-medium focus:outline-none cursor-pointer text-xs"
                >
                  <option value={2.0} className="bg-zinc-800">2s</option>
                  <option value={3.0} className="bg-zinc-800">3s (Default)</option>
                  <option value={5.0} className="bg-zinc-800">5s</option>
                  <option value={10.0} className="bg-zinc-800">10s</option>
                  <option value={0.0} className="bg-zinc-800">Manual</option>
                </select>
              </div>

              {/* Manual Refresh Button */}
              <button
                onClick={() => fetchData(true)}
                className="p-1.5 rounded-lg bg-white/[0.04] border border-white/[0.08] hover:bg-white/[0.08] text-blue-400 hover:text-blue-300 transition-colors cursor-pointer"
                title="Refresh now"
              >
                <RotateCw size={14} className={isLoading ? 'animate-spin' : ''} />
              </button>
            </div>

            {/* Top 10 Consumers Sub-bar */}
            {selectedCategory === 'topConsumers' && (
              <div className="px-6 py-2 bg-red-500/[0.07] border-b border-red-500/20 flex items-center justify-between text-xs select-none">
                <div className="flex items-center gap-2">
                  <Flame size={14} className="text-red-400" />
                  <span className="font-semibold text-red-300">Top 10 Resource Ranking</span>
                  <span className="text-zinc-500 text-[10px]">
                    (Composite Score = RAM + CPU%×25 + Peak)
                  </span>
                </div>
                <div className="flex items-center gap-3">
                  <div className="flex items-center gap-1.5 text-zinc-300 text-xs">
                    <span>Window:</span>
                    <select
                      value={historyWindowMinutes}
                      onChange={e => setHistoryWindowMinutes(parseInt(e.target.value, 10))}
                      className="bg-zinc-800 border border-white/[0.1] rounded px-2 py-0.5 text-xs text-white"
                    >
                      <option value={5}>Last 5m</option>
                      <option value={15}>Last 15m</option>
                      <option value={30}>Last 30m</option>
                      <option value={60}>Last 1h (Default)</option>
                      <option value={120}>Last 2h</option>
                    </select>
                  </div>
                  <label className="flex items-center gap-1.5 text-zinc-300 text-xs cursor-pointer">
                    <input
                      type="checkbox"
                      checked={liveTopConsumers}
                      onChange={e => setLiveTopConsumers(e.target.checked)}
                      className="rounded border-zinc-700 bg-zinc-800 text-red-500 w-3 h-3"
                    />
                    <span>Live Updates</span>
                  </label>
                  {!liveTopConsumers && (
                    <button
                      onClick={handleRecalculateSnapshot}
                      className="px-2 py-0.5 text-xs font-medium rounded bg-red-500/20 text-red-300 hover:bg-red-500/30 cursor-pointer"
                    >
                      Recalculate
                    </button>
                  )}
                </div>
              </div>
            )}

            {/* Critical Resource Alert Banner */}
            {activeAlert && (
              <div className="px-6 py-2 bg-amber-500/10 border-b border-amber-500/30 flex items-center justify-between text-xs animate-in fade-in select-none">
                <div className="flex items-center gap-2">
                  <AlertTriangle size={15} className="text-amber-400 shrink-0" />
                  <span className="font-semibold text-amber-300">Resource Warning:</span>
                  <span className="text-zinc-300 select-text">{activeAlert.msg}</span>
                </div>
                <div className="flex items-center gap-2">
                  <button
                    onClick={() => {
                      const target = processes.find(p => p.pid === activeAlert.pid);
                      if (target) setSelectedProcess(target);
                    }}
                    className="px-2 py-0.5 text-[11px] font-semibold bg-amber-500/20 text-amber-300 hover:bg-amber-500/30 rounded cursor-pointer"
                  >
                    Focus Process
                  </button>
                  <button onClick={() => setActiveAlert(null)} className="text-zinc-400 hover:text-white p-1 cursor-pointer">
                    <X size={13} />
                  </button>
                </div>
              </div>
            )}

            {/* Grouped Process List */}
            <div className="flex-1 overflow-y-auto px-4 py-3 space-y-4 select-text">
              {Object.keys(groupedProcesses).length === 0 ? (
                <div className="flex flex-col items-center justify-center h-64 text-zinc-600 select-none">
                  {selectedCategory === 'favorites' ? (
                    <>
                      <Star size={44} className="text-amber-400/40 mb-3" />
                      <div className="text-sm font-semibold text-zinc-300">No Starred Favorites Yet</div>
                      <p className="text-xs text-zinc-500 mt-1">
                        Click the star icon (⭐) on any port row or in the context menu to pin it here.
                      </p>
                    </>
                  ) : (
                    <>
                      <AppLogo size={44} />
                      <div className="text-sm font-semibold text-zinc-400 mt-3">No active listening ports found</div>
                      <p className="text-xs text-zinc-500 mt-1">Try clearing your search or adjusting category filters.</p>
                    </>
                  )}
                </div>
              ) : (
                Object.entries(groupedProcesses).map(([catKey, items]) => {
                  const catMeta = CATEGORIES[catKey] || CATEGORIES.other;
                  const Icon = catMeta.icon;

                  // Partition items by app group if groupByApp is enabled and not in topConsumers
                  const appGroups: Record<string, PortProcess[]> = {};
                  if (groupByApp && selectedCategory !== 'topConsumers') {
                    for (const p of items) {
                      const groupKey = p.app_group || p.process_name;
                      if (!appGroups[groupKey]) appGroups[groupKey] = [];
                      appGroups[groupKey].push(p);
                    }
                  }

                  return (
                    <div key={catKey} className="space-y-1">
                      {/* Category Header */}
                      <div className="flex items-center gap-2 px-3 py-1 text-xs text-zinc-400 select-none">
                        <Icon size={14} style={{ color: catMeta.color }} />
                        <span className="uppercase font-bold tracking-wider text-[11px] text-zinc-300">
                          {catMeta.label}
                        </span>
                        <span className="text-zinc-600 font-mono font-medium">({items.length})</span>
                      </div>

                      {/* Process Rows & Subprocess Accordion Groups */}
                      <div className="space-y-1.5">
                        {!groupByApp || selectedCategory === 'topConsumers' ? (
                          items.map((p, idx) => renderRow(p, idx, false, catMeta.color))
                        ) : (
                          Object.entries(appGroups).map(([groupName, groupProcs]) => {
                            // If only 1 subprocess in this group, render as clean direct row
                            if (groupProcs.length === 1) {
                              return renderRow(groupProcs[0], undefined, false, catMeta.color);
                            }

                            // Multiple subprocesses in this group: render wrapped accordion card
                            const groupKey = `${catKey}:${groupName}`;
                            const isExpanded = !!expandedAppGroups[groupKey];
                            const totalMem = groupProcs.reduce((acc, p) => acc + p.memory, 0);
                            const totalCpu = groupProcs.reduce((acc, p) => acc + p.cpu, 0);
                            const distinctPorts = Array.from(new Set(groupProcs.map(p => p.port)));
                            const listeningPorts = distinctPorts.filter(pt => pt > 0);
                            const groupPids = Array.from(new Set(groupProcs.map(p => p.pid)));
                            const hasTracked = groupProcs.some(p => trackedPids.includes(p.pid));
                            const hasFav = groupProcs.some(p => favoritePorts.includes(p.port > 0 ? p.port : -p.pid));

                            return (
                              <div
                                key={groupKey}
                                className="rounded-xl border border-white/[0.08] bg-[#141824]/60 overflow-hidden transition-all"
                              >
                                {/* Accordion Header */}
                                <div
                                  onClick={() => toggleAppGroup(groupKey)}
                                  className="px-3.5 py-2.5 flex items-center justify-between gap-3 cursor-pointer hover:bg-white/[0.03] transition-colors select-none group"
                                >
                                  {/* Left: Chevron + App Identity + Subprocess Count */}
                                  <div className="flex items-center gap-2.5 min-w-0">
                                    <div className="text-zinc-400 group-hover:text-white transition-transform duration-150">
                                      {isExpanded ? <ChevronDown size={15} /> : <ChevronRight size={15} />}
                                    </div>
                                    <Layers size={15} style={{ color: catMeta.color }} className="shrink-0" />
                                    <span className="text-xs font-bold text-white truncate select-text">{groupName}</span>
                                    
                                    <span className="text-[10px] px-2 py-0.5 rounded font-mono font-medium bg-white/[0.06] text-zinc-300 border border-white/[0.08] shrink-0 select-text">
                                      {groupProcs.length} Subprocesses
                                    </span>

                                    {/* Copyable Ports Summary / Desktop App Tag */}
                                    {listeningPorts.length > 0 ? (
                                      <button
                                        onClick={(e) => {
                                          e.stopPropagation();
                                          navigator.clipboard.writeText(listeningPorts.join(', '));
                                          flashStatus(`Copied ports: ${listeningPorts.join(', ')}`);
                                        }}
                                        className="text-[10px] font-mono px-2 py-0.5 rounded border border-white/[0.08] bg-white/[0.02] text-zinc-300 hover:text-white hover:border-white/[0.15] transition-all cursor-pointer truncate max-w-[180px]"
                                        title="Click to copy all listening ports for this app"
                                      >
                                        Ports: {listeningPorts.map(pt => ':' + pt).join(' ')}
                                      </button>
                                    ) : (
                                      <span className="text-[10px] font-mono px-2 py-0.5 rounded border border-white/[0.06] bg-white/[0.02] text-zinc-400 truncate max-w-[180px] select-text">
                                        Desktop App / IPC
                                      </span>
                                    )}

                                    {groupPids.length > 1 && (
                                      <span className="text-[10px] font-mono text-zinc-500 shrink-0">
                                        {groupPids.length} PIDs
                                      </span>
                                    )}

                                    {hasTracked && (
                                      <span className="text-[10px] px-1.5 py-0.2 rounded font-mono font-bold bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 flex items-center gap-1 select-none">
                                        <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
                                        TRACKING
                                      </span>
                                    )}

                                    {hasFav && <Star size={12} className="text-amber-400 fill-amber-400 shrink-0" />}
                                  </div>

                                  {/* Right: Aggregated Metrics & Group Actions */}
                                  <div className="flex items-center gap-3 shrink-0">
                                    <div className="flex items-center gap-2.5 text-xs select-text">
                                      <span className="font-mono text-zinc-300 font-medium">{fmtBytes(totalMem)}</span>
                                      <span className="font-mono text-amber-400 font-medium">{totalCpu.toFixed(1)}% CPU</span>
                                    </div>

                                    {/* Kill All Subprocesses Button */}
                                    <button
                                      onClick={(e) => {
                                        e.stopPropagation();
                                        handleKillAppGroup(groupPids, groupName);
                                      }}
                                      className="p-1.5 rounded-md hover:bg-red-500/20 text-zinc-500 hover:text-red-400 transition-colors cursor-pointer"
                                      title={`Kill all ${groupProcs.length} subprocesses of ${groupName}`}
                                    >
                                      <X size={14} />
                                    </button>
                                  </div>
                                </div>

                                {/* Accordion Subprocess List */}
                                {isExpanded && (
                                  <div className="px-3 pb-2.5 pt-1 border-t border-white/[0.04] bg-[#0f121a]/60 space-y-1">
                                    <div className="text-[10px] uppercase font-bold tracking-widest text-zinc-500 px-2 py-0.5">
                                      Active Subprocesses & Differentiated Roles
                                    </div>
                                    <div className="ml-2 pl-2 border-l border-white/[0.08] space-y-1">
                                      {groupProcs.map((p) => renderRow(p, undefined, true, catMeta.color))}
                                    </div>
                                  </div>
                                )}
                              </div>
                            );
                          })
                        )}
                      </div>
                    </div>
                  );
                })
              )}
            </div>

            {/* Bottom Status Bar */}
            <div className="px-6 py-2 border-t border-white/[0.06] bg-[#0d1017] text-xs text-zinc-500 flex items-center justify-between select-none">
              <div className="flex items-center gap-2">
                <AppLogo size={14} />
                <span className="w-1.5 h-1.5 rounded-full bg-emerald-400" />
                <span>{filteredProcesses.length} active processes & ports</span>
              </div>
              {statusMessage ? (
                <span className="text-amber-400 font-medium animate-pulse select-text">{statusMessage}</span>
              ) : (
                <span className="select-text">Total Tracked Memory: {totalMemoryUsage}</span>
              )}
            </div>
          </>
        )}
      </div>

      {/* ════════════════════════════════════════════════════
          3. COLLAPSIBLE INSPECTOR PANE
         ════════════════════════════════════════════════════ */}
      {selectedProcess && (
        <ProcessDetail
          proc={selectedProcess}
          onClose={() => setSelectedProcess(null)}
          onKill={handleKill}
          onHideToggle={toggleHide}
          isPortHidden={hiddenPorts.includes(selectedProcess.port > 0 ? selectedProcess.port : -selectedProcess.pid)}
          categoryColor={CATEGORIES[selectedProcess.category]?.color || '#3B82F6'}
          isTracked={trackedPids.includes(selectedProcess.pid)}
          onToggleTrack={handleToggleTrack}
        />
      )}

      {/* ════════════════════════════════════════════════════
          4. RIGHT-CLICK & ACTION CONTEXT MENU
         ════════════════════════════════════════════════════ */}
      {contextMenu && (
        <ContextMenu
          state={contextMenu}
          onClose={() => setContextMenu(null)}
          isTracked={trackedPids.includes(contextMenu.proc.pid)}
          onToggleTrack={handleToggleTrack}
          isFav={favoritePorts.includes(contextMenu.proc.port > 0 ? contextMenu.proc.port : -contextMenu.proc.pid)}
          onToggleFav={toggleFavorite}
          onHideToggle={toggleHide}
          onKill={handleKill}
          onOpenBrowser={handleOpenBrowser}
          onRevealExplorer={handleRevealExplorer}
          onSearchOnline={handleSearchOnline}
          onFlashStatus={flashStatus}
        />
      )}
    </div>
  );
}
