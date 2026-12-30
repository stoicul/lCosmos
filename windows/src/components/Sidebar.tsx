import type { ReactNode } from 'react';
import { AppLogo } from './AppLogo';
import { CATEGORIES, SERVICES, VIEWS } from '../lib/categories';

export interface Filters {
  hideSystem: boolean;
  showAll: boolean;
  showHidden: boolean;
  alerts: boolean;
  alertCpu: number;
  alertMemoryGb: number;
}

interface Props {
  category: string;
  counts: Record<string, number>;
  hiddenCount: number;
  grouped: boolean;
  filters: Filters;
  switcher: ReactNode;
  onCategory: (key: string) => void;
  onGrouped: (v: boolean) => void;
  onFilters: (patch: Partial<Filters>) => void;
}

export function Sidebar({ category, counts, hiddenCount, grouped, filters, switcher, onCategory, onGrouped, onFilters }: Props) {
  const item = (key: string) => {
    const { label, color, icon: Icon } = CATEGORIES[key];
    const active = category === key;
    return (
      <button key={key} onClick={() => onCategory(key)} aria-current={active ? 'page' : undefined} className={`sidebar-item ${active ? 'active' : 'text-zinc-300'}`}>
        <Icon size={16} style={{ color }} className="shrink-0" />
        <span className="flex-1 truncate">{label}</span>
        {counts[key] > 0 && <span className="text-[11px] font-mono text-zinc-400">{counts[key]}</span>}
      </button>
    );
  };
  const toggle = (label: string, checked: boolean, onChange: (v: boolean) => void, title?: string) => (
    <label className="sidebar-item text-zinc-300 !text-xs" title={title}>
      <input type="checkbox" className="checkbox" checked={checked} onChange={e => onChange(e.target.checked)} />
      <span>{label}</span>
    </label>
  );

  return (
    <nav className="starfield w-[240px] min-w-[240px] border-r border-white/[0.08] flex flex-col h-full select-none">
      <div className="px-4 pt-4 pb-3 flex items-center gap-2.5">
        <AppLogo size={32} />
        <div>
          <div className="text-[15px] font-bold text-white tracking-tight">pCosmos</div>
          <div className="text-[11px] text-zinc-400">Processes Cosmos</div>
        </div>
      </div>
      {switcher}
      <div className="flex-1 overflow-y-auto px-2 pb-4 space-y-4">
        <div>{VIEWS.map(item)}</div>
        <div>
          <div className="section-title px-3 pb-1">Categories</div>
          {SERVICES.filter(k => counts[k] > 0 || k === category).map(item)}
        </div>
        <div>
          <div className="section-title px-3 pb-1">Show</div>
          {toggle('Group by app', grouped, onGrouped, 'Collect the processes of one app into a single row')}
          {toggle('Background processes', filters.showAll, v => onFilters({ showAll: v }), 'Also list processes that use no network and match no known app')}
          {toggle('System processes', !filters.hideSystem, v => onFilters({ hideSystem: !v }))}
          {toggle(`Hidden items (${hiddenCount})`, filters.showHidden, v => onFilters({ showHidden: v }))}
        </div>
        <div>
          <div className="section-title px-3 pb-1">Alerts</div>
          {toggle('Warn about heavy use', filters.alerts, v => onFilters({ alerts: v }))}
          {filters.alerts && (
            <div className="flex items-center gap-1.5 px-3 pt-1 text-[11px] text-zinc-400">
              <select aria-label="CPU limit" className="select" value={filters.alertCpu} onChange={e => onFilters({ alertCpu: Number(e.target.value) })}>
                {[25, 50, 80].map(n => <option key={n} value={n}>{n}% CPU</option>)}
              </select>
              or
              <select aria-label="Memory limit" className="select" value={filters.alertMemoryGb} onChange={e => onFilters({ alertMemoryGb: Number(e.target.value) })}>
                {[1.5, 4, 8, 16].map(n => <option key={n} value={n}>{n} GB</option>)}
              </select>
            </div>
          )}
        </div>
      </div>
    </nav>
  );
}
