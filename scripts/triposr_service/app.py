"""TripoSR 本机 HTTP 服务（与 scripts/triposr_space/app.py 同协议）。

  GET  /health   -> {"ok": true, "ready": bool, "device": "cpu|cuda", "error": str|null}
  POST /generate -> multipart file=<图片>，请求头 X-Auth-Token=<密钥>，返回 GLB 二进制

运行方式：由 start.bat 用 D:\triposr\.env310 的 Python 启动（torch/torchmcubes/tsr
依赖全部来自该环境；tsr 包通过 TSREPO_DIR 指向 D:\triposr\repo）。
必须手动启动，无任何开机自启注册。

绕序/法线根治：导出前 trimesh fix_normals()（marching cubes 网格水密，可统一朝外），
并以 include_normals=True 写入 NORMAL 属性 —— 修复 2026-11-18 记录的
"GLB 只有 POSITION+COLOR_0 且绕序朝内" 问题。
"""

from __future__ import annotations

import io
import logging
import os
import sys
import threading
import time
import traceback
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
# TripoSR 源码目录（含 tsr 包）；torchmcubes 来自 .env310 已安装的编译轮子。
REPO_DIR = Path(os.environ.get("TSREPO_DIR", r"D:\triposr\repo"))
sys.path.insert(0, str(REPO_DIR))

import numpy as np
import rembg
import torch
from fastapi import FastAPI, File, Header, HTTPException, UploadFile
from fastapi.responses import Response
from PIL import Image

from tsr.system import TSR
from tsr.utils import remove_background, resize_foreground

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("triposr-local")

MODEL_ID = "stabilityai/TripoSR"
AUTH_TOKEN = os.environ.get("AUTH_TOKEN", "").strip()
MC_RESOLUTION = int(os.environ.get("MC_RESOLUTION", "256"))

app = FastAPI(title="TripoSR Local API")
_state_lock = threading.Lock()
_model: TSR | None = None
_rembg_session = None
_load_error: str | None = None
_device = "cpu"


def _load_model() -> None:
    """后台线程加载权重，/health 立即可用。"""
    global _model, _rembg_session, _load_error, _device
    try:
        started = time.time()
        _device = "cuda" if torch.cuda.is_available() else "cpu"
        logger.info("使用设备: %s", _device)
        model = TSR.from_pretrained(
            MODEL_ID,
            config_name="config.yaml",
            weight_name="model.ckpt",
        )
        model.renderer.set_chunk_size(8192)
        model.to(_device)
        model.eval()
        _model = model
        _rembg_session = rembg.new_session()
        logger.info("TripoSR 加载完成，用时 %.1f 秒", time.time() - started)
    except Exception:  # noqa: BLE001
        _load_error = traceback.format_exc()
        logger.error("TripoSR 加载失败:\n%s", _load_error)


threading.Thread(target=_load_model, daemon=True).start()


def _check_auth(token: str | None) -> None:
    if AUTH_TOKEN and token != AUTH_TOKEN:
        raise HTTPException(status_code=401, detail="invalid auth token")


def _preprocess(image: Image.Image) -> Image.Image:
    """官方 run.py 同款流程：抠背景 -> 主体居中 85% -> 灰底合成。"""
    image = remove_background(image, _rembg_session)
    image = resize_foreground(image, 0.85)
    image = np.array(image).astype(np.float32) / 255.0
    image = image[:, :, :3] * image[:, :, 3:4] + (1 - image[:, :, 3:4]) * 0.5
    return Image.fromarray((image * 255.0).astype(np.uint8))


@app.get("/health")
def health() -> dict:
    return {
        "ok": True,
        "ready": _model is not None,
        "device": _device,
        "error": _load_error,
    }


@app.post("/generate")
async def generate(
    file: UploadFile = File(...),
    x_auth_token: str | None = Header(default=None),
    resolution: int = 0,
) -> Response:
    _check_auth(x_auth_token)
    if _model is None:
        raise HTTPException(status_code=503, detail="model still loading, retry later")
    if _rembg_session is None:
        raise HTTPException(status_code=503, detail="rembg session not ready, retry later")

    data = await file.read()
    if not data:
        raise HTTPException(status_code=400, detail="empty upload")
    try:
        image = Image.open(io.BytesIO(data)).convert("RGB")
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(status_code=400, detail="unreadable image") from exc

    res = resolution if 64 <= resolution <= 512 else MC_RESOLUTION

    with _state_lock:  # 串行化推理，避免并发挤爆显存
        try:
            started = time.time()
            image = _preprocess(image)
            with torch.no_grad():
                scene_codes = _model([image], device=_device)
            meshes = _model.extract_mesh(scene_codes, True, resolution=res)
            mesh = meshes[0]
            try:
                # 根治绕序朝内：统一面朝向为向外（体积为正）。
                mesh.fix_normals(multibody=False)
            except Exception:  # noqa: BLE001 - 兜底走渲染端双面着色
                logger.warning("fix_normals 失败，按原网格导出:\n%s", traceback.format_exc())
            buffer = io.BytesIO()
            try:
                mesh.export(buffer, file_type="glb", include_normals=True)
            except TypeError:
                mesh.export(buffer, file_type="glb")
            logger.info("GLB 生成完成（resolution=%d, device=%s），用时 %.1f 秒", res, _device, time.time() - started)
        except HTTPException:
            raise
        except Exception as exc:  # noqa: BLE001
            logger.error("生成失败:\n%s", traceback.format_exc())
            raise HTTPException(status_code=500, detail=f"generation failed: {exc}") from exc

    glb = buffer.getvalue()
    if not glb.startswith(b"glTF"):
        raise HTTPException(status_code=500, detail="generated mesh is not a valid GLB")
    return Response(content=glb, media_type="model/gltf-binary")
