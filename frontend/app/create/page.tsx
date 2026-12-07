"use client";

import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { CSSProperties, FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import clsx from "clsx";
import {
  ArrowLeft,
  ArrowRight,
  Check,
  CheckCircle2,
  FileText,
  Image as ImageIcon,
  Info,
  Layers3,
  Lightbulb,
  Loader2,
  RefreshCw,
  ScanSearch,
  Sparkles,
  UploadCloud,
  Wand2,
} from "lucide-react";
import Uploader from "@/components/Uploader";
import FlowSteps from "@/components/create/FlowSteps";
import { api, getAppConfig, uploadInBatches } from "@/lib/api";
import { HALLS, hallInfo } from "@/lib/halls";
import type { AppConfig, RoomStyle, Task } from "@/lib/types";

const THEME_EXAMPLES = [
  "毛绒玩偶与日常记忆",
  "初音未来的插画收藏",
  "校园里的青铜器",
  "家庭相册：1990—2010",
];

const MEDIA_EXTENSIONS = [".jpg", ".jpeg", ".png", ".webp", ".pdf", ".docx", ".doc", ".txt", ".md"];

const PROGRESS_STEPS = [
  { label: "读取素材", detail: "检查图片与文字资料" },
  { label: "划分展品", detail: "把图片和文字对应到每件展品" },
  { label: "联网查询背景", detail: "为每件展品补充公开资料" },
  { label: "补齐图片", detail: "联网搜索优先，失败后 AI 生成" },
  { label: "整理概览与介绍", detail: "介绍以你的文字为主，没有资料则留白" },
];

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
  const hall = hallInfo(initialHall);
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

  const totalSize = useMemo(() => files.reduce((sum, file) => sum + file.size, 0), [files]);
  const imageCount = files.filter((file) => /\.(jpg|jpeg|png|webp)$/i.test(file.name)).length;
  const documentCount = files.filter((file) => /\.(pdf|docx|doc|txt|md)$/i.test(file.name)).length;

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
      setError("请先填写展览主题。系统会围绕它识别展品与组织叙事。");
      return;
    }
    if (!files.length) {
      setError("请至少上传一张图片或一份文字资料，系统才能识别本次有几件展品。");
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
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[760px] overflow-hidden">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-10 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[130px]" />
        <div className="absolute inset-x-0 top-24 mx-auto h-[540px] max-w-[1440px] overflow-hidden opacity-[0.08]">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={hall.hero} alt="" className="h-full w-full object-cover blur-[3px]" onError={(event) => { event.currentTarget.style.display = "none"; }} />
          <div className="absolute inset-0 bg-gradient-to-r from-paper via-transparent to-paper" />
          <div className="absolute inset-0 bg-gradient-to-b from-paper/40 via-transparent to-paper" />
        </div>
      </div>

      <div className="relative mx-auto max-w-[1220px] px-5 md:px-8">
        <div className="flex items-center justify-between">
          <Link href="/" className="inline-flex items-center gap-2 text-[12px] text-ink/45 hover:text-ink">
            <ArrowLeft size={14} /> 返回首页
          </Link>
          <span className="hidden items-center gap-2 text-[10px] uppercase tracking-[0.18em] text-ink/30 sm:flex">
            <Layers3 size={12} /> 三步完成一场数字展览
          </span>
        </div>

        <div className="mt-7 flex flex-col justify-between gap-6 lg:flex-row lg:items-end">
          <div className="max-w-[760px]">
            <p className="eyebrow mb-4">Step 01 · Theme &amp; Materials</p>
            <h1 className="display text-[44px] leading-[1.05] md:text-[62px]">只给一个主题，<br />让资料自己组成展览。</h1>
            <p className="mt-5 max-w-[640px] text-sm leading-7 text-ink/50">
              第一步只需要填写展览主题，上传文字资料和图片。系统会先识别出有几件展品、每件是什么，
              再把文字与图片归类到对应展品，并为缺少图片的展品补齐素材。
            </p>
          </div>
          <div className="shrink-0 rounded-2xl border border-black/[0.07] bg-white/55 px-4 py-3 text-right">
            <p className="text-[9px] uppercase tracking-[0.18em] text-ink/35">策展方式</p>
            <p className="display mt-1 text-[18px]">个人策展</p>
            <p className="mt-0.5 text-[9px] text-ink/35">展厅将在第 3 步选择</p>
          </div>
        </div>

        <div className="mt-7 rounded-[22px] border border-black/[0.06] bg-white/35 p-3">
          <FlowSteps current={1} compact />
        </div>

        <form onSubmit={submit} className="mt-8 grid items-start gap-6 lg:grid-cols-[1fr_360px]">
          <div className="space-y-6">
            <section className="paper-card p-6 md:p-8">
              <div className="mb-6 flex items-end justify-between gap-4">
                <div>
                  <p className="text-[10px] uppercase tracking-[0.22em] text-ink/35">Theme</p>
                  <h2 className="display mt-1 text-[28px]">这场展览关于什么？</h2>
                </div>
                <span className="hidden text-[10px] text-ink/30 sm:block">只需一句话</span>
              </div>
              <label className="label" htmlFor="theme">展览主题 <span className="text-bronze">*</span></label>
              <input
                id="theme"
                className="field !py-4 !text-[16px]"
                value={theme}
                onChange={(event) => setTheme(event.target.value)}
                placeholder="例如：毛绒玩偶与日常记忆 / 初音未来的插画收藏 / 校园里的青铜器"
                autoFocus
              />
              <div className="mt-3 flex flex-wrap items-center gap-1.5">
                <span className="inline-flex items-center gap-1 text-[9px] text-ink/30"><Lightbulb size={11} /> 试试</span>
                {THEME_EXAMPLES.map((example) => (
                  <button
                    key={example}
                    type="button"
                    onClick={() => setTheme(example)}
                    className="rounded-full border border-black/[0.08] bg-white/40 px-2.5 py-1 text-[9px] text-ink/45 transition-colors hover:border-bronze/40 hover:text-ink"
                  >
                    {example}
                  </button>
                ))}
              </div>
              <div className="mt-5 flex items-start gap-2 rounded-2xl bg-jade/[0.055] px-4 py-3 text-[10px] leading-5 text-jade">
                <Info size={13} className="mt-0.5 shrink-0" />
                <p>主题只用于理解语境，不会被写成未经验证的事实。展品身份优先由图片识别、你的文字资料和公开网页共同判断。</p>
              </div>
            </section>

            <section className="paper-card p-6 md:p-8">
              <div className="mb-5 flex items-end justify-between gap-4">
                <div>
                  <p className="text-[10px] uppercase tracking-[0.22em] text-ink/35">Materials</p>
                  <h2 className="display mt-1 text-[28px]">上传文字资料和图片</h2>
                  <p className="mt-2 max-w-xl text-[11px] leading-5 text-ink/40">
                    第一页不需要为图片写说明。系统会识别图片中的角色、品牌、器物或照片内容，并按文字条目自动归类。
                  </p>
                </div>
                <span className="hidden shrink-0 items-center gap-1 text-[10px] text-ink/35 sm:flex"><UploadCloud size={12} /> 图片 / 文档</span>
              </div>
              <Uploader
                files={files}
                onChange={setFiles}
                accept={MEDIA_EXTENSIONS.join(",")}
                allowedExtensions={MEDIA_EXTENSIONS}
                allowModels={false}
              />
              {files.length > 0 && (
                <div className="mt-4 grid grid-cols-3 gap-2 text-center">
                  <div className="rounded-2xl bg-black/[0.025] px-3 py-2.5">
                    <p className="display text-[20px]">{imageCount}</p>
                    <p className="text-[9px] text-ink/35">张图片</p>
                  </div>
                  <div className="rounded-2xl bg-black/[0.025] px-3 py-2.5">
                    <p className="display text-[20px]">{documentCount}</p>
                    <p className="text-[9px] text-ink/35">份文字资料</p>
                  </div>
                  <div className="rounded-2xl bg-black/[0.025] px-3 py-2.5">
                    <p className="display text-[20px]">{(totalSize / 1024 / 1024).toFixed(1)}</p>
                    <p className="text-[9px] text-ink/35">MB 合计</p>
                  </div>
                </div>
              )}
              <p className="mt-3 flex items-center gap-1.5 text-[9px] text-ink/30">
                <Info size={11} /> 3D 模型不在这里上传。第 2 步可以给每件展品单独上传模型，单件最大 600MB。
              </p>
            </section>

            {error && (
              <div className="rounded-2xl border border-red-200 bg-red-50/90 p-4 text-[11px] leading-6 text-red-700">
                <p>{error}</p>
                {retryId && (
                  <button type="button" onClick={retry} className="mt-2 inline-flex items-center gap-1.5 rounded-full bg-white px-3 py-1.5 text-[10px] text-red-700 shadow-sm hover:bg-red-100">
                    <RefreshCw size={11} /> 重试识别
                  </button>
                )}
              </div>
            )}
          </div>

          <aside className="sticky top-24 space-y-4">
            <div className="overflow-hidden rounded-[28px] bg-ink text-paper shadow-soft">
              <div className="relative aspect-[16/9] overflow-hidden">
                <div className="hall-preview absolute inset-0" style={{ "--hall-wall": hall.colors.wall, "--hall-floor": hall.colors.floor } as CSSProperties} />
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={hall.hero} alt="" className="absolute inset-0 h-full w-full object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                <div className="absolute inset-0 bg-gradient-to-t from-ink via-ink/30 to-transparent" />
                <div className="absolute bottom-4 left-5 right-5">
                  <p className="text-[8px] uppercase tracking-[0.24em] text-white/45">Suggested Hall</p>
                  <p className="display mt-1 text-[24px]">{hall.name}</p>
                </div>
              </div>
              <div className="p-6">
                <p className="text-[10px] uppercase tracking-[0.24em] text-white/35">What happens next</p>
                <div className="mt-4 space-y-3">
                  {[
                    { icon: ScanSearch, title: "识别展品数量与身份", detail: "区分著名 IP、品牌、公开作品与私人藏品" },
                    { icon: ImageIcon, title: "为每件展品补齐图片", detail: "优先联网检索，失败后 AI 生成" },
                    { icon: FileText, title: "概览与介绍分开写", detail: "介绍以你的文字为主；没有资料时留白" },
                    { icon: Sparkles, title: "进入校对页", detail: "编辑文字、补图、上传 3D 模型" },
                  ].map((item) => {
                    const Icon = item.icon;
                    return (
                      <div key={item.title} className="flex items-start gap-2.5">
                        <span className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-white/[0.08] text-white/55"><Icon size={12} /></span>
                        <span>
                          <span className="block text-[11px] text-white/75">{item.title}</span>
                          <span className="mt-0.5 block text-[9px] leading-4 text-white/35">{item.detail}</span>
                        </span>
                      </div>
                    );
                  })}
                </div>
                <div className="mt-5 border-t border-white/10 pt-4 text-[9px] leading-5 text-white/35">
                  单文件上限：图片与文档 {config?.max_upload_mb ?? 512}MB；单批 {config?.max_batch_upload_mb ?? 2048}MB。
                </div>
              </div>
            </div>

            <button type="submit" disabled={submitting} className="btn-primary w-full !py-4">
              {submitting ? <Loader2 size={16} className="animate-spin" /> : <Wand2 size={16} />}
              {submitting ? "正在识别与整理…" : "开始策展"}
              {!submitting && <ArrowRight size={15} />}
            </button>
            <div className="flex items-center justify-center gap-2 text-[10px] text-ink/35">
              <CheckCircle2 size={12} className="text-jade" /> 识别完成后先进入校对页，不会直接生成展厅
            </div>
            <p className="px-2 text-center text-[10px] leading-5 text-ink/30">
              点击开始即表示同意将上传资料用于本次 AI 处理。API Key 只保存在后端 .env 中。
            </p>
          </aside>
        </form>
      </div>

      {submitting && (
        <div className="fixed inset-0 z-[90] flex items-center justify-center bg-[#0f0d0a]/80 px-5 backdrop-blur-md" role="dialog" aria-label="正在识别展品" aria-busy="true">
          <div className="w-full max-w-[540px] overflow-hidden rounded-[30px] border border-white/10 bg-[#171410] text-paper shadow-2xl">
            <div className="relative h-[132px] overflow-hidden">
              <div className="hall-preview absolute inset-0" style={{ "--hall-wall": hall.colors.wall, "--hall-floor": hall.colors.floor } as CSSProperties} />
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={hall.hero} alt="" className="absolute inset-0 h-full w-full object-cover opacity-75" onError={(event) => { event.currentTarget.style.display = "none"; }} />
              <div className="absolute inset-0 bg-gradient-to-t from-[#171410] via-[#171410]/30 to-transparent" />
              <div className="absolute bottom-4 left-6 right-6 flex items-end justify-between">
                <div>
                  <p className="text-[8px] uppercase tracking-[0.24em] text-white/45">Reading your materials</p>
                  <p className="display mt-1 text-[24px]">{theme || "新的展览"}</p>
                </div>
                <span className="rounded-full border border-white/15 bg-black/25 px-2.5 py-1 text-[8px] text-white/55">识别中</span>
              </div>
            </div>
            <div className="p-6">
              <div className="flex items-center justify-between">
                <p className="text-[10px] uppercase tracking-[0.22em] text-white/35">Curatorial analysis</p>
                <span className="display text-2xl text-white/80">{Math.round(progress)}<span className="text-xs text-white/30">%</span></span>
              </div>
              <div className="mt-3 h-1 overflow-hidden rounded-full bg-white/10">
                <div className="h-full rounded-full bg-gradient-to-r from-bronze to-[#d9a36a] transition-all duration-500" style={{ width: `${Math.max(4, progress)}%` }} />
              </div>
              <p className="mt-2 text-[10px] text-white/40" aria-live="polite">{stage || "准备中"}</p>
              <div className="mt-4 space-y-2">
                {PROGRESS_STEPS.map((item, index) => {
                  const activeIndex = stageIndex(progress);
                  const done = index < activeIndex;
                  const active = index === activeIndex;
                  return (
                    <div key={item.label} className={clsx("flex items-start gap-3 rounded-2xl border px-3 py-2.5 transition-colors", active ? "border-white/15 bg-white/[0.06]" : "border-transparent")}>
                      <span className={clsx("mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded-full border text-[8px]", done ? "border-jade/40 bg-jade/20 text-jade" : active ? "border-bronze/50 bg-bronze/15 text-bronze" : "border-white/10 text-white/25")}>
                        {done ? <Check size={11} /> : active ? <Loader2 size={10} className="animate-spin" /> : String(index + 1).padStart(2, "0")}
                      </span>
                      <span className="min-w-0">
                        <span className="block text-[11px] text-white/75">{item.label}</span>
                        <span className="block text-[9px] text-white/35">{item.detail}</span>
                      </span>
                    </div>
                  );
                })}
              </div>
              <p className="mt-4 flex items-center justify-center gap-1.5 text-[9px] text-white/30"><Info size={11} /> 联网检索与 AI 写作可能需要 1–3 分钟，请保持页面开启</p>
            </div>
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
