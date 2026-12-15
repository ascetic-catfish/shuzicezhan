"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { Fragment, useCallback, useEffect, useState } from "react";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  CheckCircle2,
  Loader2,
  MapPin,
  Sparkles,
} from "lucide-react";
import FlowSteps from "@/components/create/FlowSteps";
import { api } from "@/lib/api";
import type { CurationPlan, Exhibition, RoomStyle } from "@/lib/types";

export default function PlanPage() {
  const params = useParams<{ id: string }>();
  const router = useRouter();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [plan, setPlan] = useState<CurationPlan | null>(null);
  const [loading, setLoading] = useState(true);
  const [publishing, setPublishing] = useState(false);
  const [error, setError] = useState("");

  const load = useCallback(async () => {
    const [data, planned] = await Promise.all([api.getExhibition(params.id), api.plan(params.id)]);
    setExhibition(data);
    setPlan(planned.plan);
    return { data, plan: planned.plan };
  }, [params.id]);

  useEffect(() => {
    let alive = true;
    (async () => {
      try {
        await load();
        if (!alive) return;
        setLoading(false);
      } catch (err) {
        if (!alive) return;
        setError(err instanceof Error ? err.message : "无法读取展览");
        setLoading(false);
      }
    })();
    return () => {
      alive = false;
    };
  }, [load]);

  async function enterHall() {
    if (!exhibition) return;
    const roomStyle = (exhibition.room_style || exhibition.visual_style || "museum") as RoomStyle;
    if (plan && plan.venue !== roomStyle) {
      setError("方案与展览锁定的展厅不一致，请返回上一步重新生成");
      return;
    }
    setPublishing(true);
    setError("");
    try {
      // 发布必须沿用展览自己的场馆，不能固定成博物馆，否则非博物馆展览
      // 会被塞进博物馆的行走场景，章节与落位全部对不上。
      await api.publish(exhibition.id, roomStyle);
      router.push(`/exhibitions/${exhibition.id}/view`);
    } catch (err) {
      setError(err instanceof Error ? err.message : "进入展厅失败");
      setPublishing(false);
    }
  }

  if (loading) {
    return (
      <div className="flex min-h-[70vh] items-center justify-center">
        <Loader2 className="animate-spin text-bronze" />
      </div>
    );
  }

  if (!exhibition) {
    return (
      <main className="flex min-h-[70vh] flex-col items-center justify-center gap-4 px-5 text-center">
        <p className="display text-3xl">无法打开发布页</p>
        <p className="max-w-md text-sm text-ink/45">{error || "展览不存在"}</p>
        <Link href="/create" className="btn-primary"><ArrowLeft size={14} /> 返回创建</Link>
      </main>
    );
  }

  const themes = plan?.themes || [];
  const totalPlaced = plan?.placements.length || 0;
  const route = ["入口门厅", ...themes.map((theme) => theme.room_name)].filter(
    (name, index, list) => index === 0 || name !== list[index - 1],
  );

  return (
    <main className="relative min-h-screen overflow-hidden pb-28 pt-8 md:pt-10">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[520px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-0 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-32 top-10 h-[380px] w-[380px] rounded-full bg-jade/10 blur-[120px]" />
      </div>

      <div className="relative mx-auto max-w-[1100px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href={`/create/hall/${exhibition.id}`} className="inline-flex items-center gap-2 text-[13px] text-ink/50 transition-colors hover:text-ink">
            <ArrowLeft size={14} /> 返回选择展厅
          </Link>
          <span className="text-[12px] text-ink/40">{exhibition.exhibits.length} 件展品</span>
        </div>

        <div className="mt-5 rounded-2xl border border-black/[0.06] bg-white/40 p-1.5">
          <FlowSteps current={4} exhibitionId={exhibition.id} compact />
        </div>

        <header className="mt-8 max-w-[760px]">
          <h1 className="display text-[36px] leading-[1.12] md:text-[46px]">发布展览</h1>
          <p className="mt-3 text-[14px] text-ink/50">确认策展方案后发布，即可进入展厅参观。</p>
        </header>

        {!plan && !error && (
          <section className="mt-7 rounded-[22px] border border-black/[0.07] bg-white/60 p-6">
            <p className="display text-[22px]">还没有策展方案</p>
            <p className="mt-1.5 text-[13px] text-ink/50">先选择展厅并生成方案，再回来发布。</p>
            <Link href={`/create/hall/${exhibition.id}`} className="btn-primary mt-4 !py-3">
              <ArrowRight size={15} /> 去选择展厅
            </Link>
          </section>
        )}

        {error && (
          <section className="mt-5 flex items-start gap-2 rounded-2xl border border-red-200/70 bg-red-50/70 px-4 py-3 text-[13px] leading-5 text-red-900/80">
            <AlertTriangle size={14} className="mt-0.5 shrink-0" />
            <span>{error}</span>
          </section>
        )}

        {plan && (
          <>
            <section className="mt-7 rounded-[22px] border border-black/[0.07] bg-white/60 p-6 md:p-7">
              {plan.title && (
                <p className="display max-w-[820px] text-[24px] leading-9 md:text-[28px]">{plan.title}</p>
              )}
              <p className="mt-3 max-w-[820px] text-[14px] leading-7 text-ink/60">
                {plan.thesis || `${plan.venue_name} · 共 ${plan.exhibit_count} 件展品，分为 ${themes.length} 个主题。`}
              </p>
              <div className="mt-5 flex flex-wrap items-center gap-2">
                <span className="badge bg-ink text-paper"><Sparkles size={11} /> {themes.length} 个主题</span>
                <span className="badge bg-white/70 text-ink/55"><MapPin size={11} /> {totalPlaced} 个陈列位</span>
                <span className="badge bg-white/70 text-ink/55"><CheckCircle2 size={11} /> {plan.venue_name}</span>
              </div>
              {themes.length > 0 && (
                <div className="mt-5 flex flex-wrap items-center gap-1.5 border-t border-black/[0.06] pt-4 text-[12px] text-ink/50">
                  <span className="mr-1 text-ink/40">观展动线</span>
                  {route.map((name, index) => (
                    <Fragment key={`route-${index}-${name}`}>
                      {index > 0 && <ArrowRight size={11} className="text-ink/30" />}
                      <span className="rounded-full bg-white/70 px-2.5 py-1">{name}</span>
                    </Fragment>
                  ))}
                </div>
              )}
            </section>

            {plan.venue !== (exhibition.room_style || exhibition.visual_style) && (
              <section className="mt-4 flex items-start gap-2 rounded-2xl border border-amber-200/70 bg-amber-50/70 px-4 py-3 text-[13px] leading-5 text-amber-900/80">
                <AlertTriangle size={14} className="mt-0.5 shrink-0" />
                <span>
                  方案位于「{plan.venue_name}」，与当前锁定的展厅不一致。
                  <Link href={`/create/hall/${exhibition.id}`} className="ml-1 underline">去重新生成</Link>
                </span>
              </section>
            )}

            {plan.exhibit_count !== exhibition.exhibits.length && (
              <section className="mt-4 flex items-start gap-2 rounded-2xl border border-amber-200/70 bg-amber-50/70 px-4 py-3 text-[13px] leading-5 text-amber-900/80">
                <AlertTriangle size={14} className="mt-0.5 shrink-0" />
                <span>
                  方案按 {plan.exhibit_count} 件展品生成，当前清单为 {exhibition.exhibits.length} 件，建议重新生成方案后再发布。
                </span>
              </section>
            )}

            <section className="mt-5 space-y-3">
              {themes.map((theme) => {
                const items = plan.placements.filter((item) => item.room_id === theme.room_id);
                return (
                  <article key={theme.id} className="rounded-[20px] border border-black/[0.07] bg-white/55 p-5">
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div className="min-w-0">
                        <p className="text-[12px] text-ink/40">主题 {String(theme.order).padStart(2, "0")}</p>
                        <h2 className="display mt-1 text-[21px] leading-snug text-ink/90">{theme.name}</h2>
                        {theme.thesis && <p className="mt-1.5 max-w-[640px] text-[13px] leading-6 text-ink/55">{theme.thesis}</p>}
                      </div>
                      <div className="flex items-center gap-2">
                        <span className="badge bg-bronze/10 text-bronzeDark"><MapPin size={11} /> {theme.room_name}</span>
                        <span className="badge bg-white/70 text-ink/50">{theme.exhibit_count} 件</span>
                      </div>
                    </div>
                    <div className="mt-3 flex flex-wrap gap-1.5">
                      {items.slice(0, 12).map((item) => {
                        const exhibit = exhibition.exhibits.find((row) => row.id === item.exhibit_id);
                        return (
                          <span key={item.exhibit_id} className="rounded-full border border-black/[0.06] bg-white/70 px-2.5 py-1 text-[12px] text-ink/55">
                            {exhibit?.title || item.exhibit_id.slice(0, 6)}
                          </span>
                        );
                      })}
                      {items.length > 12 && <span className="px-2 py-1 text-[12px] text-ink/35">+{items.length - 12}</span>}
                    </div>
                  </article>
                );
              })}
            </section>

            {plan.unused_rooms.length > 0 && (
              <p className="mt-4 text-[13px] text-ink/45">
                留白展厅：{plan.unused_rooms.map((room) => room.name).join("、")}
              </p>
            )}

            {plan.warnings.length > 0 && (
              <details className="mt-4 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[12px] leading-5 text-amber-900/75">
                <summary className="flex cursor-pointer items-center gap-2 font-medium text-amber-900">
                  <AlertTriangle size={13} /> {plan.warnings.length} 条规划提示
                </summary>
                <ul className="mt-2 space-y-1.5 pl-4">
                  {plan.warnings.map((warning, index) => <li key={index} className="list-disc">{warning}</li>)}
                </ul>
              </details>
            )}

            <div className="mt-8 flex flex-wrap items-center gap-3">
              <button type="button" onClick={enterHall} disabled={publishing} className="btn-primary !py-3.5 !px-7">
                {publishing ? <Loader2 size={15} className="animate-spin" /> : <ArrowRight size={15} />}
                {publishing ? "正在发布…" : "发布并进入展厅"}
              </button>
              <Link href={`/create/hall/${exhibition.id}`} className="btn-secondary">
                <ArrowLeft size={14} /> 返回调整展厅
              </Link>
            </div>
          </>
        )}
      </div>
    </main>
  );
}
