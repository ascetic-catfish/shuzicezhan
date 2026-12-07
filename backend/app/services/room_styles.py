from __future__ import annotations

from sqlalchemy.orm import Session

from ..models import RoomTemplate


ROOM_STYLES: list[dict] = [
    {
        "id": "museum",
        "name": "博物馆纪实",
        "description": "暖白石材、深色木地板与柔和轨道光，强调藏品的庄重感与历史气息。",
        "preview_color": "#b9713f",
        "config": {
            "wall": "#e9e2d5",
            "floor": "#6b4a32",
            "ceiling": "#f3eee4",
            "accent": "#b9713f",
            "fog": "#d9d0c0",
            "light": "#ffe7c2",
            "pedestal": "#efe8dc",
            "trim": "#8f6a4b",
            "wallHeight": 4.8,
        },
    },
    {
        "id": "minimal",
        "name": "现代简约",
        "description": "清水混凝土、纯白展墙和细金属线条，以留白突出展品轮廓。",
        "preview_color": "#8c8f91",
        "config": {
            "wall": "#d9d8d3",
            "floor": "#b8b6ae",
            "ceiling": "#efefeb",
            "accent": "#3f5d55",
            "fog": "#d1d1cc",
            "light": "#ffffff",
            "pedestal": "#f1f0ec",
            "trim": "#74777a",
            "wallHeight": 4.6,
        },
    },
    {
        "id": "chinese",
        "name": "中华传统",
        "description": "深木格栅、朱砂点缀与月洞门意象，在光影层叠中呈现东方叙事。",
        "preview_color": "#9f3b2d",
        "config": {
            "wall": "#d8ccb8",
            "floor": "#4a3128",
            "ceiling": "#2c211c",
            "accent": "#9f3b2d",
            "fog": "#c4b39b",
            "light": "#ffd9a0",
            "pedestal": "#e8ddcb",
            "trim": "#6f4534",
            "wallHeight": 5.0,
        },
    },
    {
        "id": "tech",
        "name": "科技沉浸",
        "description": "深蓝空间、发光导视与动态光带，营造面向未来的沉浸式观看体验。",
        "preview_color": "#2f7d8e",
        "config": {
            "wall": "#101b28",
            "floor": "#0b1119",
            "ceiling": "#060b12",
            "accent": "#45d6d0",
            "fog": "#0a1926",
            "light": "#8ff7f2",
            "pedestal": "#172b3d",
            "trim": "#2f7d8e",
            "wallHeight": 4.8,
        },
    },
    {
        "id": "gallery",
        "name": "艺术画廊",
        "description": "高挑白色空间、天窗漫射光与极简画框，让作品成为唯一焦点。",
        "preview_color": "#d8cbb5",
        "config": {
            "wall": "#f3f1eb",
            "floor": "#d7d1c6",
            "ceiling": "#fbfaf7",
            "accent": "#a78b62",
            "fog": "#ebe8e0",
            "light": "#fff8ea",
            "pedestal": "#ffffff",
            "trim": "#bcb4a5",
            "wallHeight": 5.6,
        },
    },
    {
        "id": "campus",
        "name": "校园文化",
        "description": "浅木、青绿与可书写的展墙，轻盈亲切，适合校园记忆与社团成果。",
        "preview_color": "#5c8c6f",
        "config": {
            "wall": "#e7e4d5",
            "floor": "#b58b62",
            "ceiling": "#f4f1e6",
            "accent": "#5c8c6f",
            "fog": "#dedacb",
            "light": "#fff3d6",
            "pedestal": "#f4eedf",
            "trim": "#8f7457",
            "wallHeight": 4.4,
        },
    },
]

ROOM_STYLE_MAP = {item["id"]: item for item in ROOM_STYLES}


def seed_room_templates(db: Session) -> None:
    existing = {row.id for row in db.query(RoomTemplate).all()}
    for style in ROOM_STYLES:
        if style["id"] in existing:
            row = db.get(RoomTemplate, style["id"])
            row.name = style["name"]
            row.description = style["description"]
            row.config_json = style["config"]
            row.preview_color = style["preview_color"]
        else:
            db.add(
                RoomTemplate(
                    id=style["id"],
                    name=style["name"],
                    description=style["description"],
                    config_json=style["config"],
                    preview_color=style["preview_color"],
                    is_builtin=True,
                )
            )
    db.commit()
