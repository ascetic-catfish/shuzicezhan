from __future__ import annotations

import argparse
import asyncio
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

from .core.config import UPLOAD_DIR
from .database import SessionLocal, init_db
from .models import Asset, Exhibition
from .services.staged_curation import analyze_exhibition, publish_exhibition
from .services.storage import _load_font


PLUSHES = [
    ("云朵兔", "奶油白毛绒兔，耳朵内侧为浅粉色，出生纪念款。", (235, 224, 211), (226, 167, 164)),
    ("栗子熊", "焦糖棕小熊，胸前有一枚铜色纽扣，来自旧货市场。", (155, 108, 74), (211, 167, 112)),
    ("薄荷猫", "薄荷绿短毛猫，蓝色眼睛，朋友手作礼物。", (119, 161, 145), (76, 118, 128)),
    ("暮色企鹅", "深蓝灰企鹅，橙色脚掌，旅行途中购买。", (72, 88, 112), (222, 148, 84)),
    ("桃气泡泡", "蜜桃粉圆脸玩偶，带透明串珠挂链。", (226, 159, 151), (241, 207, 190)),
    ("苔原羊", "燕麦色卷毛羊，角部为浅木色。", (201, 190, 169), (132, 109, 86)),
    ("星夜狐", "深紫狐狸，尾巴尖端为米白色，夜间市集纪念品。", (108, 89, 124), (232, 218, 190)),
    ("青瓷鹿", "青绿色小鹿，表面有细密釉光。", (101, 138, 122), (224, 218, 195)),
    ("纸灯狗", "米黄小狗，像一只被折叠过的纸灯。", (211, 192, 153), (129, 97, 70)),
    ("赤陶猴", "赤陶色长臂猴，手臂可摆动，跳蚤市场淘得。", (176, 107, 79), (224, 189, 146)),
]


def draw_plush(index: int, name: str, description: str, body: tuple[int, int, int], accent: tuple[int, int, int]) -> Path:
    width, height = 1000, 1250
    random.seed(index * 7919)
    image = Image.new("RGB", (width, height), (244, 238, 227))
    draw = ImageDraw.Draw(image)
    for y in range(height):
        ratio = y / height
        color = tuple(int(244 - ratio * 22 + body[i] * 0.06) for i in range(3))
        draw.line((0, y, width, y), fill=color)
    draw.ellipse((-240, 740, 1240, 1700), fill=(226, 213, 194))
    draw.ellipse((120, 130, width - 120, width - 50), outline=(190, 169, 141), width=2)

    cx = width // 2
    head_y = 470
    ear_offset = 150
    draw.ellipse((cx - ear_offset - 105, head_y - 210, cx - ear_offset + 75, head_y - 20), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx + ear_offset - 75, head_y - 210, cx + ear_offset + 105, head_y - 20), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx - ear_offset - 68, head_y - 168, cx - ear_offset + 36, head_y - 64), fill=accent)
    draw.ellipse((cx + ear_offset - 36, head_y - 168, cx + ear_offset + 68, head_y - 64), fill=accent)
    draw.ellipse((cx - 230, head_y - 210, cx + 230, head_y + 230), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx - 245, head_y + 210, cx + 245, head_y + 620), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx - 250, head_y + 410, cx - 135, head_y + 700), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx + 135, head_y + 410, cx + 250, head_y + 700), fill=body, outline=(68, 54, 44), width=4)
    draw.ellipse((cx - 128, head_y - 22, cx - 60, head_y + 46), fill=(46, 38, 32))
    draw.ellipse((cx + 60, head_y - 22, cx + 128, head_y + 46), fill=(46, 38, 32))
    draw.ellipse((cx - 110, head_y - 4, cx - 80, head_y + 26), fill=(250, 246, 238))
    draw.ellipse((cx + 78, head_y - 4, cx + 108, head_y + 26), fill=(250, 246, 238))
    draw.ellipse((cx - 36, head_y + 58, cx + 36, head_y + 96), fill=(72, 55, 44))
    draw.arc((cx - 58, head_y + 96, cx + 4, head_y + 152), 10, 150, fill=(72, 55, 44), width=4)
    draw.arc((cx - 4, head_y + 96, cx + 58, head_y + 152), 30, 170, fill=(72, 55, 44), width=4)
    draw.ellipse((cx - 190, head_y + 74, cx - 132, head_y + 106), fill=(221, 152, 145))
    draw.ellipse((cx + 132, head_y + 74, cx + 190, head_y + 106), fill=(221, 152, 145))
    draw.rounded_rectangle((cx - 84, head_y + 270, cx + 84, head_y + 390), radius=50, outline=(87, 68, 52), width=3)
    draw.line((cx, head_y + 270, cx, head_y + 390), fill=(87, 68, 52), width=2)
    draw.line((cx - 84, head_y + 330, cx + 84, head_y + 330), fill=(87, 68, 52), width=2)

    for _ in range(2200):
        x = random.randint(0, width - 1)
        y = random.randint(0, height - 1)
        shade = random.randint(-10, 10)
        base = image.getpixel((x, y))
        image.putpixel((x, y), tuple(max(0, min(255, base[i] + shade)) for i in range(3)))

    font_title = _load_font(48)
    font_small = _load_font(24)
    draw.rectangle((74, 1060, width - 74, 1190), fill=(30, 28, 25))
    draw.text((106, 1078), name, font=font_title, fill=(245, 238, 226))
    draw.text((106, 1140), f"示例素材 · {index:02d}  |  {description[:32]}", font=font_small, fill=(205, 190, 170))

    path = UPLOAD_DIR / f"seed_plush_{index:02d}.jpg"
    image.save(path, quality=92, optimize=True)
    return path


