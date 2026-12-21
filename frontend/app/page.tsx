"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import {
  ArrowRight,
  ArrowUpRight,
  ChevronRight,
  Compass,
  Layers3,
  ScanSearch,
  UploadCloud,
} from "lucide-react";
import { api } from "@/lib/api";
import { HALLS, hallInfo } from "@/lib/halls";
import type { ExhibitionSummary } from "@/lib/types";
import ExhibitionCard from "@/components/ExhibitionCard";
import Footer from "@/components/Footer";

const workflow = [
  { icon: UploadCloud, title: "上传资料", text: "图片、文档与 3D 模型" },
  { icon: ScanSearch, title: "识别整理", text: "自动拆分展品并整理文案" },
  { icon: Layers3, title: "选馆布展", text: "选定展厅，生成主题与落位" },
  { icon: Compass, title: "进入展厅", text: "在浏览器里漫步参观" },
];

export default function HomePage() {
  const [recent, setRecent] = useState<ExhibitionSummary[]>([]);
  const [online, setOnline] = useState<boolean | null>(null);

  useEffect(() => {
    let active = true;
    Promise.all([api.listExhibitions(), api.health()])
      .then(([items]) => {
        if (!active) return;
        setRecent(items.slice(0, 3));
        setOnline(true);
      })
      .catch(() => active && setOnline(false));
    return () => {
      active = false;
    };
  }, []);

  const latest = recent[0];

  return (
    <main>
      <section className="relative overflow-hidden px-5 pb-16 pt-12 md:px-8 md:pb-24 md:pt-16">
        <div className="hero-grid pointer-events-none absolute inset-0" />
        <div className="pointer-events-none absolute -left-40 top-16 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="pointer-events-none absolute -right-40 top-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[140px]" />

        <div className="relative mx-auto grid max-w-[1240px] items-center gap-14 lg:grid-cols-[1.02fr_0.98fr]">
          <div className="max-w-[600px]">
            <h1 className="display text-[48px] leading-[1.14] tracking-[-0.02em] sm:text-[60px] lg:text-[68px]">
              让收藏，
              <br />
              成为
              <span className="relative inline-block text-bronze">
                可行走
                <svg className="absolute -bottom-2 left-0 w-full" height="8" viewBox="0 0 200 8" fill="none" preserveAspectRatio="none">
                  <path d="M1 5.5C48 1.5 116 1.5 199 4" stroke="#a5612f" strokeWidth="2" strokeLinecap="round" opacity="0.5" />
                </svg>
              </span>
              的展览。
            </h1>
            <div className="mt-12 flex flex-wrap items-center gap-3">
              <Link href="/create" className="btn-primary !px-7 !py-3.5 !text-[14px]">
                开始策展 <ArrowRight size={16} />
              </Link>
              {latest && (
                <Link href={`/exhibitions/${latest.id}/view`} className="btn-ghost !px-4 !py-2.5">
                  查看最近展览 <ChevronRight size={15} />
                </Link>
              )}
            </div>
          </div>

          <div className="relative mx-auto w-full max-w-[540px] lg:mr-0">
            <div className="absolute -inset-8 rounded-[48px] bg-gradient-to-br from-bronze/10 via-transparent to-jade/10 blur-3xl" />
            <div className="relative aspect-[0.94]">
              <div className="absolute left-[4%] top-[2%] h-[70%] w-[64%] -rotate-[3deg] overflow-hidden rounded-[22px] border border-black/10 bg-porcelain shadow-soft">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={hallInfo("museum").hero}
                  alt="博物馆纪实场馆"
                  className="h-full w-full object-cover"
                  onError={(event) => { event.currentTarget.style.opacity = "0"; }}
                />
                <div className="absolute inset-0 bg-gradient-to-t from-black/30 via-transparent to-transparent" />
              </div>
              <div className="absolute right-0 top-[16%] h-[56%] w-[50%] rotate-[4deg] overflow-hidden rounded-[22px] border border-white/20 bg-ink shadow-soft">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={hallInfo("tech").hero}
                  alt="科技沉浸场馆"
                  className="h-full w-full object-cover opacity-95"
                  onError={(event) => { event.currentTarget.style.opacity = "0"; }}
                />
                <div className="absolute inset-0 bg-gradient-to-t from-black/45 via-transparent to-transparent" />
              </div>

              <div className="absolute bottom-[2%] left-[2%] w-[80%] rounded-[20px] border border-black/[0.08] bg-white/90 p-5 shadow-soft backdrop-blur-md">
                <p className="text-[11px] tracking-[0.08em] text-ink/40">最近展览</p>
                <p className="display mt-1.5 truncate text-[22px] leading-snug">{latest?.title || "第一场展览，等你开始"}</p>
                <div className="mt-4 flex items-center justify-between border-t border-black/[0.07] pt-3">
                  <span className="text-[12px] text-ink/45">
                    {latest ? `${latest.exhibit_count} 件展品 · ${latest.is_public ? "已公开" : "个人策展"}` : "尚未创建展览"}
                  </span>
                  <Link
                    href={latest ? `/exhibitions/${latest.id}/view` : "/create"}
                    className="flex h-8 w-8 items-center justify-center rounded-full bg-ink text-paper transition-transform hover:-translate-y-0.5"
                    aria-label={latest ? "查看最近展览" : "开始策展"}
                  >
                    <ArrowUpRight size={15} />
                  </Link>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <section className="border-y border-black/[0.07] bg-[#efe9dd]/70 px-5 py-16 md:px-8 md:py-20">
        <div className="mx-auto max-w-[1240px]">
          <div className="mb-10 flex flex-col justify-between gap-3 sm:flex-row sm:items-end">
            <h2 className="display text-[34px] leading-tight md:text-[42px]">从资料到展厅</h2>
            <Link href="/create" className="inline-flex items-center gap-1.5 text-[13px] text-ink/50 transition-colors hover:text-ink">
              新建展览 <ArrowRight size={14} />
            </Link>
          </div>
          <div className="grid gap-px overflow-hidden rounded-[22px] border border-black/[0.07] bg-black/[0.07] md:grid-cols-4">
            {workflow.map((item, index) => (
              <div key={item.title} className="bg-paper px-6 py-7 md:px-7 md:py-8">
                <div className="flex items-center justify-between">
                  <span className="flex h-9 w-9 items-center justify-center rounded-full border border-black/[0.08] bg-white/70 text-ink/70">
                    <item.icon size={16} />
                  </span>
                  <span className="display text-[26px] leading-none text-black/[0.12]">0{index + 1}</span>
                </div>
                <h3 className="mt-7 text-[16px] font-medium">{item.title}</h3>
                <p className="mt-1.5 text-[13px] leading-6 text-ink/50">{item.text}</p>
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="relative overflow-hidden bg-[#1b1713] px-5 py-16 text-paper md:px-8 md:py-24">
        <div className="pointer-events-none absolute -left-40 top-0 h-[520px] w-[520px] rounded-full bg-bronze/15 blur-[150px]" />
        <div className="pointer-events-none absolute -right-40 bottom-0 h-[520px] w-[520px] rounded-full bg-jade/10 blur-[150px]" />
        <div className="relative mx-auto max-w-[1240px]">
          <div className="flex flex-col justify-between gap-5 md:flex-row md:items-end">
            <h2 className="display text-[36px] leading-tight md:text-[48px]">
              六座主题展厅，
              <br className="hidden md:block" />
              同一场展览。
            </h2>
            <Link href="/create" className="inline-flex items-center gap-1.5 text-[13px] text-white/60 transition-colors hover:text-white">
              为展览选择展厅 <ArrowRight size={14} />
            </Link>
          </div>
          <div className="mt-10 grid gap-4 md:grid-cols-2 lg:grid-cols-3">
            {HALLS.map((hall) => (
              <Link
                key={hall.id}
                href={`/create?hall=${hall.id}`}
                className="group overflow-hidden rounded-[20px] border border-white/10 bg-white/[0.04] transition-all duration-300 hover:-translate-y-1 hover:border-white/25 hover:bg-white/[0.07]"
              >
                <div
                  className="relative aspect-[16/10] overflow-hidden"
                  style={{ background: `linear-gradient(135deg, ${hall.colors.wall} 0%, ${hall.colors.floor} 100%)` }}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={hall.preview}
                    alt={`${hall.name}展厅`}
                    className="h-full w-full object-cover transition-transform duration-700 group-hover:scale-[1.04]"
                    onError={(event) => { event.currentTarget.style.display = "none"; }}
                  />
                  <div className="absolute inset-0 bg-gradient-to-t from-black/70 via-black/10 to-transparent" />
                  <div className="absolute bottom-4 left-5 right-5 flex items-end justify-between text-white">
                    <h3 className="display text-[24px] leading-none">{hall.name}</h3>
                    <span className="flex h-8 w-8 items-center justify-center rounded-full border border-white/25 bg-white/10 transition-transform duration-300 group-hover:rotate-45">
                      <ArrowRight size={14} />
                    </span>
                  </div>
                </div>
                <p className="px-5 py-4 text-[13px] text-white/50">{hall.tagline}</p>
              </Link>
            ))}
          </div>
        </div>
      </section>

      <section className="px-5 py-16 md:px-8 md:py-20">
        <div className="mx-auto max-w-[1240px]">
          <div className="mb-9 flex items-end justify-between gap-4">
            <h2 className="display text-[34px] leading-tight md:text-[42px]">最近展览</h2>
            <Link href="/projects" className="inline-flex items-center gap-1.5 text-[13px] text-ink/50 transition-colors hover:text-ink">
              全部展览 <ArrowRight size={14} />
            </Link>
          </div>
          {recent.length ? (
            <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {recent.map((exhibition) => <ExhibitionCard key={exhibition.id} exhibition={exhibition} />)}
            </div>
          ) : (
            <div className="rounded-[22px] border border-dashed border-black/12 bg-white/30 px-6 py-14 text-center">
              <p className="display text-[24px]">{online === false ? "服务未连接" : "还没有展览"}</p>
              <p className="mt-2 text-[13px] text-ink/45">
                {online === false ? "请先启动本地服务。" : "从一份资料开始，创建第一场展览。"}
              </p>
              <Link href="/create" className="btn-primary mt-6">
                新建展览 <ArrowRight size={15} />
              </Link>
            </div>
          )}
        </div>
      </section>

      <Footer />
    </main>
  );
}
