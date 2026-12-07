"use client";

/**
 * 第二步校对页的 3D 模型库：批量上传（总数不超过展品总数，前端预检 + 后端强校验）、
 * 点击模型卡片弹出 3D 预览、可取消关联/删除。
 * 关联入口在每件展品的抽屉「3D 模型」页：点展品卡片 → 模型清单 → 预览并勾选关联。
 * 展品抽屉内的单件上传、Tripo 图生 3D、第一步的素材上传等功能保持不变。
 */

import { useMemo, useRef, useState } from "react";
import {
  Box,
  Loader2,
  Trash2,
  Unlink,
  UploadCloud,
} from "lucide-react";
import { api, getAppConfig, uploadInBatches, uploadLimitMbFor } from "@/lib/api";
import { formatBytes } from "@/lib/format";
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
    const remaining = exhibits.length - poolModels.length;
    if (main.length > remaining) {
      onToast(
        `模型总数不能超过展品总数：展览共 ${exhibits.length} 件展品，素材库已有 ${poolModels.length} 个模型，本次最多还能上传 ${Math.max(0, remaining)} 个`,
        "error",
      );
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

  return (
    <>
      <section className="mt-6 rounded-[24px] border border-black/[0.07] bg-white/55 p-4 md:p-5">
        <div className="flex flex-wrap items-start justify-between gap-3">
          <div className="min-w-0">
            <p className="flex items-center gap-1.5 text-[10px] uppercase tracking-[0.18em] text-ink/35">
              <Box size={12} /> 3D 模型库 · 批量上传
            </p>
            <p className="mt-1 max-w-[720px] text-[10px] leading-5 text-ink/45">
              在这里批量上传模型（总数不能超过展品总数，当前 {poolModels.length}/{exhibits.length}）；
              点击模型卡片可 3D 预览。关联请点开下方任意展品，在其「3D 模型」页勾选。
            </p>
          </div>
          <button
            type="button"
            onClick={() => inputRef.current?.click()}
            disabled={uploading}
            className="btn-secondary shrink-0 !px-3 !py-2 !text-[10px]"
          >
            {uploading ? <Loader2 size={12} className="animate-spin" /> : <UploadCloud size={12} />}
            {uploading ? `上传中 ${uploadProgress}%` : "批量上传模型"}
          </button>
        </div>

        {poolModels.length ? (
          <div className="mt-4 grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
            {poolModels.map((asset) => {
              const bound = boundExhibitOf(asset);
              return (
                <div
                  key={asset.id}
                  className="group flex flex-col rounded-2xl border border-black/[0.07] bg-white/70 transition-shadow hover:shadow-soft"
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
                    <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-[#171410] text-white/80">
                      <Box size={18} />
                    </span>
                    <span className="min-w-0 flex-1">
                      <span className="block truncate text-[11px] text-ink/80">{asset.original_name}</span>
                      <span className="mt-0.5 block text-[9px] text-ink/35">
                        {formatBytes(asset.size_bytes)}
                        {asset.is_ai_reconstruction ? " · Tripo 推断" : ""}
                      </span>
                      {bound ? (
                        <span className="mt-1 inline-block rounded-full bg-jade/10 px-1.5 py-0.5 text-[8px] text-jade">
                          已关联：{bound.title}
                        </span>
                      ) : (
                        <span className="mt-1 inline-block rounded-full bg-black/[0.05] px-1.5 py-0.5 text-[8px] text-ink/40">
                          未关联
                        </span>
                      )}
                    </span>
                  </button>
                  <div className="flex items-center gap-1.5 border-t border-black/[0.06] px-2.5 py-1.5">
                    {bound ? (
                      <button
                        type="button"
                        onClick={() => unassignExhibit(bound.id)}
                        disabled={saving}
                        className="inline-flex flex-1 items-center justify-center gap-1 rounded-lg px-1.5 py-1 text-[9px] text-ink/55 transition-colors hover:bg-black/[0.04] hover:text-ink"
                      >
                        <Unlink size={11} /> 取消关联
                      </button>
                    ) : (
                      <span className="min-w-0 flex-1 truncate px-1.5 text-[8px] text-ink/30">
                        在展品的「3D 模型」页关联
                      </span>
                    )}
                    <button
                      type="button"
                      onClick={() => deletePoolModel(asset)}
                      className="inline-flex shrink-0 items-center justify-center rounded-lg px-1.5 py-1 text-[9px] text-red-700/55 transition-colors hover:bg-red-50 hover:text-red-700"
                      aria-label="删除模型"
                    >
                      <Trash2 size={11} />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        ) : (
          <p className="mt-4 rounded-2xl border border-dashed border-black/12 bg-white/40 px-4 py-6 text-center text-[10px] text-ink/35">
            还没有上传 3D 模型。点右上角「批量上传模型」，上传后点开展品进行关联；不上传也不影响图片展示。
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
        <p className="mt-2.5 text-[9px] leading-5 text-ink/30">
          glTF / OBJ 请把 .bin、.mtl 与贴图同批选中上传；单个模型最大 600MB。
        </p>
      </section>

      {previewAsset && (
        <ModelPreviewModal asset={previewAsset} onClose={() => setPreviewAsset(null)} />
      )}
    </>
  );
}
