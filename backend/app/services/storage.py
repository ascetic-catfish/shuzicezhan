from __future__ import annotations

import io
import logging
import mimetypes
import re
import shutil
import subprocess
import tempfile
import time
import uuid
import zipfile
from pathlib import Path

import httpx
from PIL import Image, ImageDraw, ImageFont, ImageOps

from ..core.config import GENERATED_DIR, UPLOAD_DIR, settings


logger = logging.getLogger(__name__)


IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
DOCUMENT_EXTENSIONS = {".pdf", ".docx", ".doc", ".txt", ".md"}
MODEL_EXTENSIONS = {".glb", ".gltf", ".obj"}
SUPPORT_EXTENSIONS = {".bin", ".mtl"}
TEXTURE_EXTENSIONS = IMAGE_EXTENSIONS
ALLOWED_EXTENSIONS = IMAGE_EXTENSIONS | DOCUMENT_EXTENSIONS | MODEL_EXTENSIONS | SUPPORT_EXTENSIONS
OLE_MAGIC = b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1"
PDF_MAGIC = b"%PDF"

_MARKDOWN_HEADING_RE = re.compile(r"^\s*#{1,6}\s+(.+?)\s*$")
_EXPLICIT_ITEM_RE = re.compile(
    r"^\s*(?:"
    r"(?:展品|藏品|展项|条目)\s*[0-9一二三四五六七八九十百]+\s*[:：、.．-]?"
    r"|第\s*[0-9一二三四五六七八九十百]+\s*[件号]?\s*[:：、.．-]?"
    r"|[0-9]{1,3}\s*[.、)）]"
    r")\s*"
)
_DOCUMENT_METADATA_RE = re.compile(
    r"^\s*(?:展览主题|陈列主题|策展主题|展览名称|展览说明|策展说明|主题|机构|策展人|作者|日期|时间|地点|目标观众)\s*[:：]"
)


def safe_unlink(path: Path, attempts: int = 8, delay_seconds: float = 0.12) -> bool:
    """Remove a file without turning a transient Windows lock into an API failure."""
    for attempt in range(attempts):
        try:
            path.unlink(missing_ok=True)
            return True
        except PermissionError:
            if attempt + 1 == attempts:
                break
            time.sleep(delay_seconds)
        except OSError as exc:
            logger.warning("Could not remove upload file %s: %s", path, exc)
            return False
    logger.warning("Upload file remains locked after retries: %s", path)
    return False


def safe_extension(filename: str) -> str:
    return Path(filename or "").suffix.lower()


def upload_limit_bytes(filename: str) -> int:
    """Model files may be larger than images/documents (600MB by default)."""
    if safe_extension(filename) in MODEL_EXTENSIONS | SUPPORT_EXTENSIONS:
        return settings.max_model_upload_bytes
    return settings.max_upload_bytes


def upload_limit_mb(filename: str) -> int:
    if safe_extension(filename) in MODEL_EXTENSIONS | SUPPORT_EXTENSIONS:
        return max(1, int(settings.max_model_upload_mb))
    return max(1, int(settings.max_upload_mb))


def classify_asset(filename: str) -> str:
    ext = safe_extension(filename)
    if ext in IMAGE_EXTENSIONS:
        return "image"
    if ext in DOCUMENT_EXTENSIONS:
        return "document"
    if ext in MODEL_EXTENSIONS:
        return "model"
    if ext in SUPPORT_EXTENSIONS:
        return "model_support"
    return "other"


def clean_filename(filename: str) -> str:
    name = Path(filename or "upload").name
    return re.sub(r"[^A-Za-z0-9._\-\u4e00-\u9fff ]", "_", name)[:180] or "upload"


def _extract_pdf(path: Path) -> str:
    from pypdf import PdfReader

    reader = PdfReader(str(path))
    pages = [(page.extract_text() or "").strip() for page in reader.pages]
    return "\n\n".join(page for page in pages if page)


