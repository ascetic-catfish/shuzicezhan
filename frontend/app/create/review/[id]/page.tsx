"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { useCallback, useEffect, useMemo, useState } from "react";
import clsx from "clsx";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Box,
  ChevronRight,
  Loader2,
  Pencil,
  RefreshCw,
} from "lucide-react";
import FlowSteps from "@/components/create/FlowSteps";
import ExhibitReviewDrawer from "@/components/create/ExhibitReviewDrawer";
import ModelPoolSection from "@/components/create/ModelPoolSection";
import Toast, { type ToastState } from "@/components/Toast";
import { AiBadge } from "@/components/Badges";
import { api, assetUrl, getAppConfig } from "@/lib/api";
import { MISSING_PLACEHOLDER, isDisplayableImage } from "@/lib/media";
import type { AppConfig, Exhibition, Exhibit, ProviderStatus } from "@/lib/types";

function coverOf(exhibit: Exhibit): string {
  const cover = [exhibit.cover, ...exhibit.images].find(isDisplayableImage);
  return cover ? assetUrl(cover.file_url) : MISSING_PLACEHOLDER;
}

export default function ReviewPage() {
  const params = useParams<{ id: string }>();
  const router = useRouter();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [providers, setProviders] = useState<ProviderStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [toast, setToast] = useState<ToastState | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [drawerInitialTab, setDrawerInitialTab] = useState<"text" | "model">("text");
  const [confirming, setConfirming] = useState(false);

  const load = useCallback(async () => {
    const data = await api.getExhibition(params.id);
    setExhibition(data);
    return data;
  }, [params.id]);

  useEffect(() => {
    let alive = true;
    (async () => {
      try {
        const [data, appConfig] = await Promise.all([api.getExhibition(params.id), getAppConfig()]);
        if (!alive) return;
        setExhibition(data);
        setConfig(appConfig);
        setLoading(false);
        api.providers().then((status) => { if (alive) setProviders(status); }).catch(() => null);
        if (data.status === "analyzing") {
          const tasks = await api.tasks(params.id);
          const active = tasks.find((task) => task.status === "running" || task.status === "queued");
          if (active) {
            let latest = active;
            for (let attempt = 0; attempt < 400; attempt += 1) {
              await new Promise((resolve) => window.setTimeout(resolve, 900));
              latest = await api.task(active.id);
              if (["succeeded", "failed", "needs_user_action", "skipped"].includes(latest.status)) break;
            }
            if (alive) {
              const fresh = await api.getExhibition(params.id);
              setExhibition(fresh);
            }
          }
        }
      } catch (err) {
        if (alive) {
          setError(err instanceof Error ? err.message : "无法读取展览");
          setLoading(false);
        }
      }
    })();
    return () => { alive = false; };
  }, [params.id]);

  const selected = useMemo(
    () => exhibition?.exhibits.find((item) => item.id === selectedId) || null,
    [exhibition, selectedId],
  );
  const imageCount = useMemo(
    () => (exhibition?.exhibits || []).reduce((sum, item) => sum + item.displayable.image_count, 0),
    [exhibition],
  );
  const modelCount = useMemo(
    () => (exhibition?.exhibits || []).filter((item) => item.displayable.has_model).length,
    [exhibition],
  );
  const missingMaterials = useMemo(
    () => (exhibition?.exhibits || []).filter((item) => !item.displayable.ok),
    [exhibition],
  );
  const ready = Boolean(exhibition?.exhibits.length) && missingMaterials.length === 0;
  const warnings = exhibition?.generation_notes.warnings || [];
  const tripoReady = Boolean(providers?.image_to_3d.configured || config?.models.tripo_ready);

  async function refresh() {
    try {
      await load();
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "刷新失败", type: "error" });
    }
  }

  async function goHall() {
    if (!exhibition) return;
    if (!exhibition.exhibits.length) {
      setToast({ message: "还没有展品，先添加展品再进入展厅。", type: "error" });
      return;
    }
    if (!ready) {
      const names = missingMaterials.slice(0, 3).map((item) => `「${item.title}」`).join("、");
      setToast({
        message: `每件展品至少需要一项展示素材。还有 ${missingMaterials.length} 件待补：${names}${missingMaterials.length > 3 ? " 等" : ""}`,
        type: "error",
      });
      const first = missingMaterials[0];
      document.getElementById(`exhibit-card-${first.id}`)?.scrollIntoView({ behavior: "smooth", block: "center" });
      return;
    }
    setConfirming(true);
    try {
      router.push(`/create/hall/${exhibition.id}`);
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "无法进入下一步", type: "error" });
      setConfirming(false);
    }
  }

  if (loading) {
    return (
      <div className="flex min-h-[70vh] flex-col items-center justify-center gap-3 text-ink/40">
        <Loader2 className="animate-spin text-bronze" />
        <p className="text-[13px]">加载中…</p>
      </div>
    );
  }

  if (error || !exhibition) {
    return (
      <main className="flex min-h-[70vh] flex-col items-center justify-center gap-4 px-5 text-center">
        <p className="display text-3xl">无法打开校对页</p>
        <p className="max-w-md text-sm text-ink/45">{error || "展览不存在"}</p>
        <Link href="/create" className="btn-primary"><ArrowLeft size={14} /> 返回创建</Link>
      </main>
    );
  }

  return (
    <main className="relative min-h-screen overflow-hidden pb-28 pt-8 md:pt-10">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[520px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-0 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-32 top-10 h-[380px] w-[380px] rounded-full bg-jade/10 blur-[120px]" />
      </div>

      <div className="relative mx-auto max-w-[1240px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href="/create" className="inline-flex items-center gap-2 text-[13px] text-ink/50 transition-colors hover:text-ink">
            <ArrowLeft size={14} /> 返回上一步
          </Link>
          <Link href={`/studio/${exhibition.id}`} className="text-[13px] text-ink/45 transition-colors hover:text-ink">
            进入工作台
          </Link>
        </div>

        <div className="mt-5 rounded-2xl border border-black/[0.06] bg-white/40 p-1.5">
          <FlowSteps current={2} exhibitionId={exhibition.id} compact />
        </div>

        <header className="mt-8 flex flex-col justify-between gap-6 lg:flex-row lg:items-end">
          <div className="max-w-[780px]">
            <h1 className="display text-[36px] leading-[1.14] md:text-[48px]">{exhibition.title}</h1>
            <p className="mt-3 text-[14px] text-ink/50">
              已识别 {exhibition.exhibits.length} 件展品 · {imageCount} 张图片 · {modelCount} 件 3D 模型
            </p>
            <div className="mt-3 flex flex-wrap items-center gap-2">
              <span className="badge bg-white/70 text-ink/55">{exhibition.theme || "未命名主题"}</span>
              <AiBadge mode={exhibition.ai_mode} />
            </div>
          </div>
          <div className="flex shrink-0 flex-wrap gap-2">
            <button type="button" onClick={refresh} className="btn-secondary"><RefreshCw size={14} /> 刷新</button>
          </div>
        </header>

        {warnings.length > 0 && (
          <details className="mt-5 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[12px] leading-5 text-amber-900/75">
            <summary className="flex cursor-pointer items-center gap-2 font-medium text-amber-900">
              <AlertTriangle size={13} /> {warnings.length} 条识别提示
            </summary>
            <ul className="mt-2 space-y-1.5 pl-4">
              {warnings.map((warning, index) => <li key={index} className="list-disc">{warning}</li>)}
            </ul>
          </details>
        )}

        <ModelPoolSection
          exhibition={exhibition}
          onRefresh={refresh}
          onToast={(message, type = "success") => setToast({ message, type })}
        />

        <div className="mt-6 grid gap-5 lg:grid-cols-2">
          {exhibition.exhibits.map((exhibit, index) => {
            const canDisplay = exhibit.displayable.ok;
            return (
              <article
                key={exhibit.id}
                id={`exhibit-card-${exhibit.id}`}
                className={clsx(
                  "group flex flex-col overflow-hidden rounded-[20px] border bg-white/60 transition-all duration-300 hover:-translate-y-0.5 hover:shadow-card",
                  canDisplay ? "border-black/[0.07]" : "border-amber-300/70",
                )}
              >
                <button type="button" onClick={() => { setDrawerInitialTab("text"); setSelectedId(exhibit.id); }} className="block w-full flex-1 text-left">
                  <div className="flex gap-4 p-4">
                    <div className="relative h-[132px] w-[108px] shrink-0 overflow-hidden rounded-[14px] bg-white">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={coverOf(exhibit)} alt={exhibit.title} className="h-full w-full bg-white object-contain transition-transform duration-500 group-hover:scale-[1.03]" />
                      <span className="absolute left-2 top-2 flex h-6 w-6 items-center justify-center rounded-full bg-black/50 text-[11px] text-white/90 backdrop-blur">
                        {String(index + 1).padStart(2, "0")}
                      </span>
                      {exhibit.displayable.has_model && (
                        <span className="absolute right-2 top-2 rounded-full bg-jade/90 px-2 py-0.5 text-[11px] text-white">3D</span>
                      )}
                      {!canDisplay && (
                        <span className="absolute inset-x-2 bottom-2 rounded bg-amber-500/90 px-1.5 py-1 text-center text-[11px] text-white">缺少素材</span>
                      )}
                    </div>
                    <div className="min-w-0 flex-1 py-0.5">
                      <div className="flex flex-wrap items-center gap-1.5">
                        {exhibit.category && (
                          <span className="rounded-full bg-black/[0.04] px-2 py-0.5 text-[11px] text-ink/45">{exhibit.category}</span>
                        )}
                        {!canDisplay && <span className="rounded-full bg-amber-500/10 px-2 py-0.5 text-[11px] text-amber-700">待补素材</span>}
                        {!exhibit.displayable.image_count && exhibit.displayable.has_model && (
                          <span className="rounded-full bg-jade/10 px-2 py-0.5 text-[11px] text-jade">仅 3D 模型</span>
                        )}
                      </div>
                      <h2 className="display mt-2 line-clamp-2 text-[21px] leading-snug">{exhibit.title}</h2>
                      <p className="mt-2 line-clamp-2 text-[13px] leading-6 text-ink/50">
                        {exhibit.introduction || "暂无概览"}
                      </p>
                    </div>
                  </div>
                </button>
                <div className="flex items-center justify-between gap-3 border-t border-black/[0.06] px-4 py-2.5">
                  <span className="text-[12px] text-ink/35">
                    {exhibit.displayable.image_count ? `${exhibit.displayable.image_count} 张图片` : "无图片素材"}
                  </span>
                  <div className="flex items-center gap-3">
                    <button
                      type="button"
                      onClick={() => {
                        setDrawerInitialTab("model");
                        setSelectedId(exhibit.id);
                      }}
                      className="inline-flex items-center gap-1 rounded-full px-2 py-1 text-[12px] text-ink/55 transition-colors hover:bg-black/[0.04] hover:text-ink"
                    >
                      <Box size={12} /> {exhibit.model ? "更换模型" : "关联模型"}
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setDrawerInitialTab("text");
                        setSelectedId(exhibit.id);
                      }}
                      className="inline-flex items-center gap-1 rounded-full px-2 py-1 text-[12px] font-medium text-ink/75 transition-colors hover:bg-black/[0.04] hover:text-ink"
                    >
                      <Pencil size={12} /> 查看与编辑 <ChevronRight size={13} />
                    </button>
                  </div>
                </div>
              </article>
            );
          })}
        </div>

        {!exhibition.exhibits.length && (
          <div className="mt-6 rounded-[22px] border border-dashed border-black/15 p-10 text-center">
            <p className="display text-2xl">还没有识别到展品</p>
            <p className="mt-2 text-[13px] text-ink/45">返回上一步补充图片或文字资料后重新识别。</p>
            <Link href="/create" className="btn-primary mt-5"><ArrowLeft size={14} /> 返回创建</Link>
          </div>
        )}

        {missingMaterials.length > 0 && (
          <div className="mt-6 flex flex-wrap items-center gap-2 rounded-2xl border border-amber-200/80 bg-amber-50/70 px-4 py-3 text-[12px] leading-5 text-amber-900">
            <AlertTriangle size={14} className="shrink-0" />
            <span>{missingMaterials.length} 件展品待补素材：</span>
            {missingMaterials.slice(0, 4).map((item) => (
              <button
                key={item.id}
                type="button"
                onClick={() => {
                  setDrawerInitialTab("text");
                  setSelectedId(item.id);
                }}
                className="rounded-full border border-amber-300/70 bg-white/60 px-2.5 py-0.5 text-[12px] text-amber-800 hover:bg-white"
              >
                {item.title}
              </button>
            ))}
            {missingMaterials.length > 4 && <span>等</span>}
            <span className="text-amber-900/60">补一张图片或一个 3D 模型即可</span>
          </div>
        )}
      </div>

      <div className="fixed inset-x-0 bottom-0 z-40 border-t border-black/[0.08] bg-paper/90 backdrop-blur-xl">
        <div className="mx-auto flex max-w-[1240px] items-center justify-between gap-3 px-5 py-3 md:px-8">
          <span className="hidden text-[13px] text-ink/45 sm:block">
            {ready
              ? `共 ${exhibition.exhibits.length} 件展品，资料已就绪`
              : `还有 ${missingMaterials.length} 件展品待补素材`}
          </span>
          <button type="button" onClick={goHall} disabled={confirming} className="btn-primary ml-auto !py-3">
            {confirming ? <Loader2 size={15} className="animate-spin" /> : <ArrowRight size={15} />}
            {confirming ? "正在进入…" : "确认展品，选择展厅"}
          </button>
        </div>
      </div>

      {selected && (
        <ExhibitReviewDrawer
          key={selected.id}
          exhibition={exhibition}
          exhibit={selected}
          tripoReady={tripoReady}
          webSearchReady={Boolean(providers?.web_search.ready)}
          initialTab={drawerInitialTab}
          onClose={() => setSelectedId(null)}
          onRefresh={refresh}
          onToast={(message, type = "success") => setToast({ message, type })}
        />
      )}
      <Toast toast={toast} onClose={() => setToast(null)} />
    </main>
  );
}
