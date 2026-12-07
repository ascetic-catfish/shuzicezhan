"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
import {
  ArrowLeft,
  ArrowUpRight,
  BookOpen,
  ExternalLink,
  FileText,
  Loader2,
  Pencil,
  Printer,
  Quote,
} from "lucide-react";
import { AssetBadge } from "@/components/Badges";
import { api, assetUrl } from "@/lib/api";
import { formatDate } from "@/lib/format";
import type { Exhibition } from "@/lib/types";

export default function CurationPage() {
  const params = useParams<{ id: string }>();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    api.getExhibition(params.id)
      .then(setExhibition)
      .catch((err) => setError(err instanceof Error ? err.message : "读取失败"))
      .finally(() => setLoading(false));
  }, [params.id]);

  const grouped = useMemo(() => {
    if (!exhibition) return [];
    const groups = exhibition.sections.length ? exhibition.sections : [{ id: "all", title: "展品", description: "", display_order: 0, color: "#b06c3f" }];
    const size = Math.ceil(exhibition.exhibits.length / groups.length) || 1;
    return groups.map((section, index) => ({
      section,
      exhibits: exhibition.exhibits.slice(index * size, index === groups.length - 1 ? undefined : (index + 1) * size),
    }));
  }, [exhibition]);

  if (loading) return <main className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></main>;
  if (error || !exhibition) {
    return <main className="mx-auto max-w-xl px-5 py-24 text-center"><h1 className="display text-3xl">无法打开策展结果</h1><p className="mt-3 text-sm text-ink/45">{error}</p></main>;
  }

  return (
    <main className="pb-24">
      <div className="mx-auto max-w-[1120px] px-5 pt-8 md:px-8">
        <div className="flex items-center justify-between">
          <Link href={`/studio/${exhibition.id}`} className="inline-flex items-center gap-1.5 text-[11px] text-ink/40 hover:text-ink"><ArrowLeft size={13} /> 返回工作台</Link>
          <div className="flex gap-2">
            <button onClick={() => window.print()} className="btn-ghost"><Printer size={14} /> 打印 / PDF</button>
            <Link href={`/exhibitions/${exhibition.id}/view`} className="btn-primary !px-5 !py-2.5">打开 Godot 交接页 <ArrowUpRight size={14} /></Link>
          </div>
        </div>

        <header className="mt-10 grid gap-10 border-b border-black/[0.09] pb-12 md:grid-cols-[1fr_320px]">
          <div>
            <div className="mb-5 text-[10px] uppercase tracking-[0.18em] text-ink/35">个人策展</div>
            <p className="eyebrow mb-4">Curatorial Statement</p>
            <h1 className="display text-[48px] leading-[1.07] md:text-[66px]">{exhibition.title}</h1>
            <p className="mt-6 max-w-[660px] text-[15px] leading-8 text-ink/55">{exhibition.summary}</p>
            <div className="mt-8 flex flex-wrap gap-x-8 gap-y-3 text-[11px] text-ink/35">
              <span>主题 · {exhibition.theme || "未设定"}</span>
              <span>观众 · {exhibition.target_audience}</span>
              <span>生成 · {formatDate(exhibition.updated_at)}</span>
            </div>
          </div>
          <div className="relative overflow-hidden rounded-[24px] bg-porcelain">
            {exhibition.cover?.file_available ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={assetUrl(exhibition.cover.file_url)} alt={exhibition.title} className="aspect-[4/5] h-full w-full object-cover" />
            ) : (
              <div className="flex aspect-[4/5] items-center justify-center text-ink/20"><BookOpen size={40} /></div>
            )}
            <div className="absolute inset-0 bg-gradient-to-t from-black/42 to-transparent" />
            <div className="absolute bottom-5 left-5 text-white">
              <p className="text-[9px] uppercase tracking-[0.24em] text-white/55">Digital Exhibition</p>
              <p className="display mt-1 text-2xl">{exhibition.exhibits.length} 件展品</p>
            </div>
          </div>
        </header>

        <section className="grid gap-10 border-b border-black/[0.09] py-12 md:grid-cols-[0.8fr_1.2fr]">
          <div>
            <p className="eyebrow mb-3">展览前言</p>
            <h2 className="display text-[32px]">先看，再命名。</h2>
          </div>
          <div className="prose-editorial relative pl-7">
            <Quote size={22} className="absolute left-0 top-1 text-bronze/45" />
            <p>{exhibition.curatorial_statement || "策展前言尚未生成。"}</p>
          </div>
        </section>

        {exhibition.generation_notes?.warnings?.length ? (
          <section className="mt-8 rounded-[22px] border border-amber-200/70 bg-amber-50/60 p-5 text-[11px] leading-5 text-amber-900/75">
            <p className="font-medium text-amber-900">生成说明</p>
            {exhibition.generation_notes.warnings.map((warning, index) => <p key={index} className="mt-1">· {warning}</p>)}
          </section>
        ) : null}

        {grouped.map(({ section, exhibits }, sectionIndex) => (
          <section key={section.id} className="border-b border-black/[0.09] py-12">
            <div className="mb-8 flex items-start justify-between gap-6">
              <div>
                <div className="mb-3 flex items-center gap-3">
                  <span className="display text-[13px] text-bronze">{String(sectionIndex + 1).padStart(2, "0")}</span>
                  <span className="h-px w-10 bg-bronze/30" />
                </div>
                <h2 className="display text-[36px]">{section.title}</h2>
                <p className="mt-2 max-w-xl text-sm leading-7 text-ink/45">{section.description}</p>
              </div>
              <span className="text-[10px] uppercase tracking-[0.2em] text-ink/30">{exhibits.length} works</span>
            </div>

            <div className="space-y-8">
              {exhibits.map((exhibit) => (
                <article key={exhibit.id} className="grid gap-5 border-t border-black/[0.06] pt-8 md:grid-cols-[200px_1fr]">
                  <div>
                    <div className="aspect-[4/5] overflow-hidden rounded-[18px] bg-porcelain">
                      {exhibit.cover?.file_available ? (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img src={assetUrl(exhibit.cover.file_url)} alt={exhibit.title} className="h-full w-full object-cover" />
                      ) : (
                        <div className="flex h-full items-center justify-center text-ink/20"><FileText size={26} /></div>
                      )}
                    </div>
                    <div className="mt-3 flex flex-wrap gap-1.5">{exhibit.cover && <AssetBadge ai={exhibit.cover.is_ai_generated} concept={exhibit.cover.source_type === "concept_placeholder"} />}</div>
                  </div>
                  <div>
                    <div className="flex items-start justify-between gap-4">
                      <div>
                        <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">{String(exhibit.display_order + 1).padStart(2, "0")} · {exhibit.category}</p>
                        <h3 className="display mt-2 text-[30px] leading-tight">{exhibit.title}</h3>
                      </div>
                      <Link href={`/studio/${exhibition.id}/exhibits/${exhibit.id}`} className="btn-ghost !px-3 !py-1.5 text-[11px]"><Pencil size={12} /> 编辑</Link>
                    </div>
                    <div className="mt-4">
                      <p className="text-[9px] uppercase tracking-[0.18em] text-ink/30">概览</p>
                      <p className="mt-1.5 text-[14px] leading-7 text-ink/65">{exhibit.introduction || "暂无概览。"}</p>
                    </div>
                    <div className="mt-4">
                      <p className="text-[9px] uppercase tracking-[0.18em] text-ink/30">介绍</p>
                      <p className="mt-1.5 text-[12px] leading-6 text-ink/45">{exhibit.detailed_description || "暂无介绍。"}</p>
                    </div>

                  </div>
                </article>
              ))}
            </div>
          </section>
        ))}

        <section className="py-12">
          <div className="mb-6 flex items-end justify-between">
            <div><p className="eyebrow mb-2">Sources</p><h2 className="display text-[34px]">来源</h2></div>
            <span className="text-[11px] text-ink/35">{exhibition.sources.length} 条记录</span>
          </div>
          {exhibition.sources.length ? (
            <div className="overflow-hidden rounded-[22px] border border-black/[0.08]">
              {exhibition.sources.map((source) => (
                <div key={source.id} className="grid gap-2 border-b border-black/[0.06] bg-white/40 px-5 py-4 last:border-0 md:grid-cols-[1fr_180px_100px] md:items-center">
                  <div>
                    <p className="text-[13px] font-medium">{source.title || "未命名来源"}</p>
                    <p className="mt-1 line-clamp-2 text-[10px] leading-5 text-ink/40">{source.excerpt || "无摘要"}</p>
                  </div>
                  <p className="text-[10px] text-ink/40">{source.institution || source.source_type}</p>
                  <div className="flex items-center justify-between gap-2 md:justify-end">
                    {source.url && <a href={source.url} target="_blank" rel="noreferrer" className="text-ink/35 hover:text-ink"><ExternalLink size={13} /></a>}
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="rounded-[22px] border border-dashed border-black/12 p-8 text-center text-[12px] text-ink/35">当前展览没有外部来源记录。</p>
          )}
        </section>
      </div>
    </main>
  );
}
