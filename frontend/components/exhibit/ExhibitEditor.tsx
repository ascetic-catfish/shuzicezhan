"use client";

import dynamic from "next/dynamic";
import { useEffect, useMemo, useRef, useState } from "react";
import clsx from "clsx";
import {
  AlertTriangle,
  Box,
  Boxes,
  Check,
  ExternalLink,
  Globe2,
  Link2,
  Loader2,
  RefreshCw,
  Save,
  Search,
  Sparkles,
  Trash2,
  Unlink,
  UploadCloud,
  Wand2,
} from "lucide-react";
import { api, assetUrl, getAppConfig, uploadInBatches, uploadLimitMbFor } from "@/lib/api";
import { formatBytes } from "@/lib/format";
import { MISSING_PLACEHOLDER } from "@/lib/media";
import ModelPreviewModal from "@/components/model/ModelPreviewModal";
import type { Asset, Exhibition, Exhibit, ImageSearchBatch, ImageSearchCandidate } from "@/lib/types";

const ModelViewer = dynamic(() => import("@/components/ModelViewerCanvas"), {
  ssr: false,
  loading: () => (
    <div className="flex h-full items-center justify-center text-[10px] text-white/45">
      <Loader2 size={16} className="mr-2 animate-spin" /> 正在加载 3D 查看器
    </div>
  ),
});

export type ExhibitEditorTab = "images" | "text" | "model";
type ToastType = "success" | "error";

function sourceLabel(asset: Asset): string {
  switch (asset.source_type) {
    case "user_upload":
      return "用户上传";
    case "ai_generated":
      return "AI 生成";
    case "web_image_search":
      return "联网检索";
    case "concept_placeholder":
      return "概念占位图";
    case "museum_api":
      return "馆藏来源";
    default:
      return asset.source_type || "素材";
  }
}

function sourceTone(asset: Asset): string {
  if (asset.source_type === "ai_generated") return "bg-violet-500/90 text-white";
  if (asset.source_type === "web_image_search") return "bg-sky-600/90 text-white";
  if (asset.source_type === "concept_placeholder") return "bg-amber-500/90 text-white";
  return "bg-black/45 text-white/80";
}

interface IdentityMeta {
  identified?: boolean;
  summary?: string;
  key_facts?: Array<{ fact: string; sources?: string[] }>;
}

/**
 * 唯一的展品编辑器：创建流程第二步的抽屉、工作室里的展品编辑页都用它。
 * 素材一律取自 exhibit.images / exhibit.models（本展品自己的素材），
 * 不再暴露整个展览的素材库，避免把别的展品的图片/模型挂到这件展品上。
 */
