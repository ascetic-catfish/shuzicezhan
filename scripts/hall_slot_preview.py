"""Render 2D review sheets for the fixed slot / preset layout specs."""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import hall_slots as hs  # noqa: E402
from venue_layout import VenueLayout  # noqa: E402

PALETTE = {
    "bg": (24, 26, 30),
    "panel": (33, 36, 41),
    "wall": (200, 196, 184),
    "floor": (50, 53, 58),
    "obstacle": (176, 74, 70),
    "obs_fill": (86, 48, 47),
    "door": (90, 170, 235),
    "sign": (220, 150, 70),
    "slot": (135, 140, 150),
    "sel": (80, 200, 170),
    "text": (225, 225, 220),
    "muted": (140, 146, 156),
}


def font(size: int = 12):
    try:
        return ImageFont.truetype("C:/Windows/Fonts/consola.ttf", size)
    except Exception:
        return ImageFont.load_default()


def room_extent(room) -> tuple[float, float, float, float]:
    if room.circle is not None:
        c = room.circle
        return (c["center_x"] - c["radius_out"], c["center_z"] - c["radius_out"],
                c["center_x"] + c["radius_out"], c["center_z"] + c["radius_out"])
    x0, z0, x1, z1 = room.bounds
    return x0, z0, x1, z1


def draw_panel(draw: ImageDraw.ImageDraw, box: tuple[int, int, int, int], room, slots, preset, count: int, label: str):
    x0p, y0p, x1p, y1p = box
    draw.rectangle(box, fill=PALETTE["panel"])
    pad = 16
    ex0, ez0, ex1, ez1 = room_extent(room)
    w, h = ex1 - ex0, ez1 - ez0
    scale = min((x1p - x0p - 2 * pad) / max(w, 0.1), (y1p - y0p - 2 * pad - 14) / max(h, 0.1))
    ox = x0p + ((x1p - x0p) - w * scale) / 2
    oz = y0p + 14 + ((y1p - y0p - 14) - h * scale) / 2

    def px(x: float) -> float:
        return ox + (x - ex0) * scale

    def pz(z: float) -> float:
        return oz + (z - ez0) * scale

    # room boundary
    if room.circle is not None:
        c = room.circle
        draw.ellipse([px(c["center_x"] - c["radius_out"]), pz(c["center_z"] - c["radius_out"]),
                      px(c["center_x"] + c["radius_out"]), pz(c["center_z"] + c["radius_out"])],
                     outline=PALETTE["wall"], width=2)
        if c["radius_in"] > 0:
            draw.ellipse([px(c["center_x"] - c["radius_in"]), pz(c["center_z"] - c["radius_in"]),
                          px(c["center_x"] + c["radius_in"]), pz(c["center_z"] + c["radius_in"])],
                         outline=PALETTE["muted"], width=1)
    else:
        bx0, bz0, bx1, bz1 = room.bounds
        draw.rectangle([px(bx0), pz(bz0), px(bx1), pz(bz1)], fill=PALETTE["floor"], outline=PALETTE["wall"], width=2)

    # obstacles
    for obs in room.obstacles:
        shape = str(obs.get("shape") or "")
        if shape == "circle" and obs.get("center"):
            cx, cz = obs["center"][0], obs["center"][1]
            r = float(obs.get("radius") or 0)
            draw.ellipse([px(cx - r), pz(cz - r), px(cx + r), pz(cz + r)],
                         fill=PALETTE["obs_fill"], outline=PALETTE["obstacle"], width=1)
        else:
            b = obs.get("bounds")
            if isinstance(b, list) and len(b) == 4:
                bx0, bz0, bx1, bz1 = b[0], b[1], b[2], b[3]
                draw.rectangle([px(min(bx0, bx1)), pz(min(bz0, bz1)), px(max(bx0, bx1)), pz(max(bz0, bz1))],
                               fill=PALETTE["obs_fill"], outline=PALETTE["obstacle"], width=1)

    # signage zones (approx rectangle in local axis)
    for zn in room.signage_zones:
        sx, sz = zn["x"], zn["z"]
        hw, dep = zn["half_width"], zn["depth"]
        # zone front direction = (-sin?, engine: front = dx*sin + dz*cos) ; draw simple square around anchor
        draw.rectangle([px(sx - 1.3), pz(sz - 1.3), px(sx + 1.3), pz(sz + 1.3)], outline=PALETTE["sign"], width=1)

    # doors
    for dx, dz, _hw in room.doors:
        draw.ellipse([px(dx) - 3, pz(dz) - 3, px(dx) + 3, pz(dz) + 3], fill=PALETTE["door"])

    # all slots faint
    for i, (x, z, yaw) in enumerate(slots):
        r = 3
        draw.ellipse([px(x) - r, pz(z) - r, px(x) + r, pz(z) + r], outline=PALETTE["slot"], width=1)

    # selected slots with footprint + facing arrow
    for idx in preset:
        x, z, yaw = slots[idx]
        rad = 0.58 * scale
        draw.ellipse([px(x) - rad, pz(z) - rad, px(x) + rad, pz(z) + rad], fill=PALETTE["sel"], outline=(230, 255, 245), width=1)
        ang = math.radians(yaw)
        # forward = (-sin(yaw), -cos(yaw)) maps to x,z
        fx, fz = -math.sin(ang), -math.cos(ang)
        draw.line([px(x), pz(z), px(x + fx * 0.95), pz(z + fz * 0.95)], fill=(20, 30, 28), width=2)

    draw.text((x0p + 8, y0p + 4), label, fill=PALETTE["text"], font=font(12))


