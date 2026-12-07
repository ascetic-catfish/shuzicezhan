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
      setError("方案与展览锁定的场馆不一致，请先回第 3 步按目标场馆重排");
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
        <p className="display text-3xl">无法打开策展规划</p>
        <p className="max-w-md text-sm text-ink/45">{error || "展览不存在"}</p>
        <Link href="/create" className="btn-primary"><ArrowLeft size={14} /> 返回创建</Link>
      </main>
    );
  }

  const themes = plan?.themes || [];
  const totalPlaced = plan?.placements.length || 0;

  return (
    <main className="relative min-h-screen overflow-hidden pb-28 pt-8 md:pt-11">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-[560px]">
        <div className="hero-grid absolute inset-0" />
        <div className="absolute -left-40 top-0 h-[420px] w-[420px] rounded-full bg-bronze/10 blur-[130px]" />
        <div className="absolute -right-32 top-10 h-[380px] w-[380px] rounded-full bg-jade/10 blur-[120px]" />
      </div>

      <div className="relative mx-auto max-w-[1180px] px-5 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href={`/create/hall/${exhibition.id}`} className="inline-flex items-center gap-2 text-[12px] text-ink/45 hover:text-ink">
            <ArrowLeft size={14} /> 返回选馆与规划
          </Link>
          <span className="text-[10px] text-ink/30">{exhibition.theme || "未命名主题"} · {exhibition.exhibits.length} 件展品</span>
        </div>

        <div className="mt-5 rounded-[22px] border border-black/[0.06] bg-white/35 p-3">
          <FlowSteps current={4} exhibitionId={exhibition.id} compact />
        </div>

        <header className="mt-7 max-w-[820px]">
          <p className="eyebrow mb-3">Step 04 · Publish</p>
          <h1 className="display text-[34px] leading-[1.1] md:text-[46px]">确认方案，发布进厅</h1>
          <p className="mt-3 max-w-[720px] text-sm leading-7 text-ink/50">
            这里复核第 3 步按「{plan?.venue_name || "所选场馆"}」排出的主题、动线与落位。确认无误就发布，
            展览会锁定场馆并导出 Godot 展览包，随后进入 3D 场馆参观。
          </p>
        </header>

        {!plan && !error && (
          <section className="mt-7 rounded-[22px] border border-black/[0.07] bg-white/60 p-6">
            <p className="text-sm text-ink">还没有策展方案</p>
            <p className="mt-1 text-[11px] leading-5 text-ink/45">
              先回到第 3 步选一座场馆并完成规划，再回来发布。
            </p>
            <Link href={`/create/hall/${exhibition.id}`} className="btn-primary mt-4 !py-3">
              <ArrowRight size={15} /> 去选馆并规划
            </Link>
          </section>
        )}

        {error && (
          <section className="mt-5 flex items-start gap-2 rounded-2xl border border-red-200/70 bg-red-50/60 px-4 py-3 text-[11px] leading-5 text-red-900/75">
            <AlertTriangle size={13} className="mt-0.5 shrink-0" />
            <span>{error}</span>
          </section>
        )}

        {plan && (
          <>
            <section className="mt-7 rounded-[22px] border border-black/[0.07] bg-white/55 p-6">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <p className="text-[10px] uppercase tracking-[0.2em] text-ink/30">展览命题</p>
                  {plan.title && (
                    <p className="mt-2 max-w-[760px] font-display text-[24px] leading-9 text-ink/85">{plan.title}</p>
                  )}
                  <p className="mt-2 max-w-[760px] text-[15px] leading-7 text-ink/60">
                    {plan.thesis || `${plan.venue_name} · 共 ${plan.exhibit_count} 件展品，分为 ${themes.length} 个主题。`}
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                  <span className="badge bg-ink text-paper"><Sparkles size={11} /> {themes.length} 个主题</span>
                  <span className="badge bg-white/60 text-ink/55"><MapPin size={11} /> {totalPlaced} 个陈列位</span>
                  <span className="badge bg-white/60 text-ink/55"><CheckCircle2 size={11} /> {plan.venue_name}</span>
                </div>
              </div>
              {themes.length > 0 && (
                <div className="mt-4 flex flex-wrap items-center gap-1.5 text-[11px] text-ink/45">
                  <span className="mr-1 text-[10px] uppercase tracking-[0.16em] text-ink/25">观展动线</span>
                  <span className="rounded-full bg-white/60 px-2 py-0.5 text-ink/40">入口门厅</span>
                  {themes.map((theme) => (
                    <Fragment key={`route-${theme.id}`}>
                      <ArrowRight size={11} className="text-ink/25" />
                      <span className="rounded-full bg-white/60 px-2 py-0.5">{theme.room_name}</span>
                    </Fragment>
                  ))}
                </div>
              )}
            </section>

            {plan.venue !== (exhibition.room_style || exhibition.visual_style) && (
              <section className="mt-4 flex items-start gap-2 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[11px] leading-5 text-amber-900/75">
                <AlertTriangle size={13} className="mt-0.5 shrink-0" />
                <span>
                  方案排在「{plan.venue_name}」，但展览当前锁定的场馆不是这一座。请回第 3 步按目标场馆重排，否则进厅会落到不存在的房间。
                  <Link href={`/create/hall/${exhibition.id}`} className="ml-1 underline">去重排</Link>
                </span>
              </section>
            )}

            {plan.exhibit_count !== exhibition.exhibits.length && (
              <section className="mt-4 flex items-start gap-2 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[11px] leading-5 text-amber-900/75">
                <AlertTriangle size={13} className="mt-0.5 shrink-0" />
                <span>
                  这份方案按 {plan.exhibit_count} 件展品生成，当前清单是 {exhibition.exhibits.length} 件，
                  建议点“重新规划”后再进入展厅。
                </span>
              </section>
            )}

            <section className="mt-5 space-y-3">
              {themes.map((theme) => {
                const items = plan.placements.filter((item) => item.room_id === theme.room_id);
                return (
                  <article key={theme.id} className="rounded-[20px] border border-black/[0.07] bg-white/50 p-5">
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div className="min-w-0">
                        <p className="text-[10px] text-ink/30">主题 {String(theme.order).padStart(2, "0")}</p>
                        <h2 className="mt-1 text-[19px] font-medium text-ink/85">{theme.name}</h2>
                        {theme.thesis && <p className="mt-1.5 max-w-[640px] text-[12px] leading-6 text-ink/50">{theme.thesis}</p>}
                      </div>
                      <div className="flex items-center gap-2">
                        <span className="badge bg-bronze/10 text-bronzeDark"><MapPin size={11} /> {theme.room_name}</span>
                        <span className="badge bg-white/60 text-ink/50">{theme.exhibit_count} 件</span>
                      </div>
                    </div>
                    <div className="mt-3 flex flex-wrap gap-1.5">
                      {items.slice(0, 12).map((item) => {
                        const exhibit = exhibition.exhibits.find((row) => row.id === item.exhibit_id);
                        return (
                          <span key={item.exhibit_id} className="rounded-full border border-black/[0.06] bg-white/60 px-2.5 py-1 text-[10px] text-ink/55">
                            {exhibit?.title || item.exhibit_id.slice(0, 6)}
                          </span>
                        );
                      })}
                      {items.length > 12 && <span className="px-2 py-1 text-[10px] text-ink/35">+{items.length - 12}</span>}
                    </div>
                  </article>
                );
              })}
            </section>

            {plan.unused_rooms.length > 0 && (
              <section className="mt-4 rounded-[18px] border border-dashed border-black/[0.08] bg-white/30 px-4 py-3 text-[11px] leading-6 text-ink/40">
                留白展厅：
                {plan.unused_rooms.map((room) => (
                  <span key={room.id} className="ml-1 text-ink/55">{room.name}</span>
                ))}
                <span className="ml-2 text-ink/30">（展品数量不足，暂不启用）</span>
              </section>
            )}

            {plan.warnings.length > 0 && (
              <details className="mt-3 rounded-2xl border border-amber-200/70 bg-amber-50/60 px-4 py-3 text-[10px] leading-5 text-amber-900/75">
                <summary className="flex cursor-pointer items-center gap-2 font-medium text-amber-900">
                  <AlertTriangle size={12} /> {plan.warnings.length} 条规划提示
                </summary>
                <ul className="mt-2 space-y-1.5 pl-4">
                  {plan.warnings.map((warning, index) => <li key={index} className="list-disc">{warning}</li>)}
                </ul>
              </details>
            )}

            <div className="mt-8 flex flex-wrap items-center gap-3">
              <button type="button" onClick={enterHall} disabled={publishing} className="btn-primary !py-3">
                {publishing ? <Loader2 size={15} className="animate-spin" /> : <ArrowRight size={15} />}
                {publishing ? "正在发布…" : "发布并进入展厅"}
              </button>
              <Link href={`/create/hall/${exhibition.id}`} className="btn-secondary">
                <ArrowLeft size={14} /> 回去调整场馆或重排
              </Link>
            </div>
          </>
        )}
      </div>
    </main>
  );
}
