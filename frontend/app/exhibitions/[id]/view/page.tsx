"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useCallback, useEffect, useMemo, useState } from "react";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Box,
  Loader2,
  MonitorPlay,
  Play,
} from "lucide-react";
import { StatusBadge } from "@/components/Badges";
import { api, assetUrl } from "@/lib/api";
import { MISSING_PLACEHOLDER, isDisplayableImage } from "@/lib/media";
import { hallInfo } from "@/lib/halls";
import type { Exhibition } from "@/lib/types";

function errorText(error: unknown): string {
  if (error instanceof Error && error.message) return error.message;
  return "未知错误";
}

export default function ViewExhibitionPage() {
  const params = useParams<{ id: string }>();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [loading, setLoading] = useState(true);
  const [fatalError, setFatalError] = useState("");

  useEffect(() => {
    let alive = true;
    (async () => {
      setLoading(true);
      setFatalError("");
      try {
        const value = await api.getExhibition(params.id);
        if (alive) setExhibition(value);
      } catch (error) {
        if (alive) setFatalError(errorText(error));
      } finally {
        if (alive) setLoading(false);
      }
    })();
    return () => {
      alive = false;
    };
  }, [params.id]);

  const exhibits = useMemo(() => exhibition?.exhibits || [], [exhibition]);
  const roomStyle = exhibition?.room_style || exhibition?.visual_style || "museum";
  const hall = hallInfo(roomStyle);
  const published = exhibition?.status === "published";
  const modelCount = exhibits.filter((item) => item.model?.file_available).length;
  const imageCount = exhibits.reduce((sum, item) => sum + item.images.length, 0);
  const venueName = hall.name;

  if (loading) {
    return (
      <div className="flex min-h-[70vh] flex-col items-center justify-center gap-3 text-ink/40">
        <Loader2 className="animate-spin text-bronze" />
        <p className="text-[13px]">加载中…</p>
      </div>
    );
  }

  if (fatalError || !exhibition) {
    return (
      <main className="flex min-h-[70vh] flex-col items-center justify-center gap-4 px-5 text-center">
        <p className="display text-3xl">无法打开展览</p>
        <p className="max-w-md text-sm leading-7 text-ink/45">{fatalError || "展览不存在或已被删除。"}</p>
        <Link href="/projects" className="btn-primary">
          <ArrowLeft size={14} /> 返回我的展览
        </Link>
      </main>
    );
  }

  return (
    <main className="relative min-h-screen overflow-hidden pb-24 pt-8 md:pt-10">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[560px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -left-32 top-24 h-[380px] w-[380px] rounded-full bg-jade/10 blur-[120px]" />
      </div>

      <div className="relative mx-auto max-w-[1240px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href="/projects" className="inline-flex items-center gap-2 text-[13px] text-ink/50 transition-colors hover:text-ink">
            <ArrowLeft size={14} /> 返回我的展览
          </Link>
          <Link href={`/studio/${exhibition.id}`} className="text-[13px] text-ink/45 transition-colors hover:text-ink">
            进入工作台
          </Link>
        </div>

        <header className="mt-7 flex flex-col justify-between gap-6 lg:flex-row lg:items-end">
          <div className="max-w-[820px]">
            <h1 className="display text-[38px] leading-[1.1] md:text-[52px]">{exhibition.title}</h1>
            {(exhibition.description || exhibition.curatorial_statement) && (
              <p className="mt-3 line-clamp-2 max-w-[700px] text-[14px] leading-7 text-ink/55">
                {exhibition.description || exhibition.curatorial_statement}
              </p>
            )}
            <div className="mt-4 flex flex-wrap items-center gap-2">
              <StatusBadge status={exhibition.status} />
              <span className="badge bg-white/65 text-ink/55">
                <MonitorPlay size={11} /> {venueName}
              </span>
              <span className="badge bg-white/65 text-ink/55" data-testid="exhibit-count">{exhibits.length} 件展品</span>
              <span className="badge bg-white/65 text-ink/55">{imageCount} 张图片</span>
              <span className="badge bg-white/65 text-ink/55">{modelCount} 件 3D 模型</span>
            </div>
          </div>
          <div className="flex shrink-0 flex-wrap gap-2">
            <Link
              href={`/exhibitions/${exhibition.id}/tour`}
              className="btn-primary"
              data-testid="web-tour-entry"
            >
              <Play size={14} /> 在网页中参观
            </Link>
            <Link href={`/create/review/${exhibition.id}`} className="btn-secondary">编辑展品</Link>
            <Link href={`/create/hall/${exhibition.id}`} className="btn-secondary">更换展厅</Link>
          </div>
        </header>

        {!published && (
          <section
            className="mt-6 flex flex-col gap-3 rounded-[20px] border border-amber-300/70 bg-amber-50/85 px-5 py-4 sm:flex-row sm:items-center sm:justify-between"
            data-testid="exhibition-unpublished"
          >
            <div className="flex items-start gap-2.5">
              <AlertTriangle size={15} className="mt-0.5 shrink-0 text-amber-700" />
              <div>
                <p className="text-[13px] font-medium text-amber-900">展览尚未发布</p>
                <p className="mt-0.5 text-[12px] leading-5 text-amber-900/70">发布后观众才能通过链接进入参观。</p>
              </div>
            </div>
            <Link href={`/create/hall/${params.id}`} className="btn-primary shrink-0 !py-2.5 !text-[12px]">
              去发布 <ArrowRight size={13} />
            </Link>
          </section>
        )}

        <div className="mt-8 grid items-start gap-6 lg:grid-cols-[minmax(0,1fr)_380px]">
          <section aria-label="展品清单">
            <div className="flex flex-wrap items-end justify-between gap-3 border-b border-black/[0.07] pb-4">
              <h2 className="display text-[28px] leading-tight">展品</h2>
              <span className="text-[12px] text-ink/40">{exhibits.length} 件</span>
            </div>

            {exhibits.length ? (
              <div className="mt-5 grid gap-4 sm:grid-cols-2">
                {exhibits.map((exhibit, index) => {
                  const cover = [exhibit.cover, ...exhibit.images].find(isDisplayableImage);
                  return (
                    <article key={exhibit.id} className="paper-card overflow-hidden" data-testid="exhibit-list-card">
                      <div className="relative aspect-[16/10] overflow-hidden bg-white">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={cover ? assetUrl(cover.file_url) : MISSING_PLACEHOLDER}
                          alt={exhibit.title}
                          className="h-full w-full bg-white object-contain"
                          onError={(event) => {
                            event.currentTarget.src = MISSING_PLACEHOLDER;
                          }}
                        />
                        <span className="absolute left-2.5 top-2.5 flex h-6 w-6 items-center justify-center rounded-full bg-black/50 text-[11px] text-white/90 backdrop-blur">
                          {String(index + 1).padStart(2, "0")}
                        </span>
                        {exhibit.model?.file_available && (
                          <span className="absolute right-2.5 top-2.5 inline-flex items-center gap-1 rounded-full bg-jade/90 px-2 py-0.5 text-[11px] text-white">
                            <Box size={10} /> 3D 模型
                          </span>
                        )}
                      </div>
                      <div className="p-4">
                        <div className="flex flex-wrap items-center gap-1.5">
                          {exhibit.category && (
                            <span className="rounded-full bg-black/[0.05] px-2 py-0.5 text-[11px] text-ink/50">{exhibit.category}</span>
                          )}
                          {exhibit.images.some((image) => image.is_ai_generated) && (
                            <span className="rounded-full bg-violet-500/10 px-2 py-0.5 text-[11px] text-violet-700">含 AI 配图</span>
                          )}
                        </div>
                        <h3 className="display mt-2 line-clamp-2 text-[20px] leading-snug">{exhibit.title}</h3>
                        <div className="mt-3 space-y-2.5">
                          <div>
                            <p className="text-[12px] text-ink/40">概览</p>
                            <p className="mt-0.5 line-clamp-3 text-[12px] leading-6 text-ink/60">
                              {exhibit.introduction || "暂无概览"}
                            </p>
                          </div>
                          <div>
                            <p className="text-[12px] text-ink/40">介绍</p>
                            <p className="mt-0.5 line-clamp-3 text-[12px] leading-6 text-ink/60">
                              {exhibit.detailed_description || "暂无介绍"}
                            </p>
                          </div>
                        </div>
                      </div>
                    </article>
                  );
                })}
              </div>
            ) : (
              <div className="paper-card mt-5 px-6 py-12 text-center">
                <p className="display text-2xl">展览里还没有展品</p>
                <p className="mt-2 text-[13px] text-ink/45">先补充展品与图片，再发布。</p>
                <Link href={`/create/review/${exhibition.id}`} className="btn-primary mt-5">
                  补充展品 <ArrowRight size={14} />
                </Link>
              </div>
            )}
          </section>

          <aside className="space-y-4 lg:sticky lg:top-24">
            <section
              className="overflow-hidden rounded-[24px] bg-[#1b1713] p-5 text-paper shadow-soft md:p-6"
              aria-label="网页参观"
              data-testid="web-tour-panel"
            >
              <div className="flex items-start justify-between gap-3">
                <h2 className="display text-[24px] leading-tight">网页参观</h2>
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-white/[0.08] text-white/70">
                  <MonitorPlay size={16} />
                </span>
              </div>
              <p className="mt-2 text-[12px] leading-6 text-white/45">
                用浏览器直接走进展厅：第一人称行走、馆内小地图、展品清单与 AI 讲解员都在，和桌面端同一套场馆与展品数据，不需要安装任何客户端。
              </p>

              <Link
                href={`/exhibitions/${exhibition.id}/tour`}
                className="btn-primary mt-5 w-full !bg-paper !py-3 !text-ink hover:!bg-white"
                data-testid="web-tour-panel-entry"
              >
                <Play size={15} /> 开始参观
              </Link>
              {!published && (
                <p className="mt-2 text-center text-[11px] leading-5 text-white/40">
                  展览尚未发布：现在可以自己进去看，发布后观众也能通过链接进入。
                </p>
              )}

              <div className="mt-5 rounded-2xl bg-white/[0.05] p-4">
                <p className="flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>展厅</span>
                  <span className="text-white/70">{venueName}</span>
                </p>
                <p className="mt-1.5 flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>展品</span>
                  <span className="text-white/70">{exhibits.length} 件 · {modelCount} 件 3D 模型</span>
                </p>
                <p className="mt-1.5 flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>图片</span>
                  <span className="text-white/70">{imageCount} 张</span>
                </p>
                <p className="mt-3 rounded-xl bg-white/[0.04] px-3 py-2 text-[11px] leading-5 text-white/40">
                  进馆后按 F 呼叫讲解员，点击展品查看展签；左上角随时退出回到这页。
                </p>
              </div>
            </section>

            <section className="overflow-hidden rounded-[22px] border border-black/[0.07] bg-white/60">
              <div className="relative aspect-[16/9] overflow-hidden">
                <div className="hall-preview absolute inset-0" style={{ "--hall-wall": hall.colors.wall, "--hall-floor": hall.colors.floor } as React.CSSProperties} />
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={hall.hero}
                  alt={`${hall.name}场馆`}
                  className="absolute inset-0 h-full w-full object-cover"
                  onError={(event) => {
                    event.currentTarget.style.display = "none";
                  }}
                />
                <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/10 to-transparent" />
                <div className="absolute bottom-3 left-4 right-4 flex items-end justify-between gap-2 text-white">
                  <p className="display text-[22px] leading-none">{venueName}</p>
                  <span className="rounded-full bg-black/30 px-2.5 py-1 text-[11px] text-white/75 backdrop-blur">
                    {`${exhibits.length} 件展品`}
                  </span>
                </div>
              </div>
              <div className="p-4">
                <p className="text-[13px] text-ink/55">{hall.tagline}</p>
                <Link href={`/create/hall/${params.id}`} className="btn-secondary mt-4 w-full !py-2.5 !text-[12px]">
                  更换展厅 <ArrowRight size={12} />
                </Link>
              </div>
            </section>
          </aside>
        </div>
      </div>
    </main>
  );
}