def _repair_sample_files(db, exhibition: Exhibition) -> int:
    """Restore missing programmatic demo files without touching user uploads."""
    repaired = 0
    plush_by_name = {name: (index, name, description, body, accent) for index, (name, description, body, accent) in enumerate(PLUSHES, start=1)}
    for asset in exhibition.assets:
        missing_path = UPLOAD_DIR / asset.stored_name
        if missing_path.exists():
            continue
        metadata = asset.metadata_json or {}
        generated: Path | None = None
        if asset.asset_type == "image" and metadata.get("sample"):
            sample = plush_by_name.get(asset.original_name.removesuffix(".jpg"))
            if sample:
                generated = draw_plush(*sample)
        elif asset.asset_type == "model" and asset.source_type == "sample_asset":
            generated = make_sample_model()
        if not generated:
            continue
        if generated != missing_path:
            if missing_path.exists():
                missing_path.unlink()
            generated.replace(missing_path)
        asset.size_bytes = missing_path.stat().st_size
        asset.metadata_json = {**metadata, "file_repaired": True}
        repaired += 1
    if repaired:
        db.commit()
    return repaired


def make_sample_model() -> Path:
    import trimesh
    import numpy as np

    parts = []
    body = trimesh.creation.icosphere(subdivisions=3, radius=0.48)
    body.apply_scale([1.0, 0.72, 1.18])
    body.apply_translation([0, 0, 0.58])
    parts.append(body)
    head = trimesh.creation.icosphere(subdivisions=3, radius=0.38)
    head.apply_translation([0, 0, 1.28])
    parts.append(head)
    for x in (-0.29, 0.29):
        ear = trimesh.creation.icosphere(subdivisions=2, radius=0.15)
        ear.apply_translation([x, 0, 1.54])
        parts.append(ear)
        arm = trimesh.creation.capsule(height=0.55, radius=0.13)
        arm.apply_transform(trimesh.transformations.rotation_matrix(math.radians(28 if x > 0 else -28), [0, 1, 0]))
        arm.apply_translation([x * 1.85, 0, 0.78])
        parts.append(arm)
        leg = trimesh.creation.capsule(height=0.42, radius=0.15)
        leg.apply_transform(trimesh.transformations.rotation_matrix(math.radians(65), [1, 0, 0]))
        leg.apply_translation([x * 0.95, 0.06, 0.22])
        parts.append(leg)
    nose = trimesh.creation.icosphere(subdivisions=2, radius=0.09)
    nose.apply_scale([1.15, 0.7, 0.8])
    nose.apply_translation([0, -0.34, 1.24])
    parts.append(nose)
    scene = trimesh.Scene()
    colors = [(168, 116, 80, 255), (180, 130, 92, 255), (160, 110, 74, 255), (160, 110, 74, 255)]
    for index, mesh in enumerate(parts):
        color = colors[min(index, len(colors) - 1)]
        mesh.visual = trimesh.visual.ColorVisuals(mesh=mesh, vertex_colors=np.tile(color, (len(mesh.vertices), 1)))
        scene.add_geometry(mesh, node_name=f"part_{index}")
    path = UPLOAD_DIR / "seed_teddy_model.glb"
    scene.export(path)
    return path


