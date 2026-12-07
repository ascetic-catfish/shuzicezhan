"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import clsx from "clsx";
import { Box, FileText, Image as ImageIcon, Plus, UploadCloud, X } from "lucide-react";
import { formatBytes } from "@/lib/format";
import { FALLBACK_CONFIG, getAppConfig, uploadLimitMbFor } from "@/lib/api";
import type { AppConfig } from "@/lib/types";

const DEFAULT_ACCEPT = ".jpg,.jpeg,.png,.webp,.pdf,.docx,.doc,.txt,.md,.glb,.gltf,.obj,.bin,.mtl";

export default function Uploader({
  files,
  onChange,
  maxFiles,
  accept,
  allowedExtensions,
  allowModels = true,
  compact = false,
}: {
  files: File[];
  onChange: (files: File[]) => void;
  maxFiles?: number;
  /** Override the input accept list, e.g. the first step only accepts images and documents. */
  accept?: string;
  /** Drop files whose extension is not in this list (drag & drop is not filtered by `accept`). */
  allowedExtensions?: string[];
  allowModels?: boolean;
  compact?: boolean;
}) {
  const inputRef = useRef<HTMLInputElement>(null);
  const [dragging, setDragging] = useState(false);
  const [notice, setNotice] = useState("");
  const [config, setConfig] = useState<AppConfig>(FALLBACK_CONFIG);
  const totalSize = useMemo(() => files.reduce((sum, file) => sum + file.size, 0), [files]);
  const batchLimit = Math.max(1, config.max_batch_upload_mb) * 1024 * 1024;
  const limitFiles = maxFiles || config.max_files_per_upload || 100;
  const acceptList = accept || (config.allowed_extensions.length ? config.allowed_extensions.join(",") : DEFAULT_ACCEPT);
  const perFileLimit = (file: File) => uploadLimitMbFor(file.name, config);
  const extensionAllowed = (file: File) => {
    if (!allowedExtensions || !allowedExtensions.length) return true;
    const extension = file.name.toLowerCase().match(/\.[a-z0-9]+$/)?.[0] || "";
    return allowedExtensions.includes(extension);
  };

  useEffect(() => {
    let alive = true;
    getAppConfig().then((value) => {
      if (alive) setConfig(value);
    });
    return () => {
      alive = false;
    };
  }, []);

  function addFiles(incoming: FileList | File[]) {
    const existing = new Set(files.map((file) => `${file.name}:${file.size}:${file.lastModified}`));
    const candidates = Array.from(incoming).filter((file) => !existing.has(`${file.name}:${file.size}:${file.lastModified}`));
    const duplicates = Array.from(incoming).length - candidates.length;
    const wrongType = candidates.filter((file) => !extensionAllowed(file));
    const typeAccepted = candidates.filter((file) => extensionAllowed(file));
    const oversized = typeAccepted.filter((file) => file.size > perFileLimit(file) * 1024 * 1024);
    const accepted = typeAccepted.filter((file) => file.size <= perFileLimit(file) * 1024 * 1024);
    const merged = [...files, ...accepted];
    const limited = merged.slice(0, limitFiles);
    const notices: string[] = [];
    if (wrongType.length) {
      notices.push(`${wrongType.length} 个文件类型不符合本步骤要求，已忽略：${wrongType.slice(0, 2).map((file) => file.name).join("、")}`);
    }
    if (oversized.length) {
      const names = oversized.slice(0, 2).map((file) => `${file.name}（${formatBytes(file.size)}）`).join("、");
      notices.push(`${oversized.length} 个文件超过单文件上限，已忽略：${names}`);
    }
    if (merged.length > limitFiles) {
      notices.push(`最多 ${limitFiles} 个文件，已忽略 ${merged.length - limitFiles} 个；可先上传一批再继续添加。`);
    }
    if (duplicates > 0) {
      notices.push(`已忽略 ${duplicates} 个重复文件。`);
    }
    const nextTotal = limited.reduce((sum, file) => sum + file.size, 0);
    if (nextTotal > batchLimit) {
      notices.push(
        `当前合计 ${formatBytes(nextTotal)}，超过单批 ${config.max_batch_upload_mb}MB；开始策展后会自动拆分为多批上传。`,
      );
    }
    setNotice(notices.join(" "));
    onChange(limited);
  }

  return (
    <div>
      <div
        role="button"
        tabIndex={0}
        aria-label="上传展品素材"
        onClick={() => inputRef.current?.click()}
        onKeyDown={(event) => {
          if (event.key === "Enter" || event.key === " ") {
            event.preventDefault();
            inputRef.current?.click();
          }
        }}
        onDragOver={(event) => {
          event.preventDefault();
          setDragging(true);
        }}
        onDragLeave={(event) => {
          if (event.currentTarget.contains(event.relatedTarget as Node)) return;
          setDragging(false);
        }}
        onDrop={(event) => {
          event.preventDefault();
          setDragging(false);
          addFiles(event.dataTransfer.files);
        }}
        className={clsx(
          "group relative cursor-pointer overflow-hidden rounded-[24px] border border-dashed text-center transition-all",
          compact ? "px-5 py-6" : "px-6 py-9",
          dragging ? "border-bronze bg-bronze/[0.08]" : "border-black/15 bg-white/40 hover:border-bronze/60 hover:bg-white/70",
        )}
      >
        <span className={clsx("mx-auto mb-4 flex items-center justify-center rounded-full bg-ink text-paper transition-transform duration-300 group-hover:-translate-y-0.5 group-hover:rotate-3", compact ? "h-10 w-10" : "h-12 w-12")}>
          <UploadCloud size={compact ? 16 : 19} />
        </span>
        <p className={clsx("font-medium", compact ? "text-[13px]" : "text-sm")}>
          {compact ? "点击选择文件，或拖放到这里" : "拖放文件到这里，或点击选择"}
        </p>
        <p className="mt-2 text-[11px] leading-5 text-ink/40">
          {allowModels
            ? "支持 JPG / PNG / WebP / PDF / DOCX / DOC / TXT / Markdown / GLB / glTF / OBJ"
            : "支持 JPG / PNG / WebP / PDF / DOCX / DOC / TXT / Markdown"}
          <br />
          图片与文档单文件不超过 {config.max_upload_mb}MB
          {allowModels ? `，3D 模型不超过 ${config.max_model_upload_mb}MB` : ""}，单批不超过 {config.max_batch_upload_mb}MB，最多 {limitFiles} 个
          <br />
          超出单批上限会自动拆分上传，大文件直接写入磁盘
        </p>
        <div className="mt-4 flex flex-wrap items-center justify-center gap-1.5">
          {(allowModels ? ["图片", "文档", "3D 模型", "glTF 配套"] : ["图片", "文字资料"]).map((tag) => (
            <span key={tag} className="rounded-full border border-black/[0.07] bg-white/50 px-2.5 py-1 text-[8px] uppercase tracking-[0.12em] text-ink/40">{tag}</span>
          ))}
        </div>
      </div>

      <input
        ref={inputRef}
        type="file"
        multiple
        accept={acceptList}
        className="hidden"
        onChange={(event) => {
          if (event.target.files) addFiles(event.target.files);
          event.target.value = "";
        }}
      />

      {notice && <p className="mt-2 rounded-xl bg-amber-50 px-3 py-2 text-[10px] leading-5 text-amber-800/80">{notice}</p>}

      {files.length > 0 && (
        <div className="mt-4 space-y-2">
          {files.map((file, index) => {
            const isImage = /\.(jpg|jpeg|png|webp)$/i.test(file.name);
            const isDocument = /\.(pdf|docx|doc|txt|md)$/i.test(file.name);
            const isModel = /\.(glb|gltf|obj)$/i.test(file.name);
            const limitMb = perFileLimit(file);
            const oversized = file.size > limitMb * 1024 * 1024;
            return (
              <div key={`${file.name}-${file.size}-${index}`} className={clsx("flex items-center gap-3 rounded-2xl border px-4 py-2.5", oversized ? "border-red-200 bg-red-50/50" : "border-black/[0.06] bg-white/55")}>
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-porcelain text-ink/55">
                  {isImage ? <ImageIcon size={15} /> : isDocument ? <FileText size={15} /> : isModel ? <Box size={15} /> : <Plus size={15} />}
                </span>
                <div className="min-w-0 flex-1">
                  <p className="truncate text-[12px] font-medium">{file.name}</p>
                  <p className={clsx("text-[9px]", oversized ? "text-red-600/80" : "text-ink/40")}>
                    {formatBytes(file.size)} · {oversized ? `超过 ${limitMb}MB 上限` : isModel ? "3D 模型" : isDocument ? "文档资料" : isImage ? "图片素材" : "配套文件"}
                  </p>
                </div>
                <button
                  type="button"
                  onClick={() => onChange(files.filter((_, itemIndex) => itemIndex !== index))}
                  className="flex h-7 w-7 items-center justify-center rounded-full text-ink/35 transition-colors hover:bg-black/[0.05] hover:text-ink"
                  aria-label={`移除 ${file.name}`}
                >
                  <X size={14} />
                </button>
              </div>
            );
          })}
          <div className="flex items-center justify-between px-1 pt-1 text-[9px] text-ink/35">
            <span>{files.length} 个文件 · {formatBytes(totalSize)}</span>
            <span>{totalSize > batchLimit ? "超过单批上限，开始时会自动拆分上传" : "可继续追加文件"}</span>
          </div>
        </div>
      )}
    </div>
  );
}
