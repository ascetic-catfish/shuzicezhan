import type {
  AppConfig,
  Asset,
  AuthUser,
  CurationPlanResponse,
  Exhibition,
  ExhibitionSummary,
  Exhibit,
  GodotBundleState,
  ImageSearchBatch,
  Mode,
  PlazaResponse,
  ProviderStatus,
  RoomStyle,
  RoomTemplate,
  Stats,
  Task,
  TokenResponse,
} from "./types";
import { getToken } from "./auth";

export const API_BASE = (process.env.NEXT_PUBLIC_API_URL || "http://127.0.0.1:8000").replace(/\/$/, "");

export const FALLBACK_CONFIG: AppConfig = {
  max_upload_mb: 512,
  max_model_upload_mb: 600,
  max_batch_upload_mb: 2048,
  max_files_per_upload: 100,
  allowed_extensions: [".jpg", ".jpeg", ".png", ".webp", ".pdf", ".docx", ".doc", ".txt", ".md", ".glb", ".gltf", ".obj", ".bin", ".mtl"],
  model_extensions: [".glb", ".gltf", ".obj", ".bin", ".mtl"],
  model_inspect_max_mb: 256,
  document_text_max_chars: 200000,
  ai: { mode: "mock", text_model: "deepseek-flash", vision_model: "deepseek-flash", vision_max_images: 16 },
  web_search: { enabled: true, providers: ["bing", "sogou", "so"], max_exhibits: 16, max_results: 6 },
  image_search: { enabled: true, providers: ["bing", "so"], max_candidates: 6, generation_limit: 16 },
  models: { tripo_ready: false, max_model_upload_mb: 600 },
};

const MODEL_EXTENSIONS = new Set([".glb", ".gltf", ".obj", ".bin", ".mtl"]);

export function isModelFile(name: string): boolean {
  const match = name.toLowerCase().match(/\.[a-z0-9]+$/);
  return Boolean(match && MODEL_EXTENSIONS.has(match[0]));
}

export function uploadLimitMbFor(name: string, config: AppConfig = FALLBACK_CONFIG): number {
  return isModelFile(name) ? Math.max(1, config.max_model_upload_mb || 600) : Math.max(1, config.max_upload_mb || 512);
}

let configPromise: Promise<AppConfig> | null = null;

export function getAppConfig(): Promise<AppConfig> {
  if (!configPromise) {
    configPromise = request<AppConfig>("/api/config").catch(() => {
      // Allow a later retry if the backend was still starting.
      configPromise = null;
      return FALLBACK_CONFIG;
    });
  }
  return configPromise;
}

export class ApiError extends Error {
  status: number;
  constructor(message: string, status: number) {
    super(message);
    this.status = status;
  }
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const controller = new AbortController();
  const timer = window.setTimeout(() => controller.abort(), 300_000);
  const token = getToken();
  try {
    const response = await fetch(`${API_BASE}${path}`, {
      ...init,
      signal: controller.signal,
      headers: {
        ...(init?.body instanceof FormData ? {} : { "Content-Type": "application/json" }),
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...(init?.headers || {}),
      },
      cache: "no-store",
    });
    if (!response.ok) {
      let detail = `请求失败 (${response.status})`;
      try {
        const payload = await response.json();
        detail = typeof payload.detail === "string" ? payload.detail : JSON.stringify(payload.detail || payload);
      } catch {
        // keep default detail
      }
      throw new ApiError(detail, response.status);
    }
    return response.json() as Promise<T>;
  } catch (error) {
    if (error instanceof DOMException && error.name === "AbortError") {
      throw new ApiError("请求超时，请检查后端服务是否仍在运行", 0);
    }
    if (error instanceof TypeError) {
      // fetch 只在网络层失败时抛 TypeError（浏览器原文是 "Failed to fetch"）
      throw new ApiError("连不上后端服务，请确认后台还在运行后重试", 0);
    }
    throw error;
  } finally {
    window.clearTimeout(timer);
  }
}

export function assetUrl(path: string | null | undefined): string {
  if (!path) return "";
  if (path.startsWith("http")) return path;
  return `${API_BASE}${path}`;
}

