#!/usr/bin/env python3
"""Static & synthetic verification suite for 'The Cost' v1.4.0."""

import glob
import json
import os
import re
import wave
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTE = {
    (0x18, 0x14, 0x25), (0x26, 0x2b, 0x44), (0x3a, 0x44, 0x66), (0x5a, 0x69, 0x88),
    (0x8b, 0x9b, 0xb4), (0xe4, 0xe8, 0xf0), (0x3e, 0x27, 0x31), (0x73, 0x3e, 0x39),
    (0xb8, 0x6f, 0x50), (0xe4, 0xa6, 0x72), (0xfe, 0xae, 0x34), (0xfe, 0xe7, 0x61),
    (0x63, 0xc7, 0x4d), (0x3e, 0x89, 0x48), (0xe4, 0x3b, 0x44), (0x2c, 0xe8, 0xf5),
}
CHOICE_SPECS = [
    ("stage_0_infant.json", "infant", 30),
    ("stage_1_child.json", "child", 40),
    ("stage_2_teen.json", "teen", 60),
    ("stage_3_young.json", "young", 60),
    ("stage_4_adult.json", "adult", 80),
    ("stage_5_elder.json", "elder", 50),
]
EXPECTED_ENDINGS = [
    "early_death", "fatal_incident", "redemption", "healthy_longevity",
    "family_person", "genius_on_edge", "self_made", "golden_cage",
    "price_of_ambition", "outcast", "lone_wolf", "burned_out",
    "shadow_mind", "honest_worker", "clean_hands", "ordinary_life",
]
REQUIRED_ENDING_TITLES = [
    "Честный трудяга", "Одинокий волк", "Гений на грани", "Изгнанник", "Семьянин",
]
AVATAR_STAGES = ("infant", "child", "teen", "adult", "elder")
AVATAR_BUILDS = ("thin", "normal", "heavy")


def resolve_ending(stats: dict, flags: dict, age: int = 70, nq: float = 55.0, sm: float = 1.0, cause: str = "old_age") -> str:
    """Mirror of systems/EndingResolver.gd priority matrix (v1.4.0)."""
    h, mind, mor, money, bonds = stats["health"], stats["mind"], stats["morality"], stats["money"], stats["bonds"]
    has_shady = flags.get("took_shady_loan") or flags.get("shady_past")
    has_biz = flags.get("owns_business") or flags.get("has_career_start")
    if h <= 0 or cause == "health_zero":
        return "early_death"
    if cause == "fatal":
        return "fatal_incident"
    if flags.get("fixed_old_wrong") and mor >= 55:
        return "redemption"
    if age >= 72 and h >= 60 and nq >= 65.0:
        return "healthy_longevity"
    if bonds >= 72 and (flags.get("married") or flags.get("has_child")):
        return "family_person"
    if sm >= 1.15 and mind <= 40:
        return "genius_on_edge"
    if money >= 78 and mor >= 50 and not has_shady and has_biz:
        return "self_made"
    if money >= 78 and (bonds <= 40 or mind <= 38):
        return "golden_cage"
    if money >= 68 and mor <= 38:
        return "price_of_ambition"
    if bonds <= 30 and mor <= 38:
        return "outcast"
    if bonds <= 36 and money >= 40:
        return "lone_wolf"
    if flags.get("burned_out") and h <= 40:
        return "burned_out"
    if mind <= 32:
        return "shadow_mind"
    if mor >= 68 and 30 <= money <= 75 and not has_shady:
        return "honest_worker"
    if mor >= 74 and money <= 44:
        return "clean_hands"
    return "ordinary_life"


def check_assets() -> None:
    pngs = sorted(
        glob.glob(f"{ROOT}/assets/sprites/*.png")
        + glob.glob(f"{ROOT}/assets/backgrounds/*.png")
        + glob.glob(f"{ROOT}/assets/pixel_art/avatars/*.png")
    )
    assert len(pngs) == 52, f"Expected 52 PNGs (37 core + 15 avatars), got {len(pngs)}"
    expected_avatars = {f"avatar_{s}_{b}.png" for s in AVATAR_STAGES for b in AVATAR_BUILDS}
    found_avatars = {os.path.basename(p) for p in glob.glob(f"{ROOT}/assets/pixel_art/avatars/*.png")}
    assert found_avatars == expected_avatars, f"Avatar mismatch: {found_avatars ^ expected_avatars}"

    for p in pngs:
        bn = os.path.basename(p)
        im = Image.open(p).convert("RGBA")
        if bn.startswith("hero_"):
            assert im.size == (256, 64), (bn, im.size)
        elif bn.startswith("avatar_"):
            assert im.size == (64, 64), (bn, im.size)
        elif bn == "icon_app.png":
            assert im.size == (64, 64), (bn, im.size)
        elif bn == "icon_app_192.png":
            assert im.size == (192, 192), (bn, im.size)
        elif bn.startswith("icon_"):
            assert im.size == (16, 16), (bn, im.size)
        else:
            assert im.size == (640, 200), (bn, im.size)
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                assert a in (0, 255), (bn, x, y, a)
                if a == 255:
                    assert (r, g, b) in PALETTE, (bn, (r, g, b))
    wavs = sorted(os.path.basename(p) for p in glob.glob(f"{ROOT}/assets/audio/*.wav"))
    expected_wavs = sorted([
        "sfx_click.wav", "sfx_step.wav", "sfx_stat_info.wav", "sfx_week_tick.wav",
        "sfx_stage_up.wav", "sfx_ending_good.wav", "sfx_ending_bad.wav",
    ])
    assert wavs == expected_wavs, f"WAV mismatch: {wavs}"
    for name in wavs:
        with wave.open(os.path.join(ROOT, "assets", "audio", name), "r") as wf:
            assert wf.getnchannels() == 1 and wf.getsampwidth() == 2 and wf.getnframes() > 0
    assert os.path.exists(os.path.join(ROOT, "assets", "fonts", "pixel_cyrillic.otf"))
    print("PASS: 52 palette-locked PNGs (incl. 15 64x64 avatars), 7 WAV SFX, and pixel_cyrillic.otf verified")


