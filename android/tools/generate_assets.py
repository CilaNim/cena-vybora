#!/usr/bin/env python3
"""Generate all palette-locked pixel art PNGs (including 15 aging BMI avatars & 12 relic icons), Cyrillic font import, and WAV SFX/ambient music for 'The Cost' v1.5.0."""

import math
import os
import random
import shutil
import struct
import wave
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES_DIR = os.path.join(ROOT, "assets", "sprites")
BG_DIR = os.path.join(ROOT, "assets", "backgrounds")
AVATARS_DIR = os.path.join(ROOT, "assets", "pixel_art", "avatars")
RELICS_DIR = os.path.join(ROOT, "assets", "pixel_art", "relics")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
SFX_SUBDIR = os.path.join(AUDIO_DIR, "sfx")
FONTS_DIR = os.path.join(ROOT, "assets", "fonts")
ARTIFACT_SCRATCH = (
    "/home/antigravity/.gemini/jetski/brain/"
    "v1/default/jetski_remote_agents_3p_devbox/"
    "a6ca3edb-22a7-4f48-88e4-4d71ec82224c/scratch"
)

# Strict 16-color palette
PALETTE_HEX = {
    "night": "#181425",
    "slate": "#262b44",
    "blue_grey": "#3a4466",
    "cold_grey": "#5a6988",
    "steel": "#8b9bb4",
    "white": "#e4e8f0",
    "dark_brown": "#3e2731",
    "brick": "#733e39",
    "ochre": "#b86f50",
    "skin": "#e4a672",
    "amber": "#feae34",
    "yellow": "#fee761",
    "green": "#63c74d",
    "dark_green": "#3e8948",
    "red": "#e43b44",
    "cyan": "#2ce8f5",
}


def hex_to_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


C = {k: hex_to_rgba(v) for k, v in PALETTE_HEX.items()}
ALLOWED_RGB = {(r, g, b) for (r, g, b, _) in C.values()}
TRANSPARENT = (0, 0, 0, 0)

BAYER4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]

W, H = 640, 200


def ensure_dirs() -> None:
    for d in (SPRITES_DIR, BG_DIR, AVATARS_DIR, RELICS_DIR, AUDIO_DIR, SFX_SUBDIR, FONTS_DIR, ARTIFACT_SCRATCH):
        os.makedirs(d, exist_ok=True)


def validate_palette(img: Image.Image, label: str) -> None:
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if a != 255:
                raise ValueError(f"{label}: semi-transparent pixel at ({x},{y}) alpha={a}")
            if (r, g, b) not in ALLOWED_RGB:
                raise ValueError(f"{label}: off-palette pixel ({r},{g},{b}) at ({x},{y})")


def save_png(img: Image.Image, path: str) -> None:
    validate_palette(img, os.path.basename(path))
    img.save(path, "PNG")


def rect(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int, int]) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(max(0, x0), min(w, x1 + 1)):
            px[x, y] = color


def rect_wrap(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int, int]) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(x0, x1 + 1):
            px[x % w, y] = color


def circle_wrap(
    img: Image.Image, cx: int, cy: int, r: int, color: tuple[int, int, int, int], dither_prob: float = 1.0
) -> None:
    px = img.load()
    w, h = img.size
    r2 = r * r
    for dy in range(-r, r + 1):
        y = cy + dy
        if y < 0 or y >= h:
            continue
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r2:
                x = (cx + dx) % w
                if dither_prob >= 1.0 or (BAYER4[y % 4][x % 4] / 16.0) < dither_prob:
                    px[x, y] = color


def draw_dither_band(
    img: Image.Image, y0: int, y1: int, stops: list[tuple[float, tuple[int, int, int, int]]]
) -> None:
    px = img.load()
    w, h = img.size
    span = max(1, y1 - y0)
    for y in range(max(0, y0), min(h, y1 + 1)):
        t = (y - y0) / span
        lo_t, lo_c = stops[0]
        hi_t, hi_c = stops[-1]
        for i in range(len(stops) - 1):
            if stops[i][0] <= t <= stops[i + 1][0]:
                lo_t, lo_c = stops[i]
                hi_t, hi_c = stops[i + 1]
                break
        local_t = 0.0 if hi_t == lo_t else (t - lo_t) / (hi_t - lo_t)
        for x in range(w):
            thresh = (BAYER4[y % 4][x % 4] + 0.5) / 16.0
            px[x, y] = hi_c if local_t > thresh else lo_c


def add_outline(img: Image.Image, outline_color: tuple[int, int, int, int]) -> Image.Image:
    src = img.load()
    w, h = img.size
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] == 255:
                    dst[x, y] = outline_color
                    break
    return out


# =============================================================================
# 1. SIX AGE HERO SPRITE SHEETS (256 x 64, 4 frames of 64 x 64, 32x32 @ 2x)
# =============================================================================

def draw_baby_frame(frame_idx: int) -> Image.Image:
    """Swaddled / crawling baby (0-2 years) with small rattle toy beside."""
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    is_move = frame_idx >= 2
    bob = 1 if frame_idx == 1 else (0 if frame_idx == 2 else 0)
    dx = 1 if frame_idx == 3 else 0

    # Small rattle / toy block in front
    tx = 24 if not is_move else (25 if frame_idx == 2 else 23)
    rect(img, tx, 26, tx + 2, 28, C["amber"])
    img.putpixel((tx + 1, 25), C["yellow"])
    rect(img, tx - 1, 28, tx, 29, C["red"])

    if not is_move:
        # Resting/wiggling in warm swaddle blanket
        rect(img, 8, 22 + bob, 19, 28, C["white"])
        rect(img, 9, 24 + bob, 18, 27, C["cyan"])
        rect(img, 10, 22 + bob, 17, 23 + bob, C["white"])
        # Feet wiggle
        if frame_idx == 1:
            rect(img, 6, 25, 8, 27, C["skin"])
        else:
            rect(img, 7, 26, 8, 28, C["skin"])
        # Round head
        rect(img, 16, 17 + bob, 22, 23 + bob, C["skin"])
        rect(img, 16, 19 + bob, 17, 23 + bob, C["ochre"])
        img.putpixel((20, 20 + bob), C["night"])
        img.putpixel((21, 21 + bob), C["ochre"])
        # Tiny tuft of hair
        rect(img, 17, 16 + bob, 20, 17 + bob, C["dark_brown"])
        img.putpixel((19, 15 + bob), C["brick"])
    else:
        # Crawling on hands and knees
        sh = -1 if frame_idx == 2 else 0
        # Back legs & knees
        rect(img, 7 + dx, 25, 11 + dx, 28, C["cyan"])
        rect(img, 6 + dx, 27, 8 + dx, 29, C["skin"])
        # Onesie torso
        rect(img, 10 + dx, 21 + sh, 18 + dx, 26 + sh, C["white"])
        rect(img, 11 + dx, 22 + sh, 17 + dx, 25 + sh, C["cyan"])
        # Front reaching arm
        ax = 18 + dx if frame_idx == 2 else 16 + dx
        rect(img, ax, 24, ax + 2, 28, C["skin"])
        # Head lifted looking forward
        rect(img, 16 + dx, 15 + sh, 22 + dx, 21 + sh, C["skin"])
        rect(img, 16 + dx, 17 + sh, 17 + dx, 21 + sh, C["ochre"])
        img.putpixel((20 + dx, 18 + sh), C["night"])
        img.putpixel((22 + dx, 19 + sh), C["skin"])
        rect(img, 16 + dx, 14 + sh, 20 + dx, 15 + sh, C["dark_brown"])

    outlined = add_outline(img, C["night"])
    sh = Image.new("RGBA", (32, 32), TRANSPARENT)
    rect(sh, 7, 30, 22, 30, C["night"])
    sh.alpha_composite(outlined)
    return sh.resize((64, 64), Image.NEAREST)


def draw_child_frame(frame_idx: int) -> Image.Image:
    """Child (3-11 years): shorter frame, bright jacket/shorts, backpack, brisk stride."""
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    is_walk = frame_idx >= 2
    bob = 1 if frame_idx == 1 else (-1 if frame_idx == 2 else 0)
    ty = 6 + bob
    hy = 5 + bob

    # Legs (shorts + socks + sneakers)
    if not is_walk:
        rect(img, 13, 22 + bob, 14, 24, C["blue_grey"])
        rect(img, 16, 22 + bob, 18, 24, C["blue_grey"])
        rect(img, 13, 25, 14, 27, C["skin"])
        rect(img, 16, 25, 17, 27, C["skin"])
        rect(img, 13, 28, 15, 29, C["white"])
        rect(img, 16, 28, 19, 29, C["white"])
        rect(img, 14, 28, 15, 28, C["red"])
        rect(img, 18, 28, 19, 28, C["red"])
    elif frame_idx == 2:
        rect(img, 11, 22, 13, 24, C["blue_grey"])
        rect(img, 10, 25, 12, 27, C["skin"])
        rect(img, 9, 28, 12, 29, C["white"])
        rect(img, 16, 22, 18, 24, C["blue_grey"])
        rect(img, 18, 25, 20, 27, C["skin"])
        rect(img, 18, 28, 21, 29, C["white"])
        rect(img, 20, 28, 21, 28, C["red"])
    else:
        rect(img, 17, 22, 19, 24, C["blue_grey"])
        rect(img, 19, 25, 20, 27, C["skin"])
        rect(img, 18, 28, 21, 29, C["white"])
        rect(img, 12, 22, 14, 24, C["blue_grey"])
        rect(img, 11, 25, 13, 27, C["skin"])
        rect(img, 11, 28, 14, 29, C["white"])
        rect(img, 13, 28, 14, 28, C["red"])

    # Small school backpack
    rect(img, 9, 11 + ty - 1, 12, 17 + ty - 1, C["brick"])
    rect(img, 10, 12 + ty - 1, 11, 14 + ty - 1, C["amber"])

    # Torso (green/amber tee or light jacket)
    rect(img, 12, 16 + bob, 18, 22 + bob, C["dark_green"])
    rect(img, 13, 16 + bob, 17, 21 + bob, C["green"])
    rect(img, 14, 17 + bob, 16, 18 + bob, C["yellow"])

    # Front arm
    fx = 14 if not is_walk else (12 if frame_idx == 2 else 17)
    rect(img, fx, 17 + bob, fx + 2, 20 + bob, C["green"])
    rect(img, fx, 21 + bob, fx + 1, 22 + bob, C["skin"])

    # Larger expressive head for child proportions
    rect(img, 12, 6 + hy - 1, 19, 11 + hy, C["skin"])
    rect(img, 12, 7 + hy, 13, 11 + hy, C["ochre"])
    img.putpixel((20, 9 + hy), C["skin"])
    img.putpixel((17, 8 + hy), C["night"])
    # Messy warm hair
    rect(img, 11, 4 + hy, 19, 6 + hy, C["dark_brown"])
    rect(img, 13, 4 + hy, 18, 5 + hy, C["ochre"])
    rect(img, 11, 6 + hy, 13, 9 + hy, C["dark_brown"])

    outlined = add_outline(img, C["night"])
    sh = Image.new("RGBA", (32, 32), TRANSPARENT)
    rect(sh, 10, 30, 21, 30, C["night"])
    sh.alpha_composite(outlined)
    return sh.resize((64, 64), Image.NEAREST)


