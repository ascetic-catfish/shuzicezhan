"use client";

import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import { ArrowLeft, Loader2 } from "lucide-react";
import { AiBadge } from "@/components/Badges";
import ExhibitEditor from "@/components/exhibit/ExhibitEditor";
import Toast, { type ToastState } from "@/components/Toast";
import { api, getAppConfig } from "@/lib/api";
import type { Exhibition, Exhibit } from "@/lib/types";

/**
 * 工作室（已发布展览）里的展品编辑页。
 * 与创建流程第二步的展品抽屉共用 ExhibitEditor，素材只作用于这一件展品，
 * 不再出现「从整个展览素材库里挑封面 / 删别的展品素材」这类越界操作。
 */
export default function ExhibitEditorPage() {
  const params = useParams<{ id: string; exhibitId: string }>();
  const router = useRouter();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [exhibit, setExhibit] = useState<Exhibit | null>(null);
  const [tripoReady, setTripoReady] = useState(false);
  const [webSearchReady, setWebSearchReady] = useState<boolean | undefined>(undefined);
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState<ToastState | null>(null);

  const load = useCallback(async () => {
    try {
      const data = await api.getExhibition(params.id);
      const target = data.exhibits.find((item) => item.id === params.exhibitId);
      if (!target) throw new Error("展品不存在或已被删除");
      setExhibition(data);
      setExhibit(target);
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "读取失败", type: "error" });
    } finally {
      setLoading(false);
    }
  }, [params.exhibitId, params.id]);

  useEffect(() => {
    load();
  }, [load]);

  useEffect(() => {
    let alive = true;
    (async () => {
      const [config, providers] = await Promise.all([
        getAppConfig().catch(() => null),
        api.providers().catch(() => null),
      ]);
      if (!alive) return;
      setTripoReady(Boolean(providers?.image_to_3d.configured || config?.models.tripo_ready));
      if (providers) setWebSearchReady(Boolean(providers.web_search.ready));
    })();
    return () => {
      alive = false;
    };
  }, []);

  if (loading) {
    return <main className="flex min-h-[70vh] items-center justify-center"><Loader2 className="animate-spin text-bronze" /></main>;
  }
  if (!exhibit || !exhibition) {
    return (
      <main className="mx-auto max-w-xl px-5 py-24 text-center">
        <h1 className="display text-3xl">找不到这件展品</h1>
        <Link href={`/studio/${params.id}`} className="btn-primary mt-6">返回工作台</Link>
      </main>
    );
  }

  return (
    <main className="pb-20">
      <div className="mx-auto max-w-[1000px] px-5 pt-8 md:px-8">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <Link href={`/studio/${params.id}`} className="inline-flex items-center gap-1.5 text-[11px] text-ink/40 hover:text-ink">
            <ArrowLeft size={13} /> 返回「{exhibition.title}」
          </Link>
          <span className="text-[10px] text-ink/30">与创建流程的展品编辑是同一界面</span>
        </div>

        <header className="mt-7">
          <div className="flex flex-wrap items-center gap-2">
            <span className="text-[10px] uppercase tracking-[0.2em] text-ink/35">Exhibit {String(exhibit.display_order + 1).padStart(2, "0")}</span>
            <AiBadge mode={exhibition.ai_mode} />
          </div>
          <h1 className="display mt-2 text-[38px] leading-tight md:text-[46px]">{exhibit.title}</h1>
          <p className="mt-2 text-[11px] text-ink/35">
            更新于 {exhibit.updated_at ? new Date(exhibit.updated_at).toLocaleString("zh-CN") : "—"} · 素材只作用于这件展品，不会影响其他展品的图片与模型
          </p>
        </header>

        <div className="mt-6 overflow-hidden rounded-[24px] border border-black/[0.07] bg-[#f7f2e8] shadow-soft">
          <ExhibitEditor
            exhibition={exhibition}
            exhibit={exhibit}
            tripoReady={tripoReady}
            webSearchReady={webSearchReady}
            variant="page"
            initialTab="text"
            onRefresh={load}
            onToast={(message, type = "success") => setToast({ message, type })}
            onDeleted={() => router.push(`/studio/${params.id}`)}
          />
        </div>
      </div>
      <Toast toast={toast} onClose={() => setToast(null)} />
    </main>
  );
}
