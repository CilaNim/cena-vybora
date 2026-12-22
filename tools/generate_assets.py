#!/usr/bin/env python3
"""Generate all palette-locked pixel art PNGs, Cyrillic font import, and WAV SFX for 'Цена Выбора'."""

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
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
FONTS_DIR = os.path.join(ROOT, "assets", "fonts")
ARTIFACT_SCRATCH = (
    "/home/antigravity/.gemini/jetski/brain/"
    "v1/default/jetski_remote_agents_3p_devbox/"
    "a6ca3edb-22a7-4f48-88e4-4d71ec82224c/scratch"
)

# Strict 16-color palette from specification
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


def ensure_dirs() -> None:
    for d in (SPRITES_DIR, BG_DIR, AUDIO_DIR, FONTS_DIR, ARTIFACT_SCRATCH):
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
    """Inclusive pixel rectangle helper with horizontal wrapping disabled."""
    px = img.load()
    w, h = img.size
    for y in range(max(0, y0), min(h, y1 + 1)):
        for x in range(max(0, x0), min(w, x1 + 1)):
            px[x, y] = color


def rect_wrap(img: Image.Image, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int, int]) -> None:
    """Inclusive pixel rectangle helper wrapped horizontally for seamless parallax tiling."""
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
    """Fill a vertical sky gradient strictly using palette colors and 4x4 Bayer dithering."""
    px = img.load()
    w, h = img.size
    span = max(1, y1 - y0)
    for y in range(max(0, y0), min(h, y1 + 1)):
        t = (y - y0) / span
        # Find bracketing stops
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
    """Add crisp 1px cardinal outline around all opaque pixels."""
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
# 1. HERO SPRITES (256 x 64, 4 frames of 64 x 64, drawn on 32x32 grid @ 2x)
# =============================================================================

