"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import {
  Bot,
  CheckCircle2,
  CircleAlert,
  Database,
  ExternalLink,
  Globe2,
  Image as ImageIcon,
  KeyRound,
  Loader2,
  Move3d,
  Server,
} from "lucide-react";
import { api, API_BASE } from "@/lib/api";
import type { ProviderStatus } from "@/lib/types";

export default function SettingsPage() {
  const [status, setStatus] = useState<ProviderStatus | null>(null);
  const [health, setHealth] = useState<{ status: string; database: string; storage: string; ai_mode: string } | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    Promise.all([api.providers(), api.health()])
      .then(([provider, nextHealth]) => {
        setStatus(provider);
        setHealth(nextHealth);
      })
      .catch((err) => setError(err instanceof Error ? err.message : "无法连接后端"));
  }, []);

  const cards = status ? [
    {
      icon: Bot,
      title: "文本 / 视觉大模型",
      data: status.llm,
      label: status.llm.configured ? "已配置" : "未配置",
      good: status.llm.configured,
    },
    {
      icon: ImageIcon,
      title: "图片生成",
      data: status.image,
      label: status.image.configured ? "已配置" : "未配置",
      good: status.image.configured,
    },
    {
      icon: Globe2,
      title: "联网检索",
      data: {
        configured: status.web_search.ready,
        mode: status.web_search.enabled ? "live" : "mock",
        provider: "Bing / 搜狗 / 360",
        model: status.web_search.providers.join(" · "),
        version: "",
        message: status.web_search.message,
      },
      label: status.web_search.ready ? "已启用" : "未启用",
      good: status.web_search.ready,
    },
    {
      icon: Move3d,
      title: "图生 3D（Tripo API）",
      data: status.image_to_3d,
      label: status.image_to_3d.online ? "在线" : status.image_to_3d.configured ? "离线" : "未配置",
      good: status.image_to_3d.online,
    },
  ] : [];

  return (
    <main className="px-5 pb-24 pt-12 md:px-8 md:pt-16">
      <div className="mx-auto max-w-[1080px]">
        <p className="eyebrow mb-4">System & Providers</p>
        <h1 className="display text-[46px] md:text-[58px]">系统状态</h1>
        <p className="mt-4 max-w-2xl text-sm leading-7 text-ink/45">这里只显示服务是否配置与调用模式，不读取、不打印真实 API Key。所有密钥仅保存在后端本地 `.env` 中。</p>

        {error ? (
          <div className="mt-8 flex items-center gap-3 rounded-[22px] border border-red-200 bg-red-50/70 p-5 text-sm text-red-700"><CircleAlert size={17} /> {error}。请先运行 start.bat。</div>
        ) : !status ? (
          <div className="flex h-56 items-center justify-center"><Loader2 className="animate-spin text-bronze" /></div>
        ) : (
          <>
            <section className="mt-8 grid gap-4 md:grid-cols-3">
              <div className="paper-card p-5">
                <Server size={18} className="text-bronze" />
                <p className="mt-5 text-[10px] uppercase tracking-[0.18em] text-ink/35">Backend</p>
                <p className="mt-1 text-[18px] font-medium">{health?.status === "ok" ? "运行正常" : "降级运行"}</p>
                <p className="mt-1 text-[10px] text-ink/35">{API_BASE}</p>
              </div>
              <div className="paper-card p-5">
                <Database size={18} className="text-jade" />
                <p className="mt-5 text-[10px] uppercase tracking-[0.18em] text-ink/35">Database</p>
                <p className="mt-1 text-[18px] font-medium">{health?.database === "ok" ? "SQLite 已连接" : "连接异常"}</p>
                <p className="mt-1 text-[10px] text-ink/35">本地文件存储 · 可迁移</p>
              </div>
              <div className="paper-card p-5">
                <KeyRound size={18} className="text-ink/50" />
                <p className="mt-5 text-[10px] uppercase tracking-[0.18em] text-ink/35">AI Mode</p>
                <p className="mt-1 text-[18px] font-medium">{status.effective_mode === "live" ? "真实模型" : "明确标注的模拟模式"}</p>
                <p className="mt-1 text-[10px] text-ink/35">可在 .env 中切换 AI_MODE</p>
              </div>
            </section>

            <section className="mt-8 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              {cards.map((card) => (
                <div key={card.title} className="paper-card p-6">
                  <div className="flex items-start justify-between">
                    <div className="flex h-10 w-10 items-center justify-center rounded-full bg-ink text-paper"><card.icon size={17} /></div>
                    <span className={`badge ${card.good ? "bg-jade/10 text-jade" : card.data.configured ? "bg-amber-500/10 text-amber-700" : "bg-black/[0.05] text-ink/45"}`}>
                      {card.good ? <CheckCircle2 size={11} /> : <CircleAlert size={11} />}
                      {card.label}
                    </span>
                  </div>
                  <h2 className="mt-5 text-[16px] font-medium">{card.title}</h2>
                  <p className="mt-1 text-[11px] text-ink/40">{card.data.provider} · {card.data.model}{card.data.version ? ` · ${card.data.version}` : ""}</p>
                  <p className="mt-3 min-h-[40px] text-[11px] leading-5 text-ink/45">{card.data.message}</p>
                </div>
              ))}
            </section>

            <section className="mt-8 paper-card overflow-hidden">
              <div className="border-b border-black/[0.07] px-6 py-5">
                <h2 className="display text-[26px]">联网图片与 3D 能力</h2>
                <p className="mt-1 text-[11px] text-ink/40">没有配置的服务不会被伪装成成功。</p>
              </div>
              <div className="divide-y divide-black/[0.06]">
                <div className="flex items-center gap-4 px-6 py-4">
                  <ImageIcon size={17} className="text-sky-700" />
                  <div className="min-w-0 flex-1"><p className="text-[13px] font-medium">联网图片补全</p><p className="mt-0.5 text-[10px] text-ink/35">{status.image_search.message}</p></div>
                  <span className={`badge ${status.image_search.ready ? "bg-jade/10 text-jade" : "bg-black/[0.05] text-ink/45"}`}>
                    {status.image_search.ready ? "已启用" : "未启用"}
                  </span>
                </div>
                <div className="flex items-center gap-4 px-6 py-4">
                  <Move3d size={17} className="text-ink/45" />
                  <div className="min-w-0 flex-1"><p className="text-[13px] font-medium">上传上限</p><p className="mt-0.5 text-[10px] text-ink/35">图片与文档 512MB · 3D 模型 600MB · 单批 2048MB</p></div>
                  <span className="badge bg-black/[0.05] text-ink/45">可配置</span>
                </div>
                <div className="flex items-center gap-4 px-6 py-4">
                  <Move3d size={17} className="text-ink/45" />
                  <div className="min-w-0 flex-1"><p className="text-[13px] font-medium">图生 3D（Tripo API）</p><p className="mt-0.5 text-[10px] text-ink/35">{status.image_to_3d.message}</p></div>
                  <span className={`badge ${status.image_to_3d.online ? "bg-jade/10 text-jade" : status.image_to_3d.configured ? "bg-amber-500/10 text-amber-700" : "bg-black/[0.05] text-ink/45"}`}>
                    {status.image_to_3d.online ? "在线" : status.image_to_3d.configured ? "离线" : "未配置"}
                  </span>
                </div>
              </div>
            </section>

            <section className="mt-8 rounded-[24px] bg-ink p-6 text-paper md:p-8">
              <div className="flex flex-col justify-between gap-5 md:flex-row md:items-center">
                <div>
                  <p className="text-[10px] uppercase tracking-[0.22em] text-white/35">Need help?</p>
                  <h2 className="display mt-2 text-[28px]">配置真实 API 与迁移说明</h2>
                  <p className="mt-2 max-w-xl text-[11px] leading-6 text-white/45">详细的注册步骤、环境变量、数据库备份、展览导入导出和常见错误处理见项目文档。</p>
                </div>
                <div className="flex shrink-0 gap-2">
                  <a href={`${API_BASE}/docs`} target="_blank" rel="noreferrer" className="btn-secondary !border-white/15 !bg-white/10 !text-paper hover:!bg-white/20">API 文档 <ExternalLink size={13} /></a>
                  <Link href="/projects" className="btn-primary !bg-paper !text-ink hover:!bg-white">返回展览</Link>
                </div>
              </div>
            </section>
          </>
        )}
      </div>
    </main>
  );
}
