"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import {
  ArrowRight,
  Box,
  Camera,
  ChevronRight,
  Clapperboard,
  Compass,
  Layers3,
  Move3d,
  ScanSearch,
  Sparkles,
} from "lucide-react";
import { api, assetUrl } from "@/lib/api";
import { HALLS } from "@/lib/halls";
import type { ExhibitionSummary, Stats } from "@/lib/types";
import ExhibitionCard from "@/components/ExhibitionCard";
import Footer from "@/components/Footer";

const workflow = [
  { icon: ScanSearch, title: "识读资料", text: "图片、PDF、文档与 3D 模型统一入库，分批解析。" },
  { icon: Sparkles, title: "生成策展", text: "整理展品、撰写前言与展签，并标记素材缺口。" },
  { icon: Layers3, title: "场馆布展", text: "按所选场馆的固定展位依次分配展品与展签。" },
  { icon: Compass, title: "桌面参观", text: "导出展览包，在 Godot 桌面客户端中漫步参观。" },
];

export default function HomePage() {
  const [recent, setRecent] = useState<ExhibitionSummary[]>([]);
  const [stats, setStats] = useState<Stats | null>(null);
  const [online, setOnline] = useState<boolean | null>(null);

  useEffect(() => {
    let active = true;
    Promise.all([api.listExhibitions(), api.stats(), api.health()])
      .then(([items, nextStats]) => {
        if (!active) return;
        setRecent(items.slice(0, 3));
        setStats(nextStats);
        setOnline(true);
      })
      .catch(() => active && setOnline(false));
    return () => {
      active = false;
    };
  }, []);

  const covers = recent.flatMap((item) => (item.cover?.file_available ? [assetUrl(item.cover.file_url)] : []));

  return (
    <main>
      <section className="relative overflow-hidden px-5 pb-20 pt-14 md:px-8 md:pb-28 md:pt-20">
        <div className="hero-grid pointer-events-none absolute inset-0" />
        <div className="absolute -left-40 top-20 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[120px]" />
        <div className="absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[130px]" />

        <div className="relative mx-auto grid max-w-[1280px] items-center gap-14 lg:grid-cols-[1.04fr_0.96fr]">
          <div className="max-w-[640px]">
            <div className="mb-7 flex items-center gap-3">
              <span className="h-px w-8 bg-bronze" />
              <span className="eyebrow">AI Curation × Spatial Storytelling</span>
            </div>
            <h1 className="display max-w-[700px] text-[52px] leading-[1.08] tracking-[-0.045em] sm:text-[62px] lg:text-[68px]">
              让收藏，
              <br />
              成为<span className="relative inline-block italic text-bronze">
                可行走
                <svg className="absolute -bottom-2 left-0 w-full" height="8" viewBox="0 0 200 8" fill="none" preserveAspectRatio="none">
                  <path d="M1 5.5C48 1.5 116 1.5 199 4" stroke="#b06c3c" strokeWidth="2" strokeLinecap="round" opacity="0.55" />
                </svg>
              </span>
              的展览。
            </h1>
            <p className="mt-7 max-w-[520px] text-[15px] leading-8 text-ink/55">
              上传图片、文字和 3D 模型，系统会自动识别展品、组织策展文本、分配场馆展位，
              并可导出到 Godot 桌面客户端，在六座可复用场馆中漫步参观。
            </p>
            <div className="mt-9 flex flex-wrap items-center gap-3">
              <Link href="/create" className="btn-primary !px-7 !py-3.5">
                开始个人策展 <ArrowRight size={16} />
              </Link>
              {recent[0] && (
                <Link href={`/exhibitions/${recent[0].id}/view`} className="btn-ghost">
                  查看最近展览与 Godot 交接 <ChevronRight size={15} />
                </Link>
              )}
            </div>
            <div className="mt-12 flex flex-wrap items-center gap-x-9 gap-y-4 text-[11px] text-ink/40">
              <span className="inline-flex items-center gap-2"><span className="h-1.5 w-1.5 rounded-full bg-jade" /> {stats?.published ?? 0} 场已生成展览</span>
              <span className="inline-flex items-center gap-2"><Box size={13} /> {stats?.exhibits ?? 0} 件展品</span>
              <span className="inline-flex items-center gap-2"><Move3d size={13} /> 六座主题场馆</span>
              <span className={`inline-flex items-center gap-2 ${online === false ? "text-red-500" : ""}`}>
                <span className={`h-1.5 w-1.5 rounded-full ${online === false ? "bg-red-500" : "bg-jade"}`} />
                {online === null ? "连接中" : online ? "本地服务在线" : "后端未启动"}
              </span>
            </div>
          </div>

          <div className="relative mx-auto w-full max-w-[560px] lg:mr-0">
            <div className="absolute -inset-6 rounded-[50%] bg-gradient-to-br from-bronze/10 via-transparent to-jade/10 blur-2xl" />
            <div className="relative aspect-[0.9] animate-float">
              <div className="absolute left-[8%] top-[3%] h-[72%] w-[64%] rotate-[-5deg] overflow-hidden rounded-[20px] border border-black/10 bg-porcelain shadow-soft">
                {covers[1] || HALLS[0].hero ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={HALLS[0].hero} alt="博物馆纪实场馆" className="h-full w-full object-cover" onError={(event) => { event.currentTarget.style.opacity = "0"; }} />
                ) : (
                  <div className="h-full w-full bg-gradient-to-br from-[#d9cbb8] to-[#9d8266]" />
                )}
                <div className="absolute inset-0 bg-gradient-to-t from-black/35 to-transparent" />
                <span className="absolute bottom-4 left-4 text-[10px] uppercase tracking-[0.2em] text-white/70">Exhibit 02</span>
              </div>
              <div className="absolute right-[2%] top-[14%] h-[58%] w-[52%] rotate-[5deg] overflow-hidden rounded-[20px] border border-white/30 bg-ink shadow-soft">
                {covers[2] || HALLS[3].hero ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={HALLS[3].hero} alt="科技沉浸场馆" className="h-full w-full object-cover opacity-90" onError={(event) => { event.currentTarget.style.opacity = "0"; }} />
                ) : (
                  <div className="flex h-full items-center justify-center bg-gradient-to-br from-[#27332f] to-[#121815]"><Move3d size={42} className="text-white/20" /></div>
                )}
                <div className="absolute inset-0 bg-gradient-to-t from-black/50 to-transparent" />
                <span className="absolute bottom-4 left-4 flex items-center gap-2 text-[10px] uppercase tracking-[0.2em] text-white/70"><span className="h-1.5 w-1.5 rounded-full bg-jade" /> Live Room</span>
              </div>
              <div className="absolute bottom-[4%] left-[4%] w-[76%] rounded-[22px] border border-black/10 bg-white/85 p-5 shadow-soft backdrop-blur-md">
                <div className="mb-4 flex items-center justify-between">
                  <div>
                    <p className="text-[9px] uppercase tracking-[0.24em] text-ink/35">Current Exhibition</p>
                    <p className="display mt-1 max-w-[260px] truncate text-[22px]">{recent[0]?.title || "物的回声：私人收藏"}</p>
                  </div>
                  <span className="flex h-8 w-8 items-center justify-center rounded-full bg-ink text-paper"><Camera size={14} /></span>
                </div>
                <div className="flex items-center justify-between border-t border-black/[0.07] pt-3 text-[10px] text-ink/40">
                  <span>{recent[0]?.exhibit_count || 10} 件展品 · 个人策展</span>
                  <div className="flex -space-x-1.5">
                    {covers.slice(0, 3).map((cover, index) => (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img key={index} src={cover} alt="" className="h-6 w-6 rounded-full border-2 border-white object-cover" />
                    ))}
                  </div>
                </div>
              </div>
              <div className="absolute bottom-[15%] right-[2%] rounded-2xl border border-black/10 bg-paper/90 px-3 py-2 text-[9px] uppercase tracking-[0.18em] text-ink/45 shadow-card backdrop-blur">
                <Clapperboard size={13} className="mb-1 text-bronze" />
                可交互 · 可编辑
              </div>
            </div>
          </div>
        </div>
      </section>

      <section className="px-5 py-14 md:px-8 md:py-16">
        <div className="mx-auto flex max-w-[1280px] flex-col justify-between gap-5 rounded-[28px] bg-[#29231d] p-8 text-paper md:flex-row md:items-center md:p-10">
          <div>
            <p className="eyebrow mb-3 text-white/40">Personal Curation</p>
            <h2 className="display text-[34px]">从你的资料，开始一场展览。</h2>
            <p className="mt-3 max-w-xl text-sm leading-7 text-white/55">上传图片与文字，逐步校对展品、补充素材、生成 3D 并选择展厅。</p>
          </div>
          <Link href="/create" className="btn-primary shrink-0 !bg-paper !text-ink">开始个人策展 <ArrowRight size={16} /></Link>
        </div>
      </section>

      <section className="border-y border-black/[0.07] bg-[#eee8dc]/60 px-5 py-20 md:px-8">
        <div className="mx-auto max-w-[1280px]">
          <div className="mb-12 flex flex-col justify-between gap-4 md:flex-row md:items-end">
            <div>
              <p className="eyebrow mb-4">The Workflow</p>
              <h2 className="display text-[40px] leading-tight md:text-[50px]">从一份资料，到一段可步入的叙事。</h2>
            </div>
            <p className="text-[11px] uppercase tracking-[0.2em] text-ink/35">不是静态演示页 · 每一步都可操作</p>
          </div>
          <div className="grid gap-px overflow-hidden rounded-[24px] border border-black/[0.08] bg-black/[0.08] md:grid-cols-4">
            {workflow.map((item, index) => (
              <div key={item.title} className="bg-paper/95 p-7 md:p-8">
                <div className="flex items-center justify-between">
                  <span className="flex h-10 w-10 items-center justify-center rounded-full bg-ink text-paper"><item.icon size={17} /></span>
                  <span className="display text-3xl text-black/10">0{index + 1}</span>
                </div>
                <h3 className="mt-8 text-[17px] font-medium">{item.title}</h3>
                <p className="mt-2 text-[12px] leading-6 text-ink/45">{item.text}</p>
              </div>
            ))}
          </div>
          <div className="mt-8 flex flex-wrap gap-3">
            {HALLS.map((hall) => (
              <span key={hall.id} className="inline-flex items-center gap-2 rounded-full border border-black/[0.08] bg-white/40 px-3.5 py-2 text-[11px] text-ink/50">
                <span className="h-2.5 w-2.5 rounded-full" style={{ backgroundColor: hall.colors.accent }} />
                {hall.name}
              </span>
            ))}
          </div>
        </div>
      </section>

      <section className="relative overflow-hidden border-y border-black/[0.07] bg-[#29231d] px-5 py-20 text-paper md:px-8 md:py-24">
        <div className="absolute -left-40 top-0 h-[520px] w-[520px] rounded-full bg-bronze/15 blur-[140px]" />
        <div className="absolute -right-40 bottom-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[140px]" />
        <div className="relative mx-auto max-w-[1280px]">
          <div className="flex flex-col justify-between gap-5 md:flex-row md:items-end">
            <div>
              <p className="mb-4 text-[11px] uppercase tracking-[0.26em] text-bronze">Six Reusable Halls</p>
              <h2 className="display text-[40px] leading-tight md:text-[54px]">六座主题展厅，<br className="hidden md:block" />同一套展览内容。</h2>
            </div>
            <p className="max-w-sm text-sm leading-7 text-white/45">
              每座展厅拥有独立的建筑语言、材质、灯光与展陈系统。策展完成后可随时切换风格，
              展品、展签和编辑内容保持不变。
            </p>
          </div>
          <div className="mt-10 grid gap-4 md:grid-cols-2 lg:grid-cols-3">
            {HALLS.map((hall, index) => (
              <Link
                key={hall.id}
                href={`/create&hall=${hall.id}`}
                className="group relative overflow-hidden rounded-[26px] border border-white/10 bg-white/[0.04] transition-all duration-300 hover:-translate-y-1 hover:border-white/25 hover:bg-white/[0.07]"
              >
                <div className="relative aspect-[16/10] overflow-hidden" style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}>
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={hall.preview} alt={`${hall.name}展厅`} className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]" onError={(event) => { event.currentTarget.style.display = "none"; }} />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/65 via-transparent to-transparent" />
                  <div className="absolute left-4 top-4 flex items-center gap-2">
                    <span className="rounded-full border border-white/15 bg-black/30 px-2.5 py-1 text-[8px] uppercase tracking-[0.2em] text-white/65 backdrop-blur">0{index + 1} / Hall</span>
                    <span className="rounded-full border border-white/15 bg-black/30 px-2.5 py-1 text-[8px] text-white/50 backdrop-blur">{hall.keywords[0]}</span>
                  </div>
                  <div className="absolute bottom-4 left-4 right-4 flex items-end justify-between text-white">
                    <div>
                      <p className="text-[8px] uppercase tracking-[0.22em] text-white/50">{hall.english}</p>
                      <h3 className="display mt-1 text-[26px] leading-none">{hall.name}</h3>
                    </div>
                    <span className="flex h-8 w-8 items-center justify-center rounded-full border border-white/20 bg-white/10 transition-transform group-hover:rotate-45"><ArrowRight size={14} /></span>
                  </div>
                </div>
                <div className="p-4">
                  <p className="text-[11px] leading-6 text-white/50">{hall.tagline}</p>
                  <div className="mt-3 flex flex-wrap gap-1.5">
                    {hall.keywords.slice(0, 3).map((keyword) => <span key={keyword} className="rounded-full border border-white/10 px-2 py-0.5 text-[8px] text-white/40">{keyword}</span>)}
                  </div>
                </div>
              </Link>
            ))}
          </div>
          <div className="mt-8 flex flex-col justify-between gap-3 border-t border-white/10 pt-5 text-[10px] text-white/35 sm:flex-row sm:items-center">
            <span className="inline-flex items-center gap-2"><Sparkles size={12} className="text-bronze" /> 建筑、材质、灯光、展台与展签全部由配置驱动，可复用、可扩展。</span>
            <Link href="/create" className="inline-flex items-center gap-1 text-white/60 hover:text-white">先上传主题与素材，第 3 步再定展厅 <ArrowRight size={12} /></Link>
          </div>
        </div>
      </section>

      <section className="px-5 py-20 md:px-8 md:py-24">
        <div className="mx-auto max-w-[1280px]">
          <div className="mb-9 flex items-end justify-between">
            <div>
              <p className="eyebrow mb-4">Recent Exhibitions</p>
              <h2 className="display text-[40px] md:text-[50px]">最近的展览</h2>
            </div>
            <Link href="/projects" className="btn-secondary hidden md:inline-flex">全部展览 <ArrowRight size={14} /></Link>
          </div>
          {recent.length ? (
            <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {recent.map((exhibition) => <ExhibitionCard key={exhibition.id} exhibition={exhibition} />)}
            </div>
          ) : (
            <div className="rounded-[28px] border border-dashed border-black/15 bg-white/30 px-6 py-14 text-center">
              <p className="display text-2xl">{online === false ? "后端服务尚未启动" : "还没有展览"}</p>
              <p className="mt-2 text-sm text-ink/45">{online === false ? "运行 start.bat 后，示例展厅会自动出现在这里。" : "创建第一场展览，或运行种子脚本载入 10 件玩偶示例。"}</p>
              <Link href="/create" className="btn-primary mt-6">开始策展 <ArrowRight size={15} /></Link>
            </div>
          )}
        </div>
      </section>

      <section className="px-5 pb-24 md:px-8">
        <div className="mx-auto max-w-[1280px] overflow-hidden rounded-[32px] bg-ink px-7 py-12 text-paper md:px-14 md:py-16">
          <div className="grid items-center gap-8 md:grid-cols-[1.2fr_0.8fr]">
            <div>
              <p className="mb-4 text-[11px] uppercase tracking-[0.26em] text-bronze">One Platform, Complete Loop</p>
              <h2 className="display text-[38px] leading-tight md:text-[50px]">上传、生成、编辑、参观。<br />全流程都在这里发生。</h2>
            </div>
            <div className="flex flex-col gap-3 md:items-end">
              <Link href="/create" className="btn-primary !bg-paper !text-ink hover:!bg-white">创建一场展览 <ArrowRight size={15} /></Link>
              <Link href="/projects" className="text-sm text-paper/50 hover:text-paper">浏览已有项目 <ChevronRight size={13} className="inline" /></Link>
            </div>
          </div>
        </div>
      </section>
      <Footer />
    </main>
  );
}