export interface UploadResult {
  assets: Asset[];
  errors: Array<{ file: string; error: string }>;
  count: number;
}

export const api = {
  health: () => request<{ status: string; database: string; storage: string; ai_mode: string }>("/api/health"),
  config: () => request<AppConfig>("/api/config"),
  stats: () => request<Stats>("/api/stats"),
  providers: () => request<ProviderStatus>("/api/providers/status"),
  templates: () => request<RoomTemplate[]>("/api/room-templates"),
  authRegister: (nickname: string, password: string) =>
    request<TokenResponse>("/api/auth/register", {
      method: "POST",
      body: JSON.stringify({ nickname, password }),
    }),
  authLogin: (nickname: string, password: string) =>
    request<TokenResponse>("/api/auth/login", {
      method: "POST",
      body: JSON.stringify({ nickname, password }),
    }),
  authMe: () => request<AuthUser>("/api/auth/me"),
  plaza: (limit = 60, offset = 0) =>
    request<PlazaResponse>(`/api/plaza?limit=${limit}&offset=${offset}`),
  setVisibility: (id: string, isPublic: boolean) =>
    request<{ id: string; is_public: boolean }>(`/api/exhibitions/${id}/visibility`, {
      method: "POST",
      body: JSON.stringify({ is_public: isPublic }),
    }),
  listExhibitions: (params?: { status?: string }) => {
    const search = new URLSearchParams();
    if (params?.status) search.set("status", params.status);
    return request<ExhibitionSummary[]>(`/api/exhibitions${search.size ? `?${search}` : ""}`);
  },
  createExhibition: (payload: {
    title: string;
    mode?: Mode;
    theme: string;
    target_audience: string;
    visual_style: string;
    target_exhibit_count?: number;
    description: string;
    flow?: "staged";
  }) => request<Exhibition>("/api/exhibitions", { method: "POST", body: JSON.stringify(payload) }),
  getExhibition: (id: string) => request<Exhibition>(`/api/exhibitions/${id}`),
  updateExhibition: (id: string, payload: Record<string, unknown>) =>
    request<Exhibition>(`/api/exhibitions/${id}`, { method: "PATCH", body: JSON.stringify(payload) }),
  deleteExhibition: (id: string) => request<{ deleted: string }>(`/api/exhibitions/${id}`, { method: "DELETE" }),
  uploadFiles: (id: string, files: File[], exhibitId?: string, modelPool = false) => {
    const form = new FormData();
    files.forEach((file) => form.append("files", file));
    if (exhibitId) form.append("exhibit_id", exhibitId);
    if (modelPool) form.append("model_pool", "true");
    return request<UploadResult>(`/api/exhibitions/${id}/uploads`, { method: "POST", body: form });
  },
  analyze: (id: string) => request<Task>(`/api/exhibitions/${id}/analyze`, { method: "POST" }),
  plan: (id: string) => request<CurationPlanResponse>(`/api/exhibitions/${id}/plan`),
  startPlan: (id: string) => request<Task>(`/api/exhibitions/${id}/plan`, { method: "POST" }),
  publish: (id: string, roomStyle: RoomStyle) =>
    request<Exhibition>(`/api/exhibitions/${id}/publish`, {
      method: "POST",
      body: JSON.stringify({ room_style: roomStyle }),
    }),
  generateExhibitImage: (exhibitId: string) =>
    request<{ asset: Asset; exhibit: Exhibit; warning: string }>(`/api/exhibits/${exhibitId}/images/generate`, {
      method: "POST",
    }),
  searchExhibitImages: (exhibitId: string, batch = 0) =>
    request<ImageSearchBatch>(`/api/exhibits/${exhibitId}/images/search`, {
      method: "POST",
      body: JSON.stringify({ batch }),
    }),
  attachExhibitImage: (exhibitId: string, sessionId: string, candidateId: string) =>
    request<{ asset: Asset; exhibit: Exhibit }>(
      `/api/exhibits/${exhibitId}/images/search/${sessionId}/attach`,
      {
        method: "POST",
        body: JSON.stringify({ candidate_id: candidateId }),
      },
    ),
  generateExhibitModel: (exhibitId: string, assetId?: string) =>
    request<{ asset: Asset; exhibit: Exhibit; cleanup_warning: string }>(`/api/exhibits/${exhibitId}/model/generate`, {
      method: "POST",
      body: JSON.stringify({ asset_id: assetId || null }),
    }),
  tasks: (id: string) => request<Task[]>(`/api/exhibitions/${id}/tasks`),
  task: (taskId: string) => request<Task>(`/api/tasks/${taskId}`),
  retryTask: (taskId: string) => request<Task>(`/api/tasks/${taskId}/retry`, { method: "POST" }),
  updateExhibit: (id: string, payload: Record<string, unknown>) =>
    request<Exhibit>(`/api/exhibits/${id}`, { method: "PATCH", body: JSON.stringify(payload) }),
  regenerateExhibit: (id: string, scope: "text" | "research" | "image" | "model" | "all") =>
    request<{ exhibit: Exhibit; result: { changed: string[]; messages: string[] } }>(`/api/exhibits/${id}/regenerate`, {
      method: "POST",
      body: JSON.stringify({ scope }),
    }),
  changeStyle: (id: string, roomStyle: RoomStyle) =>
    request<{ room_style: RoomStyle }>(`/api/exhibitions/${id}/style`, {
      method: "POST",
      body: JSON.stringify({ room_style: roomStyle }),
    }),
  godotBundle: (id: string) => request<GodotBundleState>(`/api/exhibitions/${id}/godot`),
  exportGodotBundle: (id: string) =>
    request<GodotBundleState>(`/api/exhibitions/${id}/godot/export`, { method: "POST", body: JSON.stringify({}) }),
  reorder: (id: string, exhibitIds: string[]) =>
    request<{ count: number }>(`/api/exhibitions/${id}/reorder`, {
      method: "POST",
      body: JSON.stringify({ exhibit_ids: exhibitIds }),
    }),
  deleteExhibit: (id: string) => request<{ deleted: string }>(`/api/exhibits/${id}`, { method: "DELETE" }),
  deleteAsset: (id: string) => request<{ deleted: string }>(`/api/assets/${id}`, { method: "DELETE" }),
  unassignExhibitModel: (id: string) =>
    request<Exhibit>(`/api/exhibits/${id}/model`, { method: "DELETE" }),
  autoAssignModels: (id: string) =>
    request<{
      assigned: Array<{
        model_id: string;
        model_name: string;
        exhibit_id: string;
        exhibit_title: string;
      }>;
      unmatched_models: string[];
      unmatched_exhibits: string[];
      messages: string[];
    }>(`/api/exhibitions/${id}/models/auto-assign`, { method: "POST" }),
  exportExhibition: (id: string) =>
    request<Record<string, unknown>>(`/api/exhibitions/${id}/export?include_files=true`),
  importExhibition: (payload: Record<string, unknown>) =>
    request<Exhibition>("/api/exhibitions/import", { method: "POST", body: JSON.stringify(payload) }),
  generationRecords: (id: string) =>
    request<Array<Record<string, unknown>>>(`/api/exhibitions/${id}/generation-records`),
};

