"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { CSSProperties, useCallback, useEffect, useMemo, useRef, useState } from "react";
import clsx from "clsx";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Check,
  CheckCircle2,
  Layers3,
  Loader2,
  MapPin,
  Move3d,
  Palette,
  RefreshCw,
  Sparkles,
  Wand2,
} from "lucide-react";
import FlowSteps from "@/components/create/FlowSteps";
import { api, assetUrl } from "@/lib/api";
import { MISSING_PLACEHOLDER, isDisplayableImage } from "@/lib/media";
import { HALLS } from "@/lib/halls";
import type { CurationPlan, Exhibition, Exhibit, RoomStyle, Task } from "@/lib/types";

function coverOf(exhibit: Exhibit): string {
  const cover = [exhibit.cover, ...exhibit.images].find(isDisplayableImage);
  return cover ? assetUrl(cover.file_url) : MISSING_PLACEHOLDER;
}

/**
 * 已完成「策展规划 + 叙事层」迁移的场馆。其余馆的 venue.json 仍是旧壳子
 * （没有 rooms[].role / entry），规划器落不了厅，所以暂不上架。
 */
const MIGRATED_HALLS = new Set<RoomStyle>([
  "museum",
  "gallery",
  "tech",
  "campus",
  "minimal",
  "chinese",
]);
const AVAILABLE_HALLS = HALLS.filter((hall) => MIGRATED_HALLS.has(hall.id));

const TERMINAL_TASK = ["succeeded", "failed", "needs_user_action", "skipped"];

function hallStyle(hall: (typeof HALLS)[number]): CSSProperties {
  return {
    "--hall-wall": hall.colors.wall,
    "--hall-floor": hall.colors.floor,
  } as CSSProperties;
}

