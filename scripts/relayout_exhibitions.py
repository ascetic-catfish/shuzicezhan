"""Re-run the in-room layout for the six published exhibitions.

Keeps each exhibition's existing themes, room assignments and chapter order;
only the per-room pedestal positions are recomputed against the current
venue geometry (obstacles, placement lines, signage clearance).

Usage:
    .venv/Scripts/python.exe scripts/relayout_exhibitions.py --dry-run
    .venv/Scripts/python.exe scripts/relayout_exhibitions.py
    .venv/Scripts/python.exe scripts/relayout_exhibitions.py --only chinese
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from sqlalchemy.orm.attributes import flag_modified

from backend.app.database import SessionLocal
from backend.app.models import Exhibit, Exhibition
from backend.app.services import curation_plan as cp

VENUES = ["museum", "gallery", "tech", "campus", "minimal", "chinese"]


def relayout(db, exhibition: Exhibition, dry_run: bool) -> dict:
    notes = dict(exhibition.generation_notes or {})
    plan = notes.get("curation_plan") or {}
    themes = plan.get("themes") or []
    if not themes:
        raise ValueError("展览没有策展方案")
    style = exhibition.room_style or plan.get("venue") or "museum"
    payload, rooms = cp.load_venue(style)
    by_room = {room.id: room for room in rooms}
    exhibits = (
        db.query(Exhibit)
        .filter(Exhibit.exhibition_id == exhibition.id)
        .order_by(Exhibit.display_order, Exhibit.id)
        .all()
    )
    by_id = {item.id: item for item in exhibits}
    warnings: list[str] = []
    placements: list[dict] = []
    report = []
    for theme in themes:
        room_id = str(theme.get("room_id") or "")
        room = by_room.get(room_id)
        if room is None:
            raise ValueError(f"方案里的展厅 {room_id} 不存在")
        items = []
        for exhibit_id in theme.get("exhibit_ids") or []:
            exhibit = by_id.get(exhibit_id)
            if exhibit is None:
                warnings.append(f"「{theme.get('name', '')}」引用了不存在的展品 {exhibit_id}")
                continue
            display, has_model = cp._display_kind(exhibit)
            items.append({
                "id": exhibit.id,
                "title": exhibit.title,
                "display": display,
                "has_model": has_model,
            })
        room_placements = cp._layout_room(room, items, warnings)
        placements.extend(room_placements)
        report.append({
            "room": room_id,
            "name": room.name,
            "items": len(items),
            "placed": len(room_placements),
            "positions": [
                [round(float(p["position"][0]), 2), round(float(p["position"][2]), 2)]
                for p in room_placements
            ],
        })
    if len(placements) != len(exhibits):
        warnings.append(f"重排后落位 {len(placements)} 件，展品总数 {len(exhibits)} 件")
    plan["placements"] = placements
    plan["warnings"] = warnings
    plan["generated_at"] = cp._now()
    plan["venue"] = style
    notes["curation_plan"] = plan
    if not dry_run:
        exhibition.generation_notes = notes
        flag_modified(exhibition, "generation_notes")
        for index, placement in enumerate(placements):
            exhibit = by_id.get(str(placement.get("exhibit_id") or ""))
            if exhibit is not None:
                exhibit.display_order = index
        db.commit()
    return {"report": report, "warnings": warnings, "placements": len(placements)}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    with SessionLocal() as db:
        query = db.query(Exhibition).filter(Exhibition.status == "published")
        for exhibition in query.order_by(Exhibition.created_at):
            style = exhibition.room_style or ""
            if args.only and args.only != style:
                continue
            if style not in VENUES:
                continue
            print(f"==== {style} {exhibition.id[:8]} {exhibition.title}")
            result = relayout(db, exhibition, args.dry_run)
            for row in result["report"]:
                print(f"  {row['room']:18s} {row['placed']}/{row['items']}  {row['positions']}")
            for warning in result["warnings"]:
                print(f"  ! {warning}")
            print(f"  placements={result['placements']} dry_run={args.dry_run}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