export function uploadWithProgress(
  exhibitionId: string,
  files: File[],
  onProgress: (percent: number) => void,
  exhibitId?: string,
  modelPool = false,
): Promise<UploadResult> {
  return new Promise((resolve, reject) => {
    const form = new FormData();
    files.forEach((file) => form.append("files", file));
    if (exhibitId) form.append("exhibit_id", exhibitId);
    if (modelPool) form.append("model_pool", "true");
    const xhr = new XMLHttpRequest();
    xhr.open("POST", `${API_BASE}/api/exhibitions/${exhibitionId}/uploads`);
    const token = getToken();
    if (token) xhr.setRequestHeader("Authorization", `Bearer ${token}`);
    // Large museum scans and GLB files can legitimately take several minutes on
    // a local disk. The previous 5-minute cap caused false timeouts.
    xhr.timeout = 30 * 60_000;
    xhr.upload.onprogress = (event) => {
      if (event.lengthComputable) onProgress(Math.round((event.loaded / event.total) * 100));
    };
    xhr.onload = () => {
      try {
        const data = JSON.parse(xhr.responseText) as UploadResult & { detail?: string };
        if (xhr.status >= 200 && xhr.status < 300) resolve(data);
        else reject(new ApiError(data.detail || "上传失败", xhr.status));
      } catch {
        reject(new ApiError("上传响应解析失败", xhr.status));
      }
    };
    xhr.onerror = () => reject(new ApiError("网络错误，无法上传文件", 0));
    xhr.ontimeout = () => reject(new ApiError("上传超时，请分批重试或检查后端服务", 0));
    xhr.send(form);
  });
}

