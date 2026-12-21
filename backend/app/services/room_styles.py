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
        "description": "粉墙黛瓦、宫墙红墙裙与青石墁地；南端新建“山水清音”牌楼，借园林月门与水面收景，呈现克制的东方叙事。",
        "preview_color": "#7f2e25",
        "config": {
            "wall": "#ece5d8",
            "floor": "#7a7f7d",
            "ceiling": "#ece6da",
            "accent": "#7f2e25",
            "fog": "#dfe2dc",
            "light": "#ffd9b0",
            "pedestal": "#d8d3c6",
            "trim": "#5a4536",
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
        "description": "温白石灰泥、灰褐微水泥与少量陶土/松绿重点墙；双天窗大画廊、色匣、光塔大厅、玻璃光庭与阅读夹层，四面由花园、黄铜园门与秋色林带收景。",
        "preview_color": "#6f6253",
        "config": {
            "wall": "#e9e0d2",
            "floor": "#c7b79f",
            "ceiling": "#efe9df",
            "accent": "#3c544b",
            "fog": "#e5e0d7",
            "light": "#ffe1bf",
            "pedestal": "#f3ede3",
            "trim": "#8f6b52",
            "wallHeight": 5.6,
        },
    },
    {
        "id": "campus",
        "name": "校园文化",
        "description": "江南书院式校园：白墙黛瓦、青砖勒脚、朱漆木柱和木格窗；“明德书院”南门、砚池庭院，北侧原礼堂改为藏书楼阅览大厅；南门外为明亮天空与成片概念中式建筑群远景。",
        "preview_color": "#a82e28",
        "config": {
            "wall": "#e9e3d4",
            "floor": "#9c9a91",
            "ceiling": "#f3eee2",
            "accent": "#a82e28",
            "fog": "#e1e3df",
            "light": "#fff1dc",
            "pedestal": "#d8cfbd",
            "trim": "#5b4738",
            "wallHeight": 7.4,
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
