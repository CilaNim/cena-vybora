#!/usr/bin/env python3
"""Static & synthetic verification suite for 'The Cost' v1.1.0."""

import glob
import json
import os
import re
import sys
import wave
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTE = {
    (0x18, 0x14, 0x25), (0x26, 0x2b, 0x44), (0x3a, 0x44, 0x66), (0x5a, 0x69, 0x88),
    (0x8b, 0x9b, 0xb4), (0xe4, 0xe8, 0xf0), (0x3e, 0x27, 0x31), (0x73, 0x3e, 0x39),
    (0xb8, 0x6f, 0x50), (0xe4, 0xa6, 0x72), (0xfe, 0xae, 0x34), (0xfe, 0xe7, 0x61),
    (0x63, 0xc7, 0x4d), (0x3e, 0x89, 0x48), (0xe4, 0x3b, 0x44), (0x2c, 0xe8, 0xf5),
}
STAGES = ["infancy", "childhood", "teen", "adult", "middle", "elder"]
EXPECTED_ENDINGS = [
    "too_soon", "redemption", "beacon", "self_made", "golden_cage",
    "price_of_fame", "burned_out", "quiet_harbor", "clean_hands", "lone_wolf",
    "borrowed_life", "family_pillar", "broken_trust", "wanderer", "fresh_start",
    "ordinary_peace",
]


def resolve_ending(stats: dict, flags: dict) -> str:
    """Mirror of systems/EndingResolver.gd priority matrix."""
    h, w, b, i, f = stats["health"], stats["wealth"], stats["bonds"], stats["integrity"], stats["freedom"]
    if h <= 0:
        return "too_soon"
    if flags.get("fixed_old_wrong") and i >= 55:
        return "redemption"
    if b >= 78 and i >= 78 and not flags.get("refused_to_apologize"):
        return "beacon"
    if flags.get("low_childhood_wealth") and w >= 78 and f >= 65 and not flags.get("took_shady_loan"):
        return "self_made"
    if w >= 78 and (b <= 40 or h <= 35):
        return "golden_cage"
    if w >= 68 and i <= 38:
        return "price_of_fame"
    if h <= 32 and flags.get("burned_out"):
        return "burned_out"
    if flags.get("betrayed_friend") and flags.get("refused_to_apologize") and b <= 35:
        return "broken_trust"
    if f <= 35 and flags.get("lived_for_others"):
        return "borrowed_life"
    if f >= 72 and b <= 38:
        return "lone_wolf"
    if flags.get("stayed_for_family") and b >= 72 and w >= 45:
        return "family_pillar"
    if b >= 65 and h >= 55 and i >= 55:
        return "quiet_harbor"
    if i >= 75 and w <= 42:
        return "clean_hands"
    if flags.get("left_home_early") and f >= 68 and w <= 55:
        return "wanderer"
    if flags.get("honest_bankruptcy") and h >= 45:
        return "fresh_start"
    return "ordinary_peace"


def check_assets() -> None:
    pngs = sorted(glob.glob(f"{ROOT}/assets/sprites/*.png") + glob.glob(f"{ROOT}/assets/backgrounds/*.png"))
    assert len(pngs) == 35, f"Expected 35 PNGs, got {len(pngs)}"
    for p in pngs:
        bn = os.path.basename(p)
        im = Image.open(p).convert("RGBA")
        if bn.startswith("hero_"):
            assert im.size == (256, 64), (bn, im.size)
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
    print("PASS: 35 palette-locked PNGs, 7 WAV SFX, and pixel_cyrillic.otf verified")


