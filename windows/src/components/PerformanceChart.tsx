
export interface ChartPoint {
  cpu: number;
  memory: number;
  seconds_ago: number;
}

interface Props {
  points: ChartPoint[];
  height?: number;
}

export function PerformanceChart({ points, height = 130 }: Props) {
  if (!points || points.length === 0) {
    return (
      <div
        className="flex flex-col items-center justify-center rounded-lg border border-white/[0.06] bg-white/[0.02] text-zinc-500 text-xs"
        style={{ height }}
      >
        <div className="animate-pulse">Gathering real-time telemetry...</div>
      </div>
    );
  }

  // Sort chronologically (oldest to newest)
  const sorted = [...points].sort((a, b) => b.seconds_ago - a.seconds_ago);
  const n = sorted.length;

  const currentCpu = sorted[n - 1].cpu;
  const currentMem = sorted[n - 1].memory;
  const peakCpu = Math.max(...sorted.map(p => p.cpu), 1.0);
  const peakMem = Math.max(...sorted.map(p => p.memory), 1024 * 1024);

  const formatMB = (bytes: number) => (bytes / (1024 * 1024)).toFixed(1) + ' MB';

  const w = 320;
  const h = height;
  const padTop = 10;
  const padBottom = 8;
  const chartH = h - padTop - padBottom;

  // Generate SVG path for CPU and Memory
  const getCoords = (val: number, maxVal: number, idx: number) => {
    const x = n > 1 ? (idx / (n - 1)) * w : w / 2;
    const norm = Math.min(1.0, Math.max(0.0, val / maxVal));
    const y = padTop + (1.0 - norm) * chartH;
    return { x, y };
  };

  const memPoints = sorted.map((p, i) => getCoords(p.memory, peakMem, i));
  const cpuPoints = sorted.map((p, i) => getCoords(p.cpu, Math.max(10, peakCpu * 1.1), i));

  const buildLine = (pts: { x: number; y: number }[]) => {
    if (pts.length === 0) return '';
    return pts.reduce((acc, pt, i) => i === 0 ? `M ${pt.x} ${pt.y}` : `${acc} L ${pt.x} ${pt.y}`, '');
  };

  const buildArea = (pts: { x: number; y: number }[]) => {
    if (pts.length === 0) return '';
    const line = buildLine(pts);
    return `${line} L ${pts[pts.length - 1].x} ${h - padBottom} L ${pts[0].x} ${h - padBottom} Z`;
  };

  return (
    <div className="flex flex-col gap-1.5">
      {/* Legend */}
      <div className="flex items-center justify-between text-[11px] font-mono px-1">
        <div className="flex items-center gap-3">
          <div className="flex items-center gap-1.5">
            <span className="w-2 h-2 rounded-full bg-amber-400" />
            <span className="text-zinc-300">CPU {currentCpu.toFixed(1)}%</span>
            <span className="text-zinc-500 text-[10px]">(pk: {peakCpu.toFixed(1)}%)</span>
          </div>
          <div className="flex items-center gap-1.5">
            <span className="w-2 h-2 rounded-full bg-blue-500" />
            <span className="text-zinc-300">RAM {formatMB(currentMem)}</span>
            <span className="text-zinc-500 text-[10px]">(pk: {formatMB(peakMem)})</span>
          </div>
        </div>
        <span className="text-zinc-500 text-[10px]">{n}s buffer</span>
      </div>

      {/* SVG Canvas */}
      <div className="relative rounded-lg border border-white/[0.08] bg-[#0c0f17] overflow-hidden" style={{ height }}>
        <svg width="100%" height={height} viewBox={`0 0 ${w} ${h}`} preserveAspectRatio="none" className="overflow-visible">
          <defs>
            <linearGradient id="memGrad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#2563EB" stopOpacity="0.35" />
              <stop offset="100%" stopColor="#2563EB" stopOpacity="0.02" />
            </linearGradient>
            <linearGradient id="cpuGrad" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#F59E0B" stopOpacity="0.35" />
              <stop offset="100%" stopColor="#F59E0B" stopOpacity="0.02" />
            </linearGradient>
          </defs>

          {/* Grid lines */}
          <line x1="0" y1={padTop + chartH * 0.25} x2={w} y2={padTop + chartH * 0.25} stroke="#ffffff" strokeOpacity="0.05" strokeDasharray="3 3" />
          <line x1="0" y1={padTop + chartH * 0.50} x2={w} y2={padTop + chartH * 0.50} stroke="#ffffff" strokeOpacity="0.05" strokeDasharray="3 3" />
          <line x1="0" y1={padTop + chartH * 0.75} x2={w} y2={padTop + chartH * 0.75} stroke="#ffffff" strokeOpacity="0.05" strokeDasharray="3 3" />

          {/* Memory Area & Line (Royal Blue) */}
          <path d={buildArea(memPoints)} fill="url(#memGrad)" />
          <path d={buildLine(memPoints)} fill="none" stroke="#3B82F6" strokeWidth="2" strokeLinecap="round" />

          {/* CPU Area & Line (Amber/Orange) */}
          <path d={buildArea(cpuPoints)} fill="url(#cpuGrad)" />
          <path d={buildLine(cpuPoints)} fill="none" stroke="#F59E0B" strokeWidth="2" strokeLinecap="round" />
        </svg>
      </div>
    </div>
  );
}
