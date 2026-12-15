"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useCallback, useEffect, useMemo, useState } from "react";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Box,
  CheckCircle2,
  Download,
  Loader2,
  MonitorPlay,
  Play,
  RefreshCw,
} from "lucide-react";
import { StatusBadge } from "@/components/Badges";
import { api, assetUrl } from "@/lib/api";
import { formatBytes } from "@/lib/format";
import { MISSING_PLACEHOLDER, isDisplayableImage } from "@/lib/media";
import { hallInfo } from "@/lib/halls";
import type { Exhibition, GodotBundleState, GodotClientInfo, GodotLaunchResult, GodotStatus } from "@/lib/types";

function formatTimestamp(value: string | null | undefined): string {
  if (!value) return "—";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("zh-CN", {
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  }).format(date);
}

function errorText(error: unknown): string {
  if (error instanceof Error && error.message) return error.message;
  return "未知错误";
}

function buildReportTimestamp(report: GodotClientInfo["build_report"]): string {
  if (!report || typeof report !== "object") return "";
  for (const key of ["exported_at", "generated_at", "built_at", "finished_at", "started_at"]) {
    const value = report[key];
    if (typeof value === "string" && value) return formatTimestamp(value);
  }
  return "";
}

function StatePill({ tone, children }: { tone: "ok" | "warn" | "muted"; children: React.ReactNode }) {
  const toneClass =
    tone === "ok"
      ? "bg-jade/20 text-emerald-100"
      : tone === "warn"
        ? "bg-amber-400/15 text-amber-100"
        : "bg-white/[0.07] text-white/55";
  return <span className={`inline-flex shrink-0 items-center gap-1.5 rounded-full px-2.5 py-1 text-[11px] ${toneClass}`}>{children}</span>;
}

