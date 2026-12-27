# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 Windy Studio contributors

"""Build Dopllon brand assets from the owner-supplied folded blue cube mark.

Usage:
    python tool/generate_brand_assets.py

Source: assets/branding/dopllon_icon_source.png (original user artwork).
Outputs:
    assets/branding/dopllon_logo.png      transparent mark for the UI
    assets/branding/dopllon_app_icon.png  1024px rounded app icon
    windows/runner/resources/app_icon.ico Windows executable/taskbar icon
"""

from __future__ import annotations

import numpy as np
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "branding" / "dopllon_icon_source.png"
LOGO_OUT = ROOT / "assets" / "branding" / "dopllon_logo.png"
ICON_OUT = ROOT / "assets" / "branding" / "dopllon_app_icon.png"
WINDOWS_ICO_OUT = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"

KEY = (255, 0, 255)


def _tight_mark(source: Image.Image) -> Image.Image:
    """Return the visible mark tightly cropped with a transparent backdrop."""
    rgba_source = source.convert("RGBA")
    if rgba_source.getchannel("A").getextrema()[0] < 250:
        # The supplied folded-cube artwork already ships with a transparent
        # backdrop. Use that alpha channel instead of discarding it.
        alpha = rgba_source.getchannel("A").point(
            lambda value: 255 if value > 8 else 0
        )
        bounds = alpha.getbbox()
        if bounds is None:
            raise RuntimeError("The source image is empty.")
        return rgba_source.crop(bounds)

    rgb = source.convert("RGB").copy()
    width, height = rgb.size

    # Flood fill the exterior backdrop. The tolerance also swallows the very
    # light anti-aliased fringe while leaving the blue artwork untouched.
    for seed in (
        (0, 0),
        (width - 1, 0),
        (0, height - 1),
        (width - 1, height - 1),
        (width // 2, 0),
        (width // 2, height - 1),
        (0, height // 2),
        (width - 1, height // 2),
    ):
        ImageDraw.floodfill(rgb, seed, KEY, thresh=26)

    rgb_array = np.asarray(rgb)
    alpha = np.where(np.all(rgb_array == KEY, axis=2), 0, 255).astype(np.uint8)
    rgba = np.dstack([np.asarray(source.convert("RGB")), alpha])
    transparent = Image.fromarray(rgba, "RGBA")

    bounds = transparent.getchannel("A").getbbox()
    if bounds is None:
        raise RuntimeError("The source image is empty after background removal.")
    return transparent.crop(bounds)


def remove_outer_background(source: Image.Image) -> Image.Image:
    """Centre the visible mark on a transparent 1024px square."""
    cropped = _tight_mark(source)
    target = 1024
    padding = round(target * 0.045)
    scale = min((target - padding * 2) / cropped.width,
                (target - padding * 2) / cropped.height)
    resized = cropped.resize(
        (round(cropped.width * scale), round(cropped.height * scale)),
        Image.Resampling.LANCZOS,
    )
    canvas = Image.new("RGBA", (target, target), (0, 0, 0, 0))
    canvas.alpha_composite(
        resized,
        ((target - resized.width) // 2, (target - resized.height) // 2),
    )
    return canvas


def build_app_icon(source: Image.Image) -> Image.Image:
    size = 1024
    radius = 232
    # A rounded white tile with a centred, trimmed mark keeps the geometric
    # logo legible at 16–48 px taskbar sizes.
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(icon).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=radius, fill=(255, 255, 255, 255)
    )
    visible = _tight_mark(source)
    target = round(size * 0.68)
    scale = min(target / visible.width, target / visible.height)
    resized = visible.resize(
        (round(visible.width * scale), round(visible.height * scale)),
        Image.Resampling.LANCZOS,
    )
    icon.alpha_composite(
        resized,
        ((size - resized.width) // 2, (size - resized.height) // 2),
    )
    return icon


def main() -> None:
    if not SOURCE.exists():
        raise FileNotFoundError(f"Brand source is missing: {SOURCE}")
    source = Image.open(SOURCE)
    LOGO_OUT.parent.mkdir(parents=True, exist_ok=True)
    logo = remove_outer_background(source)
    logo.save(LOGO_OUT, optimize=True)
    app_icon = build_app_icon(source)
    app_icon.save(ICON_OUT, optimize=True)
    WINDOWS_ICO_OUT.parent.mkdir(parents=True, exist_ok=True)
    app_icon.save(
        WINDOWS_ICO_OUT,
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64),
               (128, 128), (256, 256)],
    )
    print(f"Wrote {LOGO_OUT} ({logo.width}x{logo.height})")
    print(f"Wrote {ICON_OUT} ({app_icon.width}x{app_icon.height})")
    print(f"Wrote {WINDOWS_ICO_OUT}")


if __name__ == "__main__":
    main()
