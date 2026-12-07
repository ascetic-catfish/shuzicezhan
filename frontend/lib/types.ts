export type Mode = "personal";
export type RoomStyle = "museum" | "minimal" | "chinese" | "tech" | "gallery" | "campus";

export interface Asset {
  id: string;
  exhibition_id: string;
  exhibit_id: string | null;
  asset_type: "image" | "model" | "document" | "model_support" | "other";
  original_name: string;
  file_url: string;
  file_available: boolean;
  mime_type: string;
  size_bytes: number;
  source_type: string;
  source_url: string;
  creator: string;
  institution: string;
  license: string;
  attribution: string;
  is_ai_generated: boolean;
  is_ai_reconstruction: boolean;
  generation_model: string;
  metadata: Record<string, unknown>;
  sort_order: number;
  created_at: string | null;
}

export interface ExhibitDisplayable {
  ok: boolean;
  image_count: number;
  has_model: boolean;
  missing: boolean;
}

export interface Exhibit {
  id: string;
  exhibition_id: string;
  title: string;
  category: string;
  user_description: string;
  original_metadata: Record<string, unknown>;
  verified_metadata: Record<string, unknown>;
  material_map: {
    images?: string[];
    documents?: Array<{ asset_id: string; section_index: number; title: string }>;
  };
  detail_source: string;
  has_user_text: boolean;
  introduction: string;
  detailed_description: string;
  historical_background: string;
  display_order: number;
  cover_asset_id: string | null;
  model_asset_id: string | null;
  status: string;
  cover: Asset | null;
  model: Asset | null;
  images: Asset[];
  models: Asset[];
  documents: Asset[];
  assets: Asset[];
  displayable: ExhibitDisplayable;
  created_at: string | null;
  updated_at: string | null;
}

export interface ImageSearchCandidate {
  id: string;
  title: string;
  site: string;
  width: number;
  height: number;
  page_url: string;
  thumb_url: string;
  attached: boolean;
}

export interface ImageSearchBatch {
  session_id: string;
  batch: number;
  queries: string[];
  candidates: ImageSearchCandidate[];
  errors: string[];
  available: boolean;
}

export interface Section {
  id: string;
  title: string;
  description: string;
  display_order: number;
  color: string;
}

export interface SourceItem {
  id: string;
  exhibit_id: string | null;
  title: string;
  url: string;
  institution: string;
  source_type: string;
  excerpt: string;
  reliability: string;
  accessed_at: string | null;
}

export interface Task {
  id: string;
  exhibition_id: string;
  task_type: string;
  status: "queued" | "running" | "succeeded" | "failed" | "needs_user_action" | "skipped";
  progress: number;
  stage: string;
  message: string;
  error: string;
  result: Record<string, unknown>;
  created_at: string | null;
  started_at: string | null;
  finished_at: string | null;
}

export interface ExhibitionSummary {
  id: string;
  title: string;
  mode: Mode;
  theme: string;
  target_audience: string;
  visual_style: RoomStyle;
  room_style: RoomStyle;
  target_exhibit_count: number;
  status: string;
  ai_mode: "mock" | "live";
  flow_version: "staged_v2" | string;
  flow_stage: string;
  summary: string;
  exhibit_count: number;
  asset_count: number;
  cover: Asset | null;
  is_public?: boolean;
  owner_id?: string | null;
  created_at: string | null;
  updated_at: string | null;
}

export interface AuthUser {
  id: string;
  nickname: string;
  created_at?: string | null;
}

export interface TokenResponse {
  access_token: string;
  token_type: string;
  user: AuthUser;
}

export interface PlazaItem extends ExhibitionSummary {
  owner?: string | null;
}

export interface PlazaResponse {
  total: number;
  items: PlazaItem[];
}

export interface Exhibition extends ExhibitionSummary {
  description: string;
  curatorial_statement: string;
  cover_asset_id: string | null;
  generation_notes: {
    warnings?: string[];
    mock?: boolean;
    flow_version?: string;
    flow_stage?: string;
    hall?: string;
    published_at?: string;
    text_status?: "live" | "fallback" | "mock";
    fallback_reason?: string;
    target_mode?: "auto" | "manual";
    target_exhibit_count?: number;
    generated_exhibit_count?: number;
    partial?: boolean;
    missing_material_count?: number;
    upload_errors?: Array<{ file: string; error: string }>;
    file_cleanup_errors?: string[];
    analysis?: {
      status?: string;
      inventory?: "live" | "fallback" | "local" | string;
      exhibit_count?: number;
      image_count?: number;
      detail_blank?: number;
      detail_from_user_text?: number;
      finished_at?: string;
    };
    overview?: {
      llm_used?: boolean;
      fallback?: boolean;
      exhibition_title?: string;
      summary?: string;
      foreword?: string;
    };
    detail?: {
      llm_used?: boolean;
      fallback?: boolean;
      blank?: number;
      user_text?: number;
    };
    image_enrichment?: {
      status?: string;
      user?: number;
      web?: number;
      ai?: number;
      missing?: number;
      placeholder?: number;
      search_attempted?: number;
      search_failed?: number;
      search_enabled?: boolean;
      errors?: string[];
    };
    ai?: {
      llm?: string;
      image?: string;
      tripo?: string;
    };
    vision?: {
      requested?: number;
      analyzed?: number;
      failed?: number;
      limit?: number;
      model?: string;
      failures?: string[];
    };
    research?: {
      status?: "live" | "fallback" | "skipped";
      enabled?: boolean;
      attempted?: number;
      researched?: number;
      identified?: number;
      sources?: number;
      queries?: string[];
      providers?: string[];
      errors?: string[];
      skipped?: number;
      model?: string;
      exhibits?: Array<{
        index: number;
        title: string;
        identified: boolean;
        name: string;
        confidence: number;
        sources: number;
      }>;
    };
    model_generation?: {
      status: string;
      provider?: string;
      model?: string;
      reason: string;
      generated?: number;
      failed?: number;
      skipped?: number;
      reused?: number;
      limit?: number;
      failures?: Array<{ exhibit_id: string; title: string; error: string }>;
    };
  };
  exhibits: Exhibit[];
  sections: Section[];
  assets: Asset[];
  sources: SourceItem[];
  tasks: Task[];
}

