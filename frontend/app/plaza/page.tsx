"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { ArrowUpRight, Eye, Globe2, Loader2, Users } from "lucide-react";
import EmptyState from "@/components/EmptyState";
import { api, assetUrl } from "@/lib/api";
import { hallInfo } from "@/lib/halls";
import type { PlazaItem } from "@/lib/types";

function PlazaCard({ item }: { item: PlazaItem }) {
  const hall = hallInfo(item.room_style || item.visual_style);
  return (
    <article className="group overflow-hidden rounded-[24px] border border-black/[0.07] bg-white/50 transition-all duration-300 hover:-translate-y-1 hover:bg-white/80 hover:shadow-soft">
      <Link href={`/exhibitions/${item.id}/view`} className="block">
        <div
          className="relative aspect-[4/3] overflow-hidden"
          style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}
        >
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={item.cover?.file_available ? assetUrl(item.cover.file_url) : hall.hero}
            alt={item.title}
            className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]"
            onError={(event) => {
              event.currentTarget.style.opacity = "0";
            }}
          />
          <div className="absolute inset-x-0 top-0 h-24 bg-gradient-to-b from-black/45 to-transparent" />
          <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/20 to-transparent" />
          <div className="absolute left-4 top-4 inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-black/45 px-2.5 py-1 text-[9px] uppercase tracking-[0.16em] text-white/75 backdrop-blur">
            <Globe2 size={10} /> 公开展览
          </div>
          <div className="absolute bottom-4 left-4 right-4 flex items-end justify-between text-white">
            <div className="min-w-0">
              <p className="truncate text-[10px] uppercase tracking-[0.22em] text-white/60">{item.theme || "未设定主题"}</p>
              <h3 className="display mt-1 line-clamp-2 text-[22px] leading-tight drop-shadow-[0_2px_10px_rgba(0,0,0,0.5)]">
                {item.title}
              </h3>
            </div>
            <span className="ml-3 flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-white/15 bg-white/15 backdrop-blur transition-transform group-hover:rotate-45">
              <ArrowUpRight size={17} />
            </span>
          </div>
        </div>
      </Link>
      <div className="flex items-center justify-between gap-3 px-5 py-4">
        <div className="flex items-center gap-4 text-[11px] text-ink/50">
          <span className="inline-flex items-center gap-1.5">
            <Users size={12} /> {item.owner || "匿名策展人"}
          </span>
          <span className="inline-flex items-center gap-1.5">
            <Eye size={12} /> {item.exhibit_count} 件展品
          </span>
        </div>
        <Link
          href={`/exhibitions/${item.id}/view`}
          className="text-[11px] text-bronze transition-colors hover:text-bronze/80"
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
    <main className="px-5 pb-24 pt-8 md:px-8 md:pt-12">
      <div className="mx-auto max-w-[1280px]">
        <header className="relative overflow-hidden rounded-[32px] bg-ink px-6 py-9 text-paper shadow-soft md:px-10 md:py-12">
          <div className="pointer-events-none absolute -right-24 top-0 h-72 w-72 rounded-full bg-bronze/20 blur-[100px]" />
          <div className="relative">
            <p className="mb-4 flex items-center gap-2 text-[10px] uppercase tracking-[0.24em] text-bronze">
              <Globe2 size={12} /> Plaza
            </p>
            <h1 className="display text-[44px] leading-tight md:text-[58px]">广场</h1>
            <p className="mt-3 max-w-lg text-sm leading-7 text-white/50">
              这里陈列所有人公开的展览。点开任何一场，就能以观众的视角走进别人的策展。
            </p>
          </div>
          <div className="relative mt-8 flex flex-wrap items-center gap-x-8 gap-y-3 border-t border-white/10 pt-5 text-[10px] text-white/40">
            <span className="inline-flex items-center gap-2"><Globe2 size={13} /> {total} 场公开展览</span>
            <span className="inline-flex items-center gap-2"><Users size={13} /> 来自不同策展人</span>
          </div>
        </header>

        <div className="mt-8">
          {loading ? (
            <div className="flex h-64 items-center justify-center text-ink/35"><Loader2 className="animate-spin" /></div>
          ) : error ? (
            <EmptyState title="广场暂时打不开" description={error} />
          ) : items.length ? (
            <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {items.map((item) => <PlazaCard key={item.id} item={item} />)}
            </div>
          ) : (
            <EmptyState
              title="广场还空着"
              description="还没有人公开展览。登录后进入“我的展览”，把你的作品公开到广场，这里就会有第一个展位。"
            />
          )}
        </div>
      </div>
    </main>
  );
}
