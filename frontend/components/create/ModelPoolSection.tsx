"use client";

/**
 * 第二步校对页的 3D 模型库：批量上传（总数不超过展品总数，前端预检 + 后端强校验）、
 * 点击模型卡片弹出 3D 预览、可取消关联/删除、AI 一键关联（按展品/模型名字与
 * 封面图自动配对，只动未关联的模型与缺模型的展品）。
 * 关联入口在每件展品的抽屉「3D 模型」页：点展品卡片 → 模型清单 → 预览并勾选关联。
 * 展品抽屉内的单件上传、Tripo 图生 3D、第一步的素材上传等功能保持不变。
 */

import { useMemo, useRef, useState } from "react";
import clsx from "clsx";
import {
  Box,
  Loader2,
  Sparkles,
  Trash2,
  Unlink,
  UploadCloud,
} from "lucide-react";
import { api, getAppConfig, uploadInBatches, uploadLimitMbFor } from "@/lib/api";
import { formatBytes } from "@/lib/format";
import { modelQuotaMessage } from "@/lib/quota";
import ModelPreviewModal from "@/components/model/ModelPreviewModal";
import type { Asset, Exhibition } from "@/lib/types";

type ToastType = "success" | "error";

export default function ModelPoolSection({
  exhibition,
  onRefresh,
  onToast,
}: {
  exhibition: Exhibition;
  onRefresh: () => Promise<void>;
  onToast: (message: string, type?: ToastType) => void;
}) {
  const [uploading, setUploading] = useState(false);
  const [uploadProgress, setUploadProgress] = useState(0);
  const [previewAsset, setPreviewAsset] = useState<Asset | null>(null);
  const [saving, setSaving] = useState(false);
  const [autoAssigning, setAutoAssigning] = useState(false);
  const inputRef = useRef<HTMLInputElement>(null);

  const exhibits = exhibition.exhibits;
  const poolModels = useMemo(() => {
    const list = exhibition.assets.filter((item) => item.asset_type === "model");
    return list.sort((a, b) => {
      // 未关联的排前面；其余按上传时间。
      if ((a.exhibit_id ? 1 : 0) !== (b.exhibit_id ? 1 : 0)) {
        return (a.exhibit_id ? 1 : 0) - (b.exhibit_id ? 1 : 0);
      }
      return (a.created_at || "").localeCompare(b.created_at || "");
    });
  }, [exhibition.assets]);

  const boundExhibitOf = (asset: Asset) =>
    exhibits.find((item) => item.model_asset_id === asset.id) || null;

  async function uploadModels(files: File[]) {
    const main = files.filter((file) => /\.(glb|gltf|obj)$/i.test(file.name));
    const support = files.filter((file) => /\.(bin|mtl)$/i.test(file.name));
    if (!main.length) {
      onToast(
        support.length
          ? ".bin/.mtl 是配套文件，请与 .gltf/.obj 主模型同批上传，或直接上传 .glb"
          : "请选择 GLB / glTF / OBJ 模型文件",
        "error",
      );
      return;
    }
    const incoming = main.filter((file) => /\.(glb|gltf|obj)$/i.test(file.name)).length;
    const quotaError = modelQuotaMessage(poolModels.length, exhibits.length, incoming);
    if (quotaError) {
      onToast(quotaError, "error");
      return;
    }
    const config = await getAppConfig();
    const tooLarge = [...main, ...support].find(
      (file) => file.size > uploadLimitMbFor(file.name, config) * 1024 * 1024,
    );
    if (tooLarge) {
      onToast(`${tooLarge.name} 超过 ${uploadLimitMbFor(tooLarge.name, config)}MB 单文件上限`, "error");
      return;
    }
    setUploading(true);
    setUploadProgress(0);
    try {
      const result = await uploadInBatches(
        exhibition.id,
        [...main, ...support],
        setUploadProgress,
        undefined,
        config,
        true,
      );
      await onRefresh();
      if (result.errors.length) {
        onToast(
          `${result.errors.length} 个文件未能上传：${result.errors.map((item) => `${item.file}（${item.error}）`).join("；")}`,
          "error",
        );
      } else {
        onToast(`已上传 ${result.count} 个文件；点开任意展品，在「3D 模型」页预览并关联`);
      }
    } catch (error) {
      onToast(error instanceof Error ? error.message : "模型上传失败", "error");
    } finally {
      setUploading(false);
      setUploadProgress(0);
    }
  }

  async function autoAssignModels() {
    setAutoAssigning(true);
    try {
      const result = await api.autoAssignModels(exhibition.id);
      await onRefresh();
      if (result.assigned.length) {
        const leftover = result.unmatched_models.length
          ? `，另有 ${result.unmatched_models.length} 个模型未匹配，请手动关联`
          : "";
        const notes = result.messages.length ? `（${result.messages.join("；")}）` : "";
        onToast(`AI 已关联 ${result.assigned.length} 对模型${leftover}${notes}`);
      } else {
        const note = result.messages.length ? `：${result.messages.join("；")}` : "";
        onToast(`没有可以自动关联的模型${note}`, "error");
      }
    } catch (error) {
      onToast(error instanceof Error ? error.message : "AI 一键关联失败", "error");
    } finally {
      setAutoAssigning(false);
    }
  }

  async function unassignExhibit(exhibitId: string) {
    setSaving(true);
    try {
      await api.unassignExhibitModel(exhibitId);
      await onRefresh();
      onToast("已解除关联，模型保留在素材库");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "解除关联失败", "error");
    } finally {
      setSaving(false);
    }
  }

  async function deletePoolModel(asset: Asset) {
    if (!window.confirm(`确定删除模型「${asset.original_name}」吗？文件会从素材库删除，无法恢复。`)) return;
    try {
      await api.deleteAsset(asset.id);
      await onRefresh();
      onToast("3D 模型已删除");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "删除失败", "error");
    }
  }

  const freeModelCount = poolModels.filter((asset) => !boundExhibitOf(asset)).length;
  const freeExhibitCount = exhibits.filter((exhibit) => !exhibit.model_asset_id).length;
  const autoAssignDisabled =
    autoAssigning || uploading || !freeModelCount || !freeExhibitCount;

  return (
    <>
      <section className="mt-6 rounded-[20px] border border-black/[0.07] bg-white/55 p-5">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            <span className="flex h-8 w-8 items-center justify-center rounded-full border border-black/[0.08] bg-white/70 text-ink/65"><Box size={15} /></span>
            <h2 className="display text-[22px]">3D 模型库</h2>
            <span className={clsx("text-[12px]", poolModels.length >= exhibits.length ? "font-medium text-red-700" : "text-ink/40")}>
              {poolModels.length} / {exhibits.length}
            </span>
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={autoAssignModels}
              disabled={autoAssignDisabled}
              title={
                freeModelCount && freeExhibitCount
                  ? `AI 按展品名/简介/封面图与模型文件名配对（当前 ${freeModelCount} 个未关联模型 × ${freeExhibitCount} 件缺模型展品）`
                  : "需要同时存在未关联的模型和缺模型的展品"
              }
              className="btn-secondary !px-3.5 !py-2 !text-[12px]"
            >
              {autoAssigning ? <Loader2 size={13} className="animate-spin" /> : <Sparkles size={13} />}
              {autoAssigning ? "AI 匹配中…" : "AI 一键关联"}
            </button>
            <button
              type="button"
              onClick={() => inputRef.current?.click()}
              disabled={uploading}
              title="支持 GLB / glTF / OBJ，.bin、.mtl 请与主模型同批上传"
              className="btn-secondary !px-3.5 !py-2 !text-[12px]"
            >
              {uploading ? <Loader2 size={13} className="animate-spin" /> : <UploadCloud size={13} />}
              {uploading ? `上传中 ${uploadProgress}%` : "上传模型"}
            </button>
          </div>
        </div>

        {poolModels.length ? (
          <div className="mt-4 grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
            {poolModels.map((asset) => {
              const bound = boundExhibitOf(asset);
              return (
                <div
                  key={asset.id}
                  className="group flex flex-col rounded-[16px] border border-black/[0.07] bg-white/70 transition-shadow hover:shadow-card"
                >
                  <button
                    type="button"
                    onClick={() => {
                      if (!asset.file_available) return;
                      setPreviewAsset(asset);
                    }}
                    className="flex flex-1 items-center gap-3 px-3.5 py-3 text-left"
                    title={asset.file_available ? "点击预览 3D 模型" : "模型文件暂不可用"}
                  >
                    <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-ink text-white/80">
                      <Box size={18} />
                    </span>
                    <span className="min-w-0 flex-1">
                      <span className="block truncate text-[12px] text-ink/85">{asset.original_name}</span>
                      <span className="mt-0.5 block text-[11px] text-ink/40">
                        {formatBytes(asset.size_bytes)}
                        {asset.is_ai_reconstruction ? " · Tripo 推断" : ""}
                      </span>
                      {bound ? (
                        <span className="mt-1.5 inline-block max-w-full truncate rounded-full bg-jade/10 px-2 py-0.5 text-[11px] text-jade">
                          已关联 · {bound.title}
                        </span>
                      ) : (
                        <span className="mt-1.5 inline-block rounded-full bg-black/[0.05] px-2 py-0.5 text-[11px] text-ink/45">
                          未关联
                        </span>
                      )}
                    </span>
                  </button>
                  <div className="flex items-center justify-between gap-1.5 border-t border-black/[0.06] px-2.5 py-1.5">
                    {bound ? (
                      <button
                        type="button"
                        onClick={() => unassignExhibit(bound.id)}
                        disabled={saving}
                        className="inline-flex flex-1 items-center justify-center gap-1 rounded-lg px-1.5 py-1 text-[11px] text-ink/55 transition-colors hover:bg-black/[0.04] hover:text-ink"
                      >
                        <Unlink size={11} /> 取消关联
                      </button>
                    ) : (
                      <span className="flex-1 px-1.5 text-[11px] text-ink/30">点击卡片预览</span>
                    )}
                    <button
                      type="button"
                      onClick={() => deletePoolModel(asset)}
                      className="inline-flex shrink-0 items-center justify-center rounded-lg p-1.5 text-red-700/55 transition-colors hover:bg-red-50 hover:text-red-700"
                      aria-label="删除模型"
                    >
                      <Trash2 size={12} />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        ) : (
          <p className="mt-4 rounded-2xl border border-dashed border-black/12 bg-white/40 px-4 py-6 text-center text-[13px] text-ink/40">
            尚未上传 3D 模型
          </p>
        )}

        <input
          ref={inputRef}
          type="file"
          accept=".glb,.gltf,.obj,.bin,.mtl"
          multiple
          className="hidden"
          onChange={(event) => {
            if (event.target.files) uploadModels(Array.from(event.target.files));
            event.target.value = "";
          }}
        />
      </section>

      {previewAsset && (
        <ModelPreviewModal asset={previewAsset} onClose={() => setPreviewAsset(null)} />
      )}
    </>
  );
}
