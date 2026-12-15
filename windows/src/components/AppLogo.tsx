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
  const gradId = `localcosmos-core-${uid}`;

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
          d="M 49.0 35.6 L 49.0 55.2 C 49.0 57.8, 50.5 59.1, 53.3 59.1 C 54.5 59.1, 55.6 58.8, 56.5 58.2 L 57.5 61.2 C 56.0 62.0, 54.2 62.5, 52.2 62.5 C 47.4 62.5, 45.0 59.9, 45.0 55.3 L 45.0 40.4 L 41.8 40.4 C 42.0 38.8, 43.0 37.7, 45.0 37.4 Z"
          fill="#F0F9FF"
        />
        <circle cx={57.6} cy={43.8} r={4.4} fill="#34D399" fillOpacity={0.22} />
        <circle cx={57.6} cy={43.8} r={2.5} fill="#34D399" />
      </g>
    </svg>
  );
};
