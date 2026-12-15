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
    return <main className="mx-auto max-w-xl px-5 py-24 text-center"><h1 className="display text-3xl">无法打开策展文案</h1><p className="mt-3 text-sm text-ink/45">{error}</p></main>;
  }

  return (
    <main className="pb-24">
      <div className="mx-auto max-w-[1100px] px-5 pt-8 md:px-8">
        <div className="flex items-center justify-between gap-3">
          <Link href={`/studio/${exhibition.id}`} className="inline-flex items-center gap-1.5 text-[13px] text-ink/50 transition-colors hover:text-ink"><ArrowLeft size={14} /> 返回工作台</Link>
          <div className="flex gap-2">
            <button onClick={() => window.print()} className="btn-ghost"><Printer size={14} /> 打印</button>
            <Link href={`/exhibitions/${exhibition.id}/view`} className="btn-primary !px-5 !py-2.5">进入展厅 <ArrowUpRight size={14} /></Link>
          </div>
        </div>

        <header className="mt-10 grid gap-10 border-b border-black/[0.09] pb-12 md:grid-cols-[1fr_300px]">
          <div>
            <h1 className="display text-[44px] leading-[1.1] md:text-[60px]">{exhibition.title}</h1>
            <p className="mt-6 max-w-[660px] text-[15px] leading-8 text-ink/60">{exhibition.summary}</p>
            <div className="mt-8 flex flex-wrap gap-x-8 gap-y-2 text-[12px] text-ink/40">
              <span>主题 · {exhibition.theme || "未设定"}</span>
              <span>目标观众 · {exhibition.target_audience}</span>
              <span>更新于 {formatDate(exhibition.updated_at)}</span>
            </div>
          </div>
          <div className="relative overflow-hidden rounded-[22px] bg-porcelain">
            {exhibition.cover?.file_available ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={assetUrl(exhibition.cover.file_url)} alt={exhibition.title} className="aspect-[4/5] h-full w-full object-cover" />
            ) : (
              <div className="flex aspect-[4/5] items-center justify-center text-ink/20"><BookOpen size={40} /></div>
            )}
            <div className="absolute inset-0 bg-gradient-to-t from-black/50 via-transparent to-transparent" />
            <p className="display absolute bottom-4 left-5 text-[22px] text-white">{exhibition.exhibits.length} 件展品</p>
          </div>
        </header>

        <section className="grid gap-8 border-b border-black/[0.09] py-12 md:grid-cols-[0.7fr_1.3fr]">
          <div>
            <h2 className="display text-[28px]">展览前言</h2>
          </div>
          <div className="prose-editorial relative pl-7">
            <Quote size={20} className="absolute left-0 top-1.5 text-bronze/45" />
            <p>{exhibition.curatorial_statement || "策展前言尚未生成。"}</p>
          </div>
        </section>

        {exhibition.generation_notes?.warnings?.length ? (
          <section className="mt-8 rounded-[18px] border border-amber-200/70 bg-amber-50/60 p-5 text-[12px] leading-5 text-amber-900/75">
            <p className="font-medium text-amber-900">生成说明</p>
            {exhibition.generation_notes.warnings.map((warning, index) => <p key={index} className="mt-1">· {warning}</p>)}
          </section>
        ) : null}

        {grouped.map(({ section, exhibits }, sectionIndex) => (
          <section key={section.id} className="border-b border-black/[0.09] py-12">
            <div className="mb-8 flex items-start justify-between gap-6">
              <div>
                <p className="text-[12px] tracking-[0.12em] text-bronze">{String(sectionIndex + 1).padStart(2, "0")}</p>
                <h2 className="display mt-2 text-[32px]">{section.title}</h2>
                {section.description && <p className="mt-2 max-w-xl text-[14px] leading-7 text-ink/50">{section.description}</p>}
              </div>
              <span className="shrink-0 pt-1 text-[12px] text-ink/40">{exhibits.length} 件</span>
            </div>

            <div className="space-y-9">
              {exhibits.map((exhibit) => (
                <article key={exhibit.id} className="grid gap-6 border-t border-black/[0.06] pt-8 md:grid-cols-[200px_1fr]">
                  <div>
                    <div className="aspect-[4/5] overflow-hidden rounded-[16px] bg-porcelain">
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
                        <p className="text-[12px] text-ink/40">
                          {String(exhibit.display_order + 1).padStart(2, "0")}
                          {exhibit.category ? ` · ${exhibit.category}` : ""}
                        </p>
                        <h3 className="display mt-1.5 text-[28px] leading-tight">{exhibit.title}</h3>
                      </div>
                      <Link href={`/studio/${exhibition.id}/exhibits/${exhibit.id}`} className="btn-ghost !px-3 !py-1.5 !text-[12px]"><Pencil size={12} /> 编辑</Link>
                    </div>
                    <div className="mt-4">
                      <p className="text-[12px] text-ink/40">概览</p>
                      <p className="mt-1.5 text-[14px] leading-7 text-ink/70">{exhibit.introduction || "暂无概览"}</p>
                    </div>
                    <div className="mt-4">
                      <p className="text-[12px] text-ink/40">介绍</p>
                      <p className="mt-1.5 text-[13px] leading-7 text-ink/55">{exhibit.detailed_description || "暂无介绍"}</p>
                    </div>
                  </div>
                </article>
              ))}
            </div>
          </section>
        ))}

        <section className="py-12">
          <div className="mb-6 flex items-end justify-between">
            <h2 className="display text-[28px]">参考资料</h2>
            <span className="text-[12px] text-ink/40">{exhibition.sources.length} 条记录</span>
          </div>
          {exhibition.sources.length ? (
            <div className="overflow-hidden rounded-[18px] border border-black/[0.08]">
              {exhibition.sources.map((source) => (
                <div key={source.id} className="grid gap-2 border-b border-black/[0.06] bg-white/45 px-5 py-4 last:border-0 md:grid-cols-[1fr_180px_40px] md:items-center">
                  <div>
                    <p className="text-[13px] font-medium">{source.title || "未命名来源"}</p>
                    {source.excerpt && <p className="mt-1 line-clamp-2 text-[12px] leading-5 text-ink/45">{source.excerpt}</p>}
                  </div>
                  <p className="text-[12px] text-ink/45">{source.institution || source.source_type}</p>
                  <div className="flex items-center justify-between gap-2 md:justify-end">
                    {source.url && <a href={source.url} target="_blank" rel="noreferrer" className="text-ink/35 hover:text-ink"><ExternalLink size={13} /></a>}
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="rounded-[18px] border border-dashed border-black/12 p-8 text-center text-[13px] text-ink/40">暂无外部来源记录</p>
          )}
        </section>
      </div>
    </main>
  );
}
