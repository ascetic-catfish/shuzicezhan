"use client";

import { X } from "lucide-react";
import { AiBadge } from "@/components/Badges";
import ExhibitEditor from "@/components/exhibit/ExhibitEditor";
import type { Exhibition, Exhibit } from "@/lib/types";

type ToastType = "success" | "error";

/**
 * 展品编辑抽屉外壳。真正的编辑界面在 ExhibitEditor 里，
 * 工作室的展品编辑页复用同一个组件（page 模式），两处不再是两套 UI。
 */
export default function ExhibitReviewDrawer({
  exhibition,
  exhibit,
  tripoReady,
  webSearchReady,
  initialTab = "text",
  onClose,
  onRefresh,
  onToast,
}: {
  exhibition: Exhibition;
  exhibit: Exhibit;
  tripoReady: boolean;
  webSearchReady?: boolean;
  initialTab?: "text" | "model";
  onClose: () => void;
  onRefresh: () => Promise<void>;
  onToast: (message: string, type?: ToastType) => void;
}) {
  return (
    <div className="fixed inset-0 z-[85] flex justify-end">
      <button className="absolute inset-0 bg-black/55 backdrop-blur-md" onClick={onClose} aria-label="关闭展品校对" />
      <aside className="relative flex h-full w-full max-w-[920px] flex-col overflow-hidden bg-[#f7f2e8] shadow-[-30px_0_100px_rgba(0,0,0,0.35)]">
        <div className="flex shrink-0 items-start justify-between gap-4 border-b border-black/[0.08] px-5 py-4 md:px-7">
          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-2">
              <span className="text-[9px] uppercase tracking-[0.22em] text-ink/35">Exhibit {String(exhibit.display_order + 1).padStart(2, "0")}</span>
              <AiBadge mode={exhibition.ai_mode} />
            </div>
            <h2 className="display mt-2 truncate text-[26px] leading-tight md:text-[30px]">{exhibit.title}</h2>
          </div>
          <button onClick={onClose} className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-ink/45 transition-colors hover:bg-black/[0.06] hover:text-ink" aria-label="关闭">
            <X size={17} />
          </button>
        </div>

        <ExhibitEditor
          exhibition={exhibition}
          exhibit={exhibit}
          tripoReady={tripoReady}
          webSearchReady={webSearchReady}
          variant="drawer"
          initialTab={initialTab}
          onRefresh={onRefresh}
          onToast={onToast}
          onDeleted={onClose}
        />
      </aside>
    </div>
  );
}
