"use client";

import { useEffect, useMemo, useState } from "react";
import clsx from "clsx";
import {
  Box,
  BookOpen,
  ChevronLeft,
  ChevronRight,
  ExternalLink,
  FileText,
  Globe2,
  Image as ImageIcon,
  Info,
  Loader2,
  RotateCcw,
  Sparkles,
  Wand2,
  X,
} from "lucide-react";
import { api, assetUrl } from "@/lib/api";
import { modelQuotaMessage } from "@/lib/quota";
import type { Exhibition, Exhibit, SourceItem } from "@/lib/types";
import { hallInfo } from "@/lib/halls";

import ModelViewerCanvas from "./ModelViewerCanvas";

const PAGE_ICONS = [BookOpen, FileText] as const;

function paragraphs(text: string) {
  return text
    .split(/\n+/)
    .map((item) => item.trim())
    .filter(Boolean);
}

function imageSourceName(sourceType: string): string {
  if (sourceType === "ai_generated") return "AI 生成";
  if (sourceType === "web_image_search") return "联网配图（非实物）";
  if (sourceType === "concept_placeholder") return "概念占位图";
  if (sourceType === "museum_api") return "馆藏来源";
  return "用户上传";
}

export default function ExhibitDetailPanel({
  exhibition,
  exhibit,
  onClose,
  onRefresh,
}: {
  exhibition: Exhibition;
  exhibit: Exhibit;
  onClose: () => void;
  onRefresh?: () => Promise<void>;
}) {
  const [page, setPage] = useState(0);
  const [imageIndex, setImageIndex] = useState(0);
  const [viewMode, setViewMode] = useState<"image" | "model">("image");
  const [resetKey, setResetKey] = useState(0);
  const [generateOpen, setGenerateOpen] = useState(false);
  const [generateImageId, setGenerateImageId] = useState("");
  const [modelViewLoading, setModelViewLoading] = useState(false);
  const [generatingModel, setGeneratingModel] = useState(false);
  const [modelError, setModelError] = useState("");
  const [tripoReady, setTripoReady] = useState(false);
  const [sourcesOpen, setSourcesOpen] = useState(false);

  const images = useMemo(() => {
    const available = exhibit.images.filter((item) => item.file_available);
    const list = available.length ? available : exhibit.cover?.file_available ? [exhibit.cover] : [];
    const coverIndex = list.findIndex((item) => item.id === exhibit.cover_asset_id);
    if (coverIndex > 0) {
      return [list[coverIndex], ...list.slice(0, coverIndex), ...list.slice(coverIndex + 1)];
    }
    return list;
  }, [exhibit]);
  const modelAvailable = Boolean(exhibit.model?.file_available);
  const sources = useMemo(() => exhibition.sources.filter((source) => source.exhibit_id === exhibit.id), [exhibition.sources, exhibit.id]);
  const webSources = useMemo(() => sources.filter((source) => source.source_type === "web_search"), [sources]);
  const officialSources = useMemo(() => sources.filter((source) => source.source_type !== "web_search"), [sources]);
  const hall = hallInfo(exhibition.room_style);
  const pages = [
    { key: "overview", label: "概览", icon: PAGE_ICONS[0], text: exhibit.introduction || "暂无概览。" },
    { key: "detail", label: "介绍", icon: PAGE_ICONS[1], text: exhibit.detailed_description || "暂无介绍。" },
  ];
  const activePage = pages[page];
  const currentImage = images[imageIndex];

  useEffect(() => {
    let alive = true;
    api
      .providers()
      .then((status) => {
        if (alive) setTripoReady(Boolean(status.image_to_3d.configured));
      })
      .catch(() => null);
    return () => {
      alive = false;
    };
  }, []);

  useEffect(() => {
    setPage(0);
    setImageIndex(0);
    setViewMode("image");
    setGenerateOpen(false);
    setModelError("");
    setSourcesOpen(false);
    setModelViewLoading(false);
    setGenerateImageId(images[0]?.id || "");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [exhibit.id]);

  useEffect(() => {
    if (!generateImageId && images.length) setGenerateImageId(images[0].id);
  }, [images, generateImageId]);

  async function generateModel() {
    if (!generateImageId) return;
    const currentModels = exhibition.assets.filter((item) => item.asset_type === "model").length;
    const quotaError = modelQuotaMessage(
      currentModels,
      exhibition.exhibits.length,
      1,
      Boolean(exhibit.model?.is_ai_reconstruction),
    );
    if (quotaError) {
      setModelError(quotaError);
      return;
    }
    setGeneratingModel(true);
    setModelError("");
    try {
      await api.generateExhibitModel(exhibit.id, generateImageId);
      await onRefresh?.();
      setGenerateOpen(false);
      setModelViewLoading(true);
      setViewMode("model");
      setResetKey((value) => value + 1);
    } catch (error) {
      setModelError(error instanceof Error ? error.message : "3D 生成失败");
    } finally {
      setGeneratingModel(false);
    }
  }

  useEffect(() => {
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") onClose();
      if (event.key === "ArrowRight") {
        setSourcesOpen(false);
        setPage((value) => Math.min(1, value + 1));
      }
      if (event.key === "ArrowLeft") {
        setSourcesOpen(false);
        setPage((value) => Math.max(0, value - 1));
      }
    }
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);

  return (
    <div className="fixed inset-0 z-[80] bg-[#0b0907]/80 backdrop-blur-md animate-[fadeIn_.2s_ease]">
      <aside
        role="dialog"
        aria-modal="true"
        aria-label={`${exhibit.title} 展签`}
        className="relative flex h-full w-full flex-col overflow-hidden bg-[#f7f2e8] shadow-[0_0_120px_rgba(0,0,0,0.45)] animate-[fadeIn_.25s_ease] lg:flex-row"
      >
        <section className="relative h-[36vh] min-h-[220px] shrink-0 overflow-hidden bg-[#14110e] lg:h-auto lg:min-h-0 lg:flex-1">
          {viewMode === "image" && currentImage && (
            <div aria-hidden className="pointer-events-none absolute inset-0 z-0 overflow-hidden">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={assetUrl(currentImage.file_url)} alt="" className="h-full w-full scale-110 object-cover opacity-60 blur-3xl" />
              <div className="absolute inset-0 bg-[#14110e]/20" />
            </div>
          )}
          <div className="absolute inset-0 z-[1]">
            {viewMode === "model" && modelAvailable && exhibit.model ? (
              <>
                <ModelViewerCanvas
                  url={exhibit.model.file_url}
                  resetKey={resetKey}
                  normalizeInferredMaterial={exhibit.model.is_ai_reconstruction}
                  onLoaded={() => setModelViewLoading(false)}
                />
                {modelViewLoading && (
                  <div className="pointer-events-none absolute inset-0 z-10 flex items-center justify-center gap-2 bg-[#14110e]/55 text-[12px] font-medium text-white/90 backdrop-blur-[2px]">
                    <Loader2 size={16} className="animate-spin" /> 正在加载 3D 模型…
                  </div>
                )}
              </>
            ) : currentImage ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={assetUrl(currentImage.file_url)} alt={exhibit.title} className="h-full w-full object-contain" />
            ) : (
              <div className="h-full w-full bg-white">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src="/placeholder-missing.svg" alt="缺少图片" className="h-full w-full object-contain" />
              </div>
            )}
          </div>
          <div className="pointer-events-none absolute inset-0 z-[2] bg-gradient-to-t from-black/35 via-transparent to-black/15" />

          <div className="absolute left-4 top-4 z-10 flex max-w-[calc(100%-5.5rem)] flex-wrap items-center gap-2">
            <span className="rounded-full border border-white/15 bg-black/40 px-2.5 py-1 text-[11px] tracking-[0.08em] text-white/65 backdrop-blur">
              {exhibit.category || "未分类"}
            </span>
            {viewMode === "image" && currentImage?.source_type === "web_image_search" && (
              <span className="rounded-full border border-sky-300/30 bg-sky-600/70 px-2.5 py-1 text-[11px] text-white backdrop-blur">联网配图 · 非实物</span>
            )}
            {viewMode === "image" && currentImage?.is_ai_generated && (
              <span className="rounded-full border border-violet-300/30 bg-violet-600/70 px-2.5 py-1 text-[11px] text-white backdrop-blur">AI 生成</span>
            )}
            {viewMode === "image" && currentImage?.source_type === "concept_placeholder" && (
              <span className="rounded-full border border-amber-300/30 bg-amber-600/80 px-2.5 py-1 text-[11px] text-white backdrop-blur">概念占位图</span>
            )}
            {exhibit.model?.is_ai_reconstruction && (
              <span className="rounded-full border border-white/15 bg-black/40 px-2.5 py-1 text-[11px] text-white/65 backdrop-blur">AI 3D 推断</span>
            )}
          </div>

          {viewMode === "image" && images.length > 1 && (
            <>
              <button
                onClick={() => setImageIndex((value) => (value - 1 + images.length) % images.length)}
                className="absolute left-3 top-1/2 z-10 flex h-9 w-9 -translate-y-1/2 items-center justify-center rounded-full border border-white/10 bg-black/35 text-white backdrop-blur transition-colors hover:bg-black/60"
                aria-label="上一张"
              >
                <ChevronLeft size={17} />
              </button>
              <button
                onClick={() => setImageIndex((value) => (value + 1) % images.length)}
                className="absolute right-3 top-1/2 z-10 flex h-9 w-9 -translate-y-1/2 items-center justify-center rounded-full border border-white/10 bg-black/35 text-white backdrop-blur transition-colors hover:bg-black/60"
                aria-label="下一张"
              >
                <ChevronRight size={17} />
              </button>
            </>
          )}

          {viewMode === "image" && images.length > 1 && (
            <div className="absolute bottom-16 left-4 z-10 flex items-center gap-1.5 lg:bottom-4">
              {images.slice(0, 6).map((image, index) => (
                <button
                  key={image.id}
                  onClick={() => setImageIndex(index)}
                  aria-label={`第 ${index + 1} 张`}
                  className={clsx(
                    "h-10 w-10 overflow-hidden rounded-lg border-2 transition-all",
                    index === imageIndex ? "border-white opacity-100" : "border-white/25 opacity-60 hover:opacity-100",
                  )}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={assetUrl(image.file_url)} alt="" className="h-full w-full object-cover" />
                </button>
              ))}
              {images.length > 6 && <span className="rounded-full bg-black/45 px-2 py-1 text-[11px] text-white/60">+{images.length - 6}</span>}
            </div>
          )}

          <div className="absolute bottom-4 right-4 z-20 flex flex-wrap items-center justify-end gap-1.5">
            {viewMode === "model" && (
              <button
                onClick={() => { setModelViewLoading(true); setResetKey((value) => value + 1); }}
                className="flex h-8 items-center gap-1.5 rounded-full border border-white/10 bg-black/40 px-3 text-[11px] text-white/75 backdrop-blur transition-colors hover:bg-black/60"
              >
                <RotateCcw size={11} /> 复位
              </button>
            )}
            {viewMode === "image" && images.length > 1 && (
              <span className="rounded-full border border-white/10 bg-black/40 px-2.5 py-1 text-[11px] text-white/65 backdrop-blur">
                {imageIndex + 1} / {images.length}
              </span>
            )}
            <button
              onClick={() => setViewMode("image")}
              className={clsx("flex h-8 items-center gap-1.5 rounded-full px-3 text-[11px] backdrop-blur transition-colors", viewMode === "image" ? "bg-white text-ink" : "bg-black/40 text-white/70 hover:bg-black/60")}
            >
              <ImageIcon size={11} /> 图片
            </button>
            <button
              disabled={!modelAvailable && !images.length}
              onClick={() => {
                if (modelAvailable) {
                  setModelViewLoading(true);
                  setViewMode("model");
                } else {
                  setGenerateOpen((value) => !value);
                  setViewMode("image");
                }
              }}
              className={clsx("flex h-8 items-center gap-1.5 rounded-full px-3 text-[11px] backdrop-blur transition-colors disabled:cursor-not-allowed disabled:opacity-40", viewMode === "model" ? "bg-white text-ink" : modelAvailable ? "bg-black/40 text-white/70 hover:bg-black/60" : "bg-bronze/85 text-white hover:bg-bronze")}
              title={modelAvailable ? "查看 3D 模型" : tripoReady ? "从这件展品的图片生成推断性 3D 模型" : "接入 Tripo API 后才能使用图生 3D"}
            >
              {viewMode === "model" && modelViewLoading ? (
                <><Loader2 size={11} className="animate-spin" /> 正在加载中…</>
              ) : (
                <>{modelAvailable ? <Box size={11} /> : <Wand2 size={11} />} {modelAvailable ? "3D" : "生成 3D"}</>
              )}
            </button>
          </div>

          {generateOpen && !modelAvailable && (
            <div className="absolute bottom-16 left-4 right-4 z-30 rounded-2xl border border-white/15 bg-[#1c1813]/95 p-3 text-white shadow-2xl backdrop-blur-xl sm:left-auto sm:w-[340px]">
              <div className="flex items-start justify-between gap-3">
                <div>
                  <p className="flex items-center gap-1.5 text-[13px] font-medium text-white/85"><Wand2 size={12} /> 从图片生成 3D</p>
                  <p className="mt-1 text-[12px] leading-5 text-white/45">选择一张图片生成推断性模型，结果不是实物扫描。</p>
                </div>
                <button onClick={() => setGenerateOpen(false)} className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-white/45 hover:bg-white/10" aria-label="关闭 3D 生成面板"><X size={12} /></button>
              </div>
              <div className="mt-2.5 grid grid-cols-5 gap-1.5">
                {images.slice(0, 10).map((image) => (
                  <button
                    key={image.id}
                    onClick={() => setGenerateImageId(image.id)}
                    className={clsx("relative aspect-square overflow-hidden rounded-lg border-2", generateImageId === image.id ? "border-bronze" : "border-transparent opacity-65 hover:opacity-100")}
                    aria-label={`选择 ${image.original_name} 生成 3D`}
                  >
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={assetUrl(image.file_url)} alt="" className="h-full w-full object-cover" />
                  </button>
                ))}
              </div>
              {modelError && <p className="mt-2 rounded-lg bg-red-500/15 px-2 py-1.5 text-[11px] leading-4 text-red-200">{modelError}</p>}
              <button
                onClick={generateModel}
                disabled={generatingModel || !generateImageId || !tripoReady}
                title={tripoReady ? "用所选图片生成 3D 模型" : "配置 Tripo API 后可用"}
                className="mt-3 flex w-full items-center justify-center gap-1.5 rounded-full bg-paper px-3 py-2 text-[12px] font-medium text-ink transition-colors hover:bg-white disabled:opacity-50"
              >
                {generatingModel ? <Loader2 size={12} className="animate-spin" /> : <Sparkles size={12} />}
                {generatingModel ? "正在生成，约 1–3 分钟" : tripoReady ? "生成 3D 模型" : "接入 API 后可用"}
              </button>
              <p className="mt-2 flex items-start gap-1.5 text-[11px] leading-4 text-white/45">
                <Info size={12} className="mt-0.5 shrink-0" />
                <span>提示：尽量选择主体明确、背景简洁的展品图片；生成物为 AI 推断，仅供参考。</span>
              </p>
            </div>
          )}
        </section>

        <section className="flex min-h-0 flex-1 flex-col bg-[#f7f2e8] lg:w-[clamp(560px,40vw,760px)] lg:flex-none lg:border-l lg:border-black/[0.08]">
          <div className="flex flex-wrap items-center gap-2 border-b border-black/[0.08] px-5 py-3.5 pr-16 md:px-6 md:pr-16">
            <span className="text-[12px] text-ink/45">第 {exhibit.display_order + 1} 件展品</span>
            <span className="h-3 w-px bg-black/10" />
            <span className="text-[12px] text-ink/45">{hall.name}</span>

            {exhibit.cover?.is_ai_generated && <span className="badge bg-violet-500/10 text-violet-700">AI 图</span>}
          </div>

          <div className="min-h-0 flex-1 overflow-y-auto overscroll-contain">
            <div className="flex flex-col gap-3 px-6 pt-5 sm:flex-row sm:items-start sm:justify-between md:px-8 md:pt-7">
              <div className="min-w-0">
                <p className="text-[12px] text-ink/40">展签</p>
                <h2 className="display mt-1 text-[28px] leading-tight sm:text-[32px] md:text-[36px]">{exhibit.title}</h2>
              </div>
              <div className="flex shrink-0 flex-row items-center gap-1.5 sm:mt-2 sm:flex-col sm:items-end">
                {modelAvailable ? (
                  <span className="badge bg-bronze/10 text-bronzeDark"><Box size={10} /> {exhibit.model?.is_ai_reconstruction ? "Tripo 推断重建" : "3D 模型"}</span>
                ) : (
                  <span className="badge bg-black/[0.05] text-ink/40"><ImageIcon size={10} /> 图片展示</span>
                )}

              </div>
            </div>


            <div className="sticky top-0 z-20 mt-4 flex items-center gap-1 border-b border-black/[0.08] bg-[#f7f2e8]/95 px-5 backdrop-blur md:px-7">
              {pages.map((item, index) => {
                const Icon = item.icon;
                return (
                  <button
                    key={item.key}
                    onClick={() => {
                      setSourcesOpen(false);
                      setPage(index);
                    }}
                    className={clsx(
                      "flex items-center gap-1.5 border-b-2 px-3 py-2.5 text-[11px] transition-colors",
                      !sourcesOpen && page === index ? "border-ink text-ink" : "border-transparent text-ink/35 hover:text-ink/65",
                    )}
                  >
                    <Icon size={12} /> {item.label}
                  </button>
                );
              })}
              <button
                onClick={() => setSourcesOpen((value) => !value)}
                className={clsx(
                  "ml-auto flex items-center gap-1.5 border-b-2 px-3 py-2.5 text-[12px] transition-colors",
                  sourcesOpen ? "border-ink text-ink" : "border-transparent text-ink/35 hover:text-ink/65",
                )}
              >
                <BookOpen size={12} /> 参考资料
              </button>
            </div>

            <div className="px-6 py-5 md:px-8">
              {!sourcesOpen ? (
                <div className="space-y-3">
                  {paragraphs(activePage.text).map((paragraph, index) => (
                    <p key={index} className="text-[14px] leading-[2] text-ink/68">{paragraph}</p>
                  ))}
                </div>
              ) : (
                <div className="space-y-4">
                  <div className="flex justify-end">
                    <button onClick={() => setSourcesOpen(false)} className="text-[12px] text-ink/40 hover:text-ink">返回文案</button>
                  </div>
                  <div>
                    <p className="mb-3 flex items-center gap-1.5 text-[12px] tracking-[0.08em] text-ink/35"><Info size={12} /> 素材来源</p>
                    <div className="space-y-2">
                      {officialSources.length ? officialSources.map((source) => <SourceCard key={source.id} source={source} />) : (
                        <p className="rounded-2xl border border-dashed border-black/10 p-4 text-[12px] leading-6 text-ink/40">暂无其他外部资料来源。</p>
                      )}
                      {exhibit.cover?.attribution && (
                        <p className="rounded-2xl bg-black/[0.025] p-3 text-[12px] leading-5 text-ink/40">图片署名：{exhibit.cover.attribution}<br />权利说明：{exhibit.cover.license || "—"}</p>
                      )}
                      {exhibit.model?.attribution && (
                        <p className="rounded-2xl bg-black/[0.025] p-3 text-[12px] leading-5 text-ink/40">模型署名：{exhibit.model.attribution}<br />权利说明：{exhibit.model.license || "—"}</p>
                      )}
                      {exhibit.images.some((image) => image.source_type !== "user_upload") && (
                        <div className="space-y-1.5 rounded-2xl border border-black/[0.06] bg-white/45 p-3">
                          <p className="text-[11px] tracking-[0.08em] text-ink/35">图片素材来源</p>
                          {exhibit.images
                            .filter((image) => image.source_type !== "user_upload")
                            .slice(0, 6)
                            .map((image) => (
                              <p key={image.id} className="text-[11px] leading-4 text-ink/40">
                                <span className="text-ink/60">{imageSourceName(image.source_type)}</span>
                                {image.attribution ? ` · ${image.attribution}` : ""}
                                {image.license ? ` · ${image.license}` : ""}
                              </p>
                            ))}
                        </div>
                      )}
                    </div>
                  </div>
                  <div>
                    <p className="mb-3 flex items-center gap-1.5 text-[12px] tracking-[0.08em] text-ink/35"><Globe2 size={12} /> 参考资料</p>
                    {webSources.length ? (
                      <div className="space-y-2">
                        {webSources.map((source) => <SourceCard key={source.id} source={source} web />)}
                      </div>
                    ) : (
                      <p className="rounded-2xl border border-dashed border-black/10 p-4 text-[12px] leading-6 text-ink/40">
                        暂无参考资料
                      </p>
                    )}
                  </div>
                </div>
              )}
            </div>
          </div>

          <div className="flex shrink-0 items-center justify-between border-t border-black/[0.08] bg-[#f7f2e8] px-5 py-3.5 md:px-6">
            <button
              disabled={!sourcesOpen && page === 0}
              onClick={() => {
                setSourcesOpen(false);
                setPage((value) => Math.max(0, value - 1));
              }}
              className="btn-ghost !px-2 disabled:opacity-25"
            >
              <ChevronLeft size={15} /> 上一页
            </button>
            <div className="flex items-center gap-1.5">
              {pages.map((item, index) => (
                <button
                  key={item.key}
                  onClick={() => {
                    setSourcesOpen(false);
                    setPage(index);
                  }}
                  className={clsx("h-1.5 rounded-full transition-all", !sourcesOpen && page === index ? "w-5 bg-ink" : "w-1.5 bg-black/15")}
                  aria-label={`跳到${item.label}`}
                />
              ))}
            </div>
            <button
              disabled={!sourcesOpen && page === pages.length - 1}
              onClick={() => {
                setSourcesOpen(false);
                setPage((value) => Math.min(pages.length - 1, value + 1));
              }}
              className="btn-ghost !px-2 disabled:opacity-25"
            >
              下一页 <ChevronRight size={15} />
            </button>
          </div>
        </section>

        <button
          onClick={onClose}
          className="absolute right-4 top-3 z-40 flex h-10 w-10 items-center justify-center rounded-full border border-white/15 bg-black/45 text-white/85 shadow-lg backdrop-blur-xl transition-colors hover:bg-black/70 hover:text-white lg:border-black/10 lg:bg-white/85 lg:text-ink lg:shadow-[0_8px_30px_rgba(34,27,20,0.12)] lg:hover:bg-white"
          aria-label="关闭"
        >
          <X size={18} />
        </button>
      </aside>
    </div>
  );
}

function SourceCard({ source, web = false }: { source: SourceItem; web?: boolean }) {
  return (
    <div className={clsx("rounded-2xl border p-3.5", web ? "border-sky-200/50 bg-sky-50/40" : "border-black/[0.06] bg-white/45")}>
      <div className="flex items-start justify-between gap-3">
        <p className="text-[11px] font-medium leading-5">{source.title || "未命名来源"}</p>
        {source.url && <a href={source.url} target="_blank" rel="noreferrer" className="shrink-0 text-ink/35 hover:text-ink"><ExternalLink size={13} /></a>}
      </div>
      <p className="mt-1 text-[11px] text-ink/35">
        {source.institution || (source.source_type === "web_search" ? "公开网页" : source.source_type === "user_upload" ? "用户上传素材" : "素材来源")}
      </p>
      {source.excerpt && (
        <p className="mt-1.5 line-clamp-3 text-[11px] leading-4 text-ink/40">{source.excerpt.replace(/\s+/g, " ").slice(0, 220)}</p>
      )}
    </div>
  );
}
