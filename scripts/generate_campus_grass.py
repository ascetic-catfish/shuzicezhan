"""Generate the seamless, project-authored campus lawn PBR maps.

Run from the repository root with Pillow and NumPy installed:
    python scripts/generate_campus_grass.py

The texture is a toroidal blend of low-frequency colour variation and short
grass blades. It is authored locally for this scene (CC0 dedicated) so the Web
build has no runtime network dependency.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "godot" / "assets" / "gate3" / "materials" / "campus_grass"
SIZE = 1024
SEED = 2119


def periodic_noise(rng: np.random.Generator, cutoff: float) -> np.ndarray:
    white = rng.normal(0.0, 1.0, (SIZE, SIZE))
    spectrum = np.fft.fft2(white)
    freq = np.fft.fftfreq(SIZE) * SIZE
    fx, fy = np.meshgrid(freq, freq)
    radius = np.sqrt(fx * fx + fy * fy)
    filter_mask = np.exp(-0.5 * (radius / cutoff) ** 2)
    filtered = np.fft.ifft2(spectrum * filter_mask).real
    filtered -= filtered.mean()
    filtered /= max(float(filtered.std()), 1e-6)
    return np.clip(filtered, -2.6, 2.6) / 2.6


def save_rgb(path: Path, pixels: np.ndarray) -> None:
    Image.fromarray(np.uint8(np.clip(pixels, 0, 255)), mode="RGB").save(
        path, "JPEG", quality=92, optimize=True, subsampling=0
    )


def main() -> None:
    rng = np.random.default_rng(SEED)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    broad = periodic_noise(rng, 3.5)
    patch = periodic_noise(rng, 16.0)
    fine = periodic_noise(rng, 78.0)

    # Muted school lawn greens with broad sun / shade variation; avoid the
    # uniform, high-saturation green that made the previous field look plastic.
    base = np.empty((SIZE, SIZE, 3), dtype=np.float32)
    base[:, :, 0] = 68.0 + broad * 7.5 + patch * 7.0 + fine * 3.2
    base[:, :, 1] = 88.0 + broad * 10.0 + patch * 10.5 + fine * 4.2
    base[:, :, 2] = 54.0 + broad * 6.0 + patch * 5.0 + fine * 2.7

    # Seeded directional blade strokes make the 1K tile read as grass under
    # grazing light while remaining quiet at the 40–100 m campus sightline.
    height = np.zeros((SIZE, SIZE), dtype=np.float32)
    blade_count = 76000
    sx = rng.integers(0, SIZE, blade_count)
    sy = rng.integers(0, SIZE, blade_count)
    angles = rng.uniform(0.0, np.pi, blade_count)
    lengths = rng.uniform(3.0, 12.0, blade_count)
    shade = rng.random(blade_count)
    colors = np.empty((blade_count, 3), dtype=np.float32)
    colors[shade < 0.18] = (43.0, 63.0, 35.0)
    colors[(shade >= 0.18) & (shade < 0.77)] = (76.0, 103.0, 55.0)
    colors[(shade >= 0.77) & (shade < 0.96)] = (104.0, 127.0, 69.0)
    colors[shade >= 0.96] = (137.0, 132.0, 82.0)
    dx = np.cos(angles)
    dy = np.sin(angles)
    steps = np.linspace(0.0, 1.0, 8, dtype=np.float32)
    for step in steps:
        x = (sx + np.rint(dx * lengths * step).astype(np.int32)) % SIZE
        y = (sy + np.rint(dy * lengths * step).astype(np.int32)) % SIZE
        # A narrow highlight on one side gives blades a restrained raised edge.
        side_x = np.rint(-dy * 1.25).astype(np.int32)
        side_y = np.rint(dx * 1.25).astype(np.int32)
        base[y, x] = base[y, x] * 0.34 + colors * 0.66
        height[y, x] = np.maximum(height[y, x], 0.72)
        hx = (x + side_x) % SIZE
        hy = (y + side_y) % SIZE
        base[hy, hx] = base[hy, hx] * 0.62 + colors * 0.38
        height[hy, hx] = np.maximum(height[hy, hx], 0.42)

    # Macro mottling is carried in the shader too; this subtle baked variation
    # remains tileable at the texture borders and keeps the lawn tactile nearby.
    save_rgb(OUTPUT / "albedo.jpg", base)

    surface_height = broad * 0.12 + patch * 0.07 + fine * 0.035 + height * 0.17
    dx_h = (np.roll(surface_height, -1, axis=1) - np.roll(surface_height, 1, axis=1)) * 0.5
    dy_h = (np.roll(surface_height, -1, axis=0) - np.roll(surface_height, 1, axis=0)) * 0.5
    nx = -dx_h * 5.0
    ny = -dy_h * 5.0
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal = np.stack((nx / norm, ny / norm, nz / norm), axis=-1)
    normal_rgb = (normal * 0.5 + 0.5) * 255.0
    save_rgb(OUTPUT / "normal.jpg", normal_rgb)

    rough = 234.0 + patch * 4.0 + fine * 3.0 - height * 5.0
    ao = 238.0 + broad * 3.0 + patch * 2.0 - height * 7.0
    for name, pixels in (("roughness.jpg", rough), ("ao.jpg", ao)):
        Image.fromarray(np.uint8(np.clip(pixels, 0, 255)), mode="L").save(
            OUTPUT / name, "JPEG", quality=92, optimize=True
        )

    print(f"Generated seamless campus grass maps at {OUTPUT}")


if __name__ == "__main__":
    main()