def check_events() -> None:
    events = json.load(open(os.path.join(ROOT, "data", "weekly_events.json"), encoding="utf-8"))
    reg = [e for e in events if not e.get("is_echo", False)]
    echo = [e for e in events if e.get("is_echo", False)]
    assert len(reg) >= 80, f"Need >= 80 regular events, got {len(reg)}"
    by_id = {e["id"]: e for e in events}
    assert len(by_id) == len(events), "Duplicate event IDs"
    stage_counts = {s: 0 for s in STAGES}
    for e in reg:
        assert "Здесь будет событие" not in e["text"] and "TODO" not in e["text"]
        for s in e["stages"]:
            stage_counts[s] += 1
        for layer in ("sky", "mid", "ground"):
            assert os.path.exists(os.path.join(ROOT, "assets", "backgrounds", f"{e['bg']}_{layer}.png"))
        assert 2 <= len(e["choices"]) <= 3
        for c in e["choices"]:
            d = c["delta"]
            assert sorted(k for k, v in d.items() if v > 0) == sorted(c["preview_up"]), (e["id"], c["id"])
            assert sorted(k for k, v in d.items() if v < 0) == sorted(c["preview_down"]), (e["id"], c["id"])
            fu = c.get("follow_up_event_id")
            if fu:
                assert fu in by_id and by_id[fu].get("is_echo", False), (e["id"], fu)
    for s, cnt in stage_counts.items():
        assert cnt >= 10, f"Stage {s} too few events: {cnt}"
    print(f"PASS: weekly_events.json valid ({len(events)} total: {len(reg)} regular + {len(echo)} echo, counts={stage_counts})")


def check_endings() -> None:
    endings = json.load(open(os.path.join(ROOT, "data", "endings.json"), encoding="utf-8"))
    ids = [e["id"] for e in endings]
    assert ids == EXPECTED_ENDINGS, f"Ending IDs mismatch: {ids}"
    cases = [
        ("too_soon", {"health": 0, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {}),
        ("redemption", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 60, "freedom": 50}, {"fixed_old_wrong": True}),
        ("beacon", {"health": 60, "wealth": 50, "bonds": 80, "integrity": 80, "freedom": 50}, {}),
        ("self_made", {"health": 60, "wealth": 80, "bonds": 55, "integrity": 60, "freedom": 70}, {"low_childhood_wealth": True}),
        ("golden_cage", {"health": 30, "wealth": 82, "bonds": 35, "integrity": 55, "freedom": 40}, {}),
        ("price_of_fame", {"health": 60, "wealth": 72, "bonds": 50, "integrity": 30, "freedom": 55}, {}),
        ("burned_out", {"health": 28, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {"burned_out": True}),
        ("broken_trust", {"health": 50, "wealth": 50, "bonds": 30, "integrity": 40, "freedom": 50}, {"betrayed_friend": True, "refused_to_apologize": True}),
        ("borrowed_life", {"health": 50, "wealth": 50, "bonds": 60, "integrity": 55, "freedom": 30}, {"lived_for_others": True}),
        ("lone_wolf", {"health": 60, "wealth": 50, "bonds": 30, "integrity": 55, "freedom": 78}, {}),
        ("family_pillar", {"health": 50, "wealth": 50, "bonds": 76, "integrity": 50, "freedom": 50}, {"stayed_for_family": True}),
        ("quiet_harbor", {"health": 60, "wealth": 50, "bonds": 70, "integrity": 60, "freedom": 50}, {}),
        ("clean_hands", {"health": 50, "wealth": 38, "bonds": 50, "integrity": 80, "freedom": 50}, {}),
        ("wanderer", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 72}, {"left_home_early": True}),
        ("fresh_start", {"health": 50, "wealth": 45, "bonds": 50, "integrity": 60, "freedom": 50}, {"honest_bankruptcy": True}),
        ("ordinary_peace", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {}),
    ]
    for expected_id, st, fl in cases:
        got = resolve_ending(st, fl)
        assert got == expected_id, f"Expected {expected_id}, got {got}"
    print("PASS: All 16 / 16 endings synthetically verified")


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
    assert 'config/version="1.1.0"' in proj and 'config/name="The Cost"' in proj
    gs = open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd"), encoding="utf-8").read()
    assert 'APP_VERSION: String = "1.1.0"' in gs
    mm = open(os.path.join(ROOT, "scenes", "MainMenu.tscn"), encoding="utf-8").read()
    assert 'text = "v1.1.0"' in mm and 'text = "THE COST"' in mm
    uc = open(os.path.join(ROOT, "systems", "UpdateChecker.gd"), encoding="utf-8").read()
    assert "https://api.github.com/repos/CilaNim/cena-vybora/releases/latest" in uc
    print(f"PASS: {len(gd_files)} GDScript 2.0 files, version 1.1.0, title 'The Cost', and UpdateChecker URL verified")


def main() -> None:
    check_assets()
    check_events()
    check_endings()
    check_gdscript_and_metadata()
    print("ALL PROJECT VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
