"use client";

/**
 * 通用 3D 模型预览弹窗：模型库、展品抽屉共用。
 * footer 可选，用于在预览时直接放置「关联 / 取消关联」等操作。
 */

import dynamic from "next/dynamic";
import { useState } from "react";
import { Loader2, X } from "lucide-react";
import { assetUrl } from "@/lib/api";
import { formatBytes } from "@/lib/format";
import type { Asset } from "@/lib/types";

const ModelViewer = dynamic(() => import("@/components/ModelViewerCanvas"), {
  ssr: false,
  loading: () => (
    <div className="flex h-full items-center justify-center text-[12px] text-white/45">
      <Loader2 size={16} className="mr-2 animate-spin" /> 正在加载 3D 查看器
    </div>
  ),
});

export default function ModelPreviewModal({
  asset,
  onClose,
  footer,
}: {
  asset: Asset;
  onClose: () => void;
  footer?: React.ReactNode;
}) {
  const [resetKey, setResetKey] = useState(0);
  return (
    <div className="fixed inset-0 z-[90] flex items-center justify-center p-4">
      <button
        className="absolute inset-0 bg-black/60 backdrop-blur-md"
        onClick={onClose}
        aria-label="关闭预览"
      />
      <div className="relative flex max-h-[92vh] w-full max-w-[880px] flex-col overflow-hidden rounded-[24px] border border-black/10 bg-[#f7f2e8] shadow-2xl">
        <div className="flex shrink-0 items-center justify-between gap-3 border-b border-black/[0.08] px-5 py-3.5">
          <div className="min-w-0">
            <p className="truncate text-[14px] font-medium text-ink/90">{asset.original_name}</p>
            <p className="mt-0.5 text-[12px] text-ink/40">
              {formatBytes(asset.size_bytes)}
              {asset.is_ai_reconstruction ? " · Tripo 推断" : ""}
            </p>
          </div>
          <div className="flex shrink-0 items-center gap-2">
            <button
              type="button"
              onClick={() => setResetKey((value) => value + 1)}
              className="btn-secondary !px-3 !py-1.5 !text-[12px]"
            >
              复位视角
            </button>
            <button
              onClick={onClose}
              className="flex h-8 w-8 items-center justify-center rounded-full text-ink/45 transition-colors hover:bg-black/[0.06] hover:text-ink"
              aria-label="关闭"
            >
              <X size={16} />
            </button>
          </div>
        </div>
        <div className="h-[52vh] min-h-[320px] w-full bg-[#16130f]">
          <ModelViewer
            url={assetUrl(asset.file_url)}
            resetKey={resetKey}
            normalizeInferredMaterial={asset.is_ai_reconstruction}
          />
        </div>
        {footer && (
          <div className="flex shrink-0 items-center justify-end gap-2 border-t border-black/[0.08] px-5 py-3">
            {footer}
          </div>
        )}
      </div>
    </div>
  );
}
