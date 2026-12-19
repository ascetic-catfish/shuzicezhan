from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles

from .api.routes import router
from .core.config import DATA_DIR, settings
from .database import init_db

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    yield


app = FastAPI(
    title=settings.app_name,
    description="个人策展、素材管理与可交互 3D 展厅 API",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(router, prefix=settings.api_prefix)


@app.exception_handler(Exception)
async def unhandled_exception_handler(request: Request, exc: Exception) -> JSONResponse:
    """Answer unexpected errors as JSON that still carries CORS headers.

    Starlette's outermost error middleware runs outside ``CORSMiddleware``, so
    a plain 500 reaches the browser without ``Access-Control-Allow-Origin`` and
    ``fetch`` reports it as "Failed to fetch", hiding the real cause.
    """
    logger.exception("Unhandled error on %s %s", request.method, request.url.path)
    headers: dict[str, str] = {}
    origin = request.headers.get("origin")
    if origin and origin in settings.cors_origins:
        headers["Access-Control-Allow-Origin"] = origin
        headers["Access-Control-Allow-Credentials"] = "true"
        headers["Vary"] = "Origin"
    return JSONResponse(
        status_code=500,
        content={"detail": "后台处理这个请求时出错了，请重试一次；反复失败请查看后台日志。"},
        headers=headers,
    )

uploads = Path(settings.upload_dir)
uploads.mkdir(parents=True, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=str(uploads)), name="uploads")

search_thumbs = DATA_DIR / "image-search-thumbs"
search_thumbs.mkdir(parents=True, exist_ok=True)
app.mount("/search-thumbs", StaticFiles(directory=str(search_thumbs)), name="search-thumbs")

# Web 版参观客户端（Godot Web 构建）通过 HTTP 读取展览包里的 exhibition.json
# 与媒体文件；包目录由 export_godot_bundle.py 写入 godot_bundle_root。
bundles = Path(settings.godot_bundle_root)
bundles.mkdir(parents=True, exist_ok=True)
app.mount("/bundles", StaticFiles(directory=str(bundles)), name="bundles")

# 按馆分包的 Web 构建（build_web_packs.py 输出）。生产环境由 Nginx/CDN 直接
# 托管这些静态文件，开发环境用这条挂载方便本机验证。
web_builds = Path(settings.godot_project_dir) / "build" / "web"
if web_builds.is_dir():
    app.mount("/web", StaticFiles(directory=str(web_builds), html=True), name="web-builds")


@app.get("/")
def root():
    return {"name": settings.app_name, "docs": "/docs", "api": "/api/health"}
