#!/usr/bin/env python3
"""
Generate the original Overload 1024x1024 app icon and populate the
watchOS, iOS, and docs/icon.png assets.

Usage:
    python3 scripts/generate-icon.py

Requires:
    Pillow (pip install pillow)
"""

from __future__ import annotations

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

# Output size and supersampling factor for crisp anti-aliasing.
FINAL_SIZE = 1024
SCALE = 2
SIZE = FINAL_SIZE * SCALE
CENTER = SIZE / 2.0

# Overload pastel neon palette (matches Apps/Shared/CoreUI/OverloadTheme.swift).
STRENGTH_PINK = (251, 180, 208)      # #FBB4D0
CARDIO_MINT = (133, 236, 218)        # #85ECDA
FOCUS_LAVENDER = (183, 153, 255)     # #B799FF

STRENGTH_GLOW = (255, 110, 178)      # Deeper neon pink for outer bloom
CARDIO_GLOW = (56, 232, 204)         # Deeper neon mint for outer bloom
FOCUS_GLOW = (154, 108, 255)         # Deeper neon lavender for outer bloom

STRENGTH_TRACK = (46, 29, 44)        # Dark plum-tinted track
CARDIO_TRACK = (21, 44, 48)          # Dark teal-tinted track
FOCUS_TRACK = (34, 27, 56)           # Dark indigo-tinted track

BG_TOP_INDIGO = (24, 18, 48)         # Deep Vice-night indigo
BG_MID_DARK = (14, 15, 22)           # #0E0F16
BG_BOTTOM_BLACK = (8, 9, 13)         # Near-OLED black


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_rgb(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
    )


def create_background() -> Image.Image:
    """Deep indigo-to-black gradient with subtle pastel neon night bloom."""
    bg = Image.new("RGBA", (SIZE, SIZE), (*BG_BOTTOM_BLACK, 255))
    draw = ImageDraw.Draw(bg)

    # Smooth vertical gradient from deep twilight indigo to obsidian black.
    for y in range(SIZE):
        t = y / (SIZE - 1)
        if t < 0.55:
            color = lerp_rgb(BG_TOP_INDIGO, BG_MID_DARK, t / 0.55)
        else:
            color = lerp_rgb(BG_MID_DARK, BG_BOTTOM_BLACK, (t - 0.55) / 0.45)
        draw.line([(0, y), (SIZE, y)], fill=(*color, 255))

    # Subtle ambient Vice-City-at-night pastel radial glows behind the rings.
    bloom = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bloom)

    glow_spots = [
        # (cx_ratio, cy_ratio, radius_ratio, rgb, alpha)
        (0.32, 0.28, 0.40, STRENGTH_GLOW, 46),
        (0.72, 0.34, 0.38, CARDIO_GLOW, 38),
        (0.50, 0.68, 0.42, FOCUS_GLOW, 48),
    ]
    for cx_r, cy_r, rad_r, rgb, alpha in glow_spots:
        cx, cy, rad = cx_r * SIZE, cy_r * SIZE, rad_r * SIZE
        bdraw.ellipse(
            [cx - rad, cy - rad, cx + rad, cy + rad],
            fill=(*rgb, alpha),
        )

    bloom = bloom.filter(ImageFilter.GaussianBlur(radius=140 * SCALE))
    bg = Image.alpha_composite(bg, bloom)

    # Subtle radial vignette to frame the icon cleanly inside circular/squircle masks.
    vignette = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(vignette)
    steps = 40
    for i in range(steps):
        frac = i / (steps - 1)
        r = SIZE * (0.42 + frac * 0.32)
        alpha = int(round((frac ** 2) * 18))
        vdraw.ellipse(
            [CENTER - r, CENTER - r, CENTER + r, CENTER + r],
            outline=(4, 4, 8, alpha),
            width=int(SIZE * 0.025),
        )
    vignette = vignette.filter(ImageFilter.GaussianBlur(radius=36 * SCALE))
    return Image.alpha_composite(bg, vignette)


def polar_point(radius: float, angle_deg: float) -> tuple[float, float]:
    rad = math.radians(angle_deg)
    return (
        CENTER + radius * math.cos(rad),
        CENTER + radius * math.sin(rad),
    )