export default function ViewExhibitionPage() {
  const params = useParams<{ id: string }>();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [bundleState, setBundleState] = useState<GodotBundleState | null>(null);
  const [godotStatus, setGodotStatus] = useState<GodotStatus | null>(null);
  const [loading, setLoading] = useState(true);
  const [fatalError, setFatalError] = useState("");
  const [bundleError, setBundleError] = useState("");
  const [statusError, setStatusError] = useState("");
  const [exporting, setExporting] = useState(false);
  const [launching, setLaunching] = useState(false);
  const [refreshing, setRefreshing] = useState(false);
  const [actionError, setActionError] = useState("");
  const [exportNotice, setExportNotice] = useState("");
  const [launchResult, setLaunchResult] = useState<GodotLaunchResult | null>(null);

  const loadGodotState = useCallback(async (): Promise<{ bundle: GodotBundleState | null; status: GodotStatus | null }> => {
    const [bundleAttempt, statusAttempt] = await Promise.allSettled([api.godotBundle(params.id), api.godotStatus()]);
    let nextBundle: GodotBundleState | null = null;
    let nextStatus: GodotStatus | null = null;
    if (bundleAttempt.status === "fulfilled") {
      nextBundle = bundleAttempt.value;
      setBundleState(nextBundle);
      setBundleError("");
    } else {
      setBundleError(errorText(bundleAttempt.reason));
    }
    if (statusAttempt.status === "fulfilled") {
      nextStatus = statusAttempt.value;
      setGodotStatus(nextStatus);
      setStatusError("");
    } else {
      setStatusError(errorText(statusAttempt.reason));
    }
    return { bundle: nextBundle, status: nextStatus };
  }, [params.id]);

  useEffect(() => {
    let alive = true;
    (async () => {
      setLoading(true);
      setFatalError("");
      const [exhibitionAttempt] = await Promise.allSettled([api.getExhibition(params.id)]);
      if (!alive) return;
      if (exhibitionAttempt.status === "fulfilled") {
        setExhibition(exhibitionAttempt.value);
      } else {
        setFatalError(errorText(exhibitionAttempt.reason));
        setLoading(false);
        return;
      }
      await loadGodotState();
      if (!alive) return;
      setLoading(false);
    })();
    return () => {
      alive = false;
    };
  }, [params.id, loadGodotState]);

  const exhibits = useMemo(() => exhibition?.exhibits || [], [exhibition]);
  const roomStyle = bundleState?.room_style || exhibition?.room_style || exhibition?.visual_style || "museum";
  const hall = hallInfo(roomStyle);
  const published = bundleState?.published ?? (exhibition?.status === "published");
  const client = godotStatus?.client || null;
  const clientExists = Boolean(client?.exists) || Boolean(bundleState?.client_ready);
  const bundle = bundleState?.bundle || null;
  const bundleReady = Boolean(bundle?.exists);
  const bundleStale = Boolean(bundle?.stale);
  const modelCount = exhibits.filter((item) => item.model?.file_available).length;
  const imageCount = exhibits.reduce((sum, item) => sum + item.images.length, 0);
  const anchorCount =
    bundleState?.venue?.anchor_count ??
    godotStatus?.venues?.find((venue) => venue.room_style === roomStyle)?.anchor_count ??
    null;
  const venueName = hall.name;
  const godotVenueName = bundleState?.venue?.name || "";

  const exportBlockedReason = !published
    ? "展览尚未发布，请先发布。"
    : bundleError && !bundleState
      ? "交接服务暂不可用，无法导出。"
      : bundleState && !bundleState.can_export
        ? "当前展览状态不允许导出展览包。"
        : "";

  const launchBlockedReason = !published
    ? "展览尚未发布，无法启动客户端。"
    : bundleError && !bundleState
      ? "交接服务暂不可用，无法启动客户端。"
      : !bundleReady
        ? "请先导出展览包。"
        : bundleStale
          ? "展览内容已更新，请重新导出后再打开。"
          : !clientExists
            ? "未检测到 Godot Windows 客户端。"
            : bundleState && !bundleState.can_launch
              ? "客户端当前不可启动。"
              : "";

  async function exportBundle() {
    if (!exhibition) return;
    setExporting(true);
    setActionError("");
    setExportNotice("");
    try {
      const result = await api.exportGodotBundle(exhibition.id);
      setBundleState(result);
      setBundleError("");
      const nextBundle = result.bundle;
      if (nextBundle) {
        setExportNotice(
          `导出完成：${nextBundle.exhibit_count ?? 0} 件展品 · ${nextBundle.media?.image_count ?? 0} 张图片 · ${nextBundle.media?.model_count ?? 0} 个模型${nextBundle.warnings_count ? ` · ${nextBundle.warnings_count} 条提示` : ""}`,
        );
      } else {
        setExportNotice("导出完成。");
      }
    } catch (error) {
      setActionError(`导出失败：${errorText(error)}`);
    } finally {
      setExporting(false);
    }
  }

  async function launchClient() {
    if (!exhibition) return;
    setLaunching(true);
    setActionError("");
    setLaunchResult(null);
    try {
      const result = await api.launchGodot(exhibition.id);
      setLaunchResult(result);
      if (result.exported) {
        await loadGodotState();
      }
    } catch (error) {
      setActionError(`启动客户端失败：${errorText(error)}`);
    } finally {
      setLaunching(false);
    }
  }

  async function refreshGodot() {
    setRefreshing(true);
    setActionError("");
    await loadGodotState();
    setRefreshing(false);
  }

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
                <p className="mt-0.5 text-[12px] leading-5 text-amber-900/70">发布后才能导出展览包并启动桌面客户端。</p>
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
              aria-label="Godot 桌面客户端交接"
              data-testid="godot-panel"
            >
              <div className="flex items-start justify-between gap-3">
                <h2 className="display text-[24px] leading-tight">Godot 桌面客户端交接</h2>
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-white/[0.08] text-white/70">
                  <MonitorPlay size={16} />
                </span>
              </div>
              <p className="mt-2 text-[12px] leading-6 text-white/45">导出展览包，在 Windows 桌面客户端中参观。</p>

              <div className="mt-5 rounded-2xl bg-white/[0.05] p-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[12px] text-white/45">客户端</span>
                  {client ? (
                    client.exists ? (
                      <StatePill tone="ok"><CheckCircle2 size={11} /> 已就绪</StatePill>
                    ) : (
                      <StatePill tone="warn"><AlertTriangle size={11} /> 未找到</StatePill>
                    )
                  ) : (
                    <StatePill tone="warn"><AlertTriangle size={11} /> 状态不可用</StatePill>
                  )}
                </div>
                {client ? (
                  <>
                    <p className="mt-2 break-all font-mono text-[11px] leading-5 text-white/60" data-testid="godot-client-executable">
                      {client.executable || "—"}
                    </p>
                    <div className="mt-1.5 flex flex-wrap gap-x-4 gap-y-1 text-[11px] leading-5 text-white/40">
                      <span>体积 {client.size_bytes ? formatBytes(client.size_bytes) : "—"}</span>
                      <span>构建于 {formatTimestamp(client.modified_at)}</span>
                      {buildReportTimestamp(client.build_report) && <span>导出于 {buildReportTimestamp(client.build_report)}</span>}
                    </div>
                  </>
                ) : (
                  <p className="mt-2 text-[12px] leading-5 text-amber-200/80">{statusError || "无法读取客户端状态。"}</p>
                )}
              </div>

              <div className="mt-3 rounded-2xl bg-white/[0.05] p-4" data-testid="godot-bundle-state">
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[12px] text-white/45">展览包</span>
                  {bundle ? (
                    !bundle.exists ? (
                      <StatePill tone="muted">尚未导出</StatePill>
                    ) : bundle.stale ? (
                      <StatePill tone="warn"><AlertTriangle size={11} /> 已过期</StatePill>
                    ) : (
                      <StatePill tone="ok"><CheckCircle2 size={11} /> 已导出</StatePill>
                    )
                  ) : (
                    <StatePill tone="warn"><AlertTriangle size={11} /> 接口不可用</StatePill>
                  )}
                </div>

                {bundle ? (
                  bundle.exists ? (
                    <>
                      <p className="mt-2 break-all font-mono text-[11px] leading-5 text-white/60" data-testid="godot-bundle-path">
                        {bundle.path}
                      </p>
                      <p className="mt-1 text-[11px] leading-5 text-white/40">导出时间 {formatTimestamp(bundle.generated_at)}</p>
                      <p className="mt-1.5 text-[12px] leading-5 text-white/60" data-testid="godot-bundle-media">
                        展品 {bundle.exhibit_count ?? "—"} 件 · 展台 {bundle.placement_count ?? "—"} 个 · 图片 {bundle.media?.image_count ?? 0} 张 · 模型 {bundle.media?.model_count ?? 0} 个 · 音频 {bundle.media?.audio_count ?? 0} 段
                      </p>
                      {(bundle.warnings_count ?? 0) > 0 && (
                        <p className="mt-2 flex items-start gap-1.5 rounded-xl bg-amber-400/10 px-2.5 py-2 text-[11px] leading-5 text-amber-100/85">
                          <AlertTriangle size={12} className="mt-0.5 shrink-0" /> 导出时有 {bundle.warnings_count} 条提示
                        </p>
                      )}
                      {(bundle.missing_count ?? 0) > 0 && (
                        <p className="mt-2 flex items-start gap-1.5 rounded-xl bg-red-500/10 px-2.5 py-2 text-[11px] leading-5 text-red-100/85">
                          <AlertTriangle size={12} className="mt-0.5 shrink-0" /> {bundle.missing_count} 件素材缺失，客户端会以占位方式展示
                        </p>
                      )}
                      {bundleStale && (
                        <p className="mt-2 flex items-start gap-1.5 rounded-xl bg-amber-400/10 px-2.5 py-2 text-[11px] leading-5 text-amber-100/85">
                          <AlertTriangle size={12} className="mt-0.5 shrink-0" /> 展览有更新，请重新导出
                        </p>
                      )}
                    </>
                  ) : (
                    <p className="mt-2 text-[12px] leading-6 text-white/45">尚未导出展览包。</p>
                  )
                ) : (
                  <div className="mt-2 rounded-xl bg-red-500/10 px-3 py-2.5 text-[12px] leading-5 text-red-100/80">
                    <p className="flex items-center gap-1.5 font-medium"><AlertTriangle size={12} /> 无法读取展览包状态</p>
                    <p className="mt-1 break-all text-red-100/60">{bundleError || "请稍后刷新"}</p>
                  </div>
                )}
              </div>

              <div className="mt-4 space-y-2">
                <button
                  type="button"
                  onClick={exportBundle}
                  disabled={exporting || Boolean(exportBlockedReason)}
                  className="btn-primary w-full !bg-paper !py-3 !text-ink hover:!bg-white"
                >
                  {exporting ? <Loader2 size={15} className="animate-spin" /> : <Download size={15} />}
                  {exporting ? "正在导出…" : "导出 Godot 展览包"}
                </button>
                {exporting && (
                  <p className="text-center text-[11px] leading-5 text-white/40">正在复制模型与图片，请勿关闭页面</p>
                )}
                {!exporting && exportBlockedReason && (
                  <p className="text-center text-[11px] leading-5 text-white/40" data-testid="godot-export-reason">{exportBlockedReason}</p>
                )}

                <button
                  type="button"
                  onClick={launchClient}
                  disabled={launching || Boolean(launchBlockedReason)}
                  className="btn-secondary w-full !border-white/20 !bg-white/[0.06] !py-3 !text-paper hover:!border-white/35 hover:!bg-white/[0.12] disabled:!opacity-40"
                >
                  {launching ? <Loader2 size={15} className="animate-spin" /> : <Play size={15} />}
                  {launching ? "正在启动…" : "在 Godot 客户端中打开"}
                </button>
                {!launching && launchBlockedReason && (
                  <p className="text-center text-[11px] leading-5 text-white/40" data-testid="godot-launch-reason">{launchBlockedReason}</p>
                )}

                {exportNotice && (
                  <p className="rounded-xl bg-jade/20 px-3 py-2.5 text-[12px] leading-5 text-emerald-100" data-testid="godot-export-result">
                    <CheckCircle2 size={12} className="mr-1 inline" /> {exportNotice}
                  </p>
                )}

                {launchResult && (
                  <div className="rounded-xl bg-jade/20 px-3 py-2.5 text-[12px] leading-5 text-emerald-100" data-testid="godot-launch-result">
                    <p className="flex items-center gap-1.5 font-medium">
                      <CheckCircle2 size={12} /> 客户端已启动
                    </p>
                    <p className="mt-1 text-white/55">启动时间 {formatTimestamp(launchResult.started_at)}</p>
                    {launchResult.exported && <p className="mt-0.5 text-white/55">启动前已自动重新导出展览包</p>}
                  </div>
                )}

                {actionError && (
                  <p className="rounded-xl bg-red-500/15 px-3 py-2.5 text-[12px] leading-5 text-red-100/85" data-testid="godot-action-error">
                    <AlertTriangle size={12} className="mr-1 inline" /> {actionError}
                  </p>
                )}

                <button
                  type="button"
                  onClick={refreshGodot}
                  disabled={refreshing}
                  className="flex w-full items-center justify-center gap-1.5 pt-1.5 text-[12px] text-white/40 transition-colors hover:text-white/70 disabled:opacity-50"
                >
                  <RefreshCw size={11} className={refreshing ? "animate-spin" : ""} /> 刷新状态
                </button>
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
                    {anchorCount !== null ? `${anchorCount} 个展陈位` : "Godot 场馆"}
                  </span>
                </div>
              </div>
              <div className="p-4">
                <p className="text-[13px] text-ink/55">{hall.tagline}</p>
                {godotVenueName && godotVenueName !== hall.name && (
                  <p className="mt-1.5 break-all text-[11px] text-ink/35">场馆：{godotVenueName}</p>
                )}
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
