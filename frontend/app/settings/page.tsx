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
    <main className="px-5 pb-24 pt-10 md:px-8 md:pt-14">
      <div className="mx-auto max-w-[1120px]">
        <header className="border-b border-black/[0.08] pb-8">
          <h1 className="display text-[44px] leading-tight md:text-[52px]">服务状态</h1>
          <p className="mt-2 text-[14px] text-ink/50">模型、图片、检索与 3D 服务的连接情况。</p>
        </header>

        {error ? (
          <div className="mt-8 flex items-center gap-3 rounded-[20px] border border-red-200 bg-red-50/70 p-5 text-sm text-red-700">
            <CircleAlert size={17} /> {error}，请确认后端服务已启动。
          </div>
        ) : !status ? (
          <div className="flex h-56 items-center justify-center"><Loader2 className="animate-spin text-bronze" /></div>
        ) : (
          <>
            <section className="mt-8 grid gap-4 md:grid-cols-3">
              <div className="paper-card p-5">
                <div className="flex items-center gap-2 text-[12px] text-ink/45"><Server size={14} /> 后端服务</div>
                <p className="mt-4 text-[18px] font-medium">{health?.status === "ok" ? "运行正常" : "降级运行"}</p>
                <p className="mt-1 text-[12px] text-ink/35">本地服务运行中</p>
              </div>
              <div className="paper-card p-5">
                <div className="flex items-center gap-2 text-[12px] text-ink/45"><Database size={14} /> 数据存储</div>
                <p className="mt-4 text-[18px] font-medium">{health?.database === "ok" ? "SQLite 已连接" : "连接异常"}</p>
                <p className="mt-1 text-[12px] text-ink/35">本地文件存储</p>
              </div>
              <div className="paper-card p-5">
                <div className="flex items-center gap-2 text-[12px] text-ink/45"><KeyRound size={14} /> 运行模式</div>
                <p className="mt-4 text-[18px] font-medium">{status.effective_mode === "live" ? "真实模型" : "模拟模式"}</p>
                <p className="mt-1 text-[12px] text-ink/35">
                  {status.effective_mode === "live" ? "已接入模型服务" : "未接入真实模型时使用本地模拟"}
                </p>
              </div>
            </section>

            <section className="mt-4 grid gap-4 md:grid-cols-2 xl:grid-cols-4">
              {cards.map((card) => (
                <div key={card.title} className="paper-card p-5">
                  <div className="flex items-start justify-between gap-2">
                    <span className="flex h-9 w-9 items-center justify-center rounded-full bg-ink text-paper"><card.icon size={16} /></span>
                    <span className={`badge ${card.good ? "bg-jade/10 text-jade" : card.data.configured ? "bg-amber-500/10 text-amber-700" : "bg-black/[0.05] text-ink/45"}`}>
                      {card.good ? <CheckCircle2 size={11} /> : <CircleAlert size={11} />}
                      {card.label}
                    </span>
                  </div>
                  <h2 className="mt-5 text-[15px] font-medium">{card.title}</h2>
                  <p className="mt-1 truncate text-[12px] text-ink/40">{card.data.provider} · {card.data.model}{card.data.version ? ` · ${card.data.version}` : ""}</p>
                  <p className="mt-3 min-h-[40px] text-[12px] leading-5 text-ink/50">{card.data.message}</p>
                </div>
              ))}
            </section>

            <section className="paper-card mt-8 overflow-hidden">
              <div className="border-b border-black/[0.06] px-6 py-4">
                <h2 className="display text-[22px]">检索与上传</h2>
              </div>
              <div className="divide-y divide-black/[0.06]">
                <div className="flex items-center gap-4 px-6 py-4">
                  <ImageIcon size={17} className="shrink-0 text-ink/45" />
                  <div className="min-w-0 flex-1">
                    <p className="text-[13px] font-medium">联网图片补全</p>
                    <p className="mt-0.5 text-[12px] text-ink/45">{status.image_search.message}</p>
                  </div>
                  <span className={`badge ${status.image_search.ready ? "bg-jade/10 text-jade" : "bg-black/[0.05] text-ink/45"}`}>
                    {status.image_search.ready ? "已启用" : "未启用"}
                  </span>
                </div>
                <div className="flex items-center gap-4 px-6 py-4">
                  <Server size={17} className="shrink-0 text-ink/45" />
                  <div className="min-w-0 flex-1">
                    <p className="text-[13px] font-medium">上传上限</p>
                    <p className="mt-0.5 text-[12px] text-ink/45">图片与文档 512MB · 3D 模型 600MB · 单批 2048MB</p>
                  </div>
                </div>
              </div>
            </section>

            <section className="mt-8 flex flex-col justify-between gap-4 rounded-[20px] border border-black/[0.07] bg-white/50 px-6 py-5 sm:flex-row sm:items-center">
              <h2 className="text-[15px] font-medium">需要配置 API 或查看接口？</h2>
              <div className="flex shrink-0 gap-2">
                <a href={`${API_BASE}/docs`} target="_blank" rel="noreferrer" className="btn-secondary">
                  API 文档 <ExternalLink size={13} />
                </a>
                <Link href="/projects" className="btn-ghost">返回展览</Link>
              </div>
            </section>
          </>
        )}
      </div>
    </main>
  );
}