async def _noop_progress(_value: int, _stage: str, _message: str = "") -> None:
    return None


async def seed(force: bool = False) -> str:
    init_db()
    with SessionLocal() as db:
        existing = db.query(Exhibition).filter(Exhibition.title.like("%毛绒%")).first()
        if existing and not force:
            _repair_sample_files(db, existing)
            return existing.id
        exhibition = Exhibition(
            title="未命名展览",
            mode="personal",
            theme="毛绒玩偶与日常记忆",
            target_audience="对个人收藏与生活叙事感兴趣的公众",
            visual_style="museum",
            room_style="museum",
            target_exhibit_count=10,
            description="以十件陪伴多年的毛绒玩偶为线索，做一场温柔、克制、可步行观看的私人收藏展。",
            status="draft",
            ai_mode="mock",
        )
        db.add(exhibition)
        db.flush()
        for index, (name, description, body, accent) in enumerate(PLUSHES, start=1):
            path = draw_plush(index, name, description, body, accent)
            asset = Asset(
                exhibition_id=exhibition.id,
                asset_type="image",
                original_name=f"{name}.jpg",
                stored_name=path.name,
                relative_path=f"uploads/{path.name}",
                mime_type="image/jpeg",
                size_bytes=path.stat().st_size,
                source_type="user_upload",
                license="项目示例素材（可替换）",
                attribution="数字策展平台示例图",
                metadata_json={
                    "width": 1000,
                    "height": 1250,
                    "sample": True,
                    "description": description,
                    "dominant_rgb": list(body),
                },
                sort_order=index,
            )
            db.add(asset)
        model_path = make_sample_model()
        model_asset = Asset(
            exhibition_id=exhibition.id,
            asset_type="model",
            original_name="示例泰迪熊模型.glb",
            stored_name=model_path.name,
            relative_path=f"uploads/{model_path.name}",
            mime_type="model/gltf-binary",
            size_bytes=model_path.stat().st_size,
            source_type="sample_asset",
            license="项目示例模型（可替换）",
            attribution="数字策展平台程序化示例模型，非真实扫描",
            metadata_json={"valid": True, "sample": True},
            sort_order=1,
        )
        db.add(model_asset)
        db.commit()
        await analyze_exhibition(db, exhibition.id, None, _noop_progress)
        db.refresh(exhibition)
        publish_exhibition(db, exhibition, "museum")
        db.refresh(exhibition)
        return exhibition.id


def main() -> None:
    parser = argparse.ArgumentParser(description="Seed a runnable 10-exhibit demo exhibition")
    parser.add_argument("--force", action="store_true", help="Create another demo even if one exists")
    args = parser.parse_args()
    exhibition_id = asyncio.run(seed(args.force))
    print(exhibition_id)


if __name__ == "__main__":
    main()
