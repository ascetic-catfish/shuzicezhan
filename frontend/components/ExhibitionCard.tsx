import Link from "next/link";
import { ArrowUpRight, Box, Globe2, Images } from "lucide-react";
import clsx from "clsx";
import { assetUrl } from "@/lib/api";
import { hallInfo } from "@/lib/halls";
import type { ExhibitionSummary } from "@/lib/types";
import { AiBadge, StatusBadge } from "./Badges";

interface ExhibitionCardProps {
  exhibition: ExhibitionSummary;
  onDelete?: (id: string) => void;
  onTogglePublic?: (id: string, isPublic: boolean) => void;
}

export default function ExhibitionCard({ exhibition, onDelete, onTogglePublic }: ExhibitionCardProps) {
  const hall = hallInfo(exhibition.room_style || exhibition.visual_style);
  const href = exhibition.flow_version === "staged_v2" && exhibition.status !== "published"
    ? `/create/review/${exhibition.id}`
    : `/studio/${exhibition.id}`;
  return (
    <article className="group overflow-hidden rounded-[20px] border border-black/[0.07] bg-white/55 transition-all duration-300 hover:-translate-y-0.5 hover:bg-white/85 hover:shadow-card">
      <Link href={href} className="block">
        <div className="relative aspect-[4/3] overflow-hidden" style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}>
          {/* The hall screenshot is the fallback so the card never shows a broken or empty cover. */}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={exhibition.cover?.file_available ? assetUrl(exhibition.cover.file_url) : hall.hero}
            alt={exhibition.title}
            className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.03]"
            onError={(event) => { event.currentTarget.style.opacity = "0"; }}
          />
          <div className="absolute inset-x-0 top-0 h-20 bg-gradient-to-b from-black/40 to-transparent" />
          <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-black/10 to-transparent" />
          <div className="absolute left-3.5 top-3.5 flex flex-wrap gap-2">
            <StatusBadge status={exhibition.status} />
          </div>
          <div className="absolute right-3.5 top-3.5 rounded-full bg-black/35 px-2.5 py-1 text-[11px] text-white/85 backdrop-blur">
            {hall.name}
          </div>
          <div className="absolute bottom-4 left-4 right-4 flex items-end justify-between gap-3 text-white">
            <h3 className="display line-clamp-2 text-[22px] leading-snug drop-shadow-[0_2px_10px_rgba(0,0,0,0.45)]">{exhibition.title}</h3>
            <span className="mb-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-full border border-white/20 bg-white/10 backdrop-blur transition-transform duration-300 group-hover:rotate-45">
              <ArrowUpRight size={16} />
            </span>
          </div>
        </div>
      </Link>
      <div className="flex items-center justify-between gap-3 px-4 py-3.5">
        <div className="flex min-w-0 items-center gap-3.5 text-[12px] text-ink/50">
          <span className="inline-flex items-center gap-1.5"><Box size={12} /> {exhibition.exhibit_count} 件展品</span>
          <span className="inline-flex items-center gap-1.5"><Images size={12} /> {exhibition.asset_count} 份素材</span>
        </div>
        <div className="flex shrink-0 items-center gap-1.5">
          <AiBadge mode={exhibition.ai_mode} />
          {onTogglePublic && (
            <button
              onClick={() => onTogglePublic(exhibition.id, !exhibition.is_public)}
              className={clsx(
                "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] transition-colors",
                exhibition.is_public
                  ? "bg-jade/12 text-emerald-800 hover:bg-jade/20"
                  : "text-ink/45 hover:bg-black/[0.05] hover:text-ink",
              )}
              title={exhibition.is_public ? "已在广场公开展示，点击取消公开" : "把这场展览公开到广场"}
            >
              <Globe2 size={12} />
              {exhibition.is_public ? "已公开" : "公开到广场"}
            </button>
          )}
          {onDelete && (
            <button
              onClick={() => onDelete(exhibition.id)}
              className="rounded-full px-2 py-1 text-[11px] text-ink/35 transition-colors hover:bg-red-50 hover:text-red-600"
            >
              删除
            </button>
          )}
        </div>
      </div>
    </article>
  );
}
