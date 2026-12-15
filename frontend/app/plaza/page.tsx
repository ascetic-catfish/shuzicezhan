"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { ArrowUpRight, Eye, Loader2, UserRound } from "lucide-react";
import EmptyState from "@/components/EmptyState";
import { api, assetUrl } from "@/lib/api";
import { hallInfo } from "@/lib/halls";
import type { PlazaItem } from "@/lib/types";

function PlazaCard({ item }: { item: PlazaItem }) {
  const hall = hallInfo(item.room_style || item.visual_style);
  return (
    <article className="group overflow-hidden rounded-[20px] border border-black/[0.07] bg-white/55 transition-all duration-300 hover:-translate-y-0.5 hover:bg-white/85 hover:shadow-card">
      <Link href={`/exhibitions/${item.id}/view`} className="block">
        <div
          className="relative aspect-[4/3] overflow-hidden"
          style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}
        >
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={item.cover?.file_available ? assetUrl(item.cover.file_url) : hall.hero}
            alt={item.title}
            className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.03]"
            onError={(event) => {
              event.currentTarget.style.opacity = "0";
            }}
          />
          <div className="absolute inset-x-0 top-0 h-20 bg-gradient-to-b from-black/40 to-transparent" />
          <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-black/10 to-transparent" />
          <div className="absolute left-3.5 top-3.5 rounded-full bg-black/35 px-2.5 py-1 text-[11px] text-white/85 backdrop-blur">
            {hall.name}
          </div>
          <div className="absolute bottom-4 left-4 right-4 flex items-end justify-between gap-3 text-white">
            <h3 className="display line-clamp-2 text-[22px] leading-snug drop-shadow-[0_2px_10px_rgba(0,0,0,0.45)]">
              {item.title}
            </h3>
            <span className="mb-0.5 flex h-8 w-8 shrink-0 items-center justify-center rounded-full border border-white/20 bg-white/10 backdrop-blur transition-transform duration-300 group-hover:rotate-45">
              <ArrowUpRight size={16} />
            </span>
          </div>
        </div>
      </Link>
      <div className="flex items-center justify-between gap-3 px-4 py-3.5">
        <div className="flex min-w-0 items-center gap-3.5 text-[12px] text-ink/50">
          <span className="inline-flex items-center gap-1.5">
            <UserRound size={12} /> {item.owner || "匿名策展人"}
          </span>
          <span className="inline-flex items-center gap-1.5">
            <Eye size={12} /> {item.exhibit_count} 件展品
          </span>
        </div>
        <Link
          href={`/exhibitions/${item.id}/view`}
          className="shrink-0 rounded-full px-2.5 py-1 text-[12px] font-medium text-bronze transition-colors hover:bg-bronze/[0.08]"
        >
          观看展览
        </Link>
      </div>
    </article>
  );
}

export default function PlazaPage() {
  const [items, setItems] = useState<PlazaItem[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api
      .plaza()
      .then((data) => {
        setItems(data.items);
        setTotal(data.total);
      })
      .catch((err) => setError(err instanceof Error ? err.message : "无法读取广场列表"))
      .finally(() => setLoading(false));
  }, []);

  return (
    <main className="px-5 pb-24 pt-10 md:px-8 md:pt-14">
      <div className="mx-auto max-w-[1240px]">
        <header className="flex flex-col justify-between gap-4 border-b border-black/[0.08] pb-8 sm:flex-row sm:items-end">
          <div>
            <h1 className="display text-[44px] leading-tight md:text-[52px]">广场</h1>
            <p className="mt-2 text-[14px] text-ink/50">所有人公开的展览。</p>
          </div>
          <span className="text-[13px] text-ink/45">{total} 场展览</span>
        </header>

        <div className="mt-8">
          {loading ? (
            <div className="flex h-64 items-center justify-center text-ink/35"><Loader2 className="animate-spin" /></div>
          ) : error ? (
            <EmptyState title="广场暂时无法打开" description={error} />
          ) : items.length ? (
            <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {items.map((item) => <PlazaCard key={item.id} item={item} />)}
            </div>
          ) : (
            <EmptyState
              title="广场还没有展览"
              description="在「我的展览」中公开作品后，会展示在这里。"
            />
          )}
        </div>
      </div>
    </main>
  );
}
