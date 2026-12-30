import { fmtBytes, fmtDuration } from '../lib/format';

export interface ChartPoint {
  cpu: number;
  memory: number;
  seconds_ago: number;
}

const W = 320;
const H = 48;

interface PanelProps {
  label: string;
  color: string;
  points: ChartPoint[];
  value: (p: ChartPoint) => number;
  format: (v: number) => string;
  /** Smallest top of the scale, so noise near zero does not look like a spike. */
  floor: number;
  span: number;
}

function Panel({ label, color, points, value, format, floor, span }: PanelProps) {
  const peak = Math.max(...points.map(value));
  const top = Math.max(floor, peak * 1.1);
  // Placed by time rather than by index, so gaps between scans show as gaps.
  const xy = points.map(p => [W * (1 - p.seconds_ago / span), 2 + (1 - value(p) / top) * (H - 4)]);
  const line = xy.map(([x, y], i) => `${i ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`).join('');
  return (
    <div>
      <div className="flex justify-between text-[11px] mb-1">
        <span className="flex items-center gap-1.5 text-zinc-300">
          <span className="w-2 h-2 rounded-full" style={{ background: color }} />{label}
        </span>
        <span className="font-mono text-zinc-200">
          {format(value(points[points.length - 1]))} <span className="text-zinc-500">peak {format(peak)}</span>
        </span>
      </div>
      <svg viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="none" className="block w-full h-12 rounded-lg border border-white/[0.08] bg-[#0c0f17]" role="img" aria-label={`${label} over time`}>
        <path d={`${line} L${xy[xy.length - 1][0]} ${H} L${xy[0][0]} ${H} Z`} fill={color} fillOpacity={0.14} />
        <path d={line} fill="none" stroke={color} strokeWidth={1.75} strokeLinejoin="round" vectorEffect="non-scaling-stroke" />
      </svg>
    </div>
  );
}

export function PerformanceChart({ points }: { points: ChartPoint[] }) {
  if (points.length < 2) {
    return (
      <div className="h-24 flex items-center justify-center rounded-lg border border-white/[0.06] bg-white/[0.02] text-zinc-500 text-xs">
        Waiting for the next scans…
      </div>
    );
  }
  const sorted = [...points].sort((a, b) => b.seconds_ago - a.seconds_ago);
  const span = Math.max(30, sorted[0].seconds_ago);
  return (
    <div className="space-y-2.5">
      <Panel label="CPU" color="#F59E0B" points={sorted} value={p => p.cpu} format={v => `${v.toFixed(1)}%`} floor={5} span={span} />
      <Panel label="Memory" color="#3B82F6" points={sorted} value={p => p.memory} format={fmtBytes} floor={1048576} span={span} />
      <div className="flex justify-between text-[10px] text-zinc-500"><span>{fmtDuration(span)} ago</span><span>now</span></div>
    </div>
  );
}
