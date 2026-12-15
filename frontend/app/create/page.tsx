"use client";

import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import clsx from "clsx";
import {
  ArrowLeft,
  ArrowRight,
  Check,
  Loader2,
  RefreshCw,
  Wand2,
} from "lucide-react";
import Uploader from "@/components/Uploader";
import FlowSteps from "@/components/create/FlowSteps";
import { api, getAppConfig, uploadInBatches } from "@/lib/api";
import { HALLS } from "@/lib/halls";
import type { AppConfig, RoomStyle, Task } from "@/lib/types";

const THEME_EXAMPLES = [
  "毛绒玩偶与日常记忆",
  "初音未来的插画收藏",
  "校园里的青铜器",
  "家庭相册：1990—2010",
];

const MEDIA_EXTENSIONS = [".jpg", ".jpeg", ".png", ".webp", ".pdf", ".docx", ".doc", ".txt", ".md"];

const PROGRESS_STEPS = ["读取素材", "划分展品", "查询背景", "补齐图片", "整理概览"];

function stageIndex(progress: number): number {
  if (progress < 10) return 0;
  if (progress < 28) return 1;
  if (progress < 48) return 2;
  if (progress < 68) return 3;
  return 4;
}

function CreateFlow() {
  const router = useRouter();
  const params = useSearchParams();
  const initialHall: RoomStyle = HALLS.find((item) => item.id === params.get("hall"))?.id || "museum";
  const [theme, setTheme] = useState("");
  const [files, setFiles] = useState<File[]>([]);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [progress, setProgress] = useState(0);
  const [stage, setStage] = useState("");
  const [error, setError] = useState("");
  const [retryId, setRetryId] = useState<string | null>(null);

  useEffect(() => {
    getAppConfig().then(setConfig).catch(() => setConfig(null));
  }, []);

  const imageCount = useMemo(() => files.filter((file) => /\.(jpg|jpeg|png|webp)$/i.test(file.name)).length, [files]);
  const documentCount = useMemo(() => files.filter((file) => /\.(pdf|docx|doc|txt|md)$/i.test(file.name)).length, [files]);

  async function poll(taskId: string): Promise<Task> {
    // 大展览（几十件展品）识别可能超过 10 分钟，且后端任务必有终态；
    // 因此不再设固定轮询上限，改为一直等到任务结束（服务不可达时请求会抛错）。
    for (;;) {
      const task = await api.task(taskId);
      setProgress(task.progress || 0);
      setStage(task.stage || "正在识别展品");
      if (["succeeded", "failed", "needs_user_action", "skipped"].includes(task.status)) return task;
      await new Promise((resolve) => window.setTimeout(resolve, 900));
    }
  }

  async function startAnalysis(exhibitionId: string) {
    const task = await api.analyze(exhibitionId);
    const finished = await poll(task.id);
    if (finished.status !== "succeeded") {
      throw new Error(finished.error || "识别失败，请重试");
    }
    setProgress(100);
    setStage("识别完成，正在打开展品校对页");
    window.setTimeout(() => router.push(`/create/review/${exhibitionId}?welcome=1`), 620);
  }

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (!theme.trim()) {
      setError("请先填写展览主题。");
      return;
    }
    if (!files.length) {
      setError("请至少上传一张图片或一份文字资料。");
      return;
    }
    setSubmitting(true);
    setError("");
    setRetryId(null);
    setProgress(3);
    setStage("创建展览项目");
    let exhibitionId = "";
    try {
      const exhibition = await api.createExhibition({
        title: "未命名展览",
        mode: "personal",
        theme: theme.trim(),
        target_audience: "对个人收藏与生活叙事感兴趣的公众",
        visual_style: initialHall,
        description: "",
        flow: "staged",
      });
      exhibitionId = exhibition.id;
      setProgress(8);
      setStage(`上传 ${files.length} 个素材文件`);
      const appConfig = config || (await getAppConfig());
      const uploaded = await uploadInBatches(exhibition.id, files, (value) => setProgress(8 + value * 0.12), undefined, appConfig);
      if (uploaded.count === 0) {
        throw new Error(
          uploaded.errors.length
            ? `素材未能上传：${uploaded.errors.map((item) => `${item.file}（${item.error}）`).join("；")}`
            : "素材未能上传，请检查文件格式与大小。",
        );
      }
      if (uploaded.errors.length) {
        setError(`${uploaded.errors.length} 个文件未能上传：${uploaded.errors.map((item) => `${item.file}（${item.error}）`).join("；")}。其余素材会继续识别。`);
      }
      setProgress(22);
      setStage("启动展品识别与归类");
      await startAnalysis(exhibition.id);
    } catch (err) {
      const message = err instanceof Error ? err.message : "创建失败，请检查后端服务";
      setError(message);
      setSubmitting(false);
      setProgress(0);
      if (exhibitionId) setRetryId(exhibitionId);
    }
  }

  async function retry() {
    if (!retryId) return;
    setSubmitting(true);
    setError("");
    setProgress(20);
    setStage("重新启动展品识别");
    try {
      await startAnalysis(retryId);
    } catch (err) {
      setError(err instanceof Error ? err.message : "重试失败");
      setSubmitting(false);
      setProgress(0);
    }
  }

  return (
    <main className="relative min-h-screen overflow-hidden pb-24 pt-8 md:pt-12">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[620px] overflow-hidden">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-10 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[130px]" />
      </div>

      <div className="relative mx-auto max-w-[860px] px-5 md:px-8">
        <Link href="/" className="inline-flex items-center gap-2 text-[13px] text-ink/50 transition-colors hover:text-ink">
          <ArrowLeft size={14} /> 返回首页
        </Link>

        <header className="mt-8">
          <h1 className="display text-[40px] leading-[1.12] md:text-[52px]">创建展览</h1>
          <p className="mt-3 text-[14px] text-ink/50">填写主题并上传资料，系统会自动识别展品。</p>
        </header>

        <div className="mt-7 rounded-2xl border border-black/[0.06] bg-white/40 p-1.5">
          <FlowSteps current={1} compact />
        </div>

        <form onSubmit={submit} className="mt-6 space-y-5">
          <section className="paper-card p-6 md:p-8">
            <h2 className="display text-[26px]">展览主题</h2>
            <div className="mt-5">
              <label className="label" htmlFor="theme">展览主题 <span className="text-bronze">*</span></label>
              <input
                id="theme"
                className="field !py-4 !text-[16px]"
                value={theme}
                onChange={(event) => setTheme(event.target.value)}
                placeholder="例如：毛绒玩偶与日常记忆"
                autoFocus
              />
              <div className="mt-3.5 flex flex-wrap items-center gap-2">
                <span className="text-[12px] text-ink/40">示例</span>
                {THEME_EXAMPLES.map((example) => (
                  <button
                    key={example}
                    type="button"
                    onClick={() => setTheme(example)}
                    className="rounded-full border border-black/[0.08] bg-white/50 px-3 py-1.5 text-[12px] text-ink/55 transition-colors hover:border-bronze/40 hover:text-ink"
                  >
                    {example}
                  </button>
                ))}
              </div>
            </div>
          </section>

          <section className="paper-card p-6 md:p-8">
            <div className="flex items-end justify-between gap-4">
              <h2 className="display text-[26px]">上传资料</h2>
              {files.length > 0 && (
                <span className="text-[12px] text-ink/45">
                  {imageCount} 张图片 · {documentCount} 份文档
                </span>
              )}
            </div>
            <div className="mt-5">
              <Uploader
                files={files}
                onChange={setFiles}
                accept={MEDIA_EXTENSIONS.join(",")}
                allowedExtensions={MEDIA_EXTENSIONS}
                allowModels={false}
              />
            </div>
          </section>

          {error && (
            <div className="rounded-2xl border border-red-200 bg-red-50/90 px-4 py-3.5 text-[13px] leading-6 text-red-700">
              <p>{error}</p>
              {retryId && (
                <button type="button" onClick={retry} className="mt-2 inline-flex items-center gap-1.5 rounded-full bg-white px-3 py-1.5 text-[12px] text-red-700 shadow-sm hover:bg-red-100">
                  <RefreshCw size={12} /> 重试识别
                </button>
              )}
            </div>
          )}

          <div className="flex items-center justify-end gap-3 pt-1">
            <Link href="/" className="btn-ghost">取消</Link>
            <button type="submit" disabled={submitting} className="btn-primary !px-8 !py-3.5 !text-[14px]">
              {submitting ? <Loader2 size={16} className="animate-spin" /> : <Wand2 size={16} />}
              {submitting ? "正在识别与整理…" : "开始策展"}
              {!submitting && <ArrowRight size={15} />}
            </button>
          </div>
        </form>
      </div>

      {submitting && (
        <div className="fixed inset-0 z-[90] flex items-center justify-center bg-[#0f0d0a]/80 px-5 backdrop-blur-md" role="dialog" aria-label="正在识别展品" aria-busy="true">
          <div className="w-full max-w-[480px] rounded-[26px] border border-white/10 bg-[#171410] p-7 text-paper shadow-2xl">
            <div className="flex items-start justify-between gap-4">
              <div className="min-w-0">
                <p className="text-[12px] text-white/45">正在整理</p>
                <p className="display mt-1.5 truncate text-[24px]">{theme || "新的展览"}</p>
              </div>
              <span className="display shrink-0 text-[32px] leading-none text-white/85">
                {Math.round(progress)}<span className="ml-0.5 text-sm text-white/35">%</span>
              </span>
            </div>
            <div className="mt-5 h-1 overflow-hidden rounded-full bg-white/10">
              <div className="h-full rounded-full bg-gradient-to-r from-bronze to-[#d9a36a] transition-all duration-500" style={{ width: `${Math.max(4, progress)}%` }} />
            </div>
            <p className="mt-3 text-[12px] text-white/50" aria-live="polite">{stage || "准备中"}</p>
            <div className="mt-5 space-y-1.5">
              {PROGRESS_STEPS.map((label, index) => {
                const activeIndex = stageIndex(progress);
                const done = index < activeIndex;
                const active = index === activeIndex;
                return (
                  <div key={label} className={clsx("flex items-center gap-3 rounded-xl px-3 py-2.5 transition-colors", active ? "bg-white/[0.06]" : "")}>
                    <span className={clsx("flex h-5 w-5 shrink-0 items-center justify-center rounded-full text-[11px]", done ? "bg-jade/20 text-jade" : active ? "bg-bronze/20 text-bronze" : "bg-white/[0.06] text-white/30")}>
                      {done ? <Check size={11} /> : active ? <Loader2 size={10} className="animate-spin" /> : index + 1}
                    </span>
                    <span className={clsx("text-[13px]", active ? "text-white/85" : done ? "text-white/60" : "text-white/35")}>{label}</span>
                  </div>
                );
              })}
            </div>
            <p className="mt-5 text-center text-[12px] text-white/35">识别通常需要 1–3 分钟，请保持页面打开</p>
          </div>
        </div>
      )}
    </main>
  );
}

export default function CreatePage() {
  return (
    <Suspense fallback={<div className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></div>}>
      <CreateFlow />
    </Suspense>
  );
}
