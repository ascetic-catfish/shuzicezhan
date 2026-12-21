"""Import the bundled artifact media (25 images + 25 GLBs + one .docx) into an
exhibition, then rebuild its Godot bundle.

The museum exhibition already has the 25 exhibits with their curatorial text and
cover images; this pass attaches the matching 3D model to every exhibit and
refreshes the covers from the new image set.

Usage:
    python scripts/bootstrap_artifact_media.py --dry-run
    python scripts/bootstrap_artifact_media.py --exhibition <id> [--write]

Media source: D:\\szcz-godot\\素材下载\\二十五件文物
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sqlite3
import sys
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
DB = DATA / "curation.db"
UPLOADS = DATA / "uploads"
EXPORTS = DATA / "exports"
MEDIA = Path(r"D:\szcz-godot\素材下载\二十五件文物")
IMAGES = MEDIA / "图片"
MODELS = MEDIA / "模型"
DOCX = MEDIA / "故宫博物院藏文物资料汇编（保留25件）.docx"

PUNCT = re.compile(r"[\s·・、，,。.（）()《》\"'’“”\-—_/]+")
NUMBERED = re.compile(r"^\d+_(?P<name>.+)$")


def norm(text: str) -> str:
    return PUNCT.sub("", text or "").lower()


def index_images() -> dict[str, Path]:
    index: dict[str, Path] = {}
    for path in IMAGES.glob("*.jpg"):
        match = NUMBERED.match(path.stem)
        name = match.group("name") if match else path.stem
        index[norm(name)] = path
    return index


def index_models() -> dict[str, Path]:
    return {norm(path.stem): path for path in MODELS.glob("*.glb")}


def load_exhibition(db: sqlite3.Connection, exhibition_id: str | None) -> dict:
    if exhibition_id:
        row = db.execute(
            "select id, title, room_style, status from exhibitions where id = ?",
            (exhibition_id,),
        ).fetchone()
    else:
        row = db.execute(
            "select id, title, room_style, status from exhibitions order by updated_at desc limit 1"
        ).fetchone()
    if row is None:
        raise SystemExit("no exhibition found")
    return {"id": row[0], "title": row[1], "room_style": row[2], "status": row[3]}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--exhibition", default="")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()

    if not DB.is_file():
        raise SystemExit(f"missing database {DB}")
    if not IMAGES.is_dir() or not MODELS.is_dir():
        raise SystemExit(f"missing media under {MEDIA}")

    images = index_images()
    models = index_models()
    print(f"source images={len(images)} models={len(models)} docx={DOCX.is_file()}")

    db = sqlite3.connect(DB)
    db.row_factory = sqlite3.Row
    exhibition = load_exhibition(db, args.exhibition or None)
    print(f"exhibition={exhibition['id']} title={exhibition['title']} style={exhibition['room_style']}")

    exhibits = db.execute(
        "select id, title, display_order, cover_asset_id, model_asset_id from exhibits "
        "where exhibition_id = ? order by display_order",
        (exhibition["id"],),
    ).fetchall()
    print(f"exhibits={len(exhibits)}")

    report = {"matched_image": 0, "matched_model": 0, "missing_image": [], "missing_model": []}
    plan: list[dict] = []
    for exhibit in exhibits:
        key = norm(exhibit["title"])
        image = images.get(key)
        model = models.get(key)
        if image is None:
            # Titles occasionally carry a qualifier the file name drops.
            image = next((path for name, path in images.items() if key and (key in name or name in key)), None)
        if model is None:
            model = next((path for name, path in models.items() if key and (key in name or name in key)), None)
        if image is not None:
            report["matched_image"] += 1
        else:
            report["missing_image"].append(exhibit["title"])
        if model is not None:
            report["matched_model"] += 1
        else:
            report["missing_model"].append(exhibit["title"])
        plan.append({"exhibit": exhibit, "image": image, "model": model})

    print(f"matched images={report['matched_image']}/{len(exhibits)} models={report['matched_model']}/{len(exhibits)}")
    for title in report["missing_image"]:
        print("  no image:", title)
    for title in report["missing_model"]:
        print("  no model:", title)

    if args.dry_run or not args.write:
        total = sum(p.stat().st_size for item in plan if (p := item["model"]) for _ in [0])
        print(f"model_bytes_total_mb={total / 1e6:.1f}")
        return

    UPLOADS.mkdir(parents=True, exist_ok=True)
    inserted = {"image": 0, "model": 0}
    copied: list[Path] = []

    def insert_asset(
        exhibit_id: str,
        asset_type: str,
        source_path: Path,
        mime: str,
        suffix: str,
    ) -> str:
        asset_id = uuid.uuid4().hex
        stored = f"{asset_id}{suffix}"
        target = UPLOADS / stored
        shutil.copyfile(source_path, target)
        copied.append(target)
        db.execute(
            "insert into assets (id, exhibition_id, exhibit_id, asset_type, original_name, "
            "stored_name, relative_path, mime_type, size_bytes, source_type, source_url, creator, "
            "institution, license, attribution, is_ai_generated, is_ai_reconstruction, "
            "generation_model, sort_order, created_at) "
            "values (?,?,?,?,?,?,?,?,?,?,'','','','','',0,0,'',0,datetime('now'))",
            (
                asset_id,
                exhibition["id"],
                exhibit_id,
                asset_type,
                source_path.name,
                stored,
                f"uploads/{stored}",
                mime,
                target.stat().st_size,
                "user_upload",
            ),
        )
        return asset_id

    try:
        for item in plan:
            exhibit = item["exhibit"]
            if item["model"] is not None:
                asset_id = insert_asset(exhibit["id"], "model", item["model"], "model/gltf-binary", ".glb")
                db.execute("update exhibits set model_asset_id = ? where id = ?", (asset_id, exhibit["id"]))
                inserted["model"] += 1
            if item["image"] is not None:
                asset_id = insert_asset(exhibit["id"], "image", item["image"], "image/jpeg", ".jpg")
                db.execute("update exhibits set cover_asset_id = ? where id = ?", (asset_id, exhibit["id"]))
                inserted["image"] += 1
        db.commit()
    except Exception:
        db.rollback()
        for path in copied:
            path.unlink(missing_ok=True)
        raise
    print(f"inserted images={inserted['image']} models={inserted['model']}")
    db.close()


if __name__ == "__main__":
    main()