export default function ExhibitEditor({
  exhibition,
  exhibit,
  tripoReady = false,
  webSearchReady,
  variant = "drawer",
  initialTab = "text",
  onRefresh,
  onToast,
  onDeleted,
}: {
  exhibition: Exhibition;
  exhibit: Exhibit;
  tripoReady?: boolean;
  webSearchReady?: boolean;
  variant?: "drawer" | "page";
  initialTab?: ExhibitEditorTab;
  onRefresh: () => Promise<void>;
  onToast: (message: string, type?: ToastType) => void;
  onDeleted?: () => void;
}) {
  const [tab, setTab] = useState<ExhibitEditorTab>(initialTab);
  const [title, setTitle] = useState(exhibit.title);
  const [overview, setOverview] = useState(exhibit.introduction);
  const [detail, setDetail] = useState(exhibit.detailed_description);
  const [saving, setSaving] = useState(false);
  const [rewriting, setRewriting] = useState(false);
  const [rewriteMessages, setRewriteMessages] = useState<string[]>([]);
  const [imageUploading, setImageUploading] = useState(false);
  const [modelUploading, setModelUploading] = useState(false);
  const [uploadProgress, setUploadProgress] = useState(0);
  const [generatingImage, setGeneratingImage] = useState(false);
  const [searchingImage, setSearchingImage] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchBatch, setSearchBatch] = useState<ImageSearchBatch | null>(null);
  const [searchError, setSearchError] = useState("");
  const [attachingId, setAttachingId] = useState("");
  const [attachedCandidates, setAttachedCandidates] = useState<Record<string, string>>({});
  const [generatingModel, setGeneratingModel] = useState(false);
  const [selectedImageId, setSelectedImageId] = useState<string>("");
  const [selectedAssetId, setSelectedAssetId] = useState<string>("");
  const [busyMessage, setBusyMessage] = useState("");
  const [resetKey, setResetKey] = useState(0);
  // 模型库清单：点击条目预览，一键关联/解除关联到当前展品
  const [poolPreview, setPoolPreview] = useState<Asset | null>(null);
  const [poolBusy, setPoolBusy] = useState(false);
  const imageInputRef = useRef<HTMLInputElement>(null);
  const modelInputRef = useRef<HTMLInputElement>(null);

  const metadata = useMemo(() => (exhibit.original_metadata || {}) as Record<string, unknown>, [exhibit.original_metadata]);
  const identity = useMemo(() => (metadata.identity || {}) as IdentityMeta, [metadata.identity]);
  const hasWebBackground = Boolean((identity.key_facts || []).length);
  const materialDocuments = useMemo(() => {
    const refs = exhibit.material_map?.documents || [];
    return refs.map((ref) => ref.title).filter(Boolean);
  }, [exhibit.material_map]);

  const images = useMemo(() => {
    // Legacy concept posters are not displayable material; keep them out of the
    // review picker so the white "缺少图片" placeholder tells the truth.
    const available = exhibit.images.filter(
      (item) => item.file_available && item.source_type !== "concept_placeholder",
    );
    const list = available.length ? available : exhibit.cover?.file_available && exhibit.cover.source_type !== "concept_placeholder" ? [exhibit.cover] : [];
    const coverIndex = list.findIndex((item) => item.id === exhibit.cover_asset_id);
    if (coverIndex > 0) {
      return [list[coverIndex], ...list.slice(0, coverIndex), ...list.slice(coverIndex + 1)];
    }
    return list;
  }, [exhibit]);
  const models = useMemo(() => exhibit.models.filter((item) => item.file_available), [exhibit.models]);
  const currentModel = useMemo(
    () => models.find((item) => item.id === exhibit.model_asset_id) || models[models.length - 1] || null,
    [models, exhibit.model_asset_id],
  );
  const poolModels = useMemo(() => {
    const list = exhibition.assets.filter((item) => item.asset_type === "model");
    return list.sort((a, b) => {
      // 未关联的排前面，便于挑选；其余按上传时间。
      if ((a.exhibit_id ? 1 : 0) !== (b.exhibit_id ? 1 : 0)) {
        return (a.exhibit_id ? 1 : 0) - (b.exhibit_id ? 1 : 0);
      }
      return (a.created_at || "").localeCompare(b.created_at || "");
    });
  }, [exhibition.assets]);
  const currentImage = useMemo(
    () => images.find((item) => item.id === selectedAssetId) || images[0] || null,
    [images, selectedAssetId],
  );

  useEffect(() => {
    setTitle(exhibit.title);
    setOverview(exhibit.introduction);
    setDetail(exhibit.detailed_description);
    setTab(initialTab);
    setSelectedAssetId("");
    setSelectedImageId(exhibit.cover_asset_id || images[0]?.id || "");
    setBusyMessage("");
    setSearchOpen(false);
    setSearchBatch(null);
    setSearchError("");
    setAttachedCandidates({});
    setAttachingId("");
    setRewriteMessages([]);
    // Reset only when a different exhibit opens the editor.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [exhibit.id]);

  useEffect(() => {
    if (!selectedImageId && images.length) setSelectedImageId(images[0].id);
  }, [images, selectedImageId]);

  async function saveText() {
    setSaving(true);
    try {
      await api.updateExhibit(exhibit.id, {
        title: title.trim() || exhibit.title,
        introduction: overview,
        detailed_description: detail,
      });
      await onRefresh();
      onToast("展签文字已保存");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "保存失败", "error");
    } finally {
      setSaving(false);
    }
  }

  async function rewriteWithResearch() {
    const confirmed = window.confirm(
      "联网重写会重新识别这件展品、检索公开资料，并用结果覆盖当前概览；介绍会重置为你上传的文字资料。未保存的修改会丢失，是否继续？",
    );
    if (!confirmed) return;
    setRewriting(true);
    setRewriteMessages([]);
    try {
      const result = await api.regenerateExhibit(exhibit.id, "research");
      const next = result.exhibit;
      setTitle(next.title);
      setOverview(next.introduction);
      setDetail(next.detailed_description);
      setRewriteMessages(result.result.messages);
      const changed = result.result.changed;
      const ok = changed.includes("text") || changed.includes("research");
      onToast(ok ? "已联网查询并重写展签" : "联网重写未完成，请查看提示", ok ? "success" : "error");
      await onRefresh();
    } catch (error) {
      onToast(error instanceof Error ? error.message : "联网重写失败", "error");
    } finally {
      setRewriting(false);
    }
  }

  async function uploadImages(files: File[]) {
    const imageFiles = files.filter((file) => /\.(jpg|jpeg|png|webp)$/i.test(file.name));
    if (!imageFiles.length) {
      onToast("请选择 JPG / PNG / WebP 图片", "error");
      return;
    }
    setImageUploading(true);
    setUploadProgress(0);
    try {
      const config = await getAppConfig();
      const result = await uploadInBatches(exhibition.id, imageFiles, setUploadProgress, exhibit.id, config);
      await onRefresh();
      if (result.errors.length) {
        onToast(`${result.errors.length} 张图片未能上传：${result.errors.map((item) => `${item.file}（${item.error}）`).join("；")}`, "error");
      } else {
        onToast(`已补充 ${result.count} 张图片素材`);
      }
    } catch (error) {
      onToast(error instanceof Error ? error.message : "图片上传失败", "error");
    } finally {
      setImageUploading(false);
      setUploadProgress(0);
    }
  }

  async function uploadModel(files: File[]) {
    const modelFiles = files.filter((file) => /\.(glb|gltf|obj|bin|mtl)$/i.test(file.name));
    if (!modelFiles.length) {
      onToast("请选择 GLB / glTF / OBJ 模型文件", "error");
      return;
    }
    if (!modelFiles.some((file) => /\.(glb|gltf|obj)$/i.test(file.name))) {
      onToast("请同时选择 .gltf/.obj 主模型与配套文件", "error");
      return;
    }
    const config = await getAppConfig();
    const tooLarge = modelFiles.find((file) => file.size > uploadLimitMbFor(file.name, config) * 1024 * 1024);
    if (tooLarge) {
      onToast(`${tooLarge.name} 超过 ${uploadLimitMbFor(tooLarge.name, config)}MB 单文件上限`, "error");
      return;
    }
    setModelUploading(true);
    setUploadProgress(0);
    try {
      const result = await uploadInBatches(exhibition.id, modelFiles, setUploadProgress, exhibit.id, config);
      await onRefresh();
      if (result.errors.length) {
        onToast(result.errors.map((item) => `${item.file}（${item.error}）`).join("；"), "error");
      } else {
        onToast("3D 模型已上传并关联到这件展品");
      }
    } catch (error) {
      onToast(error instanceof Error ? error.message : "模型上传失败", "error");
    } finally {
      setModelUploading(false);
      setUploadProgress(0);
    }
  }

  async function generateImage() {
    setGeneratingImage(true);
    setBusyMessage("AI 正在生成图片…");
    try {
      const result = await api.generateExhibitImage(exhibit.id);
      await onRefresh();
      onToast(result.warning || "已生成一张新的 AI 图片素材", result.warning ? "error" : "success");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "AI 图片生成失败", "error");
    } finally {
      setGeneratingImage(false);
      setBusyMessage("");
    }
  }

  async function searchImages(batchNumber: number) {
    setSearchOpen(true);
    setSearchingImage(true);
    setSearchError("");
    try {
      const result = await api.searchExhibitImages(exhibit.id, Math.max(0, batchNumber));
      setSearchBatch(result);
      setAttachedCandidates({});
      if (!result.candidates.length) {
        setSearchError(result.errors[0] || "这一批没有可用图片，可换一批再看看。");
      }
    } catch (error) {
      setSearchBatch(null);
      setSearchError(error instanceof Error ? error.message : "联网搜索失败");
    } finally {
      setSearchingImage(false);
    }
  }

  async function attachCandidate(candidate: ImageSearchCandidate) {
    if (!searchBatch || attachingId) return;
    setAttachingId(candidate.id);
    try {
      const result = await api.attachExhibitImage(exhibit.id, searchBatch.session_id, candidate.id);
      setAttachedCandidates((current) => ({ ...current, [candidate.id]: result.asset.id }));
      setSelectedAssetId(result.asset.id);
      await onRefresh();
      onToast("已加入图片素材");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "加入图片失败", "error");
    } finally {
      setAttachingId("");
    }
  }

  async function assignPoolModel(assetId: string) {
    setPoolBusy(true);
    try {
      await api.updateExhibit(exhibit.id, { model_asset_id: assetId });
      await onRefresh();
      onToast("已关联 3D 模型，展厅展台会优先展示它");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "关联失败", "error");
    } finally {
      setPoolBusy(false);
    }
  }

  async function unassignCurrentModel() {
    setPoolBusy(true);
    try {
      await api.unassignExhibitModel(exhibit.id);
      await onRefresh();
      onToast("已解除关联，模型保留在素材库");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "解除关联失败", "error");
    } finally {
      setPoolBusy(false);
    }
  }

  async function generateModel() {
    if (!selectedImageId) {
      onToast("请先选择一张展品图片", "error");
      return;
    }
    setGeneratingModel(true);
    setBusyMessage("Tripo 正在从图片推断 3D 模型，可能需要 1–3 分钟…");
    try {
      await api.generateExhibitModel(exhibit.id, selectedImageId);
      await onRefresh();
      onToast("已生成推断性 3D 模型，展台将优先展示它");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "3D 推断失败", "error");
    } finally {
      setGeneratingModel(false);
      setBusyMessage("");
    }
  }

  async function deleteImage(assetId: string) {
    if (!window.confirm("确定删除这张图片吗？文件会从素材库删除，无法恢复。")) return;
    try {
      await api.deleteAsset(assetId);
      await onRefresh();
      setSelectedAssetId("");
      onToast("图片已删除");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "删除失败", "error");
    }
  }

  async function deleteModel(assetId: string) {
    if (!window.confirm("确定删除这个 3D 模型吗？文件会从素材库删除，无法恢复。")) return;
    try {
      await api.deleteAsset(assetId);
      await onRefresh();
      onToast("3D 模型已删除");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "删除失败", "error");
    }
  }

  async function setCover(assetId: string) {
    try {
      await api.updateExhibit(exhibit.id, { cover_asset_id: assetId });
      await onRefresh();
      onToast("已设为封面图，展厅展台会优先展示它");
    } catch (error) {
      onToast(error instanceof Error ? error.message : "设置封面失败", "error");
    }
  }

  async function deleteExhibit() {
    if (!window.confirm(`确定删除展品「${exhibit.title}」吗？此操作不可撤销。`)) return;
    try {
      await api.deleteExhibit(exhibit.id);
      onToast("展品已删除");
      await onRefresh();
      onDeleted?.();
    } catch (error) {
      onToast(error instanceof Error ? error.message : "删除失败", "error");
    }
  }

  const tabs: Array<{ key: ExhibitEditorTab; label: string; count?: number }> = [
    { key: "images", label: "图片素材", count: images.length },
    { key: "text", label: "概览与介绍" },
    { key: "model", label: "3D 模型" },
  ];

  const tabBar = (
    <div className={clsx("flex shrink-0 gap-1 border-b border-black/[0.08]", variant === "drawer" ? "px-3 md:px-5" : "px-2 md:px-4")}>
      {tabs.map((item) => (
        <button
          key={item.key}
          type="button"
          onClick={() => setTab(item.key)}
          className={clsx(
            "flex items-center gap-1.5 border-b-2 px-3 py-3 text-[11px] transition-colors",
            tab === item.key ? "border-ink text-ink" : "border-transparent text-ink/35 hover:text-ink/65",
          )}
        >
          {item.label}
          {typeof item.count === "number" && <span className="rounded-full bg-black/[0.05] px-1.5 py-0.5 text-[8px] text-ink/40">{item.count}</span>}
        </button>
      ))}
    </div>
  );

  const panel = (
    <>
      {tab === "images" && (
        <div className="space-y-5 px-5 py-5 md:px-7">
          <div className="grid gap-4 lg:grid-cols-[1.2fr_0.8fr]">
            <div className="overflow-hidden rounded-[22px] border border-black/[0.07] bg-[#171410]">
              <div className="relative aspect-[4/3]">
                {currentImage ? (
                  <>
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={assetUrl(currentImage.file_url)} alt={exhibit.title} className="h-full w-full object-contain" />
                    <span className={clsx("absolute left-3 top-3 rounded-full px-2.5 py-1 text-[9px] backdrop-blur", sourceTone(currentImage))}>
                      {sourceLabel(currentImage)}
                    </span>
                    {currentImage.id === exhibit.cover_asset_id && (
                      <span className="absolute right-3 top-3 rounded-full bg-white/90 px-2.5 py-1 text-[9px] text-ink">封面图</span>
                    )}
                  </>
                ) : (
                  <div className="h-full w-full bg-white">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={MISSING_PLACEHOLDER} alt="缺少图片" className="h-full w-full object-contain" />
                  </div>
                )}
              </div>
              {!exhibit.displayable.ok && (
                <div className="border-t border-amber-500/25 bg-amber-500/10 px-4 py-2.5 text-[10px] leading-5 text-amber-100/90">
                  还没有可展示素材：进入展厅前，请至少补充一张图片或一个可读取的 3D 模型。
                </div>
              )}
              {!currentImage && exhibit.displayable.has_model && (
                <div className="border-t border-jade/25 bg-jade/10 px-4 py-2.5 text-[10px] leading-5 text-emerald-100/90">
                  这件展品没有图片素材，展厅将直接展示 3D 模型。
                </div>
              )}
              <div className="flex flex-wrap items-center justify-between gap-2 border-t border-white/10 px-4 py-3 text-[9px] text-white/45">
                <span className="truncate">
                  {currentImage?.attribution || currentImage?.original_name || "暂无素材"}
                  {currentImage?.license ? ` · ${currentImage.license}` : ""}
                </span>
                {currentImage?.source_url && (
                  <a href={currentImage.source_url} target="_blank" rel="noreferrer" className="inline-flex shrink-0 items-center gap-1 text-sky-300/80 hover:text-sky-200">
                    来源页面 <ExternalLink size={10} />
                  </a>
                )}
              </div>
            </div>

            <div className="space-y-2.5">
              <button type="button" onClick={() => imageInputRef.current?.click()} disabled={imageUploading} className="btn-secondary w-full !justify-start !rounded-2xl">
                {imageUploading ? <Loader2 size={14} className="animate-spin" /> : <UploadCloud size={14} />}
                {imageUploading ? `上传中 ${uploadProgress}%` : "上传补充图片"}
              </button>
              <button type="button" onClick={generateImage} disabled={generatingImage} className="btn-secondary w-full !justify-start !rounded-2xl">
                {generatingImage ? <Loader2 size={14} className="animate-spin" /> : <Sparkles size={14} />}
                {generatingImage ? "AI 生成中…" : "让 AI 生成一张图"}
              </button>
              <button type="button" onClick={() => searchImages(0)} disabled={searchingImage} className="btn-secondary w-full !justify-start !rounded-2xl">
                {searchingImage ? <Loader2 size={14} className="animate-spin" /> : <Search size={14} />}
                {searchingImage ? "正在搜索候选图…" : searchOpen ? "重新搜索候选图" : "从互联网搜索图片"}
              </button>
              {currentImage && currentImage.id !== exhibit.cover_asset_id && (
                <button type="button" onClick={() => setCover(currentImage.id)} className="btn-secondary w-full !justify-start !rounded-2xl">
                  <Check size={14} /> 将当前图片设为封面
                </button>
              )}
              <button
                type="button"
                onClick={() => currentImage && deleteImage(currentImage.id)}
                disabled={!currentImage}
                className="btn-ghost w-full !justify-start !rounded-2xl !text-[11px] !text-red-700/65 hover:!bg-red-50 disabled:opacity-30"
              >
                <Trash2 size={13} /> 删除当前图片
              </button>
              {busyMessage && <p className="rounded-xl bg-bronze/[0.08] px-3 py-2 text-[10px] leading-5 text-bronzeDark">{busyMessage}</p>}
              <p className="px-1 text-[9px] leading-5 text-ink/35">
                联网图片来自公开网页，版权归原作者；AI 图片不代表实物照片。概念占位图不计入可展示素材。
              </p>
            </div>
          </div>

          {searchOpen && (
            <div className="rounded-[22px] border border-black/[0.07] bg-white/55 p-4">
              <div className="flex flex-wrap items-start justify-between gap-2">
                <div>
                  <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">联网图片候选</p>
                  <p className="mt-1 text-[10px] leading-5 text-ink/45">
                    {searchBatch?.candidates?.length ? `本次搜索到 ${searchBatch.candidates.length} 张。` : ""}
                    点击任意一张直接加入素材集；换一批不会移除已经加入的图片。
                  </p>
                </div>
                <div className="flex items-center gap-2">
                  <button
                    type="button"
                    onClick={() => searchImages(searchBatch ? searchBatch.batch + 1 : 0)}
                    disabled={searchingImage}
                    className="btn-secondary !px-3 !py-1.5 !text-[10px]"
                  >
                    <RefreshCw size={12} className={searchingImage ? "animate-spin" : ""} /> 换一批
                  </button>
                  <button type="button" onClick={() => setSearchOpen(false)} className="btn-ghost !px-3 !py-1.5 !text-[10px]">
                    收起
                  </button>
                </div>
              </div>

              {searchError && <p className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-[10px] leading-5 text-red-700">{searchError}</p>}

              <div className="mt-3 grid grid-cols-3 gap-2 sm:grid-cols-4 md:grid-cols-5">
                {searchingImage && !searchBatch
                  ? Array.from({ length: 9 }).map((_, index) => (
                      <div key={index} className="aspect-square animate-pulse rounded-xl bg-black/[0.06]" />
                    ))
                  : (searchBatch?.candidates || []).map((candidate) => {
                      const addedAssetId = attachedCandidates[candidate.id] || (candidate.attached ? "added" : "");
                      const busy = attachingId === candidate.id;
                      return (
                        <button
                          key={candidate.id}
                          type="button"
                          onClick={() => attachCandidate(candidate)}
                          disabled={Boolean(addedAssetId) || busy || searchingImage}
                          title={candidate.title || candidate.site || "联网候选图"}
                          className={clsx(
                            "group relative aspect-square overflow-hidden rounded-xl border-2 transition-all",
                            addedAssetId ? "border-jade/60" : "border-transparent hover:border-bronze/50",
                          )}
                        >
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={candidate.thumb_url ? assetUrl(candidate.thumb_url) : "/placeholder.svg"}
                            alt={candidate.title || "联网候选图"}
                            referrerPolicy="no-referrer"
                            className="h-full w-full object-cover"
                            onError={(event) => {
                              if (!event.currentTarget.dataset.fallback) {
                                event.currentTarget.dataset.fallback = "1";
                                event.currentTarget.src = "/placeholder.svg";
                              }
                            }}
                          />
                          <span className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/75 to-transparent px-1.5 pb-1 pt-4 text-left">
                            <span className="block truncate text-[8px] text-white/90">{candidate.title || "未命名图片"}</span>
                            <span className="block truncate text-[7px] text-white/55">
                              {candidate.site}
                              {candidate.width && candidate.height ? ` · ${candidate.width}×${candidate.height}` : ""}
                            </span>
                          </span>
                          {busy && (
                            <span className="absolute inset-0 flex items-center justify-center bg-black/45 text-white">
                              <Loader2 size={18} className="animate-spin" />
                            </span>
                          )}
                          {addedAssetId && (
                            <span className="absolute inset-0 flex flex-col items-center justify-center gap-1 bg-jade/75 text-white">
                              <Check size={18} />
                              <span className="text-[9px]">已加入</span>
                            </span>
                          )}
                        </button>
                      );
                    })}
              </div>

              {searchBatch && !searchBatch.candidates.length && !searchingImage && !searchError && (
                <p className="mt-3 text-[10px] text-ink/35">这一批没有可用图片，点「换一批」再试。</p>
              )}
              <p className="mt-3 text-[9px] leading-5 text-ink/35">图片来自公开网页，版权归原作者；加入前请确认是否适合展览使用。</p>
            </div>
          )}

          <div>
            <div className="mb-2 flex items-center justify-between">
              <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">
                素材集 · {exhibit.displayable.image_count} 张可展示
                {exhibit.displayable.has_model ? " · 1 个 3D 模型" : ""}
              </p>
              <span className="text-[9px] text-ink/30">封面默认使用第一张可展示图片</span>
            </div>
            <div className="grid grid-cols-3 gap-2 sm:grid-cols-4 md:grid-cols-6">
              {images.map((image) => (
                <button
                  key={image.id}
                  type="button"
                  onClick={() => setSelectedAssetId(image.id)}
                  className={clsx(
                    "group relative aspect-square overflow-hidden rounded-xl border-2 transition-all",
                    currentImage?.id === image.id ? "border-ink" : "border-transparent hover:border-black/20",
                  )}
                  aria-label={`查看素材 ${image.original_name}`}
                >
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={assetUrl(image.file_url)} alt="" className="h-full w-full object-cover" />
                  <span className={clsx("absolute inset-x-1 bottom-1 truncate rounded px-1 py-0.5 text-left text-[7px]", sourceTone(image))}>{sourceLabel(image)}</span>
                </button>
              ))}
              <button
                type="button"
                onClick={() => imageInputRef.current?.click()}
                className="flex aspect-square flex-col items-center justify-center gap-1 rounded-xl border border-dashed border-black/15 text-ink/35 transition-colors hover:border-bronze/50 hover:text-bronze"
              >
                <UploadCloud size={16} />
                <span className="text-[8px]">补充</span>
              </button>
            </div>
          </div>

          <input
            ref={imageInputRef}
            type="file"
            accept=".jpg,.jpeg,.png,.webp"
            multiple
            className="hidden"
            onChange={(event) => {
              if (event.target.files) uploadImages(Array.from(event.target.files));
              event.target.value = "";
            }}
          />
        </div>
      )}

      {tab === "text" && (
        <div className="space-y-5 px-5 py-5 md:px-7">
          <div className="rounded-2xl border border-black/[0.07] bg-white/55 p-4">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="text-[10px] uppercase tracking-[0.18em] text-ink/35">展签重写</p>
                <p className="mt-1 max-w-xl text-[10px] leading-5 text-ink/45">
                  重新识别这件展品、联网检索公开资料并重写概览；介绍仍只依据你上传的文字资料。会覆盖当前概览，未保存的修改将丢失。
                </p>
              </div>
              <button
                type="button"
                onClick={rewriteWithResearch}
                disabled={rewriting}
                title="重新识别展品、联网查询公开资料并重写展签（即原先的「重写展签」，未配置联网检索时改用已有资料重写）"
                className="btn-secondary shrink-0 !px-3 !py-2 !text-[10px]"
              >
                {rewriting ? <Loader2 size={12} className="animate-spin" /> : <Globe2 size={12} />}
                {rewriting ? "联网检索中…" : "联网重写展签"}
              </button>
            </div>
            {webSearchReady === false && (
              <p className="mt-2 flex items-center gap-1 text-[9px] leading-4 text-amber-800">
                <AlertTriangle size={10} /> 当前未配置联网检索，会沿用已有资料重写。
              </p>
            )}
            {rewriteMessages.length > 0 && (
              <div className="mt-3 rounded-xl bg-amber-50 px-3 py-2 text-[10px] leading-5 text-amber-800">
                {rewriteMessages.map((message, index) => <p key={index}>· {message}</p>)}
              </div>
            )}
          </div>

          <div className="rounded-2xl border border-black/[0.06] bg-white/45 px-4 py-3 text-[10px] leading-5 text-ink/45">
            <p className="text-[9px] uppercase tracking-[0.16em] text-ink/30">素材归类</p>
            <p className="mt-1">
              {images.length} 张图片
              {materialDocuments.length > 0 ? ` · 关联文字：${materialDocuments.slice(0, 3).join("、")}` : " · 没有关联文字段落"}
            </p>
          </div>

          <div>
            <label className="label" htmlFor={`title-${exhibit.id}`}>展签标题</label>
            <input id={`title-${exhibit.id}`} className="field" value={title} onChange={(event) => setTitle(event.target.value)} />
          </div>

          <div>
            <div className="mb-2 flex items-end justify-between gap-3">
              <label className="label !mb-0" htmlFor={`overview-${exhibit.id}`}>概览</label>
              <span className="text-[9px] text-ink/30">根据素材与背景资料整理，可编辑</span>
            </div>
            <textarea
              id={`overview-${exhibit.id}`}
              rows={5}
              className="field resize-y leading-7"
              value={overview}
              onChange={(event) => setOverview(event.target.value)}
              placeholder="2–4 句，说明这是什么、来自哪里、为什么值得看。"
            />
            <p className="mt-1.5 text-[9px] leading-5 text-ink/30">
              {!overview
                ? <span className="text-amber-700">概览为空，建议补充后再生成展厅。</span>
                : hasWebBackground ? "部分背景来自公开网页资料" : `展览文案 · ${overview.length} 字`}
            </p>
          </div>

          <div>
            <div className="mb-2 flex items-end justify-between gap-3">
              <label className="label !mb-0" htmlFor={`detail-${exhibit.id}`}>介绍</label>
              <span className="text-[9px] text-ink/30">
                {exhibit.has_user_text ? "以你上传的文字资料为主，可继续整理" : detail ? "你已手动补充介绍" : "未上传文字资料，此处暂时留白"}
              </span>
            </div>
            <textarea
              id={`detail-${exhibit.id}`}
              rows={10}
              className="field resize-y leading-7"
              value={detail}
              onChange={(event) => setDetail(event.target.value)}
              placeholder="这件展品的详细介绍。没有文字资料时留白，也可以现在补写。"
            />
            <p className="mt-1.5 text-[9px] leading-5 text-ink/35">
              {detail ? `${detail.length} 字` : "留白状态：展厅展签仍会显示概览。"}
            </p>
          </div>

          <div className="sticky bottom-0 flex flex-wrap items-center justify-between gap-3 border-t border-black/[0.08] bg-[#f7f2e8]/95 py-3 backdrop-blur">
            <button type="button" onClick={deleteExhibit} className="btn-ghost !px-3 !text-[10px] !text-red-700/60 hover:!bg-red-50">
              <Trash2 size={12} /> 删除展品
            </button>
            <button type="button" onClick={saveText} disabled={saving} className="btn-primary">
              {saving ? <Loader2 size={14} className="animate-spin" /> : <Save size={14} />}
              {saving ? "保存中…" : "保存修改"}
            </button>
          </div>
        </div>
      )}

      {tab === "model" && (
        <div className="space-y-5 px-5 py-5 md:px-7">
          <div className="rounded-[22px] border border-black/[0.07] bg-white/45 p-4">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <p className="flex items-center gap-1.5 text-[10px] uppercase tracking-[0.18em] text-ink/35"><Box size={12} /> 当前 3D 模型</p>
                <p className="mt-1 text-[12px] text-ink/65">
                  {currentModel ? currentModel.original_name : "尚未上传或生成 3D 模型；展厅将展示封面图片。"}
                </p>
                {currentModel && (
                  <p className="mt-1 text-[9px] text-ink/35">
                    {formatBytes(currentModel.size_bytes)} · {currentModel.is_ai_reconstruction ? "Tripo 推断重建，非实物扫描" : "用户上传模型"}
                  </p>
                )}
              </div>
              <div className="flex gap-2">
                {currentModel && (
                  <button type="button" onClick={() => setResetKey((value) => value + 1)} className="btn-secondary !px-3 !py-2 !text-[10px]">
                    复位视角
                  </button>
                )}
                <button type="button" onClick={() => modelInputRef.current?.click()} disabled={modelUploading} className="btn-secondary !px-3 !py-2 !text-[10px]">
                  {modelUploading ? <Loader2 size={12} className="animate-spin" /> : <UploadCloud size={12} />}
                  {modelUploading ? `上传中 ${uploadProgress}%` : "上传 3D 模型"}
                </button>
                {currentModel && (
                  <button
                    type="button"
                    onClick={() => deleteModel(currentModel.id)}
                    className="btn-ghost !px-3 !py-2 !text-[10px] !text-red-700/65 hover:!bg-red-50"
                  >
                    <Trash2 size={12} /> 删除模型
                  </button>
                )}
              </div>
            </div>
            {currentModel ? (
              <div className="mt-3 h-[300px] overflow-hidden rounded-2xl bg-[#16130f]">
                <ModelViewer
                  url={currentModel.file_url}
                  resetKey={resetKey}
                  normalizeInferredMaterial={currentModel.is_ai_reconstruction}
                />
              </div>
            ) : (
              <div className="mt-3 flex h-[180px] flex-col items-center justify-center gap-2 rounded-2xl border border-dashed border-black/10 bg-white/40 text-ink/30">
                <Box size={30} />
                <p className="text-[10px]">可选：上传 GLB / glTF / OBJ，或通过 Tripo API 图生 3D</p>
              </div>
            )}
            <input
              ref={modelInputRef}
              type="file"
              accept=".glb,.gltf,.obj,.bin,.mtl"
              multiple
              className="hidden"
              onChange={(event) => {
                if (event.target.files) uploadModel(Array.from(event.target.files));
                event.target.value = "";
              }}
            />
            <p className="mt-2 text-[9px] leading-5 text-ink/30">
              单个模型最大 600MB；glTF / OBJ 请把 .bin、.mtl 与贴图一起选中上传。上传后展台会优先展示 3D 模型。
            </p>
          </div>

          <div className="rounded-[22px] border border-black/[0.07] bg-white/45 p-4">
            <p className="flex items-center gap-1.5 text-[10px] uppercase tracking-[0.18em] text-ink/35">
              <Boxes size={12} /> 模型库 · 点击预览，勾选关联
            </p>
            <p className="mt-1 text-[10px] leading-5 text-ink/45">
              这里列出本展览素材库的全部 3D 模型（{poolModels.length}/{exhibition.exhibits.length}）。
              点击任意一条可 3D 预览；点「关联」绑定到这件展品，已关联其他展品的模型需先在那里解除。
            </p>
            {poolModels.length ? (
              <div className="mt-3 space-y-1.5">
                {poolModels.map((asset) => {
                  const bound = exhibition.exhibits.find((item) => item.model_asset_id === asset.id) || null;
                  const isCurrent = exhibit.model_asset_id === asset.id;
                  const takenByOther = Boolean(bound && bound.id !== exhibit.id);
                  return (
                    <div
                      key={asset.id}
                      className={clsx(
                        "flex items-center gap-2 rounded-xl border px-3 py-2",
                        isCurrent ? "border-jade/45 bg-jade/[0.06]" : "border-black/[0.06] bg-white/70",
                        takenByOther && "opacity-60",
                      )}
                    >
                      <button
                        type="button"
                        onClick={() => setPoolPreview(asset)}
                        disabled={!asset.file_available}
                        className="flex min-w-0 flex-1 items-center gap-2.5 text-left"
                        title={asset.file_available ? "点击预览 3D 模型" : "模型文件暂不可用"}
                      >
                        <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-[#171410] text-white/80">
                          <Box size={14} />
                        </span>
                        <span className="min-w-0 flex-1">
                          <span className="block truncate text-[11px] text-ink/80">{asset.original_name}</span>
                          <span className="mt-0.5 block text-[9px] text-ink/35">
                            {formatBytes(asset.size_bytes)}
                            {asset.is_ai_reconstruction ? " · Tripo 推断" : ""}
                            {isCurrent ? " · 当前关联" : takenByOther && bound ? ` · 已关联「${bound.title}」` : ""}
                          </span>
                        </span>
                      </button>
                      {isCurrent ? (
                        <button
                          type="button"
                          onClick={unassignCurrentModel}
                          disabled={poolBusy}
                          className="inline-flex shrink-0 items-center gap-1 rounded-lg px-2 py-1.5 text-[10px] text-ink/55 transition-colors hover:bg-black/[0.04] hover:text-ink"
                        >
                          {poolBusy ? <Loader2 size={11} className="animate-spin" /> : <Unlink size={11} />} 取消关联
                        </button>
                      ) : (
                        <button
                          type="button"
                          onClick={() => assignPoolModel(asset.id)}
                          disabled={poolBusy || takenByOther}
                          title={takenByOther ? "该模型已关联其他展品，先在那里取消关联" : "关联到这件展品"}
                          className="btn-secondary shrink-0 !px-2.5 !py-1.5 !text-[10px] disabled:opacity-40"
                        >
                          {poolBusy ? <Loader2 size={11} className="animate-spin" /> : <Link2 size={11} />} 关联
                        </button>
                      )}
                    </div>
                  );
                })}
              </div>
            ) : (
              <p className="mt-3 rounded-2xl border border-dashed border-black/10 bg-white/40 px-4 py-5 text-center text-[10px] text-ink/35">
                模型库还没有模型：可在上方上传（自动关联本展品），或回到校对页批量上传后回到这里勾选关联。
              </p>
            )}
          </div>

          <div className="rounded-[22px] border border-black/[0.07] bg-white/45 p-4">
            <div className="flex items-start justify-between gap-3">
              <div>
                <p className="flex items-center gap-1.5 text-[10px] uppercase tracking-[0.18em] text-ink/35"><Wand2 size={12} /> 从图片生成 3D（Tripo API）</p>
                <p className="mt-1 max-w-xl text-[10px] leading-5 text-ink/45">
                  选择该展品图片集中的一张图，调用 Tripo 官方 API 生成带贴图的 GLB。结果是单视角推断，比例和不可见结构可能存在误差。
                </p>
              </div>
              <span className={clsx("shrink-0 rounded-full px-2 py-1 text-[9px]", tripoReady ? "bg-jade/10 text-jade" : "bg-amber-500/10 text-amber-800")}>
                {tripoReady ? "API 已接入" : "未接入 API"}
              </span>
            </div>
            {images.length ? (
              <>
                <div className="mt-4 grid grid-cols-4 gap-2 sm:grid-cols-6">
                  {images.map((image) => (
                    <button
                      key={image.id}
                      type="button"
                      onClick={() => setSelectedImageId(image.id)}
                      className={clsx(
                        "relative aspect-square overflow-hidden rounded-xl border-2 transition-all",
                        selectedImageId === image.id ? "border-bronze" : "border-transparent hover:border-black/20",
                      )}
                      aria-label={`选择 ${image.original_name} 生成 3D`}
                    >
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={assetUrl(image.file_url)} alt="" className="h-full w-full object-cover" />
                      {selectedImageId === image.id && (
                        <span className="absolute right-1 top-1 flex h-4 w-4 items-center justify-center rounded-full bg-bronze text-white"><Check size={10} /></span>
                      )}
                    </button>
                  ))}
                </div>
                <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
                  <span className="text-[9px] text-ink/35">已选择：{images.find((item) => item.id === selectedImageId)?.original_name || "未选择"}</span>
                  <button
                    type="button"
                    onClick={generateModel}
                    disabled={generatingModel || !selectedImageId || !tripoReady}
                    title={tripoReady ? "用所选图片生成 3D" : "在 .env 填入 TRIPO_API_KEY 并重启后，才能使用图生 3D"}
                    className="btn-primary !py-2.5 !text-[11px] disabled:cursor-not-allowed disabled:opacity-40"
                  >
                    {generatingModel ? <Loader2 size={13} className="animate-spin" /> : <Sparkles size={13} />}
                    {generatingModel ? "推断中…" : tripoReady ? "用所选图片生成 3D" : "接入 Tripo API 后可用"}
                  </button>
                </div>
                {busyMessage && <p className="mt-2 rounded-xl bg-bronze/[0.08] px-3 py-2 text-[10px] leading-5 text-bronzeDark">{busyMessage}</p>}
              </>
            ) : (
              <p className="mt-3 flex items-center gap-2 text-[10px] text-ink/35"><AlertTriangle size={12} /> 先补充一张图片，才能进行图片转 3D。</p>
            )}
          </div>

          {poolPreview && (
            <ModelPreviewModal
              asset={poolPreview}
              onClose={() => setPoolPreview(null)}
              footer={
                poolPreview.id === exhibit.model_asset_id ? (
                  <button
                    type="button"
                    onClick={unassignCurrentModel}
                    disabled={poolBusy}
                    className="btn-ghost !px-3 !py-2 !text-[10px] !text-red-700/65 hover:!bg-red-50"
                  >
                    <Unlink size={12} /> 取消关联
                  </button>
                ) : (
                  (() => {
                    const bound = exhibition.exhibits.find((item) => item.model_asset_id === poolPreview.id) || null;
                    const takenByOther = Boolean(bound && bound.id !== exhibit.id);
                    return (
                      <button
                        type="button"
                        onClick={() => assignPoolModel(poolPreview.id)}
                        disabled={poolBusy || takenByOther}
                        title={takenByOther ? "该模型已关联其他展品，先在那里取消关联" : "关联到这件展品"}
                        className="btn-primary !py-2.5 !text-[11px]"
                      >
                        {poolBusy ? <Loader2 size={13} className="animate-spin" /> : <Link2 size={13} />}
                        {poolBusy ? "关联中…" : takenByOther ? "已被其他展品占用" : "关联到这件展品"}
                      </button>
                    );
                  })()
                )
              }
            />
          )}
        </div>
      )}
    </>
  );

  if (variant === "page") {
    return (
      <div className="flex flex-col">
        {tabBar}
        <div>{panel}</div>
      </div>
    );
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      {tabBar}
      <div className="min-h-0 flex-1 overflow-y-auto">{panel}</div>
    </div>
  );
}
