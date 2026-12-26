# SPDX-License-Identifier: LGPL-3.0-or-later
# Copyright (C) 2026 Windy Studio contributors

"""Build Dopllon brand assets from the original blue/cyan dolphin artwork.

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


def remove_outer_background(source: Image.Image) -> Image.Image:
    """Remove only the white backdrop connected to the image edges.

    The white play-ring inside the dolphin is enclosed by the mark and must be
    preserved, so a global "delete white" operation would be wrong here.
    """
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

    # Trim to the visible mark and centre it on a transparent square.
    bounds = transparent.getchannel("A").getbbox()
    if bounds is None:
        raise RuntimeError("The source image is empty after background removal.")
    cropped = transparent.crop(bounds)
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
    scaled = source.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=radius, fill=255
    )
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    icon.paste(scaled, (0, 0), mask)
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
