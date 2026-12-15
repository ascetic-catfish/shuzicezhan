import { HALLS } from "./halls";

export const ROOM_STYLES = HALLS.map((hall) => ({
  id: hall.id,
  name: hall.name,
  short: hall.short,
  description: hall.tagline,
  color: hall.colors.accent,
  wall: hall.colors.wall,
  floor: hall.colors.floor,
}));

export function formatDate(value: string | null | undefined): string {
  if (!value) return "—";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("zh-CN", { year: "numeric", month: "short", day: "numeric" }).format(date);
}

export function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(0)} KB`;
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
}

export function statusLabel(status: string): { label: string; className: string } {
  switch (status) {
    case "published":
      return { label: "已发布", className: "bg-white/85 text-ink" };
    case "analyzing":
      return { label: "识别中", className: "bg-white/85 text-bronzeDark" };
    case "review_ready":
      return { label: "待确认", className: "bg-white/85 text-bronzeDark" };
    case "failed":
      return { label: "失败", className: "bg-white/85 text-red-700" };
    default:
      return { label: "草稿", className: "bg-white/85 text-ink/60" };
  }
}
