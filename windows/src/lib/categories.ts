import {
  Activity, AppWindow, Box, Brain, Code2, Compass, Cpu, Database, Flame, Gamepad2, Globe, Grid, Link,
  MoreHorizontal, Server, Star, type LucideIcon,
} from 'lucide-react';

export interface CategoryMeta {
  label: string;
  icon: LucideIcon;
  color: string;
}

export const CATEGORIES: Record<string, CategoryMeta> = {
  all:          { label: 'All Processes',         icon: Grid,            color: '#A1A1AA' },
  favorites:    { label: 'Favorites',             icon: Star,            color: '#F59E0B' },
  trackers:     { label: 'Process Trackers',      icon: Activity,        color: '#2DD4BF' },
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
  system:       { label: 'System & OS',           icon: Cpu,             color: '#9CA3AF' },
  other:        { label: 'Other Services',        icon: MoreHorizontal,  color: '#818CF8' },
};

export const VIEWS = ['all', 'favorites', 'trackers', 'topConsumers'];
export const SERVICES = ['ai', 'ide', 'browser', 'games', 'productivity', 'web', 'backend', 'database', 'container', 'tunnel', 'system', 'other'];

const ROLE_STYLES: [RegExp, string][] = [
  [/renderer/, 'bg-purple-500/15 text-purple-300 border-purple-500/30'],
  [/gpu/, 'bg-amber-500/15 text-amber-300 border-amber-500/30'],
  [/network/, 'bg-sky-500/15 text-sky-300 border-sky-500/30'],
  [/extension/, 'bg-indigo-500/15 text-indigo-300 border-indigo-500/30'],
  [/lsp/, 'bg-cyan-500/15 text-cyan-300 border-cyan-500/30'],
  [/audio|storage|utility/, 'bg-teal-500/15 text-teal-300 border-teal-500/30'],
  [/crash/, 'bg-zinc-700/40 text-zinc-400 border-zinc-600/40'],
  [/script|python/, 'bg-emerald-500/15 text-emerald-300 border-emerald-500/30'],
];

/** The role most processes have. It says nothing new, so lists leave it out. */
export const DEFAULT_ROLE = 'Main Application Process';

export function roleStyle(role: string): string {
  const r = role.toLowerCase();
  return ROLE_STYLES.find(([re]) => re.test(r))?.[1] ?? 'bg-blue-500/15 text-blue-300 border-blue-500/30';
}
