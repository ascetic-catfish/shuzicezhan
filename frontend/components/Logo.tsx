import clsx from "clsx";

/**
 * 平台标识「折屏」：墨色圆角印章里立着一架五折屏风。
 * 屏风是中国厅堂里最朴素的策展家具——立起来、分出层次、把目光引到正中；
 * 两侧折面受光如纸白，两折退入阴影，正中央一折是铜色，像聚光灯下落定的那件展品，
 * 也像折页正中写下的标题。纯平涂、纯静态，无渐变、无动效。
 * tone="ink" 用于浅底（墨印），tone="light" 用于深底（纸印）。
 */

const PANELS = [
  "M11.30 45.20Q11.30 47.20 13.07 46.26L17.81 43.74Q19.58 42.80 19.58 40.80L19.58 17.60Q19.58 15.60 17.81 16.54L13.07 19.06Q11.30 20.00 11.30 22.00L11.30 45.20Z",
  "M19.58 40.80Q19.58 42.80 21.35 43.74L26.09 46.26Q27.86 47.20 27.86 45.20L27.86 22.00Q27.86 20.00 26.09 19.06L21.35 16.54Q19.58 15.60 19.58 17.60L19.58 40.80Z",
  "M27.86 45.20Q27.86 47.20 29.63 46.26L34.37 43.74Q36.14 42.80 36.14 40.80L36.14 17.60Q36.14 15.60 34.37 16.54L29.63 19.06Q27.86 20.00 27.86 22.00L27.86 45.20Z",
  "M36.14 40.80Q36.14 42.80 37.91 43.74L42.65 46.26Q44.42 47.20 44.42 45.20L44.42 22.00Q44.42 20.00 42.65 19.06L37.91 16.54Q36.14 15.60 36.14 17.60L36.14 40.80Z",
  "M44.42 45.20Q44.42 47.20 46.19 46.26L50.93 43.74Q52.70 42.80 52.70 40.80L52.70 17.60Q52.70 15.60 50.93 16.54L46.19 19.06Q44.42 20.00 44.42 22.00L44.42 45.20Z",
] as const;

const TONES = {
  ink: {
    seal: "#191612",
    panels: ["#f4efe5", "#cbbca2", "#c98852", "#cbbca2", "#f4efe5"],
    seam: "#191612",
  },
  light: {
    seal: "#f4efe5",
    panels: ["#191612", "#443c32", "#c98852", "#443c32", "#191612"],
    seam: "#f4efe5",
  },
} as const;

export function LogoMark({
  size = 36,
  tone = "ink",
  className,
}: {
  size?: number;
  tone?: keyof typeof TONES;
  className?: string;
}) {
  const t = TONES[tone];

  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 64 64"
      fill="none"
      aria-hidden="true"
      className={clsx("brand-mark shrink-0", className)}
    >
      <rect x="2" y="2" width="60" height="60" rx="19" fill={t.seal} />
      {PANELS.map((d, i) => (
        <path key={d} d={d} fill={t.panels[i]} stroke={t.seam} strokeWidth="1.5" strokeLinejoin="round" />
      ))}
    </svg>
  );
}

export function LogoWordmark({ className }: { className?: string }) {
  return <span className={clsx("display text-[19px] font-semibold leading-none tracking-[0.08em]", className)}>数字策展平台</span>;
}
