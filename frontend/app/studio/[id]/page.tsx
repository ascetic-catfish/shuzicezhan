"use client";

import Link from "next/link";
import { useParams, useSearchParams } from "next/navigation";
import { Suspense, useCallback, useEffect, useMemo, useState } from "react";
import clsx from "clsx";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Box,
  CheckCircle2,
  Download,
  FileText,
  Globe2,
  Images,
  Loader2,
  Move3d,
  Play,
  RotateCcw,
  Sparkles,
  Trash2,
  Upload,
} from "lucide-react";
import { AiBadge, StatusBadge } from "@/components/Badges";
import ExhibitMiniCard from "@/components/ExhibitMiniCard";
import ExhibitReviewDrawer from "@/components/create/ExhibitReviewDrawer";
import Toast, { type ToastState } from "@/components/Toast";
import { api, assetUrl, getAppConfig } from "@/lib/api";
import { formatBytes, formatDate } from "@/lib/format";
import { HALLS, hallInfo } from "@/lib/halls";
import type { Exhibition, RoomStyle } from "@/lib/types";

function StudioContent() {
  const params = useParams<{ id: string }>();
  const search = useSearchParams();
  const id = params.id;
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [style, setStyle] = useState<RoomStyle>("museum");
  const [toast, setToast] = useState<ToastState | null>(
    search.get("welcome") ? { message: "展览项目已创建，策展引擎正在工作。" } : null,
  );
  const [selectedExhibitId, setSelectedExhibitId] = useState<string | null>(null);
  const [tripoReady, setTripoReady] = useState(false);
  const [webSearchReady, setWebSearchReady] = useState<boolean | undefined>(undefined);

  const load = useCallback(async () => {
    try {
      const data = await api.getExhibition(id);
      setExhibition(data);
      setStyle(data.room_style);
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "无法读取展览", type: "error" });
    } finally {
      setLoading(false);
    }
  }, [id]);

  useEffect(() => {
    load();
  }, [load]);

  useEffect(() => {
    let alive = true;
    (async () => {
      const [config, providers] = await Promise.all([
        getAppConfig().catch(() => null),
        api.providers().catch(() => null),
      ]);
      if (!alive) return;
      setTripoReady(Boolean(providers?.image_to_3d.configured || config?.models.tripo_ready));
      if (providers) setWebSearchReady(Boolean(providers.web_search.ready));
    })();
    return () => {
      alive = false;
    };
  }, []);

  const selectedExhibit = useMemo(
    () => exhibition?.exhibits.find((item) => item.id === selectedExhibitId) || null,
    [exhibition, selectedExhibitId],
  );

  const latestTask = exhibition?.tasks?.[0];
  const taskActive = latestTask?.status === "queued" || latestTask?.status === "running" || exhibition?.status === "analyzing";

  useEffect(() => {
    if (!taskActive) return;
    const timer = window.setInterval(load, 1800);
    return () => window.clearInterval(timer);
  }, [taskActive, load]);

  const notes = exhibition?.generation_notes;
  const warnings = notes?.warnings || [];
  const uploadErrors = notes?.upload_errors || [];
  const hall = hallInfo(style);
  const sourceCount = exhibition?.sources?.length || 0;
  const imageCount = exhibition?.assets.filter((asset) => asset.asset_type === "image").length || 0;
  const modelCount = exhibition?.assets.filter((asset) => asset.asset_type === "model").length || 0;

  const curated = useMemo(() => (exhibition?.exhibits.length || 0) > 0, [exhibition]);


  async function retry() {
    if (!latestTask) return;
    setBusy(true);
    try {
      await api.retryTask(latestTask.id);
      setToast({ message: "已重试生成任务" });
      await load();
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "重试失败", type: "error" });
    } finally {
      setBusy(false);
    }
  }

  async function removeAsset(assetId: string, name: string) {
    if (!window.confirm(`确定删除素材「${name}」吗？文件会从素材库删除，无法恢复。`)) return;
    try {
      await api.deleteAsset(assetId);
      setToast({ message: "素材已删除" });
      await load();
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "删除失败", type: "error" });
    }
  }

  async function applyStyle(next: RoomStyle) {
    setStyle(next);
    setBusy(true);
    try {
      await api.changeStyle(id, next);
      setToast({ message: `展厅已切换为「${hallInfo(next).name}」` });
      await load();
    } catch (err) {
      setStyle(exhibition?.room_style || "museum");
      setToast({ message: err instanceof Error ? err.message : "切换失败", type: "error" });
    } finally {
      setBusy(false);
    }
  }

  async function exportJson() {
    try {
      const payload = await api.exportExhibition(id);
      const blob = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
      const url = URL.createObjectURL(blob);
      const anchor = document.createElement("a");
      anchor.href = url;
      anchor.download = `${exhibition?.title || "exhibition"}.dcp.json`;
      anchor.click();
      URL.revokeObjectURL(url);
      setToast({ message: "展览已导出，可用于备份或迁移" });
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "导出失败", type: "error" });
    }
  }

  if (loading) {
    return <main className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></main>;
  }
  if (!exhibition) {
    return (
      <main className="mx-auto max-w-xl px-5 py-24 text-center">
        <h1 className="display text-3xl">找不到这场展览</h1>
        <Link href="/projects" className="btn-primary mt-6">返回项目列表</Link>
      </main>
    );
  }

  return (
    <main className="pb-24">
      <section className="relative overflow-hidden border-b border-black/[0.07] bg-[#ebe4d7] px-5 pb-10 pt-8 md:px-8">
        {exhibition.cover?.file_available && (
          <>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={assetUrl(exhibition.cover.file_url)} alt="" className="absolute inset-0 h-full w-full object-cover opacity-20 blur-2xl" />
            <div className="absolute inset-0 bg-gradient-to-r from-[#ebe4d7] via-[#ebe4d7]/90 to-[#ebe4d7]/55" />
          </>
        )}
        <div className="relative mx-auto max-w-[1280px]">
          <div className="flex flex-wrap items-center gap-2 text-[11px] text-ink/40">
            <Link href="/projects" className="inline-flex items-center gap-1 hover:text-ink"><ArrowLeft size={12} /> 我的展览</Link>
            <span>/</span><span className="text-ink/60">{exhibition.title}</span>
          </div>
          <div className="mt-7 flex flex-col justify-between gap-6 md:flex-row md:items-end">
            <div className="max-w-3xl">
              <div className="mb-4 flex flex-wrap items-center gap-2">
                <StatusBadge status={exhibition.status} />
                <AiBadge mode={exhibition.ai_mode} />
                <span className="badge border border-black/[0.06] bg-white/45 text-ink/55">
                  <span className="h-1.5 w-1.5 rounded-full" style={{ backgroundColor: hall.colors.accent }} /> {hall.name}
                </span>
              </div>
              <h1 className="display text-[42px] leading-[1.08] md:text-[58px]">{exhibition.title}</h1>
              <p className="mt-4 max-w-2xl text-sm leading-7 text-ink/50">{exhibition.summary || exhibition.description || "策展引擎正在组织这场展览。"}</p>
            </div>
            <div className="flex flex-wrap gap-2">
              <button onClick={exportJson} className="btn-secondary"><Download size={14} /> 导出</button>
              <Link href={`/studio/${id}/curation`} className="btn-secondary"><FileText size={14} /> 策展结果</Link>
              <Link href={`/exhibitions/${id}/view`} className={clsx("btn-primary", !curated && "pointer-events-none opacity-40")}>
                <Play size={15} /> 展览与 Godot 交接
              </Link>
            </div>
          </div>
        </div>
      </section>

      <div className="mx-auto max-w-[1280px] px-5 md:px-8">
        {taskActive && latestTask && (
          <section className="mt-7 overflow-hidden rounded-[24px] bg-ink p-6 text-paper shadow-soft md:p-7">
            <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
              <div className="flex items-center gap-4">
                <span className="flex h-11 w-11 items-center justify-center rounded-full bg-white/10"><Loader2 size={19} className="animate-spin text-bronze" /></span>
                <div>
                  <p className="text-[10px] uppercase tracking-[0.2em] text-white/35">Curating in progress</p>
                  <p className="mt-1 text-[15px]">{latestTask.stage || "正在生成展览"}</p>
                </div>
              </div>
              <span className="display text-3xl text-white/75">{latestTask.progress || 0}<span className="text-sm text-white/30">%</span></span>
            </div>
            <div className="mt-5 h-1 overflow-hidden rounded-full bg-white/10">
              <div className="h-full rounded-full bg-bronze transition-all duration-700" style={{ width: `${latestTask.progress || 3}%` }} />
            </div>
            <p className="mt-3 text-[10px] text-white/35">{latestTask.message || "素材解析 → 展品整理 → 文本生成 → 3D 推断"}</p>
          </section>
        )}

        {latestTask?.status === "failed" && (
          <section className="mt-7 flex flex-col justify-between gap-4 rounded-[24px] border border-red-200 bg-red-50/80 p-5 sm:flex-row sm:items-center">
            <div className="flex gap-3">
              <AlertTriangle size={18} className="mt-0.5 shrink-0 text-red-600" />
              <div>
                <p className="text-sm font-medium text-red-800">策展任务失败</p>
                <p className="mt-1 text-[11px] leading-5 text-red-700/70">{latestTask.error || "未知错误"}</p>
              </div>
            </div>
            <button onClick={retry} disabled={busy} className="btn-secondary shrink-0"><RotateCcw size={14} /> 重试任务</button>
          </section>
        )}

        <section className="mt-7 grid grid-cols-2 gap-3 md:grid-cols-4">
          {[
            {
              label: notes?.target_mode === "auto" ? "自动识别展品" : "目标 / 实际",
              value:
                notes?.target_mode === "auto"
                  ? exhibition.exhibits.length
                  : `${notes?.target_exhibit_count || exhibition.target_exhibit_count} / ${exhibition.exhibits.length}`,
              icon: Box,
              href: null,
            },
            { label: "图片素材", value: imageCount, icon: Images, href: null },
            { label: "3D 模型", value: modelCount, icon: Move3d, href: null },
            { label: "来源记录", value: sourceCount, icon: Globe2, href: null },
          ].map((item) => (
            <div key={item.label} className="paper-card flex items-center justify-between p-5">
              <div>
                <p className="text-[10px] uppercase tracking-[0.16em] text-ink/35">{item.label}</p>
                <p className="display mt-1 text-3xl">{item.value}</p>
              </div>
              <item.icon size={20} strokeWidth={1.3} className="text-ink/20" />
            </div>
          ))}
        </section>

        {warnings.length > 0 && (
          <section className="mt-5 rounded-[22px] border border-amber-200/80 bg-amber-50/60 p-5">
            <div className="flex items-center gap-2 text-[12px] font-medium text-amber-900"><AlertTriangle size={15} /> 策展提示</div>
            <ul className="mt-2 space-y-1.5 pl-6 text-[11px] leading-5 text-amber-900/65">
              {warnings.map((warning, index) => <li key={index} className="list-disc">{warning}</li>)}
            </ul>
          </section>
        )}

        {uploadErrors.length > 0 && (
          <section className="mt-5 rounded-[22px] border border-red-200/80 bg-red-50/60 p-5">
            <div className="flex items-center gap-2 text-[12px] font-medium text-red-800"><AlertTriangle size={15} /> 上传失败的素材</div>
            <p className="mt-1 text-[10px] text-red-700/55">以下文件没有进入素材库，可重新上传；其余素材与策展结果不受影响。</p>
            <ul className="mt-2 space-y-1.5 pl-6 text-[11px] leading-5 text-red-900/65">
              {uploadErrors.map((item, index) => <li key={index} className="list-disc"><strong className="font-medium">{item.file}</strong> · {item.error}</li>)}
            </ul>
          </section>
        )}

        <div className="mt-9 grid items-start gap-7 lg:grid-cols-[1fr_330px]">
          <div>
            <div className="mb-4 flex items-center justify-between">
              <div>
                <p className="eyebrow mb-2">Exhibits</p>
                <h2 className="display text-[30px]">展品清单</h2>
              </div>
              <span className="text-[11px] text-ink/35">{exhibition.exhibits.length} 件 · 点击编辑</span>
            </div>
            {exhibition.exhibits.length ? (
              <div className="grid gap-3 md:grid-cols-2">
                {exhibition.exhibits.map((exhibit) => (
                  <ExhibitMiniCard
                    key={exhibit.id}
                    exhibit={exhibit}
                    exhibitionId={id}
                    onOpen={setSelectedExhibitId}
                  />
                ))}
              </div>
            ) : (
              <div className="rounded-[24px] border border-dashed border-black/15 py-14 text-center">
                <Sparkles size={26} className="mx-auto text-ink/20" />
                <p className="mt-3 text-sm text-ink/45">还没有展品。运行策展任务后，这里会出现展品清单。</p>
              </div>
            )}

            <div className="mt-9">
              <div className="mb-4 flex items-end justify-between">
                <div>
                  <p className="eyebrow mb-2">Material Library</p>
                  <h2 className="display text-[30px]">素材库</h2>
                </div>
                <Link href="/create" className="text-[11px] text-ink/40 hover:text-ink">上传新素材 <Upload size={11} className="inline" /></Link>
              </div>
              {exhibition.assets.length ? (
                <div className="grid grid-cols-3 gap-2 sm:grid-cols-4 md:grid-cols-5">
                  {exhibition.assets.map((asset) => (
                    <div key={asset.id} className="group relative aspect-square overflow-hidden rounded-[16px] border border-black/[0.07] bg-white/40">
                      {asset.asset_type === "image" && asset.file_available ? (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img src={assetUrl(asset.file_url)} alt={asset.original_name} className="h-full w-full object-cover" />
                      ) : (
                        <div className="flex h-full flex-col items-center justify-center gap-2 text-ink/30">
                          {asset.asset_type === "model" ? <Box size={22} /> : <FileText size={22} />}
                          <span className="text-[9px] uppercase">{asset.asset_type}</span>
                        </div>
                      )}
                      <div className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/65 to-transparent px-2 pb-2 pt-5">
                        <p className="truncate text-[9px] text-white/85">{asset.original_name}</p>
                        <p className="text-[8px] text-white/45">{formatBytes(asset.size_bytes)}</p>
                      </div>
                      {(asset.is_ai_generated || asset.is_ai_reconstruction || asset.source_type === "concept_placeholder") && (
                        <span className="absolute left-1.5 top-1.5 rounded-full bg-black/60 px-1.5 py-0.5 text-[8px] text-white">
                          {asset.is_ai_reconstruction ? "3D 推断" : asset.is_ai_generated ? "AI" : "概念"}
                        </span>
                      )}
                      <button
                        type="button"
                        onClick={() => removeAsset(asset.id, asset.original_name)}
                        className="absolute right-1.5 top-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-black/55 text-white/80 opacity-0 backdrop-blur transition-opacity hover:bg-red-600/80 hover:text-white group-hover:opacity-100"
                        aria-label={`删除 ${asset.original_name}`}
                      >
                        <Trash2 size={12} />
                      </button>
                    </div>
                  ))}
                </div>
              ) : (
                <p className="rounded-2xl border border-dashed border-black/10 p-6 text-center text-[11px] text-ink/35">暂无素材</p>
              )}
            </div>
          </div>

          <aside className="space-y-4 lg:sticky lg:top-24">
            <div className="paper-card p-5">
              <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">Quick Actions</p>
              <div className="mt-4 space-y-2">
                <Link href={`/exhibitions/${id}/view`} className={clsx("btn-primary w-full !justify-between", !curated && "pointer-events-none opacity-40")}>
                  展览与 Godot 交接 <ArrowRight size={14} />
                </Link>
                <Link href={`/studio/${id}/curation`} className="btn-secondary w-full !justify-between">查看策展文本 <ArrowRight size={14} /></Link>
              </div>
            </div>

            <div className="paper-card overflow-hidden">
              <div className="relative aspect-[16/9] overflow-hidden bg-porcelain">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={hall.hero} alt={`${hall.name}展厅`} className="h-full w-full object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                <div className="absolute inset-0 bg-gradient-to-t from-black/55 via-transparent to-transparent" />
                <div className="absolute bottom-3 left-4 right-4 flex items-end justify-between text-white">
                  <div>
                    <p className="text-[8px] uppercase tracking-[0.2em] text-white/55">Current Hall</p>
                    <p className="display mt-1 text-[20px] leading-none">{hall.name}</p>
                  </div>
                  <Link href={`/exhibitions/${id}/view`} className="rounded-full border border-white/20 bg-black/25 px-2.5 py-1 text-[8px] text-white/70 backdrop-blur hover:bg-black/45">查看交接页</Link>
                </div>
              </div>
              <div className="p-5">
                <div className="flex items-center justify-between">
                  <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">Room Style</p>
                  <span className="text-[10px] text-ink/30">即时切换</span>
                </div>
                <div className="mt-3 grid grid-cols-2 gap-2">
                  {HALLS.map((item) => (
                    <button
                      key={item.id}
                      onClick={() => applyStyle(item.id)}
                      disabled={busy}
                      className={clsx(
                        "group overflow-hidden rounded-xl border text-left transition-all",
                        style === item.id ? "border-ink bg-ink text-paper" : "border-black/[0.08] bg-white/45 text-ink/55 hover:border-black/25",
                      )}
                    >
                      <span className="relative block h-12 overflow-hidden">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={item.preview} alt="" className="h-full w-full object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                        <span className="absolute inset-0 bg-gradient-to-t from-black/40 to-transparent" />
                        {style === item.id && <span className="absolute right-1.5 top-1.5 flex h-4 w-4 items-center justify-center rounded-full bg-paper text-ink"><CheckCircle2 size={10} /></span>}
                      </span>
                      <span className="block px-2.5 py-1.5 text-[9px]">{item.name}</span>
                    </button>
                  ))}
                </div>
                <p className="mt-3 text-[9px] leading-4 text-ink/35">{hall.architecture}</p>
              </div>
            </div>

            <div className="paper-card p-5">
              <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">Project Info</p>
              <dl className="mt-4 space-y-2.5 text-[11px]">
                <div className="flex justify-between gap-3"><dt className="text-ink/35">主题</dt><dd className="text-right text-ink/60">{exhibition.theme || "—"}</dd></div>
                <div className="flex justify-between gap-3"><dt className="text-ink/35">目标观众</dt><dd className="max-w-[190px] text-right text-ink/60">{exhibition.target_audience}</dd></div>
                <div className="flex justify-between gap-3">
                  <dt className="text-ink/35">策展完成度</dt>
                  <dd className="text-ink/60">
                    {notes?.target_mode === "auto"
                      ? exhibition.exhibits.length
                        ? `已自动识别 ${exhibition.exhibits.length} 件`
                        : taskActive
                          ? "正在自动识别"
                          : "等待识别素材"
                      : notes?.partial
                        ? `部分完成 · 缺 ${notes.missing_material_count || 0} 件素材`
                        : "已满足目标"}
                  </dd>
                </div>
                <div className="flex justify-between gap-3"><dt className="text-ink/35">创建时间</dt><dd className="text-ink/60">{formatDate(exhibition.created_at)}</dd></div>
                <div className="flex justify-between gap-3"><dt className="text-ink/35">AI 模式</dt><dd className="text-ink/60">{exhibition.ai_mode === "live" ? "真实模型" : "本地模拟"}</dd></div>
              </dl>
            </div>

            {latestTask?.status === "succeeded" && (
              <div className="flex items-start gap-3 rounded-[20px] bg-jade/[0.08] p-4 text-[11px] leading-5 text-jade">
                <CheckCircle2 size={16} className="mt-0.5 shrink-0" />
                <p>
                  策展任务已完成。{notes?.model_generation?.generated
                    ? `已有 ${notes.model_generation.generated} 件展品生成本地 3D 模型；`
                    : ""}
                  你可以打开 Godot 交接页导出展览包，或先编辑展品文本、替换素材。
                </p>
              </div>
            )}
          </aside>
        </div>
      </div>
      {selectedExhibit && exhibition && (
        <ExhibitReviewDrawer
          key={selectedExhibit.id}
          exhibition={exhibition}
          exhibit={selectedExhibit}
          tripoReady={tripoReady}
          webSearchReady={webSearchReady}
          onClose={() => setSelectedExhibitId(null)}
          onRefresh={load}
          onToast={(message, type = "success") => setToast({ message, type })}
        />
      )}
      <Toast toast={toast} onClose={() => setToast(null)} />
    </main>
  );
}

export default function StudioPage() {
  return (
    <Suspense fallback={<div className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></div>}>
      <StudioContent />
    </Suspense>
  );
}
