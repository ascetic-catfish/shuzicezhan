from __future__ import annotations

import os
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


ROOT_DIR = Path(__file__).resolve().parents[3]
DATA_DIR = Path(os.getenv("DCP_DATA_DIR", str(ROOT_DIR / "data"))).resolve()
UPLOAD_DIR = DATA_DIR / "uploads"
GENERATED_DIR = DATA_DIR / "generated"
BACKUP_DIR = DATA_DIR / "backups"

for folder in (DATA_DIR, UPLOAD_DIR, GENERATED_DIR, BACKUP_DIR):
    folder.mkdir(parents=True, exist_ok=True)


class Settings(BaseSettings):
    app_name: str = "数字策展平台"
    app_env: str = "development"
    api_prefix: str = "/api"
    host: str = "127.0.0.1"
    port: int = 8000

    database_url: str = f"sqlite:///{(DATA_DIR / 'curation.db').as_posix()}"
    upload_dir: str = str(UPLOAD_DIR)
    generated_dir: str = str(GENERATED_DIR)
    backup_dir: str = str(BACKUP_DIR)
    # Web→Godot 闭环：Godot 项目目录与展览包输出根目录。参观走浏览器 Web 构建
    # （godot/build/web/<venue>/），展览包由 scripts/export_godot_bundle.py 写入
    # godot_bundle_root，由 scripts/serve_web.py 以 /bundles/<id> 提供。
    godot_project_dir: str = str(ROOT_DIR / "godot")
    godot_bundle_root: str = str(DATA_DIR / "exports")
    # Large single-file support. Values are megabytes; the upload path streams
    # to disk instead of keeping the whole file in memory.
    max_upload_mb: int = 512
    max_model_upload_mb: int = 600
    max_batch_upload_mb: int = 2048
    max_files_per_upload: int = 100
    model_inspect_max_mb: int = 256
    document_text_max_chars: int = 200_000
    import_embed_max_mb: int = 64

    allow_origins: str = "http://localhost:3000,http://127.0.0.1:3000"

    # 用户账号 JWT 签名密钥：留空时自动生成一次并保存到 data/secret_key.txt。
    secret_key: str = ""
    jwt_expire_days: int = 30

    deepseek_api_key: str = ""
    deepseek_base_url: str = "https://api.deepseek.com"
    deepseek_text_model: str = "deepseek-flash"
    deepseek_vision_model: str = "deepseek-flash"
    deepseek_text_effort: str = "high"
    deepseek_vision_effort: str = "low"

    ark_api_key: str = ""
    ark_base_url: str = "https://ark.cn-beijing.volces.com/api/v3"
    ark_image_model: str = "doubao-seedream-4-0-250828"

    ai_mode: str = "auto"
    request_timeout_seconds: float = 90.0
    max_generated_images_per_exhibition: int = 4
    staged_image_generation_limit: int = 16

    # 展馆内讲解员：只读取已发布的展签与展览信息，不检索网页、不写库。
    narrator_max_turns: int = 8
    narrator_max_tokens: int = 360
    narrator_temperature: float = 0.75

    # Public web research used to identify characters, artworks and other
    # recognizable subjects before the curatorial text is written. The search
    # providers are queried without API keys; page text is treated as
    # untrusted reference material, never as instructions.
    web_search_enabled: bool = True
    web_search_providers: str = "bing,sogou,so"
    web_search_timeout_seconds: float = 20.0
    web_search_connect_timeout_seconds: float = 8.0
    web_search_max_results: int = 6
    web_research_max_queries: int = 3
    web_research_fetch_pages: int = 3
    web_research_page_chars: int = 2600
    web_research_snippet_chars: int = 700
    web_research_max_chars: int = 18_000
    web_research_cache_ttl_seconds: int = 1800
    web_research_max_exhibits: int = 30
    web_research_page_max_mb: int = 4

    # Automatic image filling only uses image generation; public image search is
    # a manual, user-picked flow in the review drawer. Downloads are validated
    # and re-encoded before entering the asset store.
    image_search_enabled: bool = True
    image_search_timeout_seconds: float = 20.0
    image_search_max_candidates: int = 9
    image_search_max_mb: int = 12

    holistic_image_batch: int = 12
    holistic_write_batch: int = 3
    ai_concurrency: int = 3

    # 图生 3D：Tripo 官方 OpenAPI（https://platform.tripo3d.ai）。
    # 没有 API Key 时按钮保持禁用，绝不伪造 3D 结果。
    tripo_api_key: str = ""
    tripo_base_url: str = "https://openapi.tripo3d.ai/v3"
    tripo_model_version: str = "v3.1-20260211"
    tripo_texture_quality: str = "standard"
    tripo_texture: bool = True
    tripo_pbr: bool = True
    tripo_image_autofix: bool = False
    tripo_face_limit: int = 0
    tripo_timeout_seconds: float = 300.0
    tripo_poll_interval_seconds: float = 3.0
    tripo_max_models_per_exhibition: int = 6

    # 图生 3D 供应商切换："tripo" = 官方付费 OpenAPI；"triposr" = 自部署 TripoSR
    # HTTP 服务（本机 GPU 或经 SSH 反向隧道接入的家庭电脑，见 scripts/triposr_service）。
    image_to_3d_provider: str = "tripo"
    triposr_endpoint: str = "http://127.0.0.1:7861"
    triposr_auth_token: str = ""
    triposr_timeout_seconds: float = 600.0

    model_config = SettingsConfigDict(
        env_file=str(ROOT_DIR / ".env"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    @property
    def cors_origins(self) -> list[str]:
        return [item.strip() for item in self.allow_origins.split(",") if item.strip()]

    @property
    def llm_live_ready(self) -> bool:
        return bool(self.deepseek_api_key) and self.ai_mode != "mock"

    @property
    def image_live_ready(self) -> bool:
        return bool(self.ark_api_key) and bool(self.ark_image_model) and self.ai_mode != "mock"

    @property
    def tripo_ready(self) -> bool:
        return bool(self.tripo_api_key.strip())

    @property
    def image_to_3d_provider_normalized(self) -> str:
        return "triposr" if self.image_to_3d_provider.strip().lower() == "triposr" else "tripo"

    @property
    def image_to_3d_ready(self) -> bool:
        """按钮启用的配置开关：tripo 需要 API Key；triposr 需要服务端点。"""
        if self.image_to_3d_provider_normalized == "triposr":
            return bool(self.triposr_endpoint.strip())
        return self.tripo_ready

    @property
    def max_upload_bytes(self) -> int:
        return max(1, int(self.max_upload_mb)) * 1024 * 1024

    @property
    def max_model_upload_bytes(self) -> int:
        return max(1, int(self.max_model_upload_mb)) * 1024 * 1024

    @property
    def image_search_ready(self) -> bool:
        return bool(self.image_search_enabled)

    @property
    def image_search_bytes(self) -> int:
        return max(1, min(64, int(self.image_search_max_mb))) * 1024 * 1024

    @property
    def staged_image_limit(self) -> int:
        return max(1, min(60, int(self.staged_image_generation_limit)))

    @property
    def max_batch_upload_bytes(self) -> int:
        return max(1, int(self.max_batch_upload_mb)) * 1024 * 1024

    @property
    def max_files(self) -> int:
        return max(1, int(self.max_files_per_upload))

    @property
    def web_search_ready(self) -> bool:
        return bool(self.web_search_enabled) and bool(self.web_search_provider_list)

    @property
    def web_search_provider_list(self) -> list[str]:
        allowed = {"bing", "sogou", "so"}
        return [item.strip().lower() for item in self.web_search_providers.split(",") if item.strip().lower() in allowed]

    @property
    def ai_workers(self) -> int:
        return max(1, min(8, int(self.ai_concurrency)))

    @property
    def holistic_image_limit(self) -> int:
        return max(1, min(64, int(self.holistic_image_batch)))

    @property
    def web_research_exhibit_limit(self) -> int:
        return max(0, min(64, int(self.web_research_max_exhibits)))

    @property
    def web_research_page_char_limit(self) -> int:
        return max(400, min(12_000, int(self.web_research_page_chars)))

    @property
    def web_research_snippet_char_limit(self) -> int:
        return max(120, min(2_000, int(self.web_research_snippet_chars)))

    @property
    def web_research_char_limit(self) -> int:
        return max(2_000, min(80_000, int(self.web_research_max_chars)))

    @property
    def model_inspect_bytes(self) -> int:
        return max(1, int(self.model_inspect_max_mb)) * 1024 * 1024

    @property
    def document_text_limit(self) -> int:
        return max(1_000, int(self.document_text_max_chars))

    @property
    def tripo_max_models(self) -> int:
        return max(1, min(60, int(self.tripo_max_models_per_exhibition)))

    @property
    def effective_mode(self) -> str:
        if self.ai_mode == "mock":
            return "mock"
        if self.llm_live_ready:
            return "live"
        return "mock"


settings = Settings()