def check_choices() -> None:
    gs_src = open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd"), encoding="utf-8").read()
    m = re.search(r"const ALL_FLAGS: Array\[String\] = \[(.*?)\]", gs_src, re.S)
    assert m, "ALL_FLAGS missing in game_state.gd"
    known_flags = set(re.findall(r'"([^"]+)"', m.group(1)))

    seen_ids = set()
    total = 0
    total_food = 0
    total_echo = 0
    for fname, stage_key, min_count in CHOICE_SPECS:
        path = os.path.join(ROOT, "data", "choices", fname)
        assert os.path.exists(path), f"Missing {path}"
        items = json.load(open(path, encoding="utf-8"))
        assert len(items) >= min_count, f"{fname}: got {len(items)}, need >= {min_count}"
        food_cnt = 0
        echo_cnt = 0
        for item in items:
            cid = item["id"]
            assert cid not in seen_ids, f"Duplicate choice ID: {cid}"
            seen_ids.add(cid)
            assert item["stage"] == stage_key, (cid, item["stage"], stage_key)
            for req_key in ("title", "pro_text", "con_text", "effects", "weight", "min_age", "max_age"):
                assert req_key in item, (cid, req_key)
            txt_blob = f"{item['title']} {item['pro_text']} {item['con_text']}"
            assert "TODO" not in txt_blob and "Выбор 1" not in txt_blob and "Здесь будет" not in txt_blob
            assert item["min_age"] <= item["max_age"], cid
            for fk in ("required_flags", "forbid_flags", "add_flags", "remove_flags"):
                for fl in item.get(fk, []):
                    assert fl in known_flags, f"Unknown flag '{fl}' in {cid}.{fk}"
            if item["category"] == "food":
                food_cnt += 1
                assert isinstance(item.get("nutrition"), dict), f"Food choice missing nutrition: {cid}"
            ec = item.get("echo")
            if isinstance(ec, dict):
                echo_cnt += 1
                assert 4 <= ec["delay_min_weeks"] <= ec["delay_max_weeks"] <= 50, cid
                for fl in ec.get("add_flags", []):
                    assert fl in known_flags, f"Unknown echo flag '{fl}' in {cid}"
        assert 8 <= food_cnt <= 12, f"{fname}: food_cnt={food_cnt}, expected 8..12"
        total += len(items)
        total_food += food_cnt
        total_echo += echo_cnt
        print(f"  OK {fname}: {len(items)} choices ({food_cnt} food, {echo_cnt} echoes)")
    print(f"PASS: 6 modular choice JSONs valid ({total} total, {total_food} food, {total_echo} echoes)")


