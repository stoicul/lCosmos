import React, { useId } from "react";

interface AppLogoProps {
  size?: number;
  withCard?: boolean;
  className?: string;
}

export const AppLogo: React.FC<AppLogoProps> = ({
  size = 28,
  withCard = false,
  className,
}) => {
  const uid = useId().replace(/:/g, "");
  const gradId = `pcosmos-core-${uid}`;

  const ringRx = withCard ? 38 : 44;
  const ringRy = withCard ? 14 : 17;
  const ringStrokeWidth = withCard ? 4.5 : 5.5;
  const coreRadius = withCard ? 22 : 27;
  const coreStrokeWidth = withCard ? 5 : 6.2;
  const innerScale = withCard ? 1 : 1.2;

  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 100 100"
      fill="none"
      xmlns="http://www.w3.org/2000/svg"
      className={className}
      aria-hidden="true"
      style={{ flexShrink: 0, display: "block" }}
    >
      <defs>
        <radialGradient id={gradId} cx="50%" cy="45%" r="55%">
          <stop offset="0%" stopColor="#134E4A" />
          <stop offset="100%" stopColor="#141A29" />
        </radialGradient>
      </defs>

      {withCard && (
        <rect
          x={6}
          y={6}
          width={88}
          height={88}
          rx={22}
          fill="#121726"
          stroke="#0D9488"
          strokeOpacity={0.82}
          strokeWidth={2}
        />
      )}

      <ellipse
        cx={0}
        cy={0}
        rx={ringRx}
        ry={ringRy}
        transform="translate(50 50) rotate(32)"
        stroke="#34D399"
        strokeWidth={ringStrokeWidth}
      />

      <circle
        cx={50}
        cy={50}
        r={coreRadius}
        fill={`url(#${gradId})`}
        stroke="#0D9488"
        strokeWidth={coreStrokeWidth}
      />

      <g transform={`translate(50 50) scale(${innerScale}) translate(-50 -50)`}>
        <path
          d="M 46.6 36.2 L 46.6 64 L 42.6 64 L 42.6 41 L 39.4 41 C 39.6 39.4, 40.6 38.3, 42.6 38 Z"
          fill="#F0F9FF"
        />
        <circle cx={52.4} cy={46.6} r={7.8} stroke="#F0F9FF" strokeWidth={4} />
        <circle cx={52.4} cy={46.6} r={4.4} fill="#34D399" fillOpacity={0.22} />
        <circle cx={52.4} cy={46.6} r={2.5} fill="#34D399" />
      </g>
    </svg>
  );
};
