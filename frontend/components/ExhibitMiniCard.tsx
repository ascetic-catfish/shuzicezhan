"use client";

import Link from "next/link";
import { Box, Pencil } from "lucide-react";
import { assetUrl } from "@/lib/api";
import { MISSING_PLACEHOLDER, isDisplayableImage } from "@/lib/media";
import type { Exhibit } from "@/lib/types";

export default function ExhibitMiniCard({
  exhibit,
  exhibitionId,
  onOpen,
}: {
  exhibit: Exhibit;
  exhibitionId: string;
  /** 传了回调就在当前页打开同一个展品编辑抽屉；否则退回独立编辑页。 */
  onOpen?: (exhibitId: string) => void;
}) {
  const cover = [exhibit.cover, ...exhibit.images].find(isDisplayableImage);
  const hasBadges = Boolean(exhibit.displayable.has_model || cover?.is_ai_generated || !exhibit.displayable.ok);
  const className =
    "group flex w-full gap-4 rounded-[18px] border border-black/[0.07] bg-white/55 p-3 text-left transition-all hover:border-black/[0.14] hover:bg-white/85 hover:shadow-card";
  const content = (
    <>
      <div className="relative h-[104px] w-[84px] shrink-0 overflow-hidden rounded-[12px] bg-white">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src={cover ? assetUrl(cover.file_url) : MISSING_PLACEHOLDER}
          alt={exhibit.title}
          className="h-full w-full bg-white object-contain transition-transform duration-500 group-hover:scale-105"
        />
        <span className="absolute left-1.5 top-1.5 rounded-full bg-black/50 px-1.5 py-0.5 text-[11px] text-white backdrop-blur">
          {String(exhibit.display_order + 1).padStart(2, "0")}
        </span>
      </div>
      <div className="flex min-w-0 flex-1 flex-col py-0.5">
        <div className="flex items-start justify-between gap-2">
          <div className="min-w-0">
            {exhibit.category && <p className="text-[12px] text-ink/40">{exhibit.category}</p>}
            <h3 className="mt-0.5 truncate text-[15px] font-medium">{exhibit.title}</h3>
          </div>
          <Pencil size={13} className="mt-1 shrink-0 text-ink/25 group-hover:text-ink/60" />
        </div>
        <p className="mt-1 line-clamp-2 text-[12px] leading-5 text-ink/45">{exhibit.introduction || "暂无概览"}</p>
        {hasBadges && (
          <div className="mt-auto flex flex-wrap items-center gap-1.5 pt-2">
            {exhibit.displayable.has_model && <span className="badge bg-bronze/10 text-bronzeDark"><Box size={10} /> {exhibit.model?.is_ai_reconstruction ? "AI 3D 推断" : "3D 模型"}</span>}
            {cover?.is_ai_generated && <span className="badge bg-violet-500/10 text-violet-700">AI 图</span>}
            {!exhibit.displayable.ok && <span className="badge bg-amber-500/10 text-amber-700">缺少素材</span>}
          </div>
        )}
      </div>
    </>
  );

  if (onOpen) {
    return (
      <button type="button" onClick={() => onOpen(exhibit.id)} className={className}>
        {content}
      </button>
    );
  }

  return (
    <Link href={`/studio/${exhibitionId}/exhibits/${exhibit.id}`} className={className}>
      {content}
    </Link>
  );
}
