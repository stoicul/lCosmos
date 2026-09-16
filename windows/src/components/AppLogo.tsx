
export function AppLogo({ size = 28 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 100 100" fill="none" xmlns="http://www.w3.org/2000/svg">
      {/* Sweeping Orbit Ellipse (Royal Blue, rotated -32 deg) */}
      <g transform="rotate(-32 50 50)">
        <ellipse cx="50" cy="50" rx="46" ry="21" stroke="#2563EB" strokeWidth="3" fill="none" opacity="0.9" />
      </g>
      {/* Central Cosmos Ring */}
      <circle cx="50" cy="50" r="32" stroke="#1E2638" strokeWidth="5.5" fill="#141A29" />
      {/* Socket Cut-out Notch */}
      <g transform="rotate(45 50 50) translate(20, 20)">
        <rect x="0" y="0" width="3" height="12" rx="1" fill="#2563EB" />
        <rect x="5" y="0" width="3" height="12" rx="1" fill="#2563EB" />
      </g>
      {/* 3 Triad Network State Indicator Dots */}
      <circle cx="42" cy="49" r="4.5" fill="#10B981" />
      <circle cx="51" cy="49" r="4.5" fill="#F59E0B" />
      <circle cx="60" cy="49" r="4.5" fill="#3B82F6" />
    </svg>
  );
}
