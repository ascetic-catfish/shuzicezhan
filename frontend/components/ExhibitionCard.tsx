"use client";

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
    <article className="group overflow-hidden rounded-[24px] border border-black/[0.07] bg-white/50 transition-all duration-300 hover:-translate-y-1 hover:bg-white/80 hover:shadow-soft">
      <Link href={href} className="block">
        <div className="relative aspect-[4/3] overflow-hidden" style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}>
          {/* The hall screenshot is the fallback so the card never shows a broken or empty cover. */}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={exhibition.cover?.file_available ? assetUrl(exhibition.cover.file_url) : hall.hero}
            alt={exhibition.title}
            className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]"
            onError={(event) => { event.currentTarget.style.opacity = "0"; }}
          />
          <div className="absolute inset-x-0 top-0 h-24 bg-gradient-to-b from-black/45 to-transparent" />
          <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/20 to-transparent" />
          <div className="absolute left-4 top-4 flex flex-wrap gap-2">
            <StatusBadge status={exhibition.status} />
          </div>
          <div className="absolute right-4 top-4 rounded-full border border-white/15 bg-black/45 px-2.5 py-1 text-[8px] uppercase tracking-[0.16em] text-white/75 backdrop-blur">
            {hall.name}
          </div>
          <div className="absolute bottom-4 left-4 right-4 flex items-end justify-between text-white">
            <div className="min-w-0">
              <p className="truncate text-[10px] uppercase tracking-[0.22em] text-white/60">{exhibition.theme || "未设定主题"}</p>
              <h3 className="display mt-1 line-clamp-2 text-[22px] leading-tight drop-shadow-[0_2px_10px_rgba(0,0,0,0.5)]">{exhibition.title}</h3>
            </div>
            <span className="ml-3 flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-white/15 bg-white/15 backdrop-blur transition-transform group-hover:rotate-45">
              <ArrowUpRight size={17} />
            </span>
          </div>
        </div>
      </Link>
      <div className="flex items-center justify-between gap-3 px-5 py-4">
        <div className="flex items-center gap-4 text-[11px] text-ink/50">
          <span className="inline-flex items-center gap-1.5"><Box size={12} /> {exhibition.exhibit_count} 件展品</span>
          <span className="inline-flex items-center gap-1.5"><Images size={12} /> {exhibition.asset_count} 份素材</span>
        </div>
        <div className="flex items-center gap-2">
          <AiBadge mode={exhibition.ai_mode} />
          {onTogglePublic && (
            <button
              onClick={() => onTogglePublic(exhibition.id, !exhibition.is_public)}
              className={clsx(
                "inline-flex items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] transition-colors",
                exhibition.is_public
                  ? "bg-jade/15 text-emerald-700 hover:bg-jade/25"
                  : "text-ink/40 hover:bg-black/[0.05] hover:text-ink",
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
              className="text-[11px] text-ink/35 transition-colors hover:text-red-600"
            >
              删除
            </button>
          )}
        </div>
      </div>
    </article>
  );
}