def draw_rounded_arc(
    layer: Image.Image,
    radius: float,
    width: float,
    start_deg: float,
    sweep_deg: float,
    color_start: tuple[int, int, int],
    color_end: tuple[int, int, int],
    alpha: int = 255,
) -> None:
    """Draw a smooth gradient arc with perfectly rounded endcaps."""
    draw = ImageDraw.Draw(layer)
    cap_r = width / 2.0
    # Dense angular sampling produces silky-smooth gradient strokes at 2x supersampling.
    steps = max(90, int(sweep_deg * 2.5))

    for i in range(steps + 1):
        t = i / steps
        angle = start_deg + sweep_deg * t
        x, y = polar_point(radius, angle)
        rgb = lerp_rgb(color_start, color_end, t)
        draw.ellipse(
            [x - cap_r, y - cap_r, x + cap_r, y + cap_r],
            fill=(*rgb, alpha),
        )


def draw_ring_track(
    canvas: Image.Image,
    radius: float,
    width: float,
    track_rgb: tuple[int, int, int],
) -> Image.Image:
    """Draw the full 360-degree recessed dark ring track."""
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    outer_r = radius + width / 2.0
    bbox = [CENTER - outer_r, CENTER - outer_r, CENTER + outer_r, CENTER + outer_r]
    draw.ellipse(bbox, outline=(*track_rgb, 235), width=int(round(width)))
    return Image.alpha_composite(canvas, layer)


def draw_ring(
    canvas: Image.Image,
    radius: float,
    width: float,
    start_deg: float,
    sweep_deg: float,
    base_rgb: tuple[int, int, int],
    glow_rgb: tuple[int, int, int],
    track_rgb: tuple[int, int, int],
    tick_offset_deg: float | None = None,
) -> Image.Image:
    """Render a complete Overload stat ring: track, neon bloom, gradient arc, highlight, and optional white target tick."""
    # 1. Dark recessed track
    canvas = draw_ring_track(canvas, radius, width, track_rgb)

    # 2. Translucent target band ahead of the arc (Overload's signature 33.3% slice motif),
    # stopping flush at the white radial target tick mark.
    if tick_offset_deg is not None:
        target_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        tdraw = ImageDraw.Draw(target_layer)
        r_in = radius - width * 0.48
        r_out = radius + width * 0.48
        band_start = start_deg + sweep_deg
        band_end = band_start + tick_offset_deg
        band_steps = max(48, int(tick_offset_deg * 2))
        outer_pts = [
            polar_point(r_out, band_start + (band_end - band_start) * (i / band_steps))
            for i in range(band_steps + 1)
        ]
        inner_pts = [
            polar_point(r_in, band_end - (band_end - band_start) * (i / band_steps))
            for i in range(band_steps + 1)
        ]
        tdraw.polygon(outer_pts + inner_pts, fill=(*base_rgb, 62))
        canvas = Image.alpha_composite(canvas, target_layer)

    # 3. Soft neon outer bloom behind the active arc
    glow_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_rounded_arc(
        glow_layer,
        radius=radius,
        width=width * 1.18,
        start_deg=start_deg,
        sweep_deg=sweep_deg,
        color_start=glow_rgb,
        color_end=base_rgb,
        alpha=135,
    )
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=22 * SCALE))
    canvas = Image.alpha_composite(canvas, glow_layer)

    # 4. Crisp main gradient arc (slightly deeper tail -> luminous pastel head)
    tail_rgb = lerp_rgb(glow_rgb, base_rgb, 0.35)
    head_rgb = lerp_rgb(base_rgb, (255, 255, 255), 0.16)
    arc_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_rounded_arc(
        arc_layer,
        radius=radius,
        width=width,
        start_deg=start_deg,
        sweep_deg=sweep_deg,
        color_start=tail_rgb,
        color_end=head_rgb,
        alpha=255,
    )
    canvas = Image.alpha_composite(canvas, arc_layer)

    # 5. Subtle luminous specular highlight near the leading endcap
    head_x, head_y = polar_point(radius, start_deg + sweep_deg)
    cap_highlight = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(cap_highlight)
    hr = width * 0.30
    cdraw.ellipse(
        [head_x - hr, head_y - hr, head_x + hr, head_y + hr],
        fill=(255, 255, 255, 70),
    )
    cap_highlight = cap_highlight.filter(ImageFilter.GaussianBlur(radius=12 * SCALE))
    canvas = Image.alpha_composite(canvas, cap_highlight)

    # 6. Crisp white radial target tick mark at the end of the target slice
    if tick_offset_deg is not None:
        tick_angle = start_deg + sweep_deg + tick_offset_deg
        inner_pt = polar_point(radius - width * 0.56, tick_angle)
        outer_pt = polar_point(radius + width * 0.56, tick_angle)
        tick_layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        tdraw = ImageDraw.Draw(tick_layer)
        tick_w = int(round(8 * SCALE))
        tdraw.line([inner_pt, outer_pt], fill=(255, 255, 255, 245), width=tick_w)
        # Round ends on the tick mark
        tr = tick_w / 2.0
        for px, py in (inner_pt, outer_pt):
            tdraw.ellipse([px - tr, py - tr, px + tr, py + tr], fill=(255, 255, 255, 245))
        canvas = Image.alpha_composite(canvas, tick_layer)

    return canvas


