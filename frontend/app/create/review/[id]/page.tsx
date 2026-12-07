"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { useCallback, useEffect, useMemo, useState } from "react";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Box,
  CheckCircle2,
  ChevronRight,
  FileText,
  Image as ImageIcon,
  Layers3,
  Loader2,
  Pencil,
  RefreshCw,
  Sparkles,
  Wand2,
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
        message: `每件展品至少一项可展示素材。还有 ${missingMaterials.length} 件缺少素材：${names}${missingMaterials.length > 3 ? " 等" : ""}`,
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
      setToast({ message: err instanceof Error ? err.message : "无法进入选馆与规划", type: "error" });
      setConfirming(false);
    }
  }

  if (loading) {
    return (
      <div className="flex min-h-[70vh] flex-col items-center justify-center gap-4 text-ink/40">
        <Loader2 className="animate-spin text-bronze" />
        <p className="text-[11px] tracking-[0.16em]">正在读取展品识别结果</p>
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
    <main className="relative min-h-screen overflow-hidden pb-28 pt-8 md:pt-11">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[560px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-0 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-32 top-10 h-[380px] w-[380px] rounded-full bg-jade/10 blur-[120px]" />
      </div>

      <div className="relative mx-auto max-w-[1260px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href="/create" className="inline-flex items-center gap-2 text-[12px] text-ink/45 hover:text-ink">
            <ArrowLeft size={14} /> 返回主题与素材
          </Link>
          <div className="flex items-center gap-2 text-[10px] text-ink/30">
            <Layers3 size={12} /> {exhibition.theme || "未命名主题"}
            <span className="text-ink/15">/</span>
            <Link href={`/studio/${exhibition.id}`} className="hover:text-ink/60">高级工作台</Link>
          </div>
        </div>

        <div className="mt-5 rounded-[22px] border border-black/[0.06] bg-white/35 p-3">
          <FlowSteps current={2} exhibitionId={exhibition.id} compact />
        </div>

        <header className="mt-7 flex flex-col justify-between gap-6 lg:flex-row lg:items-end">
          <div className="max-w-[780px]">
            <p className="eyebrow mb-3">Step 02 · Review</p>
            <h1 className="display text-[38px] leading-[1.08] md:text-[54px]">{exhibition.title}</h1>
            <p className="mt-3 max-w-[700px] text-sm leading-7 text-ink/50">
              系统从你上传的资料中识别出 <strong className="font-medium text-ink/75">{exhibition.exhibits.length} 件展品</strong>。
              点开任意展品即可查看图片素材集、编辑概览与介绍，也可以上传图片、让 AI 生成、联网挑选 9 张候选图，或补充 3D 模型。
              还可以在下方模型库批量上传 3D 模型并手动关联到展品。
            </p>
            <div className="mt-4 flex flex-wrap items-center gap-2">
              <span className="badge bg-ink text-paper"><Sparkles size={11} /> 识别 {exhibition.exhibits.length} 件</span>
              <span className="badge bg-white/60 text-ink/55"><ImageIcon size={11} /> {imageCount} 张可展示图片</span>
              <span className="badge bg-white/60 text-ink/55"><Box size={11} /> {modelCount} 件有 3D 模型</span>
              <AiBadge mode={exhibition.ai_mode} label={exhibition.ai_mode === "live" ? "真实模型识别" : "模拟识别"} />
            </div>
          </div>
          <div className="flex shrink-0 flex-wrap gap-2">
            <button type="button" onClick={refresh} className="btn-secondary"><RefreshCw size={14} /> 刷新</button>
          </div>
        </header>

        {warnings.length > 0 && (
          <details className="mt-4 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[10px] leading-5 text-amber-900/75">
            <summary className="flex cursor-pointer items-center gap-2 text-[10px] font-medium text-amber-900">
              <AlertTriangle size={12} /> {warnings.length} 条识别提示（点击展开）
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
                className={`group relative overflow-hidden rounded-[24px] border bg-white/55 transition-all duration-300 hover:-translate-y-0.5 hover:border-black/15 hover:shadow-soft ${
                  canDisplay ? "border-black/[0.07]" : "border-amber-300/70"
                }`}
              >
                <button type="button" onClick={() => { setDrawerInitialTab("text"); setSelectedId(exhibit.id); }} className="block w-full text-left">
                  <div className="flex gap-4 p-4 md:p-5">
                    <div className="relative h-[132px] w-[110px] shrink-0 overflow-hidden rounded-2xl bg-white md:h-[150px] md:w-[128px]">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={coverOf(exhibit)} alt={exhibit.title} className="h-full w-full bg-white object-contain transition-transform duration-500 group-hover:scale-[1.03]" />
                      <span className="absolute left-2 top-2 flex h-6 w-6 items-center justify-center rounded-full bg-black/55 text-[9px] text-white/85 backdrop-blur">
                        {String(index + 1).padStart(2, "0")}
                      </span>
                      {exhibit.displayable.has_model && (
                        <span className="absolute right-2 top-2 rounded-full bg-jade/90 px-2 py-0.5 text-[8px] text-white">3D</span>
                      )}
                      {!canDisplay && (
                        <span className="absolute inset-x-2 bottom-2 rounded bg-amber-500/90 px-1.5 py-1 text-center text-[8px] text-white">缺少图片素材</span>
                      )}
                    </div>
                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span className="rounded-full bg-black/[0.04] px-2 py-0.5 text-[8px] text-ink/40">
                          {exhibit.displayable.image_count} 图
                        </span>
                        {!canDisplay && <span className="rounded-full bg-amber-500/10 px-2 py-0.5 text-[8px] text-amber-700">待补素材</span>}
                        {!exhibit.displayable.image_count && exhibit.displayable.has_model && (
                          <span className="rounded-full bg-jade/10 px-2 py-0.5 text-[8px] text-jade">仅 3D 模型</span>
                        )}
                      </div>
                      <h2 className="display mt-2 line-clamp-2 text-[22px] leading-tight">{exhibit.title}</h2>
                      <p className="mt-2 line-clamp-2 text-[11px] leading-6 text-ink/50">
                        {exhibit.introduction || "概览尚待补充。"}
                      </p>
                      <div className="mt-2.5 flex items-center gap-2 text-[9px] text-ink/30">
                        <FileText size={10} />
                        {exhibit.detailed_description
                          ? `${exhibit.has_user_text ? "介绍来自你的文字资料" : "介绍已补充"} · ${exhibit.detailed_description.length} 字`
                          : "未上传文字资料，介绍留白"}
                      </div>
                    </div>
                  </div>
                </button>
                <div className="flex items-center justify-end gap-3 border-t border-black/[0.06] px-4 py-2.5 md:px-5">
                  <button
                    type="button"
                    onClick={() => {
                      setDrawerInitialTab("model");
                      setSelectedId(exhibit.id);
                    }}
                    className="inline-flex items-center gap-1 text-[10px] text-ink/55 transition-colors hover:text-ink"
                  >
                    <Box size={11} /> {exhibit.model ? "更换模型" : "关联模型"}
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setDrawerInitialTab("text");
                      setSelectedId(exhibit.id);
                    }}
                    className="inline-flex items-center gap-1 text-[10px] text-ink/55 transition-colors hover:text-ink"
                  >
                    <Pencil size={11} /> 查看与编辑 <ChevronRight size={12} />
                  </button>
                </div>
              </article>
            );
          })}
        </div>

        {!exhibition.exhibits.length && (
          <div className="mt-6 rounded-[24px] border border-dashed border-black/15 p-10 text-center">
            <p className="display text-2xl">还没有识别到展品</p>
            <p className="mt-2 text-[11px] text-ink/40">返回第一步补充图片或文字资料后重新识别。</p>
            <Link href="/create" className="btn-primary mt-4"><ArrowLeft size={14} /> 返回创建</Link>
          </div>
        )}

        <div className="mt-6 flex flex-wrap items-center justify-between gap-3 rounded-[22px] border border-black/[0.06] bg-white/35 px-4 py-3">
          <div className="flex min-w-0 flex-wrap items-center gap-2 text-[10px] leading-5 text-ink/40">
            {ready ? <CheckCircle2 size={14} className="text-jade" /> : <AlertTriangle size={14} className="text-amber-600" />}
            {ready ? (
              <span>每件展品都有可展示素材，可以进入第 3 步选择展厅。</span>
            ) : (
              <span className="flex flex-wrap items-center gap-1.5">
                <span>每件展品至少一项可展示素材。还有 {missingMaterials.length} 件待补：</span>
                {missingMaterials.slice(0, 4).map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      setDrawerInitialTab("text");
                      setSelectedId(item.id);
                    }}
                    className="rounded-full border border-amber-300/70 bg-amber-50 px-2 py-0.5 text-[9px] text-amber-800 hover:bg-amber-100"
                  >
                    {item.title}
                  </button>
                ))}
                {missingMaterials.length > 4 && <span>等</span>}
              </span>
            )}
          </div>
          <span className="text-[9px] text-ink/25">图片或 3D 模型任一项即可；点开展品可上传、AI 生成或联网选图</span>
        </div>
      </div>

      <div className="fixed inset-x-0 bottom-0 z-40 border-t border-black/[0.08] bg-[#f4efe5]/90 backdrop-blur-xl">
        <div className="mx-auto flex max-w-[1260px] items-center justify-between gap-3 px-5 py-3 md:px-8">
          <div className="hidden min-w-0 items-center gap-2 text-[10px] text-ink/40 sm:flex">
            <Wand2 size={13} className="shrink-0 text-bronze" />
            <span className="truncate">确认后进入展厅选择；已编辑的文字和素材会立即保存。</span>
          </div>
          <button type="button" onClick={goHall} disabled={confirming} className="btn-primary ml-auto !py-3">
            {confirming ? <Loader2 size={15} className="animate-spin" /> : <ArrowRight size={15} />}
            {confirming ? "正在进入…" : "确认展品，去选馆与规划"}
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