function mergeUploadResults(results: UploadResult[]): UploadResult {
  return results.reduce<UploadResult>(
    (merged, item) => ({
      assets: [...merged.assets, ...item.assets],
      errors: [...merged.errors, ...item.errors],
      count: merged.count + item.count,
    }),
    { assets: [], errors: [], count: 0 },
  );
}

export async function uploadInBatches(
  exhibitionId: string,
  files: File[],
  onProgress: (percent: number) => void,
  exhibitId?: string,
  config: AppConfig = FALLBACK_CONFIG,
  modelPool = false,
): Promise<UploadResult> {
  const perBatchBytes = Math.max(config.max_upload_mb, config.max_model_upload_mb, config.max_batch_upload_mb) * 1024 * 1024;
  const perBatchFiles = Math.max(1, config.max_files_per_upload);
  const usable: File[] = [];
  const immediateErrors: Array<{ file: string; error: string }> = [];
  files.forEach((file) => {
    const limitMb = uploadLimitMbFor(file.name, config);
    if (file.size > limitMb * 1024 * 1024) {
      immediateErrors.push({ file: file.name, error: `文件超过 ${limitMb}MB 单文件上限` });
    } else {
      usable.push(file);
    }
  });
  const totalBytes = usable.reduce((sum, file) => sum + file.size, 0);
  const batches: File[][] = [];
  let current: File[] = [];
  let currentBytes = 0;
  for (const file of usable) {
    if (current.length && (current.length >= perBatchFiles || currentBytes + file.size > perBatchBytes)) {
      batches.push(current);
      current = [];
      currentBytes = 0;
    }
    current.push(file);
    currentBytes += file.size;
  }
  if (current.length) batches.push(current);

  let uploadedBytes = 0;
  let lastPercent = 0;
  const reportOverall = (percent: number) => {
    const next = Math.max(lastPercent, Math.min(100, Math.round(percent)));
    lastPercent = next;
    onProgress(next);
  };
  if (!totalBytes) {
    reportOverall(100);
    return { assets: [], errors: immediateErrors, count: 0 };
  }

  const sendBatch = async (batch: File[]): Promise<UploadResult> => {
    const batchBytes = batch.reduce((sum, file) => sum + file.size, 0);
    try {
      const result = await uploadWithProgress(
        exhibitionId,
        batch,
        (percent) => reportOverall(((uploadedBytes + (batchBytes * percent) / 100) / totalBytes) * 100),
        exhibitId,
        modelPool,
      );
      uploadedBytes += batchBytes;
      return result;
    } catch (error) {
      if (error instanceof ApiError && error.status === 413 && batch.length > 1) {
        const middle = Math.ceil(batch.length / 2);
        const first = await sendBatch(batch.slice(0, middle));
        const second = await sendBatch(batch.slice(middle));
        return mergeUploadResults([first, second]);
      }
      if (error instanceof ApiError && (error.status === 400 || error.status === 413)) {
        uploadedBytes += batchBytes;
        return {
          assets: [],
          errors: batch.map((file) => ({ file: file.name, error: error.message })),
          count: 0,
        };
      }
      throw error;
    }
  };

  const results: UploadResult[] = [];
  for (const batch of batches) {
    results.push(await sendBatch(batch));
  }
  const merged = mergeUploadResults(results);
  return {
    assets: merged.assets,
    errors: [...immediateErrors, ...merged.errors],
    count: merged.count,
  };
}