def draw_person_frame(stage_key: str, frame_idx: int) -> Image.Image:
    """Teen / Adult / Middle / Elder sharing crisp 32x32 anatomy upscaled 2x Nearest."""
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    is_walk = frame_idx >= 2
    bob = 1 if frame_idx == 1 else (-1 if frame_idx == 2 else 0)
    stoop = 1 if stage_key == "elder" else 0
    height_shift = {"teen": 1, "adult": 0, "middle": 0, "elder": 2}[stage_key]

    hy = height_shift + bob + stoop
    ty = height_shift + bob

    if stage_key == "teen":
        hair_main, hair_hi = C["dark_brown"], C["brick"]
        top_main, top_hi, top_sh = C["blue_grey"], C["cold_grey"], C["slate"]
        pants_main, pants_sh = C["slate"], C["night"]
        shoe_main, shoe_hi = C["white"], C["steel"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["cyan"]  # headphones / drawstring
    elif stage_key == "adult":
        hair_main, hair_hi = C["dark_brown"], C["ochre"]
        top_main, top_hi, top_sh = C["brick"], C["ochre"], C["dark_brown"]
        pants_main, pants_sh = C["slate"], C["blue_grey"]
        shoe_main, shoe_hi = C["dark_brown"], C["ochre"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["white"]  # shirt collar
    elif stage_key == "middle":
        hair_main, hair_hi = C["dark_brown"], C["steel"]
        top_main, top_hi, top_sh = C["slate"], C["blue_grey"], C["night"]
        pants_main, pants_sh = C["dark_brown"], C["night"]
        shoe_main, shoe_hi = C["dark_brown"], C["brick"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["amber"]  # scarf
    else:  # elder
        hair_main, hair_hi = C["steel"], C["white"]
        top_main, top_hi, top_sh = C["ochre"], C["skin"], C["brick"]
        pants_main, pants_sh = C["blue_grey"], C["slate"]
        shoe_main, shoe_hi = C["dark_brown"], C["slate"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["dark_green"]  # cardigan trim

    leg_top = 20 + ty
    if not is_walk:
        rect(img, 13, leg_top, 14, 27, pants_sh)
        rect(img, 16, leg_top, 18, 27, pants_main)
        rect(img, 12, 28, 15, 29, shoe_main)
        rect(img, 16, 28, 19, 29, shoe_main)
        rect(img, 14, 28, 15, 28, shoe_hi)
        rect(img, 18, 28, 19, 28, shoe_hi)
    elif frame_idx == 2:
        rect(img, 11, leg_top, 13, 24, pants_sh)
        rect(img, 10, 25, 12, 27, pants_sh)
        rect(img, 9, 28, 12, 29, shoe_main)
        rect(img, 16, leg_top, 18, 24, pants_main)
        rect(img, 18, 25, 20, 27, pants_main)
        rect(img, 18, 28, 21, 29, shoe_main)
        rect(img, 20, 28, 21, 28, shoe_hi)
    else:
        rect(img, 17, leg_top, 19, 24, pants_sh)
        rect(img, 19, 25, 21, 27, pants_sh)
        rect(img, 19, 28, 22, 29, shoe_main)
        rect(img, 12, leg_top, 14, 24, pants_main)
        rect(img, 11, 25, 13, 27, pants_main)
        rect(img, 11, 28, 14, 29, shoe_main)
        rect(img, 13, 28, 14, 28, shoe_hi)

    arm_y = 13 + ty
    if is_walk:
        bx = 19 if frame_idx == 3 else 11
        rect(img, bx, arm_y, bx + 1, arm_y + 5, top_sh)
        rect(img, bx, arm_y + 6, bx + 1, arm_y + 7, skin_sh)

    torso_l = 12 if stage_key == "teen" else 11
    torso_r = 18 if stage_key == "teen" else 19
    coat_bottom = 22 + ty if stage_key == "middle" else 20 + ty
    rect(img, torso_l, 12 + ty, torso_r, coat_bottom, top_main)
    rect(img, torso_l, 12 + ty, torso_l + 1, coat_bottom, top_sh)
    rect(img, torso_r - 1, 13 + ty, torso_r, coat_bottom - 1, top_hi)

    if stage_key == "teen":
        rect(img, 10, 12 + ty, 11, 18 + ty, C["dark_brown"])
        rect(img, 11, 11 + ty, 14, 12 + ty, top_hi)
        rect(img, 17, 13 + ty, 17, 16 + ty, accent)
        rect(img, 12, 19 + ty, 18, 20 + ty, top_sh)
    elif stage_key == "adult":
        rect(img, 15, 12 + ty, 17, 13 + ty, accent)
        rect(img, 11, 17 + ty, 12, 20 + ty, C["dark_brown"])
        rect(img, 13, 12 + ty, 13, 14 + ty, C["dark_brown"])
        rect(img, 14, 15 + ty, 15, 16 + ty, C["dark_brown"])
        rect(img, 16, 17 + ty, 17, 18 + ty, C["dark_brown"])
    elif stage_key == "middle":
        rect(img, 13, 12 + ty, 18, 13 + ty, accent)
        rect(img, 17, 13 + ty, 18, 16 + ty, accent)
        rect(img, 15, 16 + ty, 16, coat_bottom, top_sh)
        img.putpixel((16, 17 + ty), C["steel"])
        img.putpixel((16, 19 + ty), C["steel"])
    else:
        rect(img, 13, 12 + ty, 18, 13 + ty, accent)
        rect(img, 16, 14 + ty, 16, 20 + ty, C["dark_brown"])
        img.putpixel((17, 15 + ty), C["yellow"])
        img.putpixel((17, 17 + ty), C["yellow"])
        img.putpixel((17, 19 + ty), C["yellow"])

    fx = 14 if not is_walk else (12 if frame_idx == 2 else 17)
    rect(img, fx, arm_y + 1, fx + 2, arm_y + 5, top_main)
    rect(img, fx + 2, arm_y + 1, fx + 2, arm_y + 4, top_hi)
    rect(img, fx, arm_y + 6, fx + 1, arm_y + 7, skin_main)

    hx = 13 + stoop
    rect(img, hx + 1, 10 + hy, hx + 3, 12 + hy, skin_sh)
    rect(img, hx, 5 + hy, hx + 5, 10 + hy, skin_main)
    rect(img, hx, 6 + hy, hx + 1, 10 + hy, skin_sh)
    img.putpixel((hx + 6, 8 + hy), skin_main)
    img.putpixel((hx + 4, 7 + hy), C["night"])

    if stage_key == "middle":
        img.putpixel((hx + 3, 9 + hy), C["ochre"])
        img.putpixel((hx + 4, 9 + hy), C["ochre"])
    elif stage_key == "elder":
        img.putpixel((hx + 3, 7 + hy), C["steel"])
        img.putpixel((hx + 4, 7 + hy), C["night"])
        img.putpixel((hx + 5, 7 + hy), C["cyan"])
        img.putpixel((hx + 3, 9 + hy), C["ochre"])

    rect(img, hx - 1, 4 + hy, hx + 5, 5 + hy, hair_main)
    rect(img, hx - 1, 5 + hy, hx + 1, 8 + hy, hair_main)
    rect(img, hx, 3 + hy, hx + 4, 4 + hy, hair_main)
    if stage_key == "teen":
        rect(img, hx + 2, 4 + hy, hx + 5, 5 + hy, hair_hi)
        # Headphones band & cup
        img.putpixel((hx + 1, 4 + hy), C["cyan"])
        rect(img, hx + 1, 6 + hy, hx + 2, 8 + hy, C["cyan"])
    elif stage_key == "adult":
        rect(img, hx + 1, 4 + hy, hx + 4, 4 + hy, hair_hi)
    elif stage_key == "middle":
        img.putpixel((hx + 1, 6 + hy), hair_hi)
        img.putpixel((hx + 1, 7 + hy), hair_hi)
        img.putpixel((hx + 2, 4 + hy), hair_hi)
    else:
        rect(img, hx, 4 + hy, hx + 4, 4 + hy, hair_hi)
        img.putpixel((hx + 1, 6 + hy), hair_hi)
        img.putpixel((hx, 7 + hy), hair_hi)

    outlined = add_outline(img, C["night"])
    sh = Image.new("RGBA", (32, 32), TRANSPARENT)
    rect(sh, 10, 30, 21, 30, C["night"])
    sh.alpha_composite(outlined)
    return sh.resize((64, 64), Image.NEAREST)


def generate_heroes() -> None:
    specs = [
        ("hero_baby.png", lambda i: draw_baby_frame(i)),
        ("hero_child.png", lambda i: draw_child_frame(i)),
        ("hero_teen.png", lambda i: draw_person_frame("teen", i)),
        ("hero_adult.png", lambda i: draw_person_frame("adult", i)),
        ("hero_middle.png", lambda i: draw_person_frame("middle", i)),
        ("hero_elder.png", lambda i: draw_person_frame("elder", i)),
    ]
    for filename, fn in specs:
        sheet = Image.new("RGBA", (256, 64), TRANSPARENT)
        for i in range(4):
            sheet.paste(fn(i), (i * 64, 0))
        save_png(sheet, os.path.join(SPRITES_DIR, filename))


# =============================================================================
# 2. HUD & UI ICONS (16 x 16 RGBA) + APP ICON (64 x 64 & 192 x 192)
# =============================================================================

def icon_from_grid(rows: list[str], legend: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), "Icon must be 16x16"
    img = Image.new("RGBA", (16, 16), TRANSPARENT)
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch not in (".", " "):
                px[x, y] = legend[ch]
    return img


def generate_icons() -> None:
    lg = {
        "N": C["night"], "W": C["white"], "S": C["steel"], "C": C["cold_grey"],
        "B": C["blue_grey"], "D": C["dark_brown"], "K": C["brick"], "O": C["ochre"],
        "P": C["skin"], "A": C["amber"], "Y": C["yellow"], "G": C["green"],
        "g": C["dark_green"], "R": C["red"], "Z": C["cyan"],
    }

    heart = [
        "................",
        "................",
        "...NNN...NNN....",
        "..NGGGN.NGGGN...",
        ".NGYGGGGGGGGgN..",
        ".NGYGGGGGGGGgN..",
        ".NGGGGGGGGGGgN..",
        ".NGGGGGGGGGggN..",
        "..NGGGGGGGggN...",
        "...NGGGGGggN....",
        "....NGGGggN.....",
        ".....NGggN......",
        "......NgN.......",
        ".......N........",
        "................",
        "................",
    ]
    coin = [
        "................",
        ".....NNNNNN.....",
        "...NNAAYYAANN...",
        "..NAYYAAAAYAAN..",
        "..NAYAAOOAAYAN..",
        ".NAYAAOYYOAOOAN.",
        ".NAYAAOYYOAOAAN.",
        ".NAYAAOYYOAOAAN.",
        ".NAYAAOYYOAOAAN.",
        ".NAYAAOYYOAOAAN.",
        ".NAAAAOYYOAOAAN.",
        "..NAOAAOOAAOAN..",
        "..NOOAAAAOOOON..",
        "...NNOOOOOONN...",
        ".....NNNNNN.....",
        "................",
    ]
    bonds = [
        "................",
        "................",
        "...NNN...NNN....",
        "..NPPPN.NPPPN...",
        "..NPPON.NPOPN...",
        "..NPPPN.NPPPN...",
        "...NNN...NNN....",
        "..NNNNN.NNNNN...",
        ".NSWWSSNNAYYAN..",
        ".NSSSSSN.NAAAN..",
        ".NSSSSSN.NAAAN..",
        ".NSSSSSN.NAAON..",
        ".NCSSCSN.NOOON..",
        ".NNNNNNN.NNNNN..",
        "................",
        "................",
    ]
    shield = [
        "................",
        "..NNNNNNNNNNNN..",
        ".NWWWWSSSSCCCCN.",
        ".NWSSSASSOOCCCN.",
        ".NWSSSASSOOCCCN.",
        ".NWSSSASSOOCCCN.",
        ".NWAAAYYYAAAACN.",
        ".NWWSSASSOOCCCN.",
        ".NSSSSASSOOCCCN.",
        "..NSSSASSOOCCN..",
        "..NCCSASSOOCNN..",
        "...NCCASOOCCN...",
        "....NCCCCCCNN...",
        ".....NCCCNN.....",
        "......NNN.......",
        "................",
    ]
    bird = [
        "................",
        "................",
        ".........NNNN...",
        "........NZZZZN..",
        ".......NZWZZZAN.",
        "...NNNNNZZZZNN..",
        "..NZZZZZZZZZN...",
        ".NZZWWZZZZZZN...",
        "NZZWWZZZZZZN....",
        ".NZZZZZZZZN.....",
        "..NZZCCCCN......",
        "...NNCCNN.......",
        "....N..N........",
        "...NN..NN.......",
        "................",
        "................",
    ]
    history = [
        "................",
        "...NNNNNNNNNN...",
        "..NPPPPPPPPPON..",
        "..NPWWWWWWPPON..",
        "..NPWNNNNWPPON..",
        "..NPWWWWWWPPON..",
        "..NPWNNWWWPPON..",
        "..NPWWWWWWPPON..",
        "..NPWNNNNWPPON..",
        "..NPWWWWWWPPON..",
        "..NPWNNWWWPPON..",
        "..NAAAAAAAAAAN..",
        "..NOOOOOOOOOON..",
        "...NNNNNNNNNN...",
        "................",
        "................",
    ]
    update_ic = [
        "................",
        ".....NNNNNN.....",
        "...NNZZZZZZNN...",
        "..NZZN....NZZN..",
        ".NZZN..NN..NZZN.",
        ".NZZ..NZZN..ZZN.",
        ".NZZ..NZZN..ZZN.",
        ".NZZ.NWWWWZ.ZZN.",
        ".NZZ..NZZN..ZZN.",
        ".NZZN..NN..NZZN.",
        "..NZZN....NZZN..",
        "...NNZZZZZZNN...",
        ".....NNNNNN.....",
        "................",
        "................",
        "................",
    ]
    arrow_up = [
        "................",
        ".......NN.......",
        "......NGGN......",
        ".....NGYGGN.....",
        "....NGYGGGGN....",
        "...NGYGGGGGgN...",
        "..NGYGGGGGGggN..",
        ".NGGGGGGGGGggN..",
        ".NNNNNGGGNNNNN..",
        ".....NGGgN......",
        ".....NGGgN......",
        ".....NGGgN......",
        ".....NGggN......",
        ".....NGggN......",
        ".....NNNNN......",
        "................",
    ]
    arrow_down = [
        "................",
        ".....NNNNN......",
        ".....NRRKN......",
        ".....NRRKN......",
        ".....NRRKN......",
        ".....NRRKN......",
        ".....NRRKN......",
        ".NNNNNRRRNNNNN..",
        ".NRPRRRRRRRRKN..",
        "..NRRRRRRRRKKN..",
        "...NRRRRRRKKN...",
        "....NRRRRKKN....",
        ".....NRRKKN.....",
        "......NKKN......",
        ".......NN.......",
        "................",
    ]

    mind = [
        "................",
        "......NNNN......",
        "....NNZZZZNN....",
        "...NZZWWWWZZN...",
        "..NZZWZZZZWZZN..",
        "..NZBZZWWZZBZN..",
        "..NZZZZZZZWZZN..",
        "...NZZBZZBZZN...",
        "...NNZZZZZZNN...",
        "....NZZBBZZN....",
        ".....NZZZZN.....",
        ".....NWWWWN.....",
        "......NSSN......",
        "......NNNN......",
        "................",
        "................",
    ]
    food = [
        "................",
        "........NN..NN..",
        ".......NDN.NGgN.",
        "........NDNGGGN.",
        "....NNNNNNNNN...",
        "...NGGGGGGGGGN..",
        "..NGYGGGGGGGGgN.",
        "..NGYGGGGGGGGgN.",
        "..NGGGGGGGGGGgN.",
        "..NGGGGGGGGGggN.",
        "...NGGGGGGGggN..",
        "...NAAYYYYAAgN..",
        "....NAAAAAAAN...",
        ".....NNNNNNN....",
        "................",
        "................",
    ]

    mapping = {
        "icon_health.png": heart,
        "icon_wealth.png": coin,
        "icon_bonds.png": bonds,
        "icon_integrity.png": shield,
        "icon_freedom.png": bird,
        "icon_mind.png": mind,
        "icon_food.png": food,
        "icon_history.png": history,
        "icon_update.png": update_ic,
        "icon_arrow_up.png": arrow_up,
        "icon_arrow_down.png": arrow_down,
    }
    for fname, grid in mapping.items():
        save_png(icon_from_grid(grid, lg), os.path.join(SPRITES_DIR, fname))

    # App icon 64x64 + 192x192
    app = Image.new("RGBA", (64, 64), C["night"])
    draw_dither_band(
        app, 4, 44,
        [(0.0, C["slate"]), (0.45, C["brick"]), (0.78, C["ochre"]), (1.0, C["amber"])],
    )
    circle_wrap(app, 32, 34, 12, C["yellow"])
    rect(app, 4, 44, 59, 59, C["night"])
    for y in range(44, 60):
        spread = int((y - 44) * 1.1)
        rect(app, 31 - spread, y, 32 + spread, y, C["slate"])
        if y % 3 == 0:
            rect(app, 31, y, 32, y, C["amber"])
    rect(app, 0, 0, 63, 3, C["amber"])
    rect(app, 0, 60, 63, 63, C["amber"])
    rect(app, 0, 0, 3, 63, C["amber"])
    rect(app, 60, 0, 63, 63, C["amber"])
    mini = draw_person_frame("adult", 2).resize((32, 32), Image.NEAREST)
    app.alpha_composite(mini, (16, 18))
    save_png(app, os.path.join(SPRITES_DIR, "icon_app.png"))
    save_png(app.resize((192, 192), Image.NEAREST), os.path.join(SPRITES_DIR, "icon_app_192.png"))


# =============================================================================
# 3. SIX SEAMLESS PARALLAX BACKGROUNDS (640 x 200, sky / mid / ground)
# =============================================================================

def draw_tree_wrap(img: Image.Image, cx: int, ground_y: int, trunk_h: int, r: int, leaf_dark: tuple, leaf_hi: tuple) -> None:
    rect_wrap(img, cx - 2, ground_y - trunk_h, cx + 2, ground_y, C["dark_brown"])
    circle_wrap(img, cx, ground_y - trunk_h - r + 2, r, leaf_dark)
    circle_wrap(img, cx - r // 2, ground_y - trunk_h - r // 2 + 2, max(4, r - 4), leaf_dark)
    circle_wrap(img, cx + r // 2, ground_y - trunk_h - r // 2 + 2, max(4, r - 4), leaf_dark)
    circle_wrap(img, cx - 2, ground_y - trunk_h - r - 1, max(3, r - 5), leaf_hi)


def draw_building_wrap(
    img: Image.Image, x: int, w: int, top_y: int, bottom_y: int,
    wall: tuple, shade: tuple, win_off: tuple, win_on: tuple,
    rng: random.Random, lit_chance: float, roof_trim: tuple | None = None,
) -> None:
    rect_wrap(img, x, top_y, x + w - 1, bottom_y, wall)
    rect_wrap(img, x + w - 6, top_y, x + w - 1, bottom_y, shade)
    if roof_trim:
        rect_wrap(img, x - 1, top_y, x + w, top_y + 2, roof_trim)
    wy = top_y + 8
    while wy < bottom_y - 12:
        wx = x + 6
        while wx < x + w - 10:
            rect_wrap(img, wx, wy, wx + 4, wy + 6, win_on if rng.random() < lit_chance else win_off)
            wx += 10
        wy += 13


def draw_lamp_wrap(img: Image.Image, x: int, ground_y: int, height: int, glow_col: tuple, core_col: tuple) -> None:
    top_y = ground_y - height
    rect_wrap(img, x, top_y, x + 1, ground_y, C["night"])
    rect_wrap(img, x - 4, top_y, x + 1, top_y + 1, C["night"])
    circle_wrap(img, x - 4, top_y + 5, 16, glow_col, dither_prob=0.22)
    circle_wrap(img, x - 4, top_y + 5, 8, glow_col, dither_prob=0.45)
    rect_wrap(img, x - 5, top_y + 2, x - 2, top_y + 4, core_col)


def generate_bg_nursery() -> None:
    """Warm nursery room: sunlit morning window, crib, shelf, curtains, rug, toy blocks."""
    sky = Image.new("RGBA", (W, H), C["brick"])
    # Subtle warm wallpaper stripes
    draw_dither_band(sky, 0, 166, [(0.0, C["brick"]), (0.65, C["ochre"]), (1.0, C["skin"])])
    for x in range(0, W, 24):
        rect_wrap(sky, x, 0, x + 3, 166, C["brick"])
    # Baseboard & wall trim
    rect_wrap(sky, 0, 160, W - 1, 168, C["dark_brown"])
    rect_wrap(sky, 0, 160, W - 1, 161, C["amber"])
    rect_wrap(sky, 0, 169, W - 1, H - 1, C["dark_brown"])

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    # Two morning windows with warm curtains
    for wx in (110, 420):
        rect_wrap(mid, wx - 4, 42, wx + 86, 118, C["dark_brown"])
        rect_wrap(mid, wx, 46, wx + 82, 114, C["steel"])
        draw_dither_band(mid, 46, 114, [(0.0, C["cyan"]), (0.65, C["white"]), (1.0, C["yellow"])])
        # Clip outside sky back to room frame x bounds
        rect_wrap(mid, 0, 46, wx - 5, 114, TRANSPARENT) if wx == 110 else None
    # Draw windows cleanly without overriding wallpaper
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    for wx in (110, 420):
        rect_wrap(mid, wx - 4, 42, wx + 86, 118, C["dark_brown"])
        for y in range(46, 115):
            col = C["yellow"] if y > 96 else (C["white"] if y > 68 else C["cyan"])
            for x in range(wx, wx + 83):
                if (y <= 96 and y > 68) and (BAYER4[y % 4][x % 4] < 6):
                    mid.putpixel((x % W, y), C["cyan"])
                else:
                    mid.putpixel((x % W, y), col)
        # Window mullion cross
        rect_wrap(mid, wx + 40, 46, wx + 42, 114, C["dark_brown"])
        rect_wrap(mid, wx, 78, wx + 82, 80, C["dark_brown"])
        # Side curtains
        rect_wrap(mid, wx - 8, 40, wx + 8, 124, C["white"])
        rect_wrap(mid, wx - 8, 40, wx - 2, 124, C["steel"])
        rect_wrap(mid, wx + 74, 40, wx + 90, 124, C["white"])
        rect_wrap(mid, wx + 84, 40, wx + 90, 124, C["steel"])
        # Soft morning light shaft on wall
        for s in range(0, 44):
            y = 119 + s
            if y < 168:
                for x in range(wx + s // 2, wx + 82 + s // 2):
                    if (BAYER4[y % 4][x % 4] < 3):
                        mid.putpixel((x % W, y), C["yellow"])

    # Wooden shelf with toys / books
    for sx in (260, 560):
        rect_wrap(mid, sx, 86, sx + 74, 90, C["dark_brown"])
        rect_wrap(mid, sx + 2, 68, sx + 10, 85, C["cyan"])
        rect_wrap(mid, sx + 12, 72, sx + 20, 85, C["red"])
        rect_wrap(mid, sx + 22, 70, sx + 28, 85, C["green"])
        # Small plush silhouette
        rect_wrap(mid, sx + 48, 72, sx + 60, 85, C["amber"])
        rect_wrap(mid, sx + 50, 64, sx + 58, 72, C["amber"])
        mid.putpixel((sx + 52, 67), C["night"])
        mid.putpixel((sx + 56, 67), C["night"])

    # Wooden crib at x=250..340
    for cx in (228, 540):
        rect_wrap(mid, cx, 114, cx + 84, 118, C["skin"])
        rect_wrap(mid, cx, 114, cx + 4, 170, C["dark_brown"])
        rect_wrap(mid, cx + 80, 114, cx + 84, 170, C["dark_brown"])
        rect_wrap(mid, cx + 4, 146, cx + 80, 158, C["white"])
        rect_wrap(mid, cx + 4, 156, cx + 80, 162, C["cyan"])
        for bx in range(cx + 12, cx + 78, 10):
            rect_wrap(mid, bx, 118, bx + 2, 156, C["ochre"])
        rect_wrap(mid, cx, 158, cx + 84, 164, C["dark_brown"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 199, C["ochre"])
    rect_wrap(grd, 0, 168, W - 1, 171, C["skin"])
    # Wooden floorboards
    for y in (176, 184, 192):
        rect_wrap(grd, 0, y, W - 1, y, C["dark_brown"])
    for x in range(0, W, 64):
        rect_wrap(grd, x, 169, x, 176, C["dark_brown"])
        rect_wrap(grd, x + 32, 176, x + 32, 184, C["dark_brown"])
        rect_wrap(grd, x + 16, 184, x + 16, 192, C["dark_brown"])
    # Cozy woven rug
    for rx in (86, 386):
        rect_wrap(grd, rx, 178, rx + 120, 194, C["blue_grey"])
        rect_wrap(grd, rx + 6, 180, rx + 114, 192, C["slate"])
        rect_wrap(grd, rx + 12, 183, rx + 108, 189, C["amber"])
        rect_wrap(grd, rx + 18, 185, rx + 102, 187, C["white"])
    # Toy blocks
    for bx, col in ((204, C["red"]), (216, C["yellow"]), (210, C["cyan"]), (492, C["green"])):
        rect_wrap(grd, bx, 166, bx + 10, 176, C["night"])
        rect_wrap(grd, bx + 1, 167, bx + 9, 175, col)

    save_png(sky, os.path.join(BG_DIR, "bg_nursery_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_nursery_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_nursery_ground.png"))


def generate_bg_schoolyard() -> None:
    """Dawn schoolyard: panel apartments, low brick school, courtyard trees, swing set, fence."""
    rng = random.Random(101)
    sky = Image.new("RGBA", (W, H), C["slate"])
    draw_dither_band(
        sky, 0, 155,
        [(0.0, C["blue_grey"]), (0.45, C["cold_grey"]), (0.76, C["ochre"]), (0.95, C["skin"]), (1.0, C["amber"])],
    )
    draw_dither_band(sky, 156, H - 1, [(0.0, C["ochre"]), (1.0, C["slate"])])
    circle_wrap(sky, 470, 128, 22, C["amber"])
    circle_wrap(sky, 470, 128, 15, C["yellow"])
    for cx, cy, cw in ((80, 40, 48), (255, 58, 56), (555, 34, 48)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 5, C["white"])
        rect_wrap(sky, cx + 8, cy - 4, cx + cw - 12, cy, C["white"])
        rect_wrap(sky, cx + 4, cy + 4, cx + cw - 4, cy + 6, C["skin"])

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    # Panel apartments on flanks
    draw_building_wrap(mid, 8, 86, 56, 174, C["slate"], C["night"], C["blue_grey"], C["yellow"], rng, 0.28, C["cold_grey"])
    draw_building_wrap(mid, 504, 96, 52, 174, C["slate"], C["night"], C["blue_grey"], C["yellow"], rng, 0.25, C["cold_grey"])
    # Low wide brick school building in center
    draw_building_wrap(mid, 180, 176, 98, 174, C["brick"], C["dark_brown"], C["blue_grey"], C["yellow"], rng, 0.45, C["ochre"])
    rect_wrap(mid, 250, 134, 286, 174, C["dark_brown"])
    rect_wrap(mid, 256, 144, 280, 174, C["ochre"])
    # School flag pole
    rect_wrap(mid, 268, 72, 269, 98, C["night"])
    rect_wrap(mid, 270, 74, 282, 81, C["amber"])
    # Yard trees
    for tx, th, tr in ((128, 18, 15), (392, 20, 16), (456, 14, 12), (612, 18, 13)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_green"], C["green"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    # Low schoolyard metal fence
    rect_wrap(grd, 0, 158, W - 1, 160, C["slate"])
    for fx in range(0, W, 12):
        rect_wrap(grd, fx, 154, fx + 1, 172, C["blue_grey"])
    # Grass strip & yard asphalt
    rect_wrap(grd, 0, 168, W - 1, 173, C["dark_green"])
    rect_wrap(grd, 0, 173, W - 1, 175, C["steel"])
    rect_wrap(grd, 0, 175, W - 1, 199, C["cold_grey"])
    rect_wrap(grd, 0, 183, W - 1, 199, C["blue_grey"])
    for x in range(0, W, 36):
        rect_wrap(grd, x, 175, x + 1, 181, C["slate"])
    # Swing set silhouette at x=395
    sx = 382
    rect_wrap(grd, sx, 118, sx + 56, 121, C["dark_brown"])
    for px in (sx, sx + 54):
        for s in range(0, 56):
            grd.putpixel(((px - s // 6) % W, 118 + s), C["night"])
            grd.putpixel(((px + s // 6) % W, 118 + s), C["night"])
    for rope_x in (sx + 14, sx + 26, sx + 36, sx + 48):
        rect_wrap(grd, rope_x, 121, rope_x, 152, C["steel"])
    rect_wrap(grd, sx + 12, 152, sx + 28, 154, C["amber"])
    rect_wrap(grd, sx + 34, 150, sx + 50, 152, C["amber"])
    for lx in (74, 290, 566):
        draw_lamp_wrap(grd, lx, 174, 56, C["amber"], C["yellow"])

    save_png(sky, os.path.join(BG_DIR, "bg_schoolyard_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_schoolyard_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_schoolyard_ground.png"))


def generate_bg_city_day() -> None:
    rng = random.Random(202)
    sky = Image.new("RGBA", (W, H), C["cold_grey"])
    draw_dither_band(sky, 0, 155, [(0.0, C["blue_grey"]), (0.35, C["cold_grey"]), (0.75, C["steel"]), (1.0, C["white"])])
    rect_wrap(sky, 0, 156, W - 1, 199, C["steel"])
    for cx, cy, cw in ((40, 28, 62), (195, 44, 78), (380, 24, 66), (520, 52, 58)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 8, C["white"])
        rect_wrap(sky, cx + 10, cy - 6, cx + cw - 14, cy, C["white"])
        rect_wrap(sky, cx + 4, cy + 7, cx + cw - 4, cy + 9, C["steel"])

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    draw_building_wrap(mid, 14, 78, 40, 174, C["blue_grey"], C["slate"], C["cold_grey"], C["cyan"], rng, 0.22, C["steel"])
    draw_building_wrap(mid, 196, 86, 30, 174, C["slate"], C["night"], C["blue_grey"], C["white"], rng, 0.30, C["steel"])
    draw_building_wrap(mid, 412, 92, 48, 174, C["blue_grey"], C["slate"], C["cold_grey"], C["white"], rng, 0.18, C["steel"])
    draw_building_wrap(mid, 104, 80, 96, 174, C["brick"], C["dark_brown"], C["slate"], C["yellow"], rng, 0.20, C["dark_brown"])
    draw_building_wrap(mid, 294, 106, 88, 174, C["brick"], C["dark_brown"], C["slate"], C["amber"], rng, 0.24, C["ochre"])
    draw_building_wrap(mid, 518, 96, 86, 174, C["ochre"], C["brick"], C["slate"], C["white"], rng, 0.20, C["dark_brown"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 170, W - 1, 174, C["steel"])
    rect_wrap(grd, 0, 175, W - 1, 199, C["slate"])
    for x in range(0, W, 40):
        rect_wrap(grd, x, 187, x + 20, 188, C["white"])
    poles = [80, 240, 400, 560]
    for px in poles:
        rect_wrap(grd, px, 64, px + 3, 172, C["dark_brown"])
        rect_wrap(grd, px - 8, 70, px + 11, 72, C["dark_brown"])
    for i in range(len(poles)):
        x0 = poles[i]
        x1 = poles[(i + 1) % len(poles)]
        if x1 < x0:
            x1 += W
        span = x1 - x0
        for step in range(span):
            sag = int(math.sin((step / span) * math.pi) * 14)
            grd.putpixel(((x0 + step) % W, 72 + sag), C["night"])
            grd.putpixel(((x0 + step) % W, 80 + sag), C["night"])
    rect_wrap(grd, 300, 128, 356, 132, C["night"])
    rect_wrap(grd, 302, 130, 354, 131, C["amber"])
    rect_wrap(grd, 304, 133, 306, 171, C["night"])
    rect_wrap(grd, 350, 133, 352, 171, C["night"])
    rect_wrap(grd, 307, 134, 349, 162, C["cyan"])
    rect_wrap(grd, 314, 134, 319, 162, C["white"])
    rect_wrap(grd, 309, 158, 347, 161, C["dark_brown"])
    rect_wrap(grd, 366, 118, 367, 171, C["night"])
    rect_wrap(grd, 362, 114, 371, 123, C["amber"])
    rect_wrap(grd, 364, 116, 369, 121, C["white"])

    save_png(sky, os.path.join(BG_DIR, "bg_city_day_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_city_day_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_city_day_ground.png"))


def generate_bg_home_evening() -> None:
    rng = random.Random(303)
    sky = Image.new("RGBA", (W, H), C["slate"])
    draw_dither_band(
        sky, 0, 152,
        [(0.0, C["night"]), (0.32, C["slate"]), (0.62, C["blue_grey"]), (0.84, C["brick"]), (1.0, C["ochre"])],
    )
    draw_dither_band(sky, 153, H - 1, [(0.0, C["brick"]), (1.0, C["night"])])
    circle_wrap(sky, 540, 38, 10, C["yellow"])
    circle_wrap(sky, 544, 35, 9, C["night"])
    for sx, sy in ((45, 22), (118, 48), (210, 18), (334, 35), (420, 20), (490, 62), (610, 28)):
        sky.putpixel((sx, sy), C["white"])

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    for hx, hw, hy in ((16, 98, 76), (164, 88, 66), (310, 108, 74), (470, 96, 70)):
        draw_building_wrap(mid, hx, hw, hy, 174, C["brick"], C["dark_brown"], C["slate"], C["yellow"], rng, 0.58, C["dark_brown"])
        rect_wrap(mid, hx + 14, hy - 14, hx + 22, hy, C["dark_brown"])
    for tx, th, tr in ((132, 22, 18), (274, 18, 16), (438, 22, 20), (598, 20, 18)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_green"], C["green"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 173, C["dark_green"])
    rect_wrap(grd, 0, 174, W - 1, 199, C["dark_brown"])
    rect_wrap(grd, 0, 174, W - 1, 177, C["ochre"])
    for x in range(0, W, 16):
        rect_wrap(grd, x + 2, 180, x + 12, 184, C["brick"])
        rect_wrap(grd, x + 8, 188, x + 18, 193, C["brick"])
    for bx in (150, 480):
        rect_wrap(grd, bx, 152, bx + 44, 155, C["ochre"])
        rect_wrap(grd, bx, 157, bx + 44, 160, C["ochre"])
        rect_wrap(grd, bx - 2, 162, bx + 46, 165, C["skin"])
        rect_wrap(grd, bx + 4, 151, bx + 6, 173, C["night"])
        rect_wrap(grd, bx + 38, 151, bx + 40, 173, C["night"])
    for lx in (96, 290, 444, 594):
        draw_lamp_wrap(grd, lx, 174, 60, C["amber"], C["yellow"])

    save_png(sky, os.path.join(BG_DIR, "bg_home_evening_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_home_evening_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_home_evening_ground.png"))


def generate_bg_crisis_night() -> None:
    rng = random.Random(404)
    sky = Image.new("RGBA", (W, H), C["night"])
    draw_dither_band(sky, 0, 165, [(0.0, C["night"]), (0.55, C["slate"]), (0.88, C["blue_grey"]), (1.0, C["slate"])])
    for _ in range(180):
        rx, ry, ln = rng.randrange(0, W), rng.randrange(0, 175), rng.randint(5, 11)
        col = C["cold_grey"] if rng.random() < 0.72 else C["cyan"]
        for s in range(ln):
            sky.putpixel(((rx - s // 2) % W, (ry + s) % H), col)

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    draw_building_wrap(mid, 18, 108, 72, 174, C["night"], C["slate"], C["slate"], C["cyan"], rng, 0.14, C["blue_grey"])
    rect_wrap(mid, 44, 92, 92, 97, C["red"])
    rect_wrap(mid, 48, 94, 88, 95, C["white"])
    rect_wrap(mid, 0, 118, W - 1, 124, C["slate"])
    for x in range(132, W, 64):
        rect_wrap(mid, x, 80, x + 5, 174, C["night"])
        rect_wrap(mid, x + 6, 86, x + 10, 120, C["slate"])
        for i in range(0, 56):
            y_up = 118 - int(i * 0.58)
            mid.putpixel(((x + 5 + i) % W, y_up), C["blue_grey"])
            mid.putpixel(((x + 5 + i) % W, y_up + 1), C["blue_grey"])
    rect_wrap(mid, 430, 82, 486, 102, C["night"])
    rect_wrap(mid, 432, 84, 484, 100, C["blue_grey"])
    rect_wrap(mid, 436, 89, 480, 91, C["cyan"])
    rect_wrap(mid, 444, 94, 472, 96, C["red"])
    rect_wrap(mid, 210, 102, 338, 118, C["night"])
    rect_wrap(mid, 212, 104, 336, 116, C["slate"])
    rect_wrap(mid, 212, 104, 336, 106, C["blue_grey"])
    for wx in range(218, 330, 14):
        rect_wrap(mid, wx, 108, wx + 8, 113, C["yellow"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 146, W - 1, 148, C["blue_grey"])
    rect_wrap(grd, 0, 160, W - 1, 162, C["blue_grey"])
    for x in range(0, W, 20):
        rect_wrap(grd, x, 148, x + 1, 172, C["slate"])
    rect_wrap(grd, 0, 172, W - 1, 199, C["night"])
    rect_wrap(grd, 0, 173, W - 1, 176, C["slate"])
    for px, pw, col in ((46, 52, C["red"]), (178, 38, C["cyan"]), (432, 56, C["cyan"]), (560, 42, C["amber"])):
        rect_wrap(grd, px, 180, px + pw, 181, col)
        rect_wrap(grd, px + 8, 185, px + pw - 10, 186, col)
        rect_wrap(grd, px + 14, 190, px + pw - 18, 190, C["blue_grey"])
    for lx in (116, 368, 568):
        draw_lamp_wrap(grd, lx, 173, 58, C["cyan"], C["white"])

    save_png(sky, os.path.join(BG_DIR, "bg_crisis_night_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_crisis_night_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_crisis_night_ground.png"))


def generate_bg_finale_sunset() -> None:
    sky = Image.new("RGBA", (W, H), C["amber"])
    draw_dither_band(
        sky, 0, 158,
        [(0.0, C["slate"]), (0.26, C["blue_grey"]), (0.50, C["brick"]), (0.74, C["ochre"]), (0.92, C["amber"]), (1.0, C["yellow"])],
    )
    draw_dither_band(sky, 159, H - 1, [(0.0, C["amber"]), (1.0, C["dark_brown"])])
    circle_wrap(sky, 320, 134, 34, C["amber"])
    circle_wrap(sky, 320, 134, 24, C["yellow"])
    for cx, cy, cw in ((64, 34, 80), (206, 54, 72), (410, 40, 86), (540, 62, 60)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 4, C["amber"])
        rect_wrap(sky, cx + 10, cy - 3, cx + cw - 12, cy, C["skin"])

    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    for x in range(W):
        hill_h = 152 + int(math.sin(x / W * math.pi * 4.0) * 9 + math.cos(x / W * math.pi * 2.0) * 5)
        rect_wrap(mid, x, hill_h, x, 174, C["dark_brown"])
    for tx, th, tr in ((54, 30, 22), (144, 24, 18), (222, 18, 13), (420, 20, 15), (506, 28, 22), (598, 24, 18)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_brown"], C["dark_green"])

    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 173, C["dark_green"])
    rect_wrap(grd, 0, 174, W - 1, 199, C["ochre"])
    rect_wrap(grd, 0, 174, W - 1, 177, C["amber"])
    for sx in (40, 150, 380, 500):
        for dy in range(0, 24):
            shift = dy * 2
            rect_wrap(grd, sx + shift, 175 + dy, sx + 14 + shift, 175 + dy, C["dark_brown"])
    rect_wrap(grd, 286, 152, 354, 155, C["dark_brown"])
    rect_wrap(grd, 286, 157, 354, 160, C["brick"])
    rect_wrap(grd, 284, 162, 356, 165, C["dark_brown"])
    rect_wrap(grd, 292, 151, 295, 173, C["night"])
    rect_wrap(grd, 345, 151, 348, 173, C["night"])

    save_png(sky, os.path.join(BG_DIR, "bg_finale_sunset_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_finale_sunset_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_finale_sunset_ground.png"))


# =============================================================================
# 4. FONT SETUP (Native bitmap Cyrillic Unifont, AA disabled)
# =============================================================================

def setup_font() -> None:
    src = "/usr/share/fonts/opentype/unifont/unifont.otf"
    dst = os.path.join(FONTS_DIR, "pixel_cyrillic.otf")
    if not os.path.exists(src):
        raise FileNotFoundError(f"Expected Cyrillic pixel font not found: {src}")
    if not os.path.exists(dst):
        shutil.copy2(src, dst)


# =============================================================================
# 5. AUDIO SFX GENERATION (22050 Hz, 16-bit mono PCM WAV)
# =============================================================================

SAMPLE_RATE = 22050


def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-0.95, min(0.95, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def generate_audio() -> None:
    rng = random.Random(777)

    # sfx_click.wav (~60 ms)
    n = int(SAMPLE_RATE * 0.06)
    write_wav(
        os.path.join(AUDIO_DIR, "sfx_click.wav"),
        [0.5 * math.exp(-(i / SAMPLE_RATE) * 68.0) * (1.0 - math.exp(-(i / SAMPLE_RATE) * 900.0))
         * math.sin(2.0 * math.pi * (540.0 - 180.0 * (i / n)) * (i / SAMPLE_RATE))
         for i in range(n)],
    )

    # sfx_step.wav (~90 ms)
    n = int(SAMPLE_RATE * 0.09)
    step, lp = [], 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 40.0) * math.sin(math.pi * min(1.0, t / 0.015)) if t < 0.015 else math.exp(-t * 36.0)
        raw = (rng.random() * 2.0 - 1.0) * 0.4 + math.sin(2.0 * math.pi * 105.0 * t) * 0.5
        lp = lp * 0.72 + raw * 0.28
        step.append(0.55 * env * lp)
    write_wav(os.path.join(AUDIO_DIR, "sfx_step.wav"), step)

    # sfx_stat_info.wav (~110 ms gentle cyan ping)
    n = int(SAMPLE_RATE * 0.11)
    write_wav(
        os.path.join(AUDIO_DIR, "sfx_stat_info.wav"),
        [0.28 * math.exp(-(i / SAMPLE_RATE) * 28.0) * min(1.0, (i / SAMPLE_RATE) / 0.012)
         * (math.sin(2.0 * math.pi * 660.0 * (i / SAMPLE_RATE)) + 0.2 * math.sin(2.0 * math.pi * 990.0 * (i / SAMPLE_RATE)))
         for i in range(n)],
    )

    # sfx_week_tick.wav (~45 ms soft clock tick)
    n = int(SAMPLE_RATE * 0.045)
    write_wav(
        os.path.join(AUDIO_DIR, "sfx_week_tick.wav"),
        [0.24 * math.exp(-(i / SAMPLE_RATE) * 110.0) * math.sin(2.0 * math.pi * 920.0 * (i / SAMPLE_RATE))
         for i in range(n)],
    )

    # sfx_stage_up.wav (~450 ms calm ascending motif C4-E4-G4)
    n = int(SAMPLE_RATE * 0.45)
    stage_up = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for idx, freq in enumerate((261.63, 329.63, 392.00)):
            delay = idx * 0.09
            if t >= delay:
                td = t - delay
                env = math.exp(-td * 6.5) * min(1.0, td / 0.02)
                val += 0.25 * env * (math.sin(2.0 * math.pi * freq * td) + 0.14 * math.sin(2.0 * math.pi * freq * 2.0 * td))
        stage_up.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_stage_up.wav"), stage_up)

    # sfx_ending_good.wav (~900 ms)
    n = int(SAMPLE_RATE * 0.90)
    good = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for idx, f in enumerate((174.61, 220.00, 261.63, 329.63)):
            delay = idx * 0.045
            if t >= delay:
                td = t - delay
                env = math.exp(-td * 2.8) * min(1.0, td / 0.03)
                val += 0.19 * env * (math.sin(2.0 * math.pi * f * td) + 0.12 * math.sin(2.0 * math.pi * f * 2.0 * td))
        good.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_ending_good.wav"), good)

    # sfx_ending_bad.wav (~900 ms)
    n = int(SAMPLE_RATE * 0.90)
    bad = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for idx, f in enumerate((146.83, 174.61, 207.65)):
            delay = idx * 0.06
            if t >= delay:
                td = t - delay
                env = math.exp(-td * 2.6) * min(1.0, td / 0.04)
                val += 0.24 * env * (math.sin(2.0 * math.pi * f * td) + 0.1 * math.sin(2.0 * math.pi * f * 2.0 * td))
        bad.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_ending_bad.wav"), bad)


def generate_crisis_sfx() -> None:
    """Generate sfx_crisis_hit.wav: ~0.55s sub-bass impact drop (110->36 Hz) + dissonant metallic hit."""
    rng = random.Random(1501)
    dur = 0.55
    n = int(SAMPLE_RATE * dur)
    samples: list[float] = []
    phase = 0.0
    lp_noise = 0.0
    partials = (233.08, 311.13, 466.16, 619.20, 882.40)
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        # Phase-integrated pitch drop from 110 Hz down to 36 Hz
        freq = 36.0 + 74.0 * math.exp(-t * 7.5)
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        attack = min(1.0, t / 0.005)
        sub_env = math.exp(-t * 4.4) * attack
        sub = 0.72 * sub_env * math.sin(phase)
        # Dissonant metallic ring with quick decay
        metal_env = math.exp(-t * 10.5) * attack
        metal = 0.0
        for idx, pf in enumerate(partials):
            metal += (0.11 / (idx * 0.5 + 1.0)) * math.sin(2.0 * math.pi * pf * t + idx * 0.7)
        metal *= metal_env
        # Brief low-passed transient crunch
        raw = rng.random() * 2.0 - 1.0
        lp_noise = lp_noise * 0.68 + raw * 0.32
        noise = lp_noise * 0.30 * math.exp(-t * 28.0) * attack
        tail_fade = 1.0 if u < 0.90 else (1.0 - u) / 0.10
        samples.append((sub + metal + noise) * tail_fade)
    write_wav(os.path.join(SFX_SUBDIR, "sfx_crisis_hit.wav"), samples)


def generate_ambient_music() -> None:
    """Generate music_ambient.wav: 6.0s seamless looping warm minor pad for Music bus LPF/Reverb."""
    dur = 6.0
    n = int(SAMPLE_RATE * dur)
    # Frequencies snapped to exact integer cycles per 6.0s for a click-free seamless loop.
    # A minor add9 / sus warmth spanning 110 Hz - 1320 Hz so bus LPF sweeps clearly color it.
    voices = [
        (110.0, 0.22, 0.0, 1.0, 0.0),          # A2 (660 cycles)
        (165.0, 0.15, 0.8, 2.0, 0.3),          # E3 (990 cycles)
        (196.0, 0.10, 1.7, 1.0, 1.1),          # G3 (1176 cycles)
        (220.0, 0.13, 2.2, 2.0, 2.0),          # A3 (1320 cycles)
        (261.0, 0.11, 0.5, 3.0, 0.6),          # C4 (1566 cycles)
        (247.0, 0.07, 3.1, 1.0, 2.4),          # B3 (1482 cycles)
        (330.0, 0.08, 1.4, 2.0, 1.5),          # E4 (1980 cycles)
    ]
    samples: list[float] = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for freq, amp, ph, lfo_cycles, lfo_ph in voices:
            lfo = 0.72 + 0.28 * math.sin(2.0 * math.pi * (lfo_cycles / dur) * t + lfo_ph)
            w = math.sin(2.0 * math.pi * freq * t + ph)
            w += 0.22 * math.sin(2.0 * math.pi * (freq * 2.0) * t + ph * 0.5)
            w += 0.09 * math.sin(2.0 * math.pi * (freq * 3.0) * t + ph * 0.25)
            val += amp * lfo * w
        # Subtle slow master breath (1 exact cycle over loop duration)
        breath = 0.86 + 0.14 * math.sin(2.0 * math.pi * (1.0 / dur) * t)
        samples.append(val * breath * 0.52)
    write_wav(os.path.join(AUDIO_DIR, "music_ambient.wav"), samples)


# =============================================================================
# 6. CONTACT SHEET PREVIEW
# =============================================================================

def _ellipse_fill(img: Image.Image, cx: float, cy: float, rx: float, ry: float, color: tuple[int, int, int, int]) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, int(cy - ry - 1)), min(h, int(cy + ry + 2))):
        for x in range(max(0, int(cx - rx - 1)), min(w, int(cx + rx + 2))):
            dx = (x - cx) / max(0.5, rx)
            dy = (y - cy) / max(0.5, ry)
            if dx * dx + dy * dy <= 1.0:
                px[x, y] = color


def _outline_avatar(img: Image.Image, outline_color: tuple[int, int, int, int]) -> None:
    px = img.load()
    w, h = img.size
    to_outline = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] != 0:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 255:
                    to_outline.append((x, y))
                    break
    for x, y in to_outline:
        px[x, y] = outline_color


def generate_avatars() -> None:
    """Generate 15 crisp 64x64 palette-locked pixel-art portraits (5 stages x 3 BMI builds)."""
    stages = ["infant", "child", "teen", "adult", "elder"]
    builds = {
        "thin": {"rx_off": -2.5, "sh_off": -4, "neck_off": -1, "cheek_shadow": True},
        "normal": {"rx_off": 0.0, "sh_off": 0, "neck_off": 0, "cheek_shadow": False},
        "heavy": {"rx_off": 3.5, "sh_off": 5, "neck_off": 2, "cheek_shadow": False},
    }
    stage_cfg = {
        "infant": {
            "bg": C["dark_brown"], "bg2": C["brick"], "shirt": C["white"], "trim": C["amber"],
            "hair": C["ochre"], "hair_hi": C["skin"], "head_rx": 13.0, "head_ry": 12.5, "head_cy": 33.0,
            "sh_w": 16, "sh_top": 47, "neck_h": 2,
        },
        "child": {
            "bg": C["blue_grey"], "bg2": C["slate"], "shirt": C["green"], "trim": C["dark_green"],
            "hair": C["dark_brown"], "hair_hi": C["ochre"], "head_rx": 12.0, "head_ry": 12.5, "head_cy": 31.0,
            "sh_w": 18, "sh_top": 46, "neck_h": 3,
        },
        "teen": {
            "bg": C["blue_grey"], "bg2": C["cold_grey"], "shirt": C["cyan"], "trim": C["blue_grey"],
            "hair": C["dark_brown"], "hair_hi": C["brick"], "head_rx": 11.5, "head_ry": 13.0, "head_cy": 29.0,
            "sh_w": 20, "sh_top": 45, "neck_h": 4,
        },
        "adult": {
            "bg": C["slate"], "bg2": C["night"], "shirt": C["ochre"], "trim": C["brick"],
            "hair": C["dark_brown"], "hair_hi": C["cold_grey"], "head_rx": 11.5, "head_ry": 13.5, "head_cy": 28.0,
            "sh_w": 23, "sh_top": 45, "neck_h": 5,
        },
        "elder": {
            "bg": C["brick"], "bg2": C["dark_brown"], "shirt": C["brick"], "trim": C["white"],
            "hair": C["white"], "hair_hi": C["steel"], "head_rx": 11.5, "head_ry": 13.5, "head_cy": 30.0,
            "sh_w": 21, "sh_top": 46, "neck_h": 4,
        },
    }

    for st in stages:
        sc = stage_cfg[st]
        for bname, bc in builds.items():
            img = Image.new("RGBA", (64, 64), sc["bg"])
            # Subtle pixel backdrop stripe
            rect(img, 0, 44, 63, 63, sc["bg2"])
            rect(img, 2, 2, 61, 3, sc["bg2"])
            # Portrait layer so outline hugs only silhouette
            fg = Image.new("RGBA", (64, 64), TRANSPARENT)
            cx = 32
            rx = sc["head_rx"] + bc["rx_off"]
            ry = sc["head_ry"]
            cy = sc["head_cy"]
            sh_w = sc["sh_w"] + bc["sh_off"]
            sh_top = sc["sh_top"]
            neck_half = max(3, 5 + bc["neck_off"])

            # Shoulders & torso
            _ellipse_fill(fg, cx, sh_top + 11, sh_w, 16, sc["shirt"])
            rect(fg, cx - sh_w + 1, sh_top + 12, cx + sh_w - 1, 63, sc["shirt"])
            # Collar / swaddle trim
            if st == "infant":
                _ellipse_fill(fg, cx, sh_top + 4, sh_w - 1, 7, C["white"])
                rect(fg, cx - sh_w + 3, sh_top + 6, cx + sh_w - 3, sh_top + 8, sc["trim"])
            else:
                rect(fg, cx - neck_half - 2, sh_top, cx + neck_half + 2, sh_top + 5, sc["trim"])
                rect(fg, cx - 2, sh_top + 6, cx + 2, 63, sc["trim"])

            # Neck
            rect(fg, cx - neck_half, int(cy + ry - 2), cx + neck_half, sh_top + 2, C["ochre"])
            rect(fg, cx - neck_half + 1, int(cy + ry - 2), cx + neck_half - 2, sh_top, C["skin"])

            # Ears
            ear_x = int(rx)
            _ellipse_fill(fg, cx - ear_x, cy + 1, 2.5, 3.5, C["ochre"])
            _ellipse_fill(fg, cx + ear_x, cy + 1, 2.5, 3.5, C["ochre"])

            # Head shape
            _ellipse_fill(fg, cx, cy, rx, ry, C["skin"])
            # Chin/jaw shade on right & bottom for pixel depth
            _ellipse_fill(fg, cx + 1, cy + ry - 3, rx * 0.72, 3.5, C["ochre"])
            if bname == "heavy":
                # Fuller double-chin / rounder cheeks
                _ellipse_fill(fg, cx, cy + ry - 1, rx * 0.65, 3.8, C["ochre"])
                _ellipse_fill(fg, cx - rx + 3.5, cy + 4, 3.0, 2.5, C["brick"])
                _ellipse_fill(fg, cx + rx - 3.5, cy + 4, 3.0, 2.5, C["brick"])
            elif bc["cheek_shadow"]:
                # Hollowed cheeks for underweight look
                rect(fg, int(cx - rx + 2), int(cy + 3), int(cx - rx + 3), int(cy + 7), C["ochre"])
                rect(fg, int(cx + rx - 3), int(cy + 3), int(cx + rx - 2), int(cy + 7), C["ochre"])

            # Hair by stage
            if st == "infant":
                _ellipse_fill(fg, cx, cy - ry + 2, 4.5, 2.5, sc["hair"])
                rect(fg, cx - 1, int(cy - ry - 2), cx + 2, int(cy - ry), sc["hair"])
            elif st == "child":
                _ellipse_fill(fg, cx, cy - ry + 3, rx + 0.5, 6.2, sc["hair"])
                rect(fg, int(cx - rx + 1), int(cy - 8), int(cx + rx - 1), int(cy - 4), sc["hair"])
                rect(fg, cx - 6, int(cy - ry + 1), cx + 2, int(cy - ry + 2), sc["hair_hi"])
            elif st == "teen":
                _ellipse_fill(fg, cx, cy - ry + 3, rx + 1.0, 7.0, sc["hair"])
                # Diagonal bangs
                for i in range(6):
                    rect(fg, int(cx - rx + 2 + i * 2), int(cy - 6 + (i % 3)), int(cx - rx + 4 + i * 2), int(cy - 3 + (i % 2)), sc["hair"])
                rect(fg, cx - 5, int(cy - ry + 2), cx + 4, int(cy - ry + 3), sc["hair_hi"])
            elif st == "adult":
                _ellipse_fill(fg, cx, cy - ry + 2.5, rx + 0.5, 5.8, sc["hair"])
                rect(fg, int(cx - rx), int(cy - 6), int(cx - rx + 2), int(cy + 1), sc["hair"])
                rect(fg, int(cx + rx - 2), int(cy - 6), int(cx + rx), int(cy + 1), sc["hair"])
                # Slight temple greying hint
                rect(fg, int(cx - rx), int(cy - 3), int(cx - rx + 1), int(cy - 1), C["steel"])
                rect(fg, int(cx + rx - 1), int(cy - 3), int(cx + rx), int(cy - 1), C["steel"])
            else:
                # Elder grey hair + wrinkles
                _ellipse_fill(fg, cx, cy - ry + 3, rx + 0.5, 5.2, sc["hair"])
                rect(fg, int(cx - rx), int(cy - 5), int(cx - rx + 2), int(cy + 3), sc["hair_hi"])
                rect(fg, int(cx + rx - 2), int(cy - 5), int(cx + rx), int(cy + 3), sc["hair_hi"])
                rect(fg, cx - 6, int(cy - 5), cx + 6, int(cy - 5), C["ochre"])
                rect(fg, cx - 4, int(cy - 7), cx + 4, int(cy - 7), C["ochre"])

            # Eyes
            eye_y = int(cy + 0)
            eye_dx = 4 if st != "infant" else 5
            rect(fg, cx - eye_dx - 1, eye_y, cx - eye_dx + 1, eye_y + 2, C["night"])
            rect(fg, cx + eye_dx - 1, eye_y, cx + eye_dx + 1, eye_y + 2, C["night"])
            if st == "infant":
                fg.putpixel((cx - eye_dx - 1, eye_y), C["white"])
                fg.putpixel((cx + eye_dx - 1, eye_y), C["white"])

            # Eyebrows
            brow_col = sc["hair"] if st == "elder" else C["dark_brown"]
            if st != "infant":
                rect(fg, cx - eye_dx - 2, eye_y - 3, cx - eye_dx + 2, eye_y - 3, brow_col)
                rect(fg, cx + eye_dx - 2, eye_y - 3, cx + eye_dx + 2, eye_y - 3, brow_col)

            # Glasses for elder
            if st == "elder":
                for gx in (cx - eye_dx - 2, cx + eye_dx - 2):
                    rect(fg, gx, eye_y - 1, gx + 4, eye_y - 1, C["night"])
                    rect(fg, gx, eye_y + 3, gx + 4, eye_y + 3, C["night"])
                    rect(fg, gx, eye_y, gx, eye_y + 2, C["night"])
                    rect(fg, gx + 4, eye_y, gx + 4, eye_y + 2, C["night"])
                rect(fg, cx - 1, eye_y + 1, cx + 1, eye_y + 1, C["night"])

            # Nose
            rect(fg, cx, eye_y + 3, cx + 1, eye_y + 5, C["ochre"])

            # Mouth
            my = int(cy + 8)
            if st == "infant":
                rect(fg, cx - 2, my, cx + 2, my, C["brick"])
            elif st == "child":
                rect(fg, cx - 3, my, cx + 3, my, C["brick"])
                fg.putpixel((cx - 3, my - 1), C["brick"])
                fg.putpixel((cx + 3, my - 1), C["brick"])
            else:
                rect(fg, cx - 3, my, cx + 3, my, C["brick"])

            _outline_avatar(fg, C["night"])
            img.alpha_composite(fg)
            save_png(img, os.path.join(AVATARS_DIR, f"avatar_{st}_{bname}.png"))


def relic_from_grid(rows: list[str], legend: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    h = len(rows)
    assert h == 22 and all(len(r) == 22 for r in rows), f"Relic grid must be 22x22, got {[len(r) for r in rows]}"
    img = Image.new("RGBA", (24, 24), TRANSPARENT)
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch not in (".", " "):
                px[x + 1, y + 1] = legend[ch]
    return add_outline(img, C["night"])


def generate_relic_icons() -> None:
    """Generate 12 distinct crisp 24x24 palette-locked pixel-art relic icons with #181425 1px outlines."""
    lg = {
        "N": C["night"], "S": C["slate"], "B": C["blue_grey"], "C": C["cold_grey"],
        "L": C["steel"], "W": C["white"], "D": C["dark_brown"], "K": C["brick"],
        "O": C["ochre"], "P": C["skin"], "A": C["amber"], "Y": C["yellow"],
        "G": C["green"], "g": C["dark_green"], "R": C["red"], "Z": C["cyan"],
    }

    relics: dict[str, list[str]] = {
        # 1. Old faded polaroid/framed photograph
        "old_photo": [
            "......................",
            "......................",
            "..WWWWWWWWWWWWWWWWWW..",
            "..WLLLLLLLLLLLLLLLLW..",
            "..WLSSSSSSSSSSSSSSLW..",
            "..WLSZZLLLLLLYYPPSSL..",
            "..WLSZLLWWLLLYYPPSSL..",
            "..WLSPPPPPAAAYYPPSSL..",
            "..WLSPOOOOOAAOOOPSSL..",
            "..WLSOOODDDDOOOODSSL..",
            "..WLSKKDDDDDDOOODSSL..",
            "..WLSKKDDNDDKOOODSSL..",
            "..WLSKKDDDDDKDDKDSSL..",
            "..WLSKKKDDDDKKKKDSSL..",
            "..WLSSSSSSSSSSSSSSLW..",
            "..WLLLLLLLLLLLLLLLLW..",
            "..WWWWWWPWWWWWWWWWWW..",
            "..WWLLLLPPLLLLLLLLLW..",
            "..WWWWWWWWWWWWWWWWWW..",
            "...LLLLLLLLLLLLLLLL...",
            "......................",
            "......................",
        ],
        # 2. Scratched pocket watch with crown & cracked crystal
        "scratched_watch": [
            "......................",
            ".........AAAA.........",
            "........AO..OA........",
            ".........AAAA.........",
            "........OOAAOO........",
            "......LLLLWWLLLL......",
            "....LLWWWWWWLLLLLL....",
            "...LLWWBBBBBBBBWWLL...",
            "..LLWWBWWWWWWWCWWBLL..",
            "..LLWBBWWWNWWWWBWWLL..",
            "..LLWBBWWWNWWLWBWWLL..",
            "..LLWBBWWWNWLWWBWWLL..",
            "..LLWBBWWWNNWWWBWWLL..",
            "..LLWBBWWLWWNNWBWWLL..",
            "..LLWBBWLWWWWWWBWWLL..",
            "...LLWBBBBBBBBBBWLL...",
            "...LLLCCCCCCCCCCLLL...",
            "....LLLLCCCCCCLLLL....",
            "......LLLLLLLLLL......",
            "........BBBBBB........",
            "......................",
            "......................",
        ],
        # 3. Worn leather diary with brass clasp & yellow ribbon
        "worn_diary": [
            "......................",
            "....DDDDKKKKKKKKKK....",
            "...DDOODKKKKKKKKKKK...",
            "...DDOODKKKKKKKKKKW...",
            "...DDKKDKKOOOOOOOKWW..",
            "...DDOODKKOAAAAOOKWW..",
            "...DDKKDKKKKKKKKKKWW..",
            "...DDOODKKKKKKKKKKAA..",
            "...DDKKDKKKKKKKKKKYA..",
            "...DDOODKKKKKKKKKKAA..",
            "...DDKKDKKKKKKKKKKWW..",
            "...DDOODKKKKKKKKKKWW..",
            "...DDKKDKKKKKKKKKKWW..",
            "...DDOODKKKOOOOOOKWW..",
            "...DDKKDKKKKKKKKKKWW..",
            "...DDOODKKKKKKKKKKWW..",
            "...DDKKDKKKKKKKKKKW...",
            "...DDDDDKKKKKKKKKKP...",
            "....DDDDWWWWWWWWWWP...",
            ".....DDDDLLLLLYYLL....",
            "..............YY......",
            "..............Y.Y.....",
        ],
        # 4. Gold wedding ring with glowing highlight
        "gold_ring": [
            "......................",
            "......................",
            "..............Y.......",
            ".............YWY......",
            "..............Y.......",
            ".......AAYYYYAA.......",
            ".....AAYYWWWWYYAA.....",
            "....AAYYAAOOOOYYAA....",
            "...AAYYO........OAA...",
            "..AAYYO..........OAA..",
            "..AYYO............OA..",
            "..AYYO............OA..",
            "..AAOO............OA..",
            "...AOO..........OOA...",
            "...OOOAA......AAOOO...",
            "....OOOOAAAAAAOOOO....",
            ".....OOODDDDDDOOO.....",
            ".......DDDDDDDD.......",
            "......................",
            "......................",
            "......................",
            "......................",
        ],
        # 5. Broken protective talisman split down the middle
        "broken_charm": [
            "......................",
            ".........LLLL.........",
            "........LL..LL........",
            ".........LLLL.........",
            "..........RR..........",
            ".......AAAO.AAA.......",
            ".....AAZZZA.AZZAA.....",
            "....AAZWWZA.AZZZAA....",
            "...AAZWWZBB.BBZZZAA...",
            "...AAZZZBBN.NBBZZAA...",
            "...AAZZBBBN..BBZZAA...",
            "...AAZZBBB..NBBZZAA...",
            "....AAZZBB.NBBZZAA....",
            ".....AAZBB.NBBZAA.....",
            "......AAOB.NBOAA......",
            ".......AAO.NOOA.......",
            "........AO..OA........",
            "..........RR..........",
            ".........RRRR.........",
            ".........R..R.........",
            "......................",
            "......................",
        ],
        # 6. Ornate copper key
        "copper_key": [
            "......................",
            "........OOOOOO........",
            "......OOPPAAAPPO......",
            ".....OOPA......PO.....",
            ".....OOPA..AA..PO.....",
            ".....OOPA.OOOO.PO.....",
            ".....OOPA......PO.....",
            "......OOKPPPPPPO......",
            ".......KKOOAAKK.......",
            ".........OPPK.........",
            ".........OPAK.........",
            ".........OPAK.........",
            ".........OPAK.........",
            ".........OPAKAAAA.....",
            ".........OPAKOAAO.....",
            ".........OPAK.........",
            ".........OPAKAA.......",
            ".........OPAKAAA......",
            ".........OPAKAAO......",
            ".........OPKK.........",
            "..........KK..........",
            "......................",
        ],
        # 7. Unaddressed letter with red wax seal
        "unaddressed_letter": [
            "......................",
            "......................",
            "......................",
            "......................",
            ".WWWWWWWWWWWWWWWWWWWW.",
            ".WWLLLLLLLLLLLLLLLLWW.",
            ".WLWWLLLLLLLLLLLLWWLW.",
            ".WLLWWLLLLLLLLLLWWLLW.",
            ".WLLLWWLLLLLLLLWWLLLW.",
            ".WLLLLWWLLRRLLWWLLLLW.",
            ".WLLLLLWWPRRRWWLLLLLW.",
            ".WLLLLLLRRRRRRLLLLLLW.",
            ".WLLLLLLRRRRKKLLLLLLW.",
            ".WLLLLLLWKKKKWLLLLLLW.",
            ".WLLLLWWLLLLLLWWLLLLW.",
            ".WLLLWWLLLLLLLLWWLLLW.",
            ".WLLWWLLLLLLLLLLWWLLW.",
            ".WPPLLLLLLLLLLLLLLPPW.",
            ".WWWWWWWWWWWWWWWWWWWW.",
            "......................",
            "......................",
            "......................",
        ],
        # 8. Glass marble with warm inner swirl
        "glass_marble": [
            "......................",
            "......................",
            "........ZZZZZZ........",
            "......ZZZWWWWZZZ......",
            ".....ZZWWZZZZZZZZ.....",
            "....ZZWWZZZYYZZZZZ....",
            "...ZZWWZZZYYYYZZZZB...",
            "...ZZZZZZYYAARZZZBB...",
            "..ZZZZZZYYAARZZZBBBB..",
            "..ZZZZZYYAARZZZBBBBB..",
            "..ZZZZZYAARRZZBBBBBB..",
            "..ZZBZZYARRZZBBBBBSB..",
            "..ZZBBZZARZZBBBBBSSB..",
            "...ZBBBZZZZBBBBBBSS...",
            "...ZZBBBZZBBBBBBSSS...",
            "....ZZBBBBBBBBBSSS....",
            ".....ZZBBBBBBBSSS.....",
            "......ZZSSSSSSSZ......",
            "........SSSSSS........",
            "......................",
            "......................",
            "......................",
        ],
        # 9. Diagonal silver spoon
        "silver_spoon": [
            "......................",
            ".............WWWWWW...",
            "............WWLLLLWW..",
            "...........WWLWWWLLLW.",
            "...........WLWWWWLLLW.",
            "...........WLWLLLLCCW.",
            "...........WLLCCCCLCW.",
            "............WLLCCCCW..",
            "............WWLCCCW...",
            "...........WWLCCWW....",
            "..........WWLCCW......",
            ".........WWLCCW.......",
            "........WWLCCW........",
            ".......WWLCCW.........",
            "......WWLCCW..........",
            ".....WWLCCW...........",
            "....WWLCCW............",
            "...WWLCCW.............",
            "..WWLAAW..............",
            "..WWAYAW..............",
            "...WWWW...............",
            "......................",
        ],
        # 10. Brass pocket compass
        "pocket_compass": [
            "......................",
            ".........AAAA.........",
            "........AA..AA........",
            ".........AAAA.........",
            ".......OOYYYYOO.......",
            ".....OOYYWWWWYYOO.....",
            "....OYWWWNWWWNWWYO....",
            "...OYWWWWWWWWWWWWYO...",
            "...OYWWWWWWRWWWWWYO...",
            "..OYWWWWWWWRWWWWWWYO..",
            "..OYWWNWWWRRRWWWNWYO..",
            "..OYWWWWWWLALWWWWKYO..",
            "..OYWWWWWWBBBWWWWKYO..",
            "...OKWWWWWWBWWWWKKO...",
            "...OKWWWWWWBWWWWKKO...",
            "....OKWWWNWWWNWKKO....",
            ".....OOKKWWWWKKOO.....",
            ".......OODDDDOO.......",
            ".........DDDD.........",
            "......................",
            "......................",
            "......................",
        ],
        # 11. Perforated old train ticket
        "old_ticket": [
            "......................",
            "......................",
            "......................",
            "......................",
            "..PPPPPPPPPPPPPPPPPP..",
            "..PAAAAAAAAAAAAAAAAAP.",
            ".PPPKKKKKKKKKKKKKKPPP.",
            ".PPKPPWWPPPPPPRRRPKPP.",
            ".PPKPPNNPPPPPPRWRPKPP.",
            "..PKPPPPPPPPPPPPP.KP..",
            "...KPPNNNPPPPPPP..K...",
            "..PKPPPPPPWWPPPPPPKP..",
            ".PPKPPNNNPPPNNNPPPKPP.",
            ".PPKPPPPPPNNPPPPPPKPP.",
            ".PPPKKKKKKKKKKKKKKPPP.",
            "..PAAAAAAAAAAAAAAAAAP.",
            "..POOOOOOOOOOOOOOOOO..",
            "......................",
            "......................",
            "......................",
            "......................",
            "......................",
        ],
        # 12. Coiled wool scarf with fringe
        "wool_scarf": [
            "......................",
            "......................",
            ".....RRRRRRRRRRRR.....",
            "...RRRRWWRRRRRWWRRR...",
            "..RRRRWWWRRRRWWWRRRR..",
            "..RRKKKKKAAAAKKKKKRR..",
            "..RRRKKKAAAAAAKKKRRR..",
            "...RRRRRRRRRRRRRRRR...",
            "....KKRRRRRRRRRRKK....",
            ".....KKKRRWWRRKKK.....",
            ".....RRRRRWWKRRRR.....",
            "....RRRRAAKKRRRRRR....",
            "...RRRRAAKKKKRRRRRR...",
            "...RRWWKKKKKKRRWWRR...",
            "...RRWWKK..KKRRWWRR...",
            "...RRRRKK..KKRRRRRR...",
            "...RRAAKK..KKRRAARR...",
            "...RRAAKK..KKRRAARR...",
            "...KKKKKK..KKKKKKKK...",
            "...K.K.K....K.K.K.K...",
            "......................",
            "......................",
        ],
    }

    for relic_id, grid in relics.items():
        save_png(relic_from_grid(grid, lg), os.path.join(RELICS_DIR, f"{relic_id}.png"))


def generate_preview() -> None:
    canvas = Image.new("RGBA", (1024, 920), C["night"])
    draw = ImageDraw.Draw(canvas)

    heroes = ["hero_baby", "hero_child", "hero_teen", "hero_adult", "hero_middle", "hero_elder"]
    for i, name in enumerate(heroes):
        sheet = Image.open(os.path.join(SPRITES_DIR, f"{name}.png")).convert("RGBA")
        x = 16 + (i % 2) * 280
        y = 14 + (i // 2) * 84
        draw.rectangle([x - 2, y - 2, x + 258, y + 66], fill=C["slate"], outline=C["steel"])
        canvas.alpha_composite(sheet, (x, y))
        draw.text((x + 2, y + 67), name, fill=C["white"])

    icons = [
        "icon_health", "icon_wealth", "icon_bonds", "icon_integrity",
        "icon_freedom", "icon_mind", "icon_food", "icon_history",
        "icon_update", "icon_arrow_up", "icon_arrow_down",
    ]
    for i, name in enumerate(icons):
        ic = Image.open(os.path.join(SPRITES_DIR, f"{name}.png")).convert("RGBA").resize((36, 36), Image.NEAREST)
        x = 596 + (i % 6) * 68
        y = 22 + (i // 6) * 68
        draw.rectangle([x - 2, y - 2, x + 38, y + 38], fill=C["slate"], outline=C["steel"])
        canvas.alpha_composite(ic, (x, y))
        draw.text((x - 2, y + 40), name.replace("icon_", "")[:8], fill=C["white"])

    app_ic = Image.open(os.path.join(SPRITES_DIR, "icon_app.png")).convert("RGBA")
    canvas.alpha_composite(app_ic, (600, 184))
    draw.text((674, 206), "The Cost v1.5.0", fill=C["amber"])

    bgs = [
        ("bg_nursery", "hero_baby"),
        ("bg_schoolyard", "hero_child"),
        ("bg_city_day", "hero_adult"),
        ("bg_home_evening", "hero_adult"),
        ("bg_crisis_night", "hero_middle"),
        ("bg_finale_sunset", "hero_elder"),
    ]
    for i, (bg, hero_name) in enumerate(bgs):
        comp = Image.open(os.path.join(BG_DIR, f"{bg}_sky.png")).convert("RGBA")
        comp.alpha_composite(Image.open(os.path.join(BG_DIR, f"{bg}_mid.png")).convert("RGBA"))
        comp.alpha_composite(Image.open(os.path.join(BG_DIR, f"{bg}_ground.png")).convert("RGBA"))
        hero = Image.open(os.path.join(SPRITES_DIR, f"{hero_name}.png")).convert("RGBA").crop((128, 0, 192, 64))
        comp.alpha_composite(hero, (120, 118))
        thumb = comp.resize((480, 150), Image.NEAREST)
        x = 16 + (i % 2) * 504
        y = 280 + (i // 2) * 184
        draw.rectangle([x - 2, y - 2, x + 482, y + 152], outline=C["amber"])
        canvas.alpha_composite(thumb, (x, y))
        draw.text((x + 4, y + 154), f"{bg} ({hero_name})", fill=C["white"])

    relic_names = sorted(fn[:-4] for fn in os.listdir(RELICS_DIR) if fn.endswith(".png"))
    for i, rname in enumerate(relic_names):
        ic = Image.open(os.path.join(RELICS_DIR, f"{rname}.png")).convert("RGBA").resize((48, 48), Image.NEAREST)
        x = 32 + i * 80
        y = 840
        draw.rectangle([x - 2, y - 2, x + 50, y + 50], fill=C["slate"], outline=C["steel"])
        canvas.alpha_composite(ic, (x, y))
        draw.text((x - 2, y + 52), rname[:10], fill=C["white"])

    out = os.path.join(ARTIFACT_SCRATCH, "assets_preview_v150.png")
    canvas.save(out, "PNG")
    print(f"Preview saved: {out}")


def main() -> None:
    ensure_dirs()
    generate_heroes()
    generate_icons()
    generate_avatars()
    generate_relic_icons()
    generate_bg_nursery()
    generate_bg_schoolyard()
    generate_bg_city_day()
    generate_bg_home_evening()
    generate_bg_crisis_night()
    generate_bg_finale_sunset()
    setup_font()
    generate_audio()
    generate_crisis_sfx()
    generate_ambient_music()
    generate_preview()

    png_count = sum(
        1 for d in (SPRITES_DIR, BG_DIR, AVATARS_DIR, RELICS_DIR) for fn in os.listdir(d) if fn.endswith(".png")
    )
    relic_count = sum(1 for fn in os.listdir(RELICS_DIR) if fn.endswith(".png"))
    wav_count = sum(1 for d in (AUDIO_DIR, SFX_SUBDIR) for fn in os.listdir(d) if fn.endswith(".wav"))
    print(
        f"Generated {png_count} palette-locked PNGs ({relic_count} relics), "
        f"{wav_count} WAV audio files, and verified pixel_cyrillic.otf."
    )


if __name__ == "__main__":
    main()