def count_choices(cap: int) -> list[int]:
    vals = [1, 2, 3, 4, 5, 6, 8, 10, 12, cap]
    out: list[int] = []
    for v in vals:
        if 1 <= v <= cap and v not in out:
            out.append(v)
    if cap not in out:
        out.append(cap)
    return sorted(out)


def render_venue(
    venue: str,
    specs: dict[str, Any],
    out_dir: Path,
    cols_max: int = 6,
    rooms: list[str] | None = None,
    counts: list[int] | None = None,
    panel: tuple[int, int] = (235, 165),
    suffix: str = "",
) -> Path:
    payload = json.loads((ROOT / "godot" / "venues" / venue / "venue.json").read_text(encoding="utf-8"))
    ctx = VenueLayout(payload)
    venue_spec = specs.get(venue) or {}
    built_cache: dict[str, dict[str, Any]] = {}

    def built_for(rid: str) -> dict[str, Any]:
        if rid not in built_cache:
            built_cache[rid] = hs.build_room_layout(venue_spec[rid])
        return built_cache[rid]

    rows = list(venue_spec.keys())
    if rooms:
        rows = [r for r in rooms if r in venue_spec]
    panels_per_room: dict[str, list[tuple[int, list[int]]]] = {}
    for rid in rows:
        built = built_for(rid)
        cap = len(built["slots"])
        if counts:
            choices = [min(cap, max(1, c)) for c in counts]
            choices = list(dict.fromkeys(choices))
        else:
            choices = count_choices(cap)
        panels_per_room[rid] = [(c, built["presets"][c]) for c in choices]
    panel_w, panel_h = panel
    cols = max(1, cols_max)
    header = 26
    W = cols * (panel_w + 6) + 12
    blocks = []
    for rid in rows:
        panels = panels_per_room[rid]
        nrows = (len(panels) + cols - 1) // cols
        blocks.append((rid, panels, nrows))
    H = header + sum(nrows * (panel_h + 6) for _rid, _p, nrows in blocks) + 12
    img = Image.new("RGB", (W, H), PALETTE["bg"])
    draw = ImageDraw.Draw(img)
    draw.text((12, 6), f"{venue}  fixed slots / presets  ({len(rows)} halls)", fill=PALETTE["text"], font=font(15))
    y0 = header
    for rid, panels, nrows in blocks:
        room = ctx.room(rid)
        built = built_for(rid)
        for index, (count, preset) in enumerate(panels):
            col = index % cols
            row = index // cols
            x0 = 6 + col * (panel_w + 6)
            yy = y0 + row * (panel_h + 6)
            draw_panel(draw, (x0, yy, x0 + panel_w, yy + panel_h), room, built["slots"], preset, count,
                       f"{rid}  n={count}")
        y0 += nrows * (panel_h + 6)
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{venue}{suffix}.png"
    img.save(path)
    return path


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "tmp" / "slot_previews"))
    ap.add_argument("--venue", default="")
    ap.add_argument("--rooms", default="", help="comma separated room ids")
    ap.add_argument("--counts", default="", help="comma separated counts (cap allowed)")
    ap.add_argument("--cols", type=int, default=6)
    ap.add_argument("--panel", default="235x165")
    ap.add_argument("--suffix", default="")
    args = ap.parse_args()
    specs = hs.load_specs()
    out = Path(args.out)
    rooms = [r for r in args.rooms.split(",") if r] or None
    counts = []
    for token in args.counts.split(","):
        token = token.strip()
        if token == "cap":
            counts.append(999)
        elif token:
            counts.append(int(token))
    counts = counts or None
    pw, ph = (int(v) for v in args.panel.lower().split("x"))
    for venue in ([args.venue] if args.venue else hs.VENUES):
        path = render_venue(venue, specs, out, cols_max=args.cols, rooms=rooms, counts=counts,
                            panel=(pw, ph), suffix=args.suffix)
        print("wrote", path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