export default function HallPage() {
  const params = useParams<{ id: string }>();
  const router = useRouter();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [style, setStyle] = useState<RoomStyle>("museum");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [plan, setPlan] = useState<CurationPlan | null>(null);
  const [planning, setPlanning] = useState(false);
  const [progress, setProgress] = useState(0);
  const [stage, setStage] = useState("");
  const started = useRef(false);

  const runPlan = useCallback(
    async (target: RoomStyle) => {
      setPlanning(true);
      setError("");
      setProgress(8);
      setStage("读取展品与场馆");
      try {
        // 场馆是规划的前提：先把展览锁定到目标场馆，再让规划器按这座馆的
        // 房型、门洞与门厅结构分主题、落展位。
        await api.updateExhibition(params.id, { room_style: target });
        let task: Task = await api.startPlan(params.id);
        for (let attempt = 0; attempt < 400; attempt += 1) {
          if (TERMINAL_TASK.includes(task.status)) break;
          setProgress(Math.max(8, task.progress || 8));
          setStage(task.stage || "正在规划");
          await new Promise((resolve) => window.setTimeout(resolve, 700));
          task = await api.task(task.id);
        }
        setProgress(Math.max(8, task.progress || 8));
        setStage(task.stage || "");
        if (task.status === "failed") throw new Error(task.error || "策展规划失败");
        const fresh = await api.plan(params.id);
        if (!fresh.plan) throw new Error("策展方案没有返回结果");
        if (fresh.plan.venue !== target) throw new Error(`方案没有落在${target}，请重试`);
        setPlan(fresh.plan);
      } catch (err) {
        setError(err instanceof Error ? err.message : "策展规划失败");
      } finally {
        setPlanning(false);
      }
    },
    [params.id],
  );

  useEffect(() => {
    let alive = true;
    (async () => {
      try {
        const [data, planned] = await Promise.all([api.getExhibition(params.id), api.plan(params.id)]);
        if (!alive) return;
        setExhibition(data);
        setLoading(false);
        if (planned.plan) {
          setPlan(planned.plan);
          // 已有方案时以方案所在场馆为准，避免"卡片选中 X、方案其实在 Y"。
          setStyle((planned.plan.venue || data.room_style || data.visual_style || "museum") as RoomStyle);
        } else {
          const initial = (data.room_style || data.visual_style || "museum") as RoomStyle;
          setStyle(initial);
          if (data.exhibits.length > 0 && !started.current) {
            started.current = true;
            void runPlan(initial);
          }
        }
      } catch (err) {
        if (!alive) return;
        setError(err instanceof Error ? err.message : "无法读取展览");
        setLoading(false);
      }
    })();
    return () => {
      alive = false;
    };
  }, [params.id, runPlan]);

  const selectedHall = useMemo(() => AVAILABLE_HALLS.find((item) => item.id === style) || AVAILABLE_HALLS[0] || HALLS[0], [style]);
  const missingImages = useMemo(
    () => (exhibition?.exhibits || []).filter((item) => !item.displayable.ok),
    [exhibition],
  );
  const modelCount = useMemo(
    () => (exhibition?.exhibits || []).filter((item) => item.displayable.has_model).length,
    [exhibition],
  );
  const imageCount = useMemo(
    () => (exhibition?.exhibits || []).reduce((sum, item) => sum + item.displayable.image_count, 0),
    [exhibition],
  );

  /** 方案是否就是为当前所选场馆排的；不是就不能往下走。 */
  const planReady = Boolean(plan && plan.venue === style);
  const planStale = Boolean(plan && plan.venue !== style);
  const themeCount = plan?.themes.length || 0;
  const placedCount = plan?.placements.length || 0;

  function goNext() {
    if (!exhibition || !planReady) return;
    router.push(`/create/plan/${exhibition.id}`);
  }

  if (loading) {
    return <div className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></div>;
  }

  if (error && !exhibition) {
    return (
      <main className="flex min-h-[70vh] flex-col items-center justify-center gap-4 px-5 text-center">
        <p className="display text-3xl">无法打开展厅选择</p>
        <p className="max-w-md text-sm text-ink/45">{error}</p>
        <Link href="/create" className="btn-primary"><ArrowLeft size={14} /> 返回创建</Link>
      </main>
    );
  }

  return (
    <main className="relative min-h-screen overflow-hidden pb-24 pt-8 md:pt-11">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[620px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-bronze/10 blur-[130px]" />
      </div>

      <div className="relative mx-auto max-w-[1260px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href={`/create/review/${params.id}`} className="inline-flex items-center gap-2 text-[12px] text-ink/45 hover:text-ink">
            <ArrowLeft size={14} /> 返回展品校对
          </Link>
          <span className="flex items-center gap-2 text-[10px] text-ink/30"><Layers3 size={12} /> 六座可复用主题展厅</span>
        </div>

        <div className="mt-5 rounded-[22px] border border-black/[0.06] bg-white/35 p-3">
          <FlowSteps current={3} exhibitionId={params.id} compact />
        </div>

        <header className="mt-7 flex flex-col justify-between gap-6 lg:flex-row lg:items-end">
          <div className="max-w-[760px]">
            <p className="eyebrow mb-3">Step 03 · Hall &amp; Curation</p>
            <h1 className="display text-[40px] leading-[1.06] md:text-[56px]">先选一座空间，<br />再让 AI 排展开。</h1>
            <p className="mt-4 max-w-[650px] text-sm leading-7 text-ink/50">
              场馆决定房型、门厅、门洞与家具，所以先定场馆，再分主题、排故事线、算每一件展品的落位。
              换馆会按新场馆重排一遍方案；确认后再进下一步发布并走进 3D 场馆。
            </p>
          </div>
          <div className="flex shrink-0 flex-wrap gap-2">
            <Link href={`/studio/${params.id}`} className="btn-secondary">打开高级工作台</Link>
          </div>
        </header>

        <div className="mt-7 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {[
            { label: "展品", value: exhibition?.exhibits.length || 0, unit: "件" },
            { label: "图片素材", value: imageCount, unit: "张" },
            { label: "已有 3D 模型", value: modelCount, unit: "件" },
            { label: "识别来源", value: exhibition?.ai_mode === "live" ? "真实模型" : "模拟引擎", unit: "" },
          ].map((item) => (
            <div key={item.label} className="rounded-2xl border border-black/[0.06] bg-white/45 px-4 py-3">
              <p className="text-[9px] uppercase tracking-[0.16em] text-ink/30">{item.label}</p>
              <p className="display mt-1 text-[24px] leading-none">{item.value}<span className="ml-1 text-[10px] text-ink/35">{item.unit}</span></p>
            </div>
          ))}
        </div>

        <div className="mt-8 grid items-start gap-6 lg:grid-cols-[minmax(0,1fr)_360px]">
          <div className="min-w-0 space-y-5">
            <div className="flex items-center justify-between">
              <h2 className="display text-[26px]">选择展厅</h2>
              <span className="text-[10px] text-ink/30">当前：{selectedHall.name}</span>
            </div>
            <div className="grid gap-4 sm:grid-cols-2">
              {AVAILABLE_HALLS.map((item, index) => {
                const active = style === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => setStyle(item.id)}
                    aria-label={`选择${item.name}展厅`}
                    aria-pressed={active}
                    className={clsx(
                      "group relative overflow-hidden rounded-[24px] border text-left transition-all duration-300",
                      active ? "border-ink bg-white shadow-card" : "border-black/[0.08] bg-white/40 hover:-translate-y-0.5 hover:border-black/20 hover:bg-white/70",
                    )}
                  >
                    <span className="hall-preview relative block aspect-[16/9] overflow-hidden" style={hallStyle(item)}>
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={item.preview} alt={`${item.name}展厅预览`} className="absolute inset-0 h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                      <span className="absolute inset-0 bg-gradient-to-t from-black/65 via-black/10 to-transparent" />
                      <span className="absolute left-3 top-3 flex h-6 items-center gap-1.5 rounded-full border border-white/15 bg-black/35 px-2 text-[8px] uppercase tracking-[0.16em] text-white/70 backdrop-blur">
                        <span className="h-1.5 w-1.5 rounded-full" style={{ background: item.colors.accent }} /> {String(index + 1).padStart(2, "0")}
                      </span>
                      {active && (
                        <span className="absolute right-3 top-3 flex h-6 w-6 items-center justify-center rounded-full bg-paper text-ink shadow"><Check size={13} /></span>
                      )}
                      <span className="absolute bottom-3 left-4 right-4 flex items-end justify-between text-white">
                        <span>
                          <span className="block text-[8px] uppercase tracking-[0.2em] text-white/55">{item.english}</span>
                          <span className="display mt-1 block text-[22px] leading-none">{item.name}</span>
                        </span>
                        <span className="rounded-full border border-white/15 bg-black/25 px-2 py-1 text-[8px] text-white/60 backdrop-blur">{item.keywords[0]}</span>
                      </span>
                    </span>
                    <span className="block px-4 pb-4 pt-3">
                      <span className="block text-[10px] leading-5 text-ink/45">{item.tagline}</span>
                      <span className="mt-2 flex flex-wrap gap-1">
                        {item.keywords.slice(0, 3).map((keyword) => (
                          <span key={keyword} className="rounded-full bg-black/[0.04] px-2 py-0.5 text-[8px] text-ink/40">{keyword}</span>
                        ))}
                      </span>
                    </span>
                  </button>
                );
              })}
            </div>

            <div className="rounded-[22px] border border-black/[0.06] bg-white/35 p-4">
              <div className="flex items-center justify-between">
                <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">展品预览 · 展台顺序</p>
                <span className="text-[9px] text-ink/25">第 1 张图片 = 无模型时的展台画面</span>
              </div>
              <div className="mt-3 max-h-[380px] overflow-y-auto rounded-2xl bg-black/[0.02] p-2 pr-2.5">
                <div className="grid grid-cols-3 gap-2 sm:grid-cols-4 md:grid-cols-6">
                  {(exhibition?.exhibits || []).map((exhibit, index) => (
                    <div key={exhibit.id} className="min-w-0">
                      <div className="relative aspect-square overflow-hidden rounded-xl bg-white">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={coverOf(exhibit)}
                          alt={exhibit.title}
                          className="h-full w-full bg-white object-contain"
                        />
                        <span className="absolute left-1 top-1 flex h-4 w-4 items-center justify-center rounded-full bg-black/55 text-[7px] text-white">{String(index + 1).padStart(2, "0")}</span>
                        {exhibit.displayable.has_model && <span className="absolute bottom-1 right-1 rounded bg-jade/90 px-1 py-0.5 text-[7px] text-white">3D</span>}
                        {!exhibit.displayable.ok && <span className="absolute inset-x-1 bottom-1 rounded bg-amber-500/90 px-1 py-0.5 text-center text-[7px] text-white">缺少素材</span>}
                      </div>
                      <p className="mt-1.5 truncate text-[9px] text-ink/45">{exhibit.title}</p>
                    </div>
                  ))}
                </div>
              </div>
            </div>
          </div>

          <aside className="sticky top-24 space-y-4">
            <div className="overflow-hidden rounded-[28px] bg-ink text-paper shadow-soft">
              <div className="relative aspect-[16/9] overflow-hidden">
                <div className="hall-preview absolute inset-0" style={hallStyle(selectedHall)} />
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={selectedHall.hero} alt="" className="absolute inset-0 h-full w-full object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                <div className="absolute inset-0 bg-gradient-to-t from-ink via-ink/25 to-transparent" />
                <div className="absolute bottom-4 left-5 right-5">
                  <p className="text-[8px] uppercase tracking-[0.24em] text-white/45">{selectedHall.english}</p>
                  <p className="display mt-1 text-[26px]">{selectedHall.name}</p>
                </div>
              </div>
              <div className="p-6">
                <p className="text-[10px] uppercase tracking-[0.24em] text-white/35">Exhibition Summary</p>
                <h3 className="display mt-2 line-clamp-2 text-[21px] leading-tight">{exhibition?.title}</h3>
                <div className="mt-4 space-y-2.5 border-t border-white/10 pt-4 text-[11px]">
                  <div className="flex justify-between gap-3"><span className="text-white/40">展品</span><span>{exhibition?.exhibits.length || 0} 件</span></div>
                  <div className="flex justify-between gap-3"><span className="text-white/40">图片</span><span>{imageCount} 张</span></div>
                  <div className="flex justify-between gap-3"><span className="text-white/40">3D 模型</span><span>{modelCount} 件</span></div>
                  <div className="flex justify-between gap-3"><span className="text-white/40">展厅</span><span>{selectedHall.name}</span></div>
                </div>
                <div className="mt-4 space-y-1.5 rounded-2xl bg-white/[0.055] p-3 text-[9px] leading-5 text-white/45">
                  <p className="flex items-start gap-1.5"><Move3d size={11} className="mt-0.5 shrink-0 text-white/30" /> {selectedHall.architecture}</p>
                  <p className="flex items-start gap-1.5"><Sparkles size={11} className="mt-0.5 shrink-0 text-white/30" /> {selectedHall.lighting}</p>
                  <p className="flex items-start gap-1.5"><Palette size={11} className="mt-0.5 shrink-0 text-white/30" /> {selectedHall.display}</p>
                </div>
              </div>
            </div>

            {missingImages.length > 0 && (
              <div className="rounded-2xl border border-amber-200 bg-amber-50/90 p-4 text-[10px] leading-5 text-amber-900/80">
                <p className="flex items-center gap-1.5 font-medium"><AlertTriangle size={12} /> 有 {missingImages.length} 件展品缺少可展示素材</p>
                <p className="mt-1">{missingImages.slice(0, 4).map((item) => item.title).join("、")}。请先返回校对页补充图片或 3D 模型。</p>
                <Link href={`/create/review/${params.id}`} className="mt-2 inline-flex items-center gap-1 text-amber-800 underline">返回校对页 <ArrowRight size={10} /></Link>
              </div>
            )}

            <div className="rounded-[22px] border border-black/[0.07] bg-white/60 p-4">
              <div className="flex items-center justify-between">
                <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">策展方案</p>
                <span className="text-[9px] text-ink/30">{planReady ? "已按本馆生成" : plan ? "与本馆不一致" : "尚未生成"}</span>
              </div>

              {planReady && plan ? (
                <div className="mt-3 space-y-2.5">
                  <p className="font-display text-[15px] leading-6 text-ink/85">{plan.title}</p>
                  <div className="flex flex-wrap gap-1.5 text-[9px]">
                    <span className="rounded-full bg-ink/85 px-2 py-0.5 text-paper">{themeCount} 个主题</span>
                    <span className="rounded-full bg-black/[0.05] px-2 py-0.5 text-ink/50">{placedCount} 个陈列位</span>
                    <span className="rounded-full bg-black/[0.05] px-2 py-0.5 text-ink/50">{plan.venue_name}</span>
                  </div>
                  <ul className="space-y-1 border-t border-black/[0.06] pt-2.5 text-[10px] text-ink/55">
                    {plan.themes.map((theme) => (
                      <li key={theme.id} className="flex items-center justify-between gap-2">
                        <span className="truncate"><MapPin size={9} className="mr-1 inline text-ink/30" />{theme.room_name}</span>
                        <span className="shrink-0 text-ink/35">{theme.exhibit_count} 件 · {theme.name}</span>
                      </li>
                    ))}
                  </ul>
                  {plan.unused_rooms.length > 0 && (
                    <p className="text-[9px] leading-4 text-ink/30">
                      留白：{plan.unused_rooms.map((room) => room.name).join("、")}
                    </p>
                  )}
                </div>
              ) : (
                <p className="mt-2 text-[10px] leading-5 text-ink/45">
                  {plan
                    ? `方案目前排在本馆之外（${plan.venue_name}），换馆需要按「${selectedHall.name}」的房型与门洞重排一遍。`
                    : "选中场馆后开始规划：划分主题、梳理故事线、算出每一件展品的展厅与位置。"}
                </p>
              )}

              <button
                type="button"
                onClick={() => void runPlan(style)}
                disabled={planning || !exhibition?.exhibits.length}
                className={clsx("mt-3 w-full", planReady ? "btn-secondary !py-2.5 !text-[11px]" : "btn-primary !py-3")}
              >
                {planning ? <Loader2 size={14} className="animate-spin" /> : planReady ? <RefreshCw size={13} /> : <Wand2 size={14} />}
                {planning ? "正在规划…" : planReady ? "重新规划（换一批主题）" : planStale ? `按「${selectedHall.name}」重新规划` : `按「${selectedHall.name}」开始规划`}
              </button>
            </div>

            {error && <div className="rounded-2xl border border-red-200 bg-red-50/90 p-4 text-[10px] leading-5 text-red-700">{error}</div>}

            <button
              type="button"
              onClick={goNext}
              disabled={!planReady || planning}
              className={clsx("btn-primary w-full !py-4", (!planReady || planning) && "cursor-not-allowed opacity-45")}
            >
              <ArrowRight size={15} /> 确认方案，进入发布
            </button>
            <div className="flex items-center justify-center gap-2 text-[10px] text-ink/35">
              <CheckCircle2 size={12} className="text-jade" /> 下一步只做发布与进厅，不再改动落位
            </div>
          </aside>
        </div>
      </div>

      {planning && (
        <div className="fixed inset-0 z-[90] flex items-center justify-center bg-[#0f0d0a]/80 px-5 backdrop-blur-md" role="dialog" aria-label="正在规划展览" aria-busy="true">
          <div className="w-full max-w-[500px] overflow-hidden rounded-[30px] border border-white/10 bg-[#171410] text-paper shadow-2xl">
            <div className="relative h-[150px] overflow-hidden">
              <div className="hall-preview absolute inset-0" style={hallStyle(selectedHall)} />
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={selectedHall.hero} alt="" className="absolute inset-0 h-full w-full object-cover opacity-80" onError={(event) => { event.currentTarget.style.display = "none"; }} />
              <div className="absolute inset-0 bg-gradient-to-t from-[#171410] via-[#171410]/25 to-transparent" />
              <div className="absolute bottom-4 left-6 right-6 flex items-end justify-between">
                <div>
                  <p className="text-[8px] uppercase tracking-[0.24em] text-white/45">{selectedHall.english}</p>
                  <p className="display mt-1 text-[26px]">{selectedHall.name}</p>
                </div>
                <span className="rounded-full border border-white/15 bg-black/25 px-2.5 py-1 text-[8px] text-white/55">规划中</span>
              </div>
            </div>
            <div className="p-6">
              <div className="flex items-center justify-between">
                <p className="text-[10px] uppercase tracking-[0.22em] text-white/35">Curating in this hall</p>
                <span className="display text-2xl text-white/80">{Math.round(progress)}<span className="text-xs text-white/30">%</span></span>
              </div>
              <div className="mt-3 h-1 overflow-hidden rounded-full bg-white/10">
                <div className="h-full rounded-full bg-gradient-to-r from-bronze to-[#d9a36a] transition-all duration-500" style={{ width: `${Math.max(4, progress)}%` }} />
              </div>
              <p className="mt-3 text-[10px] text-white/40" aria-live="polite">{stage}</p>
              <div className="mt-5 space-y-2">
                {["锁定场馆与素材", "划分主题与故事线", "按场馆房型排展厅", "计算每件展品的落位"].map((item, index) => {
                  const threshold = [0, 22, 66, 88][index];
                  const done = progress > threshold + 4;
                  const active = !done && progress >= threshold;
                  return (
                    <div key={item} className={clsx("flex items-center gap-3 rounded-2xl border px-3 py-2.5", active ? "border-white/15 bg-white/[0.06]" : "border-transparent")}>
                      <span className={clsx("flex h-5 w-5 items-center justify-center rounded-full border text-[8px]", done ? "border-jade/40 bg-jade/20 text-jade" : active ? "border-bronze/50 bg-bronze/15 text-bronze" : "border-white/10 text-white/25")}>
                        {done ? <Check size={11} /> : active ? <Loader2 size={10} className="animate-spin" /> : String(index + 1).padStart(2, "0")}
                      </span>
                      <span className="text-[11px] text-white/70">{item}</span>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>
        </div>
      )}
    </main>
  );
}
