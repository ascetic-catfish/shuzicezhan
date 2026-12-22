"""TripoSR HTTP 服务（本机与 HF Space 通用同一份代码）。

协议：
  GET  /health   -> {"ok": true, "ready": bool, "error": str|null}
  POST /generate -> 请求体 multipart file=<图片>，请求头 X-Auth-Token=<密钥>
                    返回 GLB 二进制（model/gltf-binary）

环境变量：
  AUTH_TOKEN     访问密钥（HF Space 里在 Settings -> Secrets 设置；未设置则不校验）
  MC_RESOLUTION  marching-cubes 分辨率，默认 256（越大细节越多、越慢）
"""

from __future__ import annotations

import io
import logging
import os
import threading
import time
import traceback

import numpy as np
import rembg
import torch
from fastapi import FastAPI, File, Header, HTTPException, UploadFile
from fastapi.responses import Response
from PIL import Image

from tsr.system import TSR
from tsr.utils import remove_background, resize_foreground

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("triposr-api")

MODEL_ID = "stabilityai/TripoSR"
AUTH_TOKEN = os.environ.get("AUTH_TOKEN", "").strip()
MC_RESOLUTION = int(os.environ.get("MC_RESOLUTION", "256"))

app = FastAPI(title="TripoSR API")
_state_lock = threading.Lock()
_model: TSR | None = None
_rembg_session = None
_load_error: str | None = None


def _load_model() -> None:
    """后台线程加载权重，/health 立即可用，不阻塞容器启动。"""
    global _model, _rembg_session, _load_error
    try:
        started = time.time()
        device = "cpu"
        model = TSR.from_pretrained(
            MODEL_ID,
            config_name="config.yaml",
            weight_name="model.ckpt",
        )
        model.renderer.set_chunk_size(8192)
        model.to(device)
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
    """官方 run.py 同款流程：抠背景 -> 主体居中占 85% -> 灰底合成。"""
    image = remove_background(image, _rembg_session)
    image = resize_foreground(image, 0.85)
    image = np.array(image).astype(np.float32) / 255.0
    image = image[:, :, :3] * image[:, :, 3:4] + (1 - image[:, :, 3:4]) * 0.5
    return Image.fromarray((image * 255.0).astype(np.uint8))


@app.get("/health")
def health() -> dict:
    return {"ok": True, "ready": _model is not None, "error": _load_error}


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

    with _state_lock:  # CPU 推理串行化，避免并发请求挤爆 2 vCPU
        try:
            started = time.time()
            image = _preprocess(image)
            with torch.no_grad():
                scene_codes = _model([image], device="cpu")
            meshes = _model.extract_mesh(scene_codes, True, resolution=res)
            buffer = io.BytesIO()
            meshes[0].export(buffer, file_type="glb")
            logger.info("GLB 生成完成（resolution=%d），用时 %.1f 秒", res, time.time() - started)
        except HTTPException:
            raise
        except Exception as exc:  # noqa: BLE001
            logger.error("生成失败:\n%s", traceback.format_exc())
            raise HTTPException(status_code=500, detail=f"generation failed: {exc}") from exc

    glb = buffer.getvalue()
    if not glb.startswith(b"glTF"):
        raise HTTPException(status_code=500, detail="generated mesh is not a valid GLB")
    return Response(content=glb, media_type="model/gltf-binary")