def check_endings() -> None:
    endings = json.load(open(os.path.join(ROOT, "data", "endings.json"), encoding="utf-8"))
    ids = [e["id"] for e in endings]
    titles = [e["title"] for e in endings]
    assert ids == EXPECTED_ENDINGS, f"Ending IDs mismatch: {ids}"
    for req_title in REQUIRED_ENDING_TITLES:
        assert req_title in titles, f"Missing required ending title: {req_title}"
    cases = [
        ("early_death", {"health": 0, "mind": 50, "morality": 50, "money": 50, "bonds": 50}, {}, 30, 55.0, 1.0, "health_zero"),
        ("fatal_incident", {"health": 50, "mind": 50, "morality": 50, "money": 50, "bonds": 50}, {}, 25, 55.0, 1.0, "fatal"),
        ("redemption", {"health": 50, "mind": 50, "morality": 60, "money": 50, "bonds": 50}, {"fixed_old_wrong": True}, 60, 55.0, 1.0, "old_age"),
        ("healthy_longevity", {"health": 68, "mind": 60, "morality": 60, "money": 50, "bonds": 55}, {}, 76, 74.0, 1.1, "old_age"),
        ("family_person", {"health": 55, "mind": 60, "morality": 60, "money": 55, "bonds": 76}, {"married": True}, 68, 55.0, 1.0, "old_age"),
        ("genius_on_edge", {"health": 55, "mind": 35, "morality": 55, "money": 60, "bonds": 50}, {}, 62, 75.0, 1.18, "old_age"),
        ("self_made", {"health": 55, "mind": 60, "morality": 60, "money": 82, "bonds": 55}, {"owns_business": True}, 66, 55.0, 1.0, "old_age"),
        ("golden_cage", {"health": 55, "mind": 50, "morality": 60, "money": 82, "bonds": 34}, {}, 66, 55.0, 1.0, "old_age"),
        ("price_of_ambition", {"health": 55, "mind": 50, "morality": 30, "money": 72, "bonds": 50}, {}, 66, 55.0, 1.0, "old_age"),
        ("outcast", {"health": 55, "mind": 50, "morality": 30, "money": 30, "bonds": 25}, {}, 66, 55.0, 1.0, "old_age"),
        ("lone_wolf", {"health": 55, "mind": 50, "morality": 55, "money": 48, "bonds": 30}, {}, 66, 55.0, 1.0, "old_age"),
        ("burned_out", {"health": 35, "mind": 50, "morality": 55, "money": 48, "bonds": 55}, {"burned_out": True}, 66, 55.0, 1.0, "old_age"),
        ("shadow_mind", {"health": 55, "mind": 28, "morality": 55, "money": 48, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"),
        ("honest_worker", {"health": 55, "mind": 55, "morality": 72, "money": 50, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"),
        ("clean_hands", {"health": 55, "mind": 55, "morality": 78, "money": 25, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"),
        ("ordinary_life", {"health": 55, "mind": 55, "morality": 55, "money": 50, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"),
    ]
    for exp_id, st, fl, age, nq, sm, cause in cases:
        got = resolve_ending(st, fl, age, nq, sm, cause)
        assert got == exp_id, f"Expected {exp_id}, got {got}"
    print("PASS: All 16 / 16 v1.4.0 endings synthetically verified")


def check_gdscript_and_metadata() -> None:
    bad_patterns = [
        (r"\byield\s*\(", "Godot 3 yield"),
        (r"(?<!@)\bonready\s+var\b", "Godot 3 onready var"),
        (r"(?<!@)\bexport\s+var\b", "Godot 3 export var"),
        (r"\bKinematicBody2D\b", "Godot 3 KinematicBody2D"),
        (r"\.instance\s*\(", "Godot 3 .instance()"),
        (r"\bemit_signal\s*\(", "Godot 3 emit_signal()"),
        (r"\bTODO\b", "TODO marker"),
        (r"^\s*pass\s*$", "stub pass"),
    ]
    gd_files = sorted(glob.glob(f"{ROOT}/scripts/**/*.gd", recursive=True) + glob.glob(f"{ROOT}/systems/**/*.gd", recursive=True))
    for gf in gd_files:
        txt = open(gf, encoding="utf-8").read()
        for pat, label in bad_patterns:
            m = re.search(pat, txt, re.M)
            assert not m, f"{label} in {gf}: {m.group(0)}"

    proj = open(os.path.join(ROOT, "project.godot"), encoding="utf-8").read()
    assert 'config/version="1.4.0"' in proj and 'config/name="The Cost"' in proj
    exp = open(os.path.join(ROOT, "export_presets.cfg"), encoding="utf-8").read()
    assert 'version/code=6' in exp and 'version/name="1.4.0"' in exp and 'package/name="The Cost"' in exp
    gs = open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd"), encoding="utf-8").read()
    assert 'APP_VERSION: String = "1.4.0"' in gs and "SAVE_VERSION: int = 5" in gs
    mm = open(os.path.join(ROOT, "scenes", "MainMenu.tscn"), encoding="utf-8").read()
    assert 'text = "v1.4.0"' in mm and 'text = "THE COST"' in mm
    assert os.path.exists(os.path.join(ROOT, "scenes", "GalleryScreen.tscn"))
    mp_src = open(os.path.join(ROOT, "systems", "MetaProgress.gd"), encoding="utf-8").read()
    ach_ids = re.findall(r'\{"id":\s*"([^"]+)"', mp_src)
    assert len(ach_ids) == 14, f"Expected 14 achievements in MetaProgress.gd, got {len(ach_ids)}"
    uc = open(os.path.join(ROOT, "systems", "UpdateChecker.gd"), encoding="utf-8").read()
    assert "https://api.github.com/repos/CilaNim/cena-vybora/releases/latest" in uc
    print(f"PASS: {len(gd_files)} GDScript 2.0 files, version 1.4.0 (code=6), 14 achievements, GalleryScreen, and UpdateChecker URL verified")


def main() -> None:
    check_assets()
    check_choices()
    check_endings()
    check_gdscript_and_metadata()
    print("ALL PROJECT VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