export interface ProviderInfo {
  configured: boolean;
  mode: "mock" | "live";
  provider: string;
  model: string;
  version?: string;
  message: string;
}

export interface ProviderStatus {
  ai_mode: string;
  effective_mode: "mock" | "live";
  llm: ProviderInfo;
  image: ProviderInfo;
  web_search: {
    enabled: boolean;
    ready: boolean;
    providers: string[];
    message: string;
  };
  image_search: {
    enabled: boolean;
    ready: boolean;
    providers: string[];
    message: string;
  };

  image_to_3d: {
    configured: boolean;
    online: boolean;
    provider: string;
    model: string;
    version: string;
    message: string;
  };
}

export interface AppConfig {
  max_upload_mb: number;
  max_model_upload_mb: number;
  max_batch_upload_mb: number;
  max_files_per_upload: number;
  allowed_extensions: string[];
  model_extensions: string[];
  model_inspect_max_mb: number;
  document_text_max_chars: number;
  ai: {
    mode: "mock" | "live";
    text_model: string;
    vision_model: string;
    vision_max_images: number;
  };
  web_search: {
    enabled: boolean;
    providers: string[];
    max_exhibits: number;
    max_results: number;
  };
  image_search: {
    enabled: boolean;
    providers: string[];
    max_candidates: number;
    generation_limit?: number;
  };
  models: {
    tripo_ready: boolean;
    max_model_upload_mb: number;
  };
}

export interface RoomTemplate {
  id: RoomStyle;
  name: string;
  description: string;
  config: Record<string, string | number>;
  preview_color: string;
  is_builtin: boolean;
}

/** Parsed build report emitted by the Godot Windows client build. */
export interface GodotClientBuildReport {
  path?: string;
  exported_at?: string;
  started_at?: string;
  [key: string]: unknown;
}

export interface GodotClientInfo {
  /** Absolute path of the built Windows client executable. */
  executable: string;
  exists: boolean;
  size_bytes: number | null;
  modified_at: string | null;
  /** Parsed godot/build/windows/build_report.json payload (or a path string). */
  build_report: string | GodotClientBuildReport | null;
}

export interface GodotVenueInfo {
  /** Godot venue directory name (e.g. museum, modern, chinese, tech, gallery, campus). */
  room_style: string;
  name: string;
  anchor_count: number;
  scene?: string;
}

/** GET /api/godot/status — local Godot project, client build and six venue scenes. */
export interface GodotStatus {
  client: GodotClientInfo;
  templates_version: string | null;
  project: string;
  bundle_root: string;
  venues: GodotVenueInfo[];
}

export interface GodotBundleMedia {
  image_count: number;
  model_count: number;
  audio_count: number;
}

export interface GodotBundleInfo {
  path: string;
  exists: boolean;
  exhibition_json: string;
  generated_at: string | null;
  schema_version: string | null;
  exhibit_count: number | null;
  placement_count: number | null;
  media: GodotBundleMedia | null;
  warnings_count: number | null;
  missing_count: number | null;
  /** True when the exhibition changed after the bundle was exported. */
  stale: boolean;
}

/** GET /api/exhibitions/{id}/godot — handoff state for one published exhibition. */
export interface GodotBundleState {
  exhibition_id: string;
  published: boolean;
  room_style: string;
  updated_at: string | null;
  venue?: GodotVenueInfo | null;
  bundle?: GodotBundleInfo | null;
  client_ready: boolean;
  can_export: boolean;
  can_launch: boolean;
  /** Present (true) on POST /godot/export responses. */
  exported?: boolean;
}

/** POST /api/exhibitions/{id}/godot/launch — a new Godot client process. */
export interface GodotLaunchResult {
  launched: boolean;
  pid: number;
  executable: string;
  bundle_path: string;
  exported: boolean;
  started_at: string;
}

export interface Stats {
  exhibitions: number;
  published: number;
  exhibits: number;
  assets: number;
  tasks_running: number;
}

/** 策展规划：识别清单之后、进入展厅之前的一步。 */
export interface CurationTheme {
  id: string;
  order: number;
  name: string;
  thesis: string;
  room_id: string;
  room_name: string;
  exhibit_count: number;
  capacity: number;
  score: number;
  exhibit_ids: string[];
}

export interface CurationPlacement {
  exhibit_id: string;
  room_id: string;
  room_name: string;
  anchor_id: string;
  anchor_kind: string;
  display: string;
  position: number[];
  rotation_y_deg: number;
  order: number;
}

export interface CurationPlan {
  version: number;
  title: string;
  venue: string;
  venue_name: string;
  generated_at: string;
  thesis: string;
  exhibit_count: number;
  themes: CurationTheme[];
  placements: CurationPlacement[];
  unused_rooms: { id: string; name: string; reason: string }[];
  warnings: string[];
}

export interface CurationPlanResponse {
  plan: CurationPlan | null;
  summary: { themes: number; rooms: number; placements: number; warnings: number } | null;
}