def _extract_docx(path: Path) -> str:
    from docx import Document

    try:
        doc = Document(str(path))
    except Exception as exc:  # noqa: BLE001
        raise ValueError(
            "文档不是有效的 .docx 文件。它可能是旧版 Word .doc 或已损坏；"
            "请用 Word/WPS 另存为 .docx，或改为上传 .txt / .md。"
        ) from exc
    blocks: list[list[str]] = []
    current: list[str] = []
    for paragraph in doc.paragraphs:
        text = paragraph.text.strip()
        if not text:
            continue
        style_name = (paragraph.style.name if paragraph.style else "").lower()
        if style_name.startswith("heading") or style_name.startswith("title") or "标题" in style_name:
            if current:
                blocks.append(current)
            current = [f"# {text}"]
        else:
            current.append(text)
    if current:
        blocks.append(current)
    for table in doc.tables:
        for row in table.rows:
            blocks.append([" | ".join(cell.text.strip() for cell in row.cells)])
    return "\n\n".join("\n".join(block) for block in blocks if any(line.strip() for line in block))


def _extract_with_libreoffice(path: Path, temp_dir: Path) -> str:
    soffice = shutil.which("soffice") or shutil.which("libreoffice")
    if not soffice:
        return ""
    target = temp_dir / "source.doc"
    shutil.copyfile(path, target)
    try:
        subprocess.run(
            [soffice, "--headless", "--norestore", "--convert-to", "txt:Text", "--outdir", str(temp_dir), str(target)],
            check=True,
            capture_output=True,
            timeout=45,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except (OSError, subprocess.SubprocessError):
        return ""
    output = temp_dir / "source.txt"
    if not output.is_file():
        return ""
    return output.read_text(encoding="utf-8", errors="replace")


def _extract_legacy_doc(path: Path) -> str:
    """Convert a Word 97-2003 .doc (OLE) file to text on this Windows host.

    Word is the authoritative converter and is installed on the target machine.
    LibreOffice/antiword are used when available. The original upload is never
    modified: a temporary copy with a .doc extension is opened read-only.
    """
    messages: list[str] = []
    with tempfile.TemporaryDirectory(prefix="dcp-doc-", ignore_cleanup_errors=True) as directory:
        temp_dir = Path(directory)
        target = temp_dir / "source.doc"
        shutil.copyfile(path, target)

        libreoffice_text = _extract_with_libreoffice(path, temp_dir)
        if libreoffice_text.strip():
            return libreoffice_text

        powershell = shutil.which("powershell.exe") or shutil.which("powershell")
        if powershell:
            escaped = str(target).replace("'", "''")
            script = f"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$word = $null
$document = $null
try {{
  $word = New-Object -ComObject Word.Application
  $word.Visible = $false
  $word.DisplayAlerts = 0
  $word.AutomationSecurity = 3
  $document = $word.Documents.Open('{escaped}', $false, $true, $false)
  [Console]::Out.Write($document.Content.Text)
}} catch {{
  [Console]::Error.Write($_.Exception.Message)
  exit 1
}} finally {{
  if ($null -ne $document) {{ try {{ $document.Close($false) }} catch {{}} }}
  if ($null -ne $word) {{ try {{ $word.Quit() }} catch {{}} }}
}}
"""
            try:
                completed = subprocess.run(
                    [
                        powershell,
                        "-NoProfile",
                        "-NonInteractive",
                        "-ExecutionPolicy",
                        "Bypass",
                        "-Command",
                        script,
                    ],
                    capture_output=True,
                    timeout=45,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                )
                if completed.returncode == 0:
                    text = completed.stdout.decode("utf-8", errors="replace")
                    if text.strip():
                        return text
                else:
                    messages.append(completed.stderr.decode("utf-8", errors="replace")[:200])
            except (OSError, subprocess.SubprocessError) as exc:
                messages.append(type(exc).__name__)

        antiword = shutil.which("antiword")
        if antiword:
            try:
                completed = subprocess.run(
                    [antiword, str(target)],
                    capture_output=True,
                    timeout=30,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                )
                if completed.returncode == 0 and completed.stdout.strip():
                    return completed.stdout.decode("utf-8", errors="replace")
            except (OSError, subprocess.SubprocessError) as exc:
                messages.append(type(exc).__name__)

    detail = "；".join(item for item in messages if item)[:300]
    suffix = f"（{detail}）" if detail else ""
    raise ValueError(
        "检测到旧版 Word .doc 文件，但本机自动转换失败"
        f"{suffix}。请用 Word/WPS 另存为 .docx，或改为上传 .txt / .md。"
    )


def extract_document_text(path: Path) -> str:
    suffix = path.suffix.lower()
    try:
        with path.open("rb") as handle:
            header = handle.read(8)
    except OSError as exc:
        raise ValueError("文档无法读取") from exc

    if suffix == ".pdf" or header.startswith(PDF_MAGIC):
        return _extract_pdf(path)
    if header.startswith(OLE_MAGIC):
        text = _extract_legacy_doc(path)
        return text.replace("\r\n", "\n").replace("\r", "\n").strip()
    if zipfile.is_zipfile(path):
        return _extract_docx(path)
    if suffix in {".txt", ".md"}:
        return path.read_text(encoding="utf-8-sig", errors="replace")
    if suffix in {".doc", ".docx"}:
        raise ValueError(
            "文档格式无法识别。请用 Word/WPS 另存为 .docx，或改为上传 .txt / .md。"
        )
    return ""


def _looks_like_short_title(line: str) -> bool:
    value = line.strip()
    if not 2 <= len(value) <= 60:
        return False
    if value.startswith(("-", "*", "•")):
        return False
    if value[-1:] in "。！？!?；;，,":
        return False
    return True


def _section_from_text(text: str) -> dict:
    lines = [line.strip() for line in text.strip().splitlines() if line.strip()]
    if not lines:
        return {}
    first = lines[0]
    heading_match = _MARKDOWN_HEADING_RE.match(first)
    explicit = bool(_EXPLICIT_ITEM_RE.match(first))
    if heading_match:
        title = heading_match.group(1).strip()
        title_source = "heading"
    elif explicit:
        title = first
        title_source = "explicit"
    elif len(lines) > 1 and _looks_like_short_title(first):
        title = first
        title_source = "short_heading"
    else:
        title = re.split(r"(?<=[。！？!?])", " ".join(lines))[0].strip()[:48].rstrip("。！？!?")
        title_source = "content_fallback"
    body_text = "\n".join(lines[1:]).strip() if len(lines) > 1 else ""
    if not title:
        title = "待人工确认的资料条目"
        title_source = "content_fallback"
    return {
        "title": title,
        "body": body_text,
        "text": "\n".join(lines),
        "title_source": title_source,
        "role": "document_metadata" if _DOCUMENT_METADATA_RE.match(title) else "content",
    }


def split_document_sections(text: str) -> list[dict]:
    """Preserve document item boundaries without dropping short titles."""
    normalized = (text or "").replace("\r\n", "\n").replace("\r", "\n").strip()
    if not normalized:
        return []

    blocks = [item.strip() for item in re.split(r"\n\s*\n+", normalized) if item.strip()]
    if len(blocks) > 1:
        return [section for block in blocks if (section := _section_from_text(block))]

    lines = [line.strip() for line in normalized.splitlines() if line.strip()]
    starts: list[int] = []
    for index, line in enumerate(lines):
        if _MARKDOWN_HEADING_RE.match(line) or _EXPLICIT_ITEM_RE.match(line):
            starts.append(index)
    if not starts:
        candidates = [
            index
            for index in range(len(lines) - 1)
            if _looks_like_short_title(lines[index]) and not _looks_like_short_title(lines[index + 1])
        ]
        if len(candidates) >= 2:
            starts = candidates
    if not starts:
        section = _section_from_text(normalized)
        return [section] if section else []

    if starts[0] > 0:
        starts.insert(0, 0)
    sections: list[dict] = []
    for position, start in enumerate(starts):
        end = starts[position + 1] if position + 1 < len(starts) else len(lines)
        section = _section_from_text("\n".join(lines[start:end]))
        if section:
            sections.append(section)
    return sections


def inspect_image(path: Path) -> dict:
    try:
        with Image.open(path) as image:
            image = ImageOps.exif_transpose(image)
            rgb = image.convert("RGB")
            small = rgb.resize((32, 32))
            if hasattr(small, "get_flattened_data"):
                pixels = list(small.get_flattened_data())
            else:
                pixels = list(small.getdata())
            avg = tuple(sum(p[i] for p in pixels) // len(pixels) for i in range(3))
            return {
                "width": image.width,
                "height": image.height,
                "format": image.format or path.suffix.lstrip(".").upper(),
                "dominant_rgb": list(avg),
            }
    except Exception as exc:  # noqa: BLE001
        return {"error": str(exc)}


def inspect_model(path: Path, max_bytes: int | None = None) -> dict:
    if max_bytes is not None and path.stat().st_size > max_bytes:
        return {
            "valid": True,
            "inspection_skipped": True,
            "inspection_reason": f"模型超过 {max_bytes // (1024 * 1024)}MB，已跳过完整网格检查以保持上传流畅",
            "size_bytes": path.stat().st_size,
        }
    try:
        import trimesh

        loaded = trimesh.load(str(path), force="scene")
        bounds = loaded.bounds.tolist() if loaded.bounds is not None else None
        geometry_count = len(loaded.geometry) if hasattr(loaded, "geometry") else 1
        return {
            "valid": True,
            "bounds": bounds,
            "geometry_count": geometry_count,
            "vertex_count": int(sum(len(g.vertices) for g in loaded.geometry.values())) if hasattr(loaded, "geometry") else 0,
        }
    except Exception as exc:  # noqa: BLE001
        return {"valid": False, "error": str(exc)}


def _inspect_asset(path: Path, asset_type: str) -> dict:
    if asset_type == "image":
        metadata = inspect_image(path)
        if metadata.get("error"):
            raise ValueError("图片无法解析，请更换文件")
        return metadata
    if asset_type == "document":
        extracted = ""
        parse_status = "ok"
        parse_error = ""
        try:
            extracted = extract_document_text(path)
        except Exception as exc:  # noqa: BLE001
            parse_status = "error"
            message = str(exc).strip()
            parse_error = (
                message[:500]
                if message
                else "文档无法解析，请检查文件格式后重新上传"
            )
            logger.warning("Could not parse document %s (%s): %s", path.name, type(exc).__name__, message[:300])
        text_length = len(extracted)
        text_limit = settings.document_text_limit
        truncated = text_length > text_limit
        stored_text = extracted[:text_limit]
        if parse_status == "ok" and not stored_text.strip():
            parse_status = "empty"
        return {
            "extracted_text": stored_text,
            "text_length": text_length,
            "stored_text_length": len(stored_text),
            "text_truncated": truncated,
            "parse_status": parse_status,
            "parse_error": parse_error,
        }
    if asset_type == "model":
        metadata = inspect_model(path, max_bytes=settings.model_inspect_bytes)
        if path.suffix.lower() == ".glb" and not metadata.get("valid"):
            raise ValueError(f"GLB 模型校验失败：{metadata.get('error', '未知错误')}")
        return metadata
    return {}


def finalize_staged_upload(
    staged_path: Path,
    filename: str,
    mime_type: str | None = None,
    size_bytes: int | None = None,
) -> tuple[str, Path, dict]:
    """Move a fully received staging file into the asset store and inspect it.

    The upload endpoint streams request bodies into a staging directory, so this
    function never needs the whole file in memory. It is also the single place
    that enforces extension and per-file size rules.
    """
    ext = safe_extension(filename)
    if ext not in ALLOWED_EXTENSIONS:
        raise ValueError(f"不支持的文件格式：{ext or '未知'}")
    actual_size = size_bytes if size_bytes is not None else staged_path.stat().st_size
    if actual_size > upload_limit_bytes(filename):
        raise ValueError(f"文件超过 {upload_limit_mb(filename)}MB 上限")
    if actual_size <= 0:
        raise ValueError("文件为空")

    asset_type = classify_asset(filename)
    stored_name = f"{uuid.uuid4().hex}{ext}"
    target = UPLOAD_DIR / stored_name
    shutil.move(str(staged_path), str(target))
    try:
        metadata = _inspect_asset(target, asset_type)
    except Exception:
        target.unlink(missing_ok=True)
        raise

    guessed = mime_type or mimetypes.guess_type(filename)[0] or "application/octet-stream"
    return stored_name, target, {
        "asset_type": asset_type,
        "mime_type": guessed,
        "metadata": metadata,
        "size_bytes": actual_size,
    }


def convert_model_to_glb(source: Path, output_dir: Path) -> tuple[str, Path, dict]:
    """Convert a glTF/OBJ bundle into a self-contained GLB for the browser viewer."""
    import trimesh

    loaded = trimesh.load(str(source), force="scene", process=False)
    if isinstance(loaded, trimesh.Trimesh):
        loaded = trimesh.Scene(loaded)
    if not getattr(loaded, "geometry", None):
        raise ValueError("模型中没有可用的网格几何体")

    stored_name = f"model_{uuid.uuid4().hex}.glb"
    target = output_dir / stored_name
    loaded.export(target)
    if not target.exists() or target.stat().st_size == 0:
        raise ValueError("模型转换没有产生有效文件")
    metadata = inspect_model(target)
    if not metadata.get("valid"):
        target.unlink(missing_ok=True)
        raise ValueError(f"转换后的 GLB 校验失败：{metadata.get('error', '未知错误')}")
    metadata["source_format"] = source.suffix.lower()
    metadata["converted_to_glb"] = True
    return stored_name, target, metadata


def save_upload(content: bytes, filename: str, mime_type: str | None = None) -> tuple[str, Path, dict]:
    """Backward-compatible bytes API used by tests and small internal imports.

    The HTTP upload endpoint uses ``finalize_staged_upload`` instead so it can
    stream very large files without holding them in memory.
    """
    ext = safe_extension(filename)
    if ext not in ALLOWED_EXTENSIONS:
        raise ValueError(f"不支持的文件格式：{ext or '未知'}")
    if len(content) > upload_limit_bytes(filename):
        raise ValueError(f"文件超过 {upload_limit_mb(filename)}MB 限制")
    if not content:
        raise ValueError("文件为空")

    staging_dir = UPLOAD_DIR / f".staging_{uuid.uuid4().hex}"
    staging_dir.mkdir(parents=True, exist_ok=False)
    staged_path = staging_dir / clean_filename(filename)
    try:
        staged_path.write_bytes(content)
        return finalize_staged_upload(staged_path, filename, mime_type, size_bytes=len(content))
    finally:
        shutil.rmtree(staging_dir, ignore_errors=True)


def _load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        Path("C:/Windows/Fonts/msyh.ttc"),
        Path("C:/Windows/Fonts/msyhbd.ttc"),
        Path("C:/Windows/Fonts/simhei.ttf"),
        Path("C:/Windows/Fonts/simsun.ttc"),
    ]
    for candidate in candidates:
        if candidate.exists():
            try:
                return ImageFont.truetype(str(candidate), size=size)
            except Exception:  # noqa: BLE001
                continue
    return ImageFont.load_default()


def create_concept_poster(title: str, subtitle: str, palette: tuple[int, int, int] = (84, 63, 48)) -> tuple[str, Path, dict]:
    width, height = 1200, 1500
    base = Image.new("RGB", (width, height), palette)
    draw = ImageDraw.Draw(base)
    for y in range(height):
        ratio = y / height
        color = tuple(int(palette[i] * (0.55 + ratio * 0.55)) for i in range(3))
        draw.line((0, y, width, y), fill=color)
    accent = (232, 206, 165)
    draw.ellipse((90, 130, width - 90, width - 50), outline=accent, width=3)
    draw.line((120, 1000, width - 120, 1000), fill=accent, width=2)
    font_title = _load_font(64)
    font_sub = _load_font(30)
    font_small = _load_font(22)
    wrapped = title
    if len(wrapped) > 12:
        wrapped = wrapped[:12] + "\n" + wrapped[12:24]
    draw.multiline_text((120, 1080), wrapped, font=font_title, fill=(248, 242, 229), spacing=18)
    draw.multiline_text((120, 1260), subtitle[:40], font=font_sub, fill=(231, 215, 190), spacing=10)
    draw.text((120, height - 90), "概念占位图 · 本地生成", font=font_small, fill=(214, 196, 168))
    filename = f"concept_{uuid.uuid4().hex}.jpg"
    path = UPLOAD_DIR / filename
    base.save(path, quality=90, optimize=True)
    return filename, path, {"width": width, "height": height, "format": "JPEG", "concept_placeholder": True}


async def download_remote_image(url: str, prefix: str = "remote") -> tuple[str, Path, dict]:
    async with httpx.AsyncClient(timeout=settings.request_timeout_seconds, follow_redirects=True) as client:
        response = await client.get(url)
        response.raise_for_status()
        content_type = response.headers.get("content-type", "").split(";")[0]
        if not content_type.startswith("image/"):
            raise ValueError(f"远程资源不是图片：{content_type}")
        if len(response.content) > settings.max_upload_mb * 1024 * 1024:
            raise ValueError("远程图片超过大小限制")
        suffix = mimetypes.guess_extension(content_type) or ".jpg"
        if suffix == ".jpe":
            suffix = ".jpg"
        filename = f"{prefix}_{uuid.uuid4().hex}{suffix}"
        path = UPLOAD_DIR / filename
        path.write_bytes(response.content)
        metadata = inspect_image(path)
        return filename, path, metadata


def save_web_image_bytes(
    content: bytes,
    *,
    prefix: str = "webimg",
    source_url: str = "",
    extra_metadata: dict | None = None,
) -> tuple[str, Path, dict]:
    """Validate, strip metadata and re-encode a downloaded image as JPEG.

    Re-encoding guarantees that the stored file is a real image and removes
    potentially hostile EXIF payloads from third-party pages.
    """
    if not content:
        raise ValueError("远程图片为空")
    if len(content) > settings.image_search_bytes:
        raise ValueError(f"远程图片超过 {settings.image_search_max_mb}MB 上限")
    try:
        with Image.open(io.BytesIO(content)) as source:
            image = ImageOps.exif_transpose(source)
            image.load()
            width, height = image.size
            if width < 300 or height < 200:
                raise ValueError("远程图片尺寸过小")
            if image.mode in {"RGBA", "LA", "P"}:
                rgba = image.convert("RGBA")
                background = Image.new("RGB", rgba.size, (255, 255, 255))
                background.paste(rgba, mask=rgba.split()[-1])
                image = background
            else:
                image = image.convert("RGB")
            if max(width, height) > 2400:
                ratio = 2400 / float(max(width, height))
                image = image.resize(
                    (max(1, round(width * ratio)), max(1, round(height * ratio))),
                    Image.Resampling.LANCZOS,
                )
            buffer = io.BytesIO()
            image.save(buffer, format="JPEG", quality=88, optimize=True)
            normalized = buffer.getvalue()
    except ValueError:
        raise
    except Exception as exc:  # noqa: BLE001
        raise ValueError(f"远程图片无法解析：{type(exc).__name__}") from exc

    filename = f"{prefix}_{uuid.uuid4().hex}.jpg"
    path = UPLOAD_DIR / filename
    path.write_bytes(normalized)
    metadata = inspect_image(path)
    metadata.update(
        {
            "normalized_from_remote": True,
            "source_url": source_url,
            **(extra_metadata or {}),
        }
    )
    return filename, path, metadata


def delete_upload(relative_path: str) -> None:
    if not relative_path:
        return
    candidate = (UPLOAD_DIR / Path(relative_path).name).resolve()
    if candidate.parent == UPLOAD_DIR.resolve() and candidate.exists():
        candidate.unlink(missing_ok=True)


def copy_to_uploads(source: Path) -> Path:
    target = UPLOAD_DIR / f"import_{uuid.uuid4().hex}{source.suffix}"
    shutil.copy2(source, target)
    return target