def draw_hero_frame(age: int, frame_idx: int) -> Image.Image:
    """Draw one 32x32 hero frame (0,1 idle; 2,3 walk) then scale 2x nearest to 64x64."""
    img = Image.new("RGBA", (32, 32), TRANSPARENT)

    # Frame kinematics
    is_walk = frame_idx >= 2
    bob = 0
    if frame_idx == 1:
        bob = 1  # gentle breathing
    elif frame_idx == 2:
        bob = -1
    elif frame_idx == 3:
        bob = 0

    stoop = 1 if age == 60 else 0
    height_shift = 0
    if age == 18:
        height_shift = 1
    elif age == 30:
        height_shift = 0
    elif age == 45:
        height_shift = 0
    elif age == 60:
        height_shift = 2

    hy = height_shift + bob + stoop  # head vertical offset
    ty = height_shift + bob          # torso vertical offset

    # Age-specific palette styling
    if age == 18:
        hair_main, hair_hi = C["dark_brown"], C["brick"]
        top_main, top_hi, top_sh = C["blue_grey"], C["cold_grey"], C["slate"]
        pants_main, pants_sh = C["slate"], C["night"]
        shoe_main, shoe_hi = C["white"], C["steel"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["amber"]  # hoodie drawstrings / trim
    elif age == 30:
        hair_main, hair_hi = C["dark_brown"], C["ochre"]
        top_main, top_hi, top_sh = C["brick"], C["ochre"], C["dark_brown"]
        pants_main, pants_sh = C["slate"], C["blue_grey"]
        shoe_main, shoe_hi = C["dark_brown"], C["ochre"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["white"]  # crisp shirt collar
    elif age == 45:
        hair_main, hair_hi = C["dark_brown"], C["steel"]  # greying temples
        top_main, top_hi, top_sh = C["slate"], C["blue_grey"], C["night"]
        pants_main, pants_sh = C["dark_brown"], C["night"]
        shoe_main, shoe_hi = C["dark_brown"], C["brick"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["amber"]  # warm scarf
    else:  # 60
        hair_main, hair_hi = C["steel"], C["white"]  # grey hair
        top_main, top_hi, top_sh = C["ochre"], C["skin"], C["brick"]
        pants_main, pants_sh = C["blue_grey"], C["slate"]
        shoe_main, shoe_hi = C["dark_brown"], C["slate"]
        skin_main, skin_sh = C["skin"], C["ochre"]
        accent = C["dark_green"]  # cardigan trim / scarf

    # Legs (walking stride vs idle stance)
    leg_top = 20 + ty
    if not is_walk:
        # Left leg (back) & right leg (front)
        rect(img, 13, leg_top, 14, 27, pants_sh)
        rect(img, 16, leg_top, 18, 27, pants_main)
        # Shoes
        rect(img, 12, 28, 15, 29, shoe_main)
        rect(img, 16, 28, 19, 29, shoe_main)
        rect(img, 14, 28, 15, 28, shoe_hi)
        rect(img, 18, 28, 19, 28, shoe_hi)
    elif frame_idx == 2:
        # Stride A: right leg forward, left leg back
        rect(img, 11, leg_top, 13, 24, pants_sh)
        rect(img, 10, 25, 12, 27, pants_sh)
        rect(img, 9, 28, 12, 29, shoe_main)
        rect(img, 16, leg_top, 18, 24, pants_main)
        rect(img, 18, 25, 20, 27, pants_main)
        rect(img, 18, 28, 21, 29, shoe_main)
        rect(img, 20, 28, 21, 28, shoe_hi)
    else:
        # Stride B: left leg forward, right leg back
        rect(img, 17, leg_top, 19, 24, pants_sh)
        rect(img, 19, 25, 21, 27, pants_sh)
        rect(img, 19, 28, 22, 29, shoe_main)
        rect(img, 12, leg_top, 14, 24, pants_main)
        rect(img, 11, 25, 13, 27, pants_main)
        rect(img, 11, 28, 14, 29, shoe_main)
        rect(img, 13, 28, 14, 28, shoe_hi)

    # Back arm (drawn behind torso during walk)
    arm_y = 13 + ty
    if is_walk:
        bx = 19 if frame_idx == 3 else 11
        rect(img, bx, arm_y, bx + 1, arm_y + 5, top_sh)
        rect(img, bx, arm_y + 6, bx + 1, arm_y + 7, skin_sh)

    # Torso (wider/structured for 30/45, slightly hunched coat for 60)
    torso_l = 12 if age == 18 else 11
    torso_r = 18 if age == 18 else 19
    if age == 60:
        torso_l, torso_r = 11, 19
    coat_bottom = 22 + ty if age == 45 else 20 + ty
    rect(img, torso_l, 12 + ty, torso_r, coat_bottom, top_main)
    rect(img, torso_l, 12 + ty, torso_l + 1, coat_bottom, top_sh)
    rect(img, torso_r - 1, 13 + ty, torso_r, coat_bottom - 1, top_hi)

    # Age-specific clothing details
    if age == 18:
        # Hoodie hood bump & drawstring & small backpack silhouette
        rect(img, 10, 12 + ty, 11, 18 + ty, C["dark_brown"])
        rect(img, 11, 11 + ty, 14, 12 + ty, top_hi)
        rect(img, 17, 13 + ty, 17, 16 + ty, accent)
        rect(img, 12, 19 + ty, 18, 20 + ty, top_sh)
    elif age == 30:
        # Crisp white collar + crossbody bag strap
        rect(img, 15, 12 + ty, 17, 13 + ty, accent)
        rect(img, 11, 17 + ty, 12, 20 + ty, C["dark_brown"])
        rect(img, 13, 12 + ty, 13, 14 + ty, C["dark_brown"])
        rect(img, 14, 15 + ty, 15, 16 + ty, C["dark_brown"])
        rect(img, 16, 17 + ty, 17, 18 + ty, C["dark_brown"])
    elif age == 45:
        # Long coat lapel + warm scarf + slight beard stubble
        rect(img, 13, 12 + ty, 18, 13 + ty, accent)
        rect(img, 17, 13 + ty, 18, 16 + ty, accent)
        rect(img, 15, 16 + ty, 16, coat_bottom, top_sh)
        img.putpixel((16, 17 + ty), C["steel"])
        img.putpixel((16, 19 + ty), C["steel"])
    else:
        # Warm cardigan buttons + scarf + gentle posture
        rect(img, 13, 12 + ty, 18, 13 + ty, accent)
        rect(img, 16, 14 + ty, 16, 20 + ty, C["dark_brown"])
        img.putpixel((17, 15 + ty), C["yellow"])
        img.putpixel((17, 17 + ty), C["yellow"])
        img.putpixel((17, 19 + ty), C["yellow"])

    # Front arm
    fx = 14
    if frame_idx == 2:
        fx = 12
    elif frame_idx == 3:
        fx = 17
    elif frame_idx == 1:
        fx = 14
    rect(img, fx, arm_y + 1, fx + 2, arm_y + 5, top_main)
    rect(img, fx + 2, arm_y + 1, fx + 2, arm_y + 4, top_hi)
    rect(img, fx, arm_y + 6, fx + 1, arm_y + 7, skin_main)

    # Neck & Head (facing right for forward journey)
    hx = 13 + stoop
    rect(img, hx + 1, 10 + hy, hx + 3, 12 + hy, skin_sh)
    rect(img, hx, 5 + hy, hx + 5, 10 + hy, skin_main)
    rect(img, hx, 6 + hy, hx + 1, 10 + hy, skin_sh)  # jaw/back cheek shadow
    # Nose bump facing right
    img.putpixel((hx + 6, 8 + hy), skin_main)
    # Eye
    img.putpixel((hx + 4, 7 + hy), C["night"])
    # Age mark / glasses / beard hint
    if age == 45:
        img.putpixel((hx + 3, 9 + hy), C["ochre"])
        img.putpixel((hx + 4, 9 + hy), C["ochre"])
    elif age == 60:
        img.putpixel((hx + 3, 7 + hy), C["steel"])
        img.putpixel((hx + 4, 7 + hy), C["night"])
        img.putpixel((hx + 5, 7 + hy), C["cyan"])
        img.putpixel((hx + 3, 9 + hy), C["ochre"])

    # Hair
    rect(img, hx - 1, 4 + hy, hx + 5, 5 + hy, hair_main)
    rect(img, hx - 1, 5 + hy, hx + 1, 8 + hy, hair_main)
    rect(img, hx, 3 + hy, hx + 4, 4 + hy, hair_main)
    if age == 18:
        rect(img, hx + 2, 4 + hy, hx + 5, 5 + hy, hair_hi)
        img.putpixel((hx + 5, 6 + hy), hair_main)
    elif age == 30:
        rect(img, hx + 1, 4 + hy, hx + 4, 4 + hy, hair_hi)
    elif age == 45:
        # Greying temples
        img.putpixel((hx + 1, 6 + hy), hair_hi)
        img.putpixel((hx + 1, 7 + hy), hair_hi)
        img.putpixel((hx + 2, 4 + hy), hair_hi)
    else:
        rect(img, hx, 4 + hy, hx + 4, 4 + hy, hair_hi)
        img.putpixel((hx + 1, 6 + hy), hair_hi)
        img.putpixel((hx, 7 + hy), hair_hi)

    outlined = add_outline(img, C["night"])
    # Grounded subtle contact shadow inside the frame
    sh = Image.new("RGBA", (32, 32), TRANSPARENT)
    rect(sh, 10, 30, 21, 30, C["night"])
    sh.alpha_composite(outlined)
    return sh.resize((64, 64), Image.NEAREST)


def generate_heroes() -> None:
    for age in (18, 30, 45, 60):
        sheet = Image.new("RGBA", (256, 64), TRANSPARENT)
        for i in range(4):
            frame = draw_hero_frame(age, i)
            sheet.paste(frame, (i * 64, 0))
        save_png(sheet, os.path.join(SPRITES_DIR, f"hero_{age}.png"))


# =============================================================================
# 2. HUD ICONS (16 x 16 RGBA) & APP ICON (64 x 64)
# =============================================================================

def icon_from_grid(rows: list[str], legend: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), "Icon must be 16x16"
    img = Image.new("RGBA", (16, 16), TRANSPARENT)
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != "." and ch != " ":
                px[x, y] = legend[ch]
    return img


def generate_icons() -> None:
    lg = {
        "N": C["night"],
        "W": C["white"],
        "S": C["steel"],
        "C": C["cold_grey"],
        "B": C["blue_grey"],
        "D": C["dark_brown"],
        "K": C["brick"],
        "O": C["ochre"],
        "P": C["skin"],
        "A": C["amber"],
        "Y": C["yellow"],
        "G": C["green"],
        "g": C["dark_green"],
        "R": C["red"],
        "Z": C["cyan"],
    }

    # Heart (health) - green per spec (#63c74d) with crisp highlight & outline
    heart = [
        "................",
        "................",
        "...NNN...NNN....",
        "..NGRGN.NGGGN...",
        ".NGRRGGNGGGGGN..",
        ".NGGWGGGGGGGGN..",
        ".NGGGGWGGGGGGN..",
        ".NGGGGGGGGGgGN..",
        "..NGGGGGGGggN...",
        "...NGGGGGggN....",
        "....NGGGggN.....",
        ".....NGggN......",
        "......NgN.......",
        ".......N........",
        "................",
        "................",
    ]
    # Clean heart using uniform vibrant green (#63c74d), highlight (#fee761), shadow (#3e8948)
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
    save_png(icon_from_grid(heart, lg), os.path.join(SPRITES_DIR, "icon_health.png"))

    # Coin (wealth)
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
    save_png(icon_from_grid(coin, lg), os.path.join(SPRITES_DIR, "icon_wealth.png"))

    # Bonds (two rounded silhouettes side by side)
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
    save_png(icon_from_grid(bonds, lg), os.path.join(SPRITES_DIR, "icon_bonds.png"))

    # Integrity (clean heraldic shield with golden cross/emblem)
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
    save_png(icon_from_grid(shield, lg), os.path.join(SPRITES_DIR, "icon_integrity.png"))

    # Freedom (bird / key in cyan)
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
    save_png(icon_from_grid(bird, lg), os.path.join(SPRITES_DIR, "icon_freedom.png"))

    # Arrow up (green)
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
    save_png(icon_from_grid(arrow_up, lg), os.path.join(SPRITES_DIR, "icon_arrow_up.png"))

    # Arrow down (red)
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
    save_png(icon_from_grid(arrow_down, lg), os.path.join(SPRITES_DIR, "icon_arrow_down.png"))

    # App icon 64x64: stylized crossroads sunset + hero silhouette + amber border
    app = Image.new("RGBA", (64, 64), C["night"])
    draw_dither_band(
        app,
        4,
        44,
        [
            (0.0, C["slate"]),
            (0.45, C["brick"]),
            (0.78, C["ochre"]),
            (1.0, C["amber"]),
        ],
    )
    circle_wrap(app, 32, 34, 12, C["yellow"])
    rect(app, 4, 44, 59, 59, C["night"])
    # Crossroads path
    for y in range(44, 60):
        spread = int((y - 44) * 1.1)
        rect(app, 31 - spread, y, 32 + spread, y, C["slate"])
        if y % 3 == 0:
            rect(app, 31, y, 32, y, C["amber"])
    # Frame border
    rect(app, 0, 0, 63, 3, C["amber"])
    rect(app, 0, 60, 63, 63, C["amber"])
    rect(app, 0, 0, 3, 63, C["amber"])
    rect(app, 60, 0, 63, 63, C["amber"])
    # Small silhouette
    mini = draw_hero_frame(30, 2).resize((32, 32), Image.NEAREST)
    app.alpha_composite(mini, (16, 18))
    save_png(app, os.path.join(SPRITES_DIR, "icon_app.png"))
    app_192 = app.resize((192, 192), Image.NEAREST)
    save_png(app_192, os.path.join(SPRITES_DIR, "icon_app_192.png"))


# =============================================================================
# 3. PARALLAX BACKGROUNDS (640 x 200, 3 layers each: sky, mid, ground)
# =============================================================================

W, H = 640, 200


def draw_tree_wrap(
    img: Image.Image, cx: int, ground_y: int, trunk_h: int, r: int, leaf_dark: tuple, leaf_hi: tuple
) -> None:
    rect_wrap(img, cx - 2, ground_y - trunk_h, cx + 2, ground_y, C["dark_brown"])
    circle_wrap(img, cx, ground_y - trunk_h - r + 2, r, leaf_dark)
    circle_wrap(img, cx - r // 2, ground_y - trunk_h - r // 2 + 2, max(4, r - 4), leaf_dark)
    circle_wrap(img, cx + r // 2, ground_y - trunk_h - r // 2 + 2, max(4, r - 4), leaf_dark)
    circle_wrap(img, cx - 2, ground_y - trunk_h - r - 1, max(3, r - 5), leaf_hi)


def draw_building_wrap(
    img: Image.Image,
    x: int,
    w: int,
    top_y: int,
    bottom_y: int,
    wall: tuple,
    shade: tuple,
    win_off: tuple,
    win_on: tuple,
    rng: random.Random,
    lit_chance: float,
    roof_trim: tuple | None = None,
) -> None:
    rect_wrap(img, x, top_y, x + w - 1, bottom_y, wall)
    rect_wrap(img, x + w - 6, top_y, x + w - 1, bottom_y, shade)
    if roof_trim:
        rect_wrap(img, x - 1, top_y, x + w, top_y + 2, roof_trim)
    # Windows
    wx_start = x + 6
    wx_end = x + w - 10
    wy = top_y + 8
    while wy < bottom_y - 12:
        wx = wx_start
        while wx < wx_end:
            lit = rng.random() < lit_chance
            rect_wrap(img, wx, wy, wx + 4, wy + 6, win_on if lit else win_off)
            wx += 10
        wy += 13


def draw_lamp_wrap(img: Image.Image, x: int, ground_y: int, height: int, glow_col: tuple, core_col: tuple) -> None:
    top_y = ground_y - height
    rect_wrap(img, x, top_y, x + 1, ground_y, C["night"])
    rect_wrap(img, x - 4, top_y, x + 1, top_y + 1, C["night"])
    # Subtle dithered light halo
    circle_wrap(img, x - 4, top_y + 5, 16, glow_col, dither_prob=0.22)
    circle_wrap(img, x - 4, top_y + 5, 8, glow_col, dither_prob=0.45)
    rect_wrap(img, x - 5, top_y + 2, x - 2, top_y + 4, core_col)


def generate_bg_youth_dawn() -> None:
    rng = random.Random(101)
    # Sky
    sky = Image.new("RGBA", (W, H), C["slate"])
    draw_dither_band(
        sky,
        0,
        155,
        [
            (0.0, C["blue_grey"]),
            (0.45, C["cold_grey"]),
            (0.76, C["ochre"]),
            (0.95, C["skin"]),
            (1.0, C["amber"]),
        ],
    )
    draw_dither_band(sky, 156, H - 1, [(0.0, C["ochre"]), (1.0, C["slate"])])
    # Dawn sun peek
    circle_wrap(sky, 470, 128, 22, C["amber"])
    circle_wrap(sky, 470, 128, 15, C["yellow"])
    # Soft clouds
    for cx, cy, cw in ((90, 42, 46), (250, 58, 56), (560, 36, 48)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 5, C["white"])
        rect_wrap(sky, cx + 8, cy - 4, cx + cw - 12, cy, C["white"])
        rect_wrap(sky, cx + 4, cy + 4, cx + cw - 4, cy + 6, C["skin"])

    # Mid: panel apartment blocks + courtyard trees
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    blocks = [
        (10, 86, 56), (112, 68, 72), (206, 94, 48), (324, 72, 64),
        (418, 60, 84), (508, 92, 52), (608, 26, 68),
    ]
    for bx, bw, by in blocks:
        draw_building_wrap(
            mid, bx, bw, by, 174, C["slate"], C["night"], C["blue_grey"], C["yellow"], rng, 0.28, C["cold_grey"]
        )
    # Courtyard canopy trees
    for tx, th, tr in ((96, 18, 14), (190, 14, 11), (308, 20, 15), (492, 16, 13), (596, 18, 12)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_green"], C["green"])

    # Ground: asphalt yard, curb, streetlights, low fence
    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 172, C["dark_green"])
    rect_wrap(grd, 0, 171, W - 1, 174, C["steel"])
    rect_wrap(grd, 0, 175, W - 1, 199, C["cold_grey"])
    rect_wrap(grd, 0, 182, W - 1, 199, C["blue_grey"])
    # Sidewalk seams & yard markings
    for x in range(0, W, 32):
        rect_wrap(grd, x, 175, x + 1, 181, C["slate"])
        if x % 64 == 0:
            rect_wrap(grd, x + 8, 190, x + 26, 191, C["steel"])
    for lx in (82, 260, 444, 610):
        draw_lamp_wrap(grd, lx, 174, 58, C["amber"], C["yellow"])

    save_png(sky, os.path.join(BG_DIR, "bg_youth_dawn_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_youth_dawn_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_youth_dawn_ground.png"))


def generate_bg_career_day() -> None:
    rng = random.Random(202)
    sky = Image.new("RGBA", (W, H), C["cold_grey"])
    draw_dither_band(
        sky,
        0,
        155,
        [
            (0.0, C["blue_grey"]),
            (0.35, C["cold_grey"]),
            (0.75, C["steel"]),
            (1.0, C["white"]),
        ],
    )
    rect_wrap(sky, 0, 156, W - 1, 199, C["steel"])
    # Crisp daytime clouds
    for cx, cy, cw in ((40, 28, 62), (195, 44, 78), (380, 24, 66), (520, 52, 58)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 8, C["white"])
        rect_wrap(sky, cx + 10, cy - 6, cx + cw - 14, cy, C["white"])
        rect_wrap(sky, cx + 4, cy + 7, cx + cw - 4, cy + 9, C["steel"])

    # Mid: mix of glass offices and brick workshops
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    # Tall offices
    draw_building_wrap(mid, 14, 78, 40, 174, C["blue_grey"], C["slate"], C["cold_grey"], C["cyan"], rng, 0.22, C["steel"])
    draw_building_wrap(mid, 196, 86, 30, 174, C["slate"], C["night"], C["blue_grey"], C["white"], rng, 0.30, C["steel"])
    draw_building_wrap(mid, 412, 92, 48, 174, C["blue_grey"], C["slate"], C["cold_grey"], C["white"], rng, 0.18, C["steel"])
    # Brick workshops
    draw_building_wrap(mid, 104, 80, 96, 174, C["brick"], C["dark_brown"], C["slate"], C["yellow"], rng, 0.20, C["dark_brown"])
    draw_building_wrap(mid, 294, 106, 88, 174, C["brick"], C["dark_brown"], C["slate"], C["amber"], rng, 0.24, C["ochre"])
    draw_building_wrap(mid, 518, 96, 86, 174, C["ochre"], C["brick"], C["slate"], C["white"], rng, 0.20, C["dark_brown"])

    # Ground: road, bus stop shelter, utility poles & overhead catenary wires
    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 170, W - 1, 174, C["steel"])
    rect_wrap(grd, 0, 175, W - 1, 199, C["slate"])
    for x in range(0, W, 40):
        rect_wrap(grd, x, 187, x + 20, 188, C["white"])
    # Utility poles & sagging power wires (seamless across 640px)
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
            t = step / span
            sag = int(math.sin(t * math.pi) * 14)
            grd.putpixel(((x0 + step) % W, 72 + sag), C["night"])
            grd.putpixel(((x0 + step) % W, 80 + sag), C["night"])
    # Bus stop shelter at x=310
    rect_wrap(grd, 300, 128, 356, 132, C["night"])
    rect_wrap(grd, 302, 130, 354, 131, C["amber"])
    rect_wrap(grd, 304, 133, 306, 171, C["night"])
    rect_wrap(grd, 350, 133, 352, 171, C["night"])
    rect_wrap(grd, 307, 134, 349, 162, C["cyan"])
    rect_wrap(grd, 314, 134, 319, 162, C["white"])
    rect_wrap(grd, 309, 158, 347, 161, C["dark_brown"])  # bench inside stop
    # Bus stop sign post
    rect_wrap(grd, 366, 118, 367, 171, C["night"])
    rect_wrap(grd, 362, 114, 371, 123, C["amber"])
    rect_wrap(grd, 364, 116, 369, 121, C["white"])

    save_png(sky, os.path.join(BG_DIR, "bg_career_day_sky.png"))
    save_png(mid, os.path.join(BG_DIR, "bg_career_day_mid.png"))
    save_png(grd, os.path.join(BG_DIR, "bg_career_day_ground.png"))


def generate_bg_home_evening() -> None:
    rng = random.Random(303)
    sky = Image.new("RGBA", (W, H), C["slate"])
    draw_dither_band(
        sky,
        0,
        152,
        [
            (0.0, C["night"]),
            (0.32, C["slate"]),
            (0.62, C["blue_grey"]),
            (0.84, C["brick"]),
            (1.0, C["ochre"]),
        ],
    )
    draw_dither_band(sky, 153, H - 1, [(0.0, C["brick"]), (1.0, C["night"])])
    # Crescent moon & quiet evening stars
    circle_wrap(sky, 540, 38, 10, C["yellow"])
    circle_wrap(sky, 544, 35, 9, C["night"])
    for sx, sy in ((45, 22), (118, 48), (210, 18), (334, 35), (420, 20), (490, 62), (610, 28)):
        sky.putpixel((sx, sy), C["white"])

    # Mid: warm brick residential houses with glowing yellow windows & park trees
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    houses = [
        (16, 98, 76), (164, 88, 66), (310, 108, 74), (470, 96, 70),
    ]
    for hx, hw, hy in houses:
        draw_building_wrap(
            mid, hx, hw, hy, 174, C["brick"], C["dark_brown"], C["slate"], C["yellow"], rng, 0.58, C["dark_brown"]
        )
        # Chimney
        rect_wrap(mid, hx + 14, hy - 14, hx + 22, hy, C["dark_brown"])
    # Dense warm park foliage between houses
    for tx, th, tr in ((132, 22, 18), (274, 18, 16), (438, 22, 20), (598, 20, 18)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_green"], C["green"])

    # Ground: cobblestone park path, wooden bench, glowing amber lamps
    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 173, C["dark_green"])
    rect_wrap(grd, 0, 174, W - 1, 199, C["dark_brown"])
    rect_wrap(grd, 0, 174, W - 1, 177, C["ochre"])
    for x in range(0, W, 16):
        rect_wrap(grd, x + 2, 180, x + 12, 184, C["brick"])
        rect_wrap(grd, x + 8, 188, x + 18, 193, C["brick"])
    # Wooden park bench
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
    draw_dither_band(
        sky,
        0,
        165,
        [
            (0.0, C["night"]),
            (0.55, C["slate"]),
            (0.88, C["blue_grey"]),
            (1.0, C["slate"]),
        ],
    )
    # Rain streaks in sky
    for _ in range(180):
        rx = rng.randrange(0, W)
        ry = rng.randrange(0, 175)
        ln = rng.randint(5, 11)
        col = C["cold_grey"] if rng.random() < 0.72 else C["cyan"]
        for s in range(ln):
            sky.putpixel(((rx - s // 2) % W, (ry + s) % H), col)

    # Mid: distant station clock tower + bridge trusses + muted cyan/red neon signs
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    # Station & dark skyline silhouettes
    draw_building_wrap(mid, 18, 108, 72, 174, C["night"], C["slate"], C["slate"], C["cyan"], rng, 0.14, C["blue_grey"])
    # Red neon strip sign on station
    rect_wrap(mid, 44, 92, 92, 97, C["red"])
    rect_wrap(mid, 48, 94, 88, 95, C["white"])
    # Bridge arches & steel truss
    rect_wrap(mid, 0, 118, W - 1, 124, C["slate"])
    for x in range(132, W, 64):
        rect_wrap(mid, x, 80, x + 5, 174, C["night"])
        rect_wrap(mid, x + 6, 86, x + 10, 120, C["slate"])
        # Diagonal truss bars
        for i in range(0, 56):
            y_up = 118 - int(i * 0.58)
            mid.putpixel(((x + 5 + i) % W, y_up), C["blue_grey"])
            mid.putpixel(((x + 5 + i) % W, y_up + 1), C["blue_grey"])
    # Cyan neon billboard
    rect_wrap(mid, 430, 82, 486, 102, C["night"])
    rect_wrap(mid, 432, 84, 484, 100, C["blue_grey"])
    rect_wrap(mid, 436, 89, 480, 91, C["cyan"])
    rect_wrap(mid, 444, 94, 472, 96, C["red"])
    # Distant train cars across bridge
    rect_wrap(mid, 210, 102, 338, 118, C["night"])
    rect_wrap(mid, 212, 104, 336, 116, C["slate"])
    rect_wrap(mid, 212, 104, 336, 106, C["blue_grey"])
    for wx in range(218, 330, 14):
        rect_wrap(mid, wx, 108, wx + 8, 113, C["yellow"])

    # Ground: wet asphalt reflecting cyan/red + metal railing
    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 146, W - 1, 148, C["blue_grey"])
    rect_wrap(grd, 0, 160, W - 1, 162, C["blue_grey"])
    for x in range(0, W, 20):
        rect_wrap(grd, x, 148, x + 1, 172, C["slate"])
    rect_wrap(grd, 0, 172, W - 1, 199, C["night"])
    rect_wrap(grd, 0, 173, W - 1, 176, C["slate"])
    # Puddle reflections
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
        sky,
        0,
        158,
        [
            (0.0, C["slate"]),
            (0.26, C["blue_grey"]),
            (0.50, C["brick"]),
            (0.74, C["ochre"]),
            (0.92, C["amber"]),
            (1.0, C["yellow"]),
        ],
    )
    draw_dither_band(sky, 159, H - 1, [(0.0, C["amber"]), (1.0, C["dark_brown"])])
    # Low warm sunset sun disc
    circle_wrap(sky, 320, 134, 34, C["amber"])
    circle_wrap(sky, 320, 134, 24, C["yellow"])
    # High thin sunset clouds
    for cx, cy, cw in ((64, 34, 80), (206, 54, 72), (410, 40, 86), (540, 62, 60)):
        rect_wrap(sky, cx, cy, cx + cw, cy + 4, C["amber"])
        rect_wrap(sky, cx + 10, cy - 3, cx + cw - 12, cy, C["skin"])

    # Mid: park alley trees & gentle distant hills
    mid = Image.new("RGBA", (W, H), TRANSPARENT)
    for x in range(W):
        hill_h = 152 + int(math.sin(x / W * math.pi * 4.0) * 9 + math.cos(x / W * math.pi * 2.0) * 5)
        rect_wrap(mid, x, hill_h, x, 174, C["dark_brown"])
    for tx, th, tr in ((54, 30, 22), (144, 24, 18), (222, 18, 13), (420, 20, 15), (506, 28, 22), (598, 24, 18)):
        draw_tree_wrap(mid, tx, 174, th, tr, C["dark_brown"], C["dark_green"])

    # Ground: golden sunset path with long diagonal shadows & bench
    grd = Image.new("RGBA", (W, H), TRANSPARENT)
    rect_wrap(grd, 0, 168, W - 1, 173, C["dark_green"])
    rect_wrap(grd, 0, 174, W - 1, 199, C["ochre"])
    rect_wrap(grd, 0, 174, W - 1, 177, C["amber"])
    # Long shadows cast across the alley
    for sx in (40, 150, 380, 500):
        for dy in range(0, 24):
            shift = dy * 2
            rect_wrap(grd, sx + shift, 175 + dy, sx + 14 + shift, 175 + dy, C["dark_brown"])
    # Quiet park bench facing sunset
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
    shutil.copy2(src, dst)

    # Write minimal [remap]+[params] only if not already imported, or patch params after Godot imports.
    import_cfg = """[remap]

importer="font_data_dynamic"
type="FontFile"

[params]

Rendering=null
antialiasing=0
generate_mipmaps=false
disable_embedded_bitmaps=true
multichannel_signed_distance_field=false
msdf_pixel_range=8
msdf_size=48
allow_system_fallback=true
force_autohinter=false
hinting=0
subpixel_positioning=0
oversampling=0.0
Fallbacks=null
fallbacks=[]
Compress=null
compress=true
preload=[]
language_support={}
script_support={}
opentype_features={}
"""
    import_path = dst + ".import"
    if not os.path.exists(import_path):
        with open(import_path, "w", encoding="utf-8") as f:
            f.write(import_cfg)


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

    # sfx_click.wav (~60 ms soft wooden UI tap)
    n = int(SAMPLE_RATE * 0.06)
    click = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 68.0) * (1.0 - math.exp(-t * 900.0))
        freq = 540.0 - 180.0 * (i / n)
        click.append(0.5 * env * math.sin(2.0 * math.pi * freq * t))
    write_wav(os.path.join(AUDIO_DIR, "sfx_click.wav"), click)

    # sfx_step.wav (~90 ms muffled footstep)
    n = int(SAMPLE_RATE * 0.09)
    step = []
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 40.0) * math.sin(math.pi * min(1.0, t / 0.015)) if t < 0.015 else math.exp(-t * 36.0)
        raw = (rng.random() * 2.0 - 1.0) * 0.4 + math.sin(2.0 * math.pi * 105.0 * t) * 0.5
        lp = lp * 0.72 + raw * 0.28
        step.append(0.55 * env * lp)
    write_wav(os.path.join(AUDIO_DIR, "sfx_step.wav"), step)

    # sfx_chapter.wav (~400 ms calm two-note transition: D4 -> A4)
    n = int(SAMPLE_RATE * 0.40)
    chap = []
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        # Note 1: 293.66 Hz (D4)
        e1 = math.exp(-t * 7.5) * min(1.0, t / 0.018)
        val += 0.34 * e1 * (math.sin(2.0 * math.pi * 293.66 * t) + 0.18 * math.sin(2.0 * math.pi * 587.33 * t))
        # Note 2: 440 Hz (A4) starts at 0.14s
        if t >= 0.14:
            t2 = t - 0.14
            e2 = math.exp(-t2 * 8.0) * min(1.0, t2 / 0.02)
            val += 0.32 * e2 * (math.sin(2.0 * math.pi * 440.0 * t2) + 0.15 * math.sin(2.0 * math.pi * 880.0 * t2))
        chap.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_chapter.wav"), chap)

    # sfx_ending_good.wav (~900 ms warm major chord F3-A3-C4-E4)
    n = int(SAMPLE_RATE * 0.90)
    good = []
    freqs_good = [174.61, 220.00, 261.63, 329.63]
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for idx, f in enumerate(freqs_good):
            delay = idx * 0.045
            if t >= delay:
                td = t - delay
                env = math.exp(-td * 2.8) * min(1.0, td / 0.03)
                val += 0.19 * env * (math.sin(2.0 * math.pi * f * td) + 0.12 * math.sin(2.0 * math.pi * f * 2.0 * td))
        good.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_ending_good.wav"), good)

    # sfx_ending_bad.wav (~900 ms restrained low minor chord D3-F3-Ab3)
    n = int(SAMPLE_RATE * 0.90)
    bad = []
    freqs_bad = [146.83, 174.61, 207.65]
    for i in range(n):
        t = i / SAMPLE_RATE
        val = 0.0
        for idx, f in enumerate(freqs_bad):
            delay = idx * 0.06
            if t >= delay:
                td = t - delay
                env = math.exp(-td * 2.6) * min(1.0, td / 0.04)
                val += 0.24 * env * (math.sin(2.0 * math.pi * f * td) + 0.1 * math.sin(2.0 * math.pi * f * 2.0 * td))
        bad.append(val)
    write_wav(os.path.join(AUDIO_DIR, "sfx_ending_bad.wav"), bad)


# =============================================================================
# 6. CONTACT SHEET PREVIEW FOR VISUAL INSPECTION
# =============================================================================

def generate_preview() -> None:
    canvas = Image.new("RGBA", (1024, 720), C["night"])
    draw = ImageDraw.Draw(canvas)

    # Row 1: 4 hero sprite sheets (1x each = 256x64)
    ages = [18, 30, 45, 60]
    for i, age in enumerate(ages):
        sheet = Image.open(os.path.join(SPRITES_DIR, f"hero_{age}.png")).convert("RGBA")
        x = 16 + (i % 2) * 300
        y = 16 + (i // 2) * 86
        draw.rectangle([x - 2, y - 2, x + 258, y + 66], fill=C["slate"], outline=C["steel"])
        canvas.alpha_composite(sheet, (x, y))
        draw.text((x + 2, y + 67), f"hero_{age}", fill=C["white"])

    # Icons row (upscaled 3x = 48x48)
    icon_names = [
        "icon_health", "icon_wealth", "icon_bonds", "icon_integrity",
        "icon_freedom", "icon_arrow_up", "icon_arrow_down",
    ]
    for i, name in enumerate(icon_names):
        ic = Image.open(os.path.join(SPRITES_DIR, f"{name}.png")).convert("RGBA").resize((48, 48), Image.NEAREST)
        x = 640 + (i % 4) * 88
        y = 20 + (i // 4) * 80
        draw.rectangle([x - 2, y - 2, x + 50, y + 50], fill=C["slate"], outline=C["steel"])
        canvas.alpha_composite(ic, (x, y))
        draw.text((x - 2, y + 52), name.replace("icon_", ""), fill=C["white"])

    app_ic = Image.open(os.path.join(SPRITES_DIR, "icon_app.png")).convert("RGBA")
    canvas.alpha_composite(app_ic, (904, 100))

    # Composited parallax backgrounds with hero standing on ground
    bgs = [
        ("bg_youth_dawn", 18),
        ("bg_career_day", 30),
        ("bg_home_evening", 45),
        ("bg_crisis_night", 45),
        ("bg_finale_sunset", 60),
    ]
    for i, (bg, age) in enumerate(bgs):
        comp = Image.open(os.path.join(BG_DIR, f"{bg}_sky.png")).convert("RGBA")
        comp.alpha_composite(Image.open(os.path.join(BG_DIR, f"{bg}_mid.png")).convert("RGBA"))
        comp.alpha_composite(Image.open(os.path.join(BG_DIR, f"{bg}_ground.png")).convert("RGBA"))
        hero = Image.open(os.path.join(SPRITES_DIR, f"hero_{age}.png")).convert("RGBA").crop((128, 0, 192, 64))
        comp.alpha_composite(hero, (120, 114))
        thumb = comp.resize((480, 150), Image.NEAREST)
        x = 16 + (i % 2) * 500
        y = 206 + (i // 2) * 168
        draw.rectangle([x - 2, y - 2, x + 482, y + 152], outline=C["amber"])
        canvas.alpha_composite(thumb, (x, y))
        draw.text((x + 4, y + 153), f"{bg} (with hero_{age})", fill=C["white"])

    out = os.path.join(ARTIFACT_SCRATCH, "assets_preview.png")
    canvas.save(out, "PNG")
    print(f"Preview saved: {out}")


def main() -> None:
    ensure_dirs()
    generate_heroes()
    generate_icons()
    generate_bg_youth_dawn()
    generate_bg_career_day()
    generate_bg_home_evening()
    generate_bg_crisis_night()
    generate_bg_finale_sunset()
    setup_font()
    generate_audio()
    generate_preview()

    png_count = sum(
        1 for d in (SPRITES_DIR, BG_DIR) for fn in os.listdir(d) if fn.endswith(".png")
    )
    wav_count = sum(1 for fn in os.listdir(AUDIO_DIR) if fn.endswith(".wav"))
    print(f"Generated {png_count} palette-locked PNGs, {wav_count} WAV SFX, and pixel_cyrillic.otf.")


if __name__ == "__main__":
    main()