def draw_center_accent(canvas: Image.Image) -> Image.Image:
    """Subtle dark core ring to give the inner Focus ring clean depth."""
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    r = 104 * SCALE
    draw.ellipse(
        [CENTER - r, CENTER - r, CENTER + r, CENTER + r],
        fill=(10, 11, 16, 175),
        outline=(255, 255, 255, 18),
        width=int(round(2 * SCALE)),
    )
    return Image.alpha_composite(canvas, layer)


def generate_icon() -> Image.Image:
    canvas = create_background()

    stroke_width = 64 * SCALE
    # Three concentric rings: Strength (outer), Cardio (middle), Focus (inner).
    # Generous outer margin (~12%) ensures clean framing inside watchOS circle & iOS squircle.
    rings = [
        {
            "radius": 362 * SCALE,
            "start_deg": -90.0,
            "sweep_deg": 248.0,
            "base_rgb": STRENGTH_PINK,
            "glow_rgb": STRENGTH_GLOW,
            "track_rgb": STRENGTH_TRACK,
            "tick_offset_deg": 52.0,
        },
        {
            "radius": 272 * SCALE,
            "start_deg": -90.0,
            "sweep_deg": 208.0,
            "base_rgb": CARDIO_MINT,
            "glow_rgb": CARDIO_GLOW,
            "track_rgb": CARDIO_TRACK,
            "tick_offset_deg": None,
        },
        {
            "radius": 182 * SCALE,
            "start_deg": -90.0,
            "sweep_deg": 152.0,
            "base_rgb": FOCUS_LAVENDER,
            "glow_rgb": FOCUS_GLOW,
            "track_rgb": FOCUS_TRACK,
            "tick_offset_deg": None,
        },
    ]

    for ring in rings:
        canvas = draw_ring(
            canvas,
            radius=ring["radius"],
            width=stroke_width,
            start_deg=ring["start_deg"],
            sweep_deg=ring["sweep_deg"],
            base_rgb=ring["base_rgb"],
            glow_rgb=ring["glow_rgb"],
            track_rgb=ring["track_rgb"],
            tick_offset_deg=ring["tick_offset_deg"],
        )

    canvas = draw_center_accent(canvas)

    # Downsample to 1024x1024 and convert to opaque RGB (required by Apple AppIcon catalogs).
    final = canvas.resize((FINAL_SIZE, FINAL_SIZE), Image.Resampling.LANCZOS).convert("RGB")
    return final


def write_asset_catalog(appiconset_dir: Path, platform: str, icon: Image.Image) -> None:
    appiconset_dir.mkdir(parents=True, exist_ok=True)
    icon_path = appiconset_dir / "AppIcon.png"
    icon.save(icon_path, format="PNG", optimize=True)

    contents = {
        "images": [
            {
                "filename": "AppIcon.png",
                "idiom": "universal",
                "platform": platform,
                "size": "1024x1024",
            }
        ],
        "info": {
            "author": "xcode",
            "version": 1,
        },
    }
    contents_path = appiconset_dir / "Contents.json"
    contents_path.write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    icon = generate_icon()

    docs_icon_path = repo_root / "docs" / "icon.png"
    docs_icon_path.parent.mkdir(parents=True, exist_ok=True)
    icon.save(docs_icon_path, format="PNG", optimize=True)

    write_asset_catalog(
        repo_root / "Apps" / "OverloadWatch" / "Assets.xcassets" / "AppIcon.appiconset",
        platform="watchos",
        icon=icon,
    )
    write_asset_catalog(
        repo_root / "Apps" / "OverloadCompanion" / "Assets.xcassets" / "AppIcon.appiconset",
        platform="ios",
        icon=icon,
    )

    print(f"Generated {FINAL_SIZE}x{FINAL_SIZE} RGB app icon:")
    print(f"  - {docs_icon_path.relative_to(repo_root)}")
    print("  - Apps/OverloadWatch/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
    print("  - Apps/OverloadCompanion/Assets.xcassets/AppIcon.appiconset/AppIcon.png")


if __name__ == "__main__":
    main()
