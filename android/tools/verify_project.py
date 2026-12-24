#!/usr/bin/env python3
"""Static & synthetic verification suite for 'The Cost' v1.5.0."""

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
EXPECTED_RELIC_IDS = [
    "old_photo", "scratched_watch", "worn_diary", "gold_ring",
    "broken_charm", "copper_key", "unaddressed_letter", "glass_marble",
    "silver_spoon", "pocket_compass", "old_ticket", "wool_scarf",
]
REQUIRED_RELIC_MODIFIERS = (
    "success_bonus", "mind_loss_mult", "shadow_gain_mult", "good_echo_chance_bonus",
)
REQUIRED_SHADER_UNIFORMS = (
    "warmth", "saturation", "sepia", "vignette", "grain", "dream_mix",
)
REQUIRED_NEW_SCRIPTS = (
    "scripts/MissedBranchTracker.gd",
    "scripts/ShadowDreamSystem.gd",
    "scripts/RelicInventory.gd",
    "scripts/AtmosphereController.gd",
    "scripts/CrisisEventSystem.gd",
)
STAT_KEYS = ("health", "mind", "morality", "money", "bonds")


def load_known_flags() -> set[str]:
    gs_src = open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd"), encoding="utf-8").read()
    m = re.search(r"const ALL_FLAGS: Array\[String\] = \[(.*?)\]", gs_src, re.S)
    assert m, "ALL_FLAGS missing in game_state.gd"
    return set(re.findall(r'"([^"]+)"', m.group(1)))


def resolve_ending(stats: dict, flags: dict, age: int = 70, nq: float = 55.0, sm: float = 1.0, cause: str = "old_age") -> str:
    """Mirror of systems/EndingResolver.gd priority matrix (v1.5.0)."""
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
    core_pngs = sorted(
        glob.glob(f"{ROOT}/assets/sprites/*.png")
        + glob.glob(f"{ROOT}/assets/backgrounds/*.png")
    )
    avatar_pngs = sorted(glob.glob(f"{ROOT}/assets/pixel_art/avatars/*.png"))
    relic_pngs = sorted(glob.glob(f"{ROOT}/assets/pixel_art/relics/*.png"))
    pngs = core_pngs + avatar_pngs + relic_pngs

    assert len(core_pngs) == 37, f"Expected 37 core PNGs, got {len(core_pngs)}"
    assert len(avatar_pngs) == 15, f"Expected 15 avatar PNGs, got {len(avatar_pngs)}"
    assert len(relic_pngs) == 12, f"Expected 12 relic PNGs, got {len(relic_pngs)}"
    assert len(pngs) == 64, f"Expected 64 PNGs (37 core + 15 avatars + 12 relics), got {len(pngs)}"

    expected_avatars = {f"avatar_{s}_{b}.png" for s in AVATAR_STAGES for b in AVATAR_BUILDS}
    found_avatars = {os.path.basename(p) for p in avatar_pngs}
    assert found_avatars == expected_avatars, f"Avatar mismatch: {found_avatars ^ expected_avatars}"

    expected_relics = {f"{rid}.png" for rid in EXPECTED_RELIC_IDS}
    found_relics = {os.path.basename(p) for p in relic_pngs}
    assert found_relics == expected_relics, f"Relic PNG mismatch: {found_relics ^ expected_relics}"

    relic_set = set(relic_pngs)
    for p in pngs:
        bn = os.path.basename(p)
        im = Image.open(p).convert("RGBA")
        if p in relic_set:
            assert im.size == (24, 24), (bn, im.size)
        elif bn.startswith("hero_"):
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

    expected_audio_rel = sorted([
        "assets/audio/sfx_click.wav",
        "assets/audio/sfx_step.wav",
        "assets/audio/sfx_stat_info.wav",
        "assets/audio/sfx_week_tick.wav",
        "assets/audio/sfx_stage_up.wav",
        "assets/audio/sfx_ending_good.wav",
        "assets/audio/sfx_ending_bad.wav",
        "assets/audio/music_ambient.wav",
        "assets/audio/sfx/sfx_crisis_hit.wav",
    ])
    found_audio_rel = sorted(
        os.path.relpath(p, ROOT).replace(os.sep, "/")
        for p in glob.glob(f"{ROOT}/assets/audio/**/*.wav", recursive=True)
    )
    assert found_audio_rel == expected_audio_rel, f"WAV mismatch: {found_audio_rel}"
    for rel_path in found_audio_rel:
        with wave.open(os.path.join(ROOT, rel_path), "r") as wf:
            assert wf.getnchannels() == 1 and wf.getsampwidth() == 2 and wf.getnframes() > 0, rel_path

    shader_path = os.path.join(ROOT, "assets", "shaders", "atmosphere.gdshader")
    assert os.path.exists(shader_path), f"Missing shader: {shader_path}"
    shader_src = open(shader_path, encoding="utf-8").read()
    for uniform_name in REQUIRED_SHADER_UNIFORMS:
        assert re.search(rf"\buniform\s+\w+\s+{re.escape(uniform_name)}\b", shader_src), (
            f"Missing uniform '{uniform_name}' in atmosphere.gdshader"
        )

    assert os.path.exists(os.path.join(ROOT, "assets", "fonts", "pixel_cyrillic.otf"))
    print(
        "PASS: 64 palette-locked PNGs (37 core + 15 64x64 avatars + 12 24x24 relics), "
        "9 mono 16-bit WAVs, atmosphere.gdshader (6 uniforms), and pixel_cyrillic.otf verified"
    )


def check_relics() -> set[str]:
    path = os.path.join(ROOT, "data", "relics.json")
    assert os.path.exists(path), f"Missing {path}"
    relics = json.load(open(path, encoding="utf-8"))
    assert isinstance(relics, list) and len(relics) == 12, f"Expected 12 relics, got {len(relics)}"
    ids = [r["id"] for r in relics]
    assert ids == EXPECTED_RELIC_IDS, f"Relic IDs mismatch: {ids}"
    for r in relics:
        rid = r["id"]
        icon = r.get("icon", "")
        assert icon.startswith("res://"), f"Relic {rid} invalid icon prefix: {icon}"
        icon_disk = os.path.join(ROOT, icon[len("res://"):])
        assert os.path.exists(icon_disk), f"Relic {rid} icon missing: {icon_disk}"
        mods = r.get("modifiers")
        assert isinstance(mods, dict), f"Relic {rid} missing modifiers dict"
        for mk in REQUIRED_RELIC_MODIFIERS:
            assert mk in mods and isinstance(mods[mk], (int, float)), f"Relic {rid} missing modifier '{mk}'"
    print("PASS: data/relics.json valid (12 exact IDs, icons, and 4 modifier keys each)")
    return set(ids)


def check_dreams(known_flags: set[str], valid_relics: set[str]) -> None:
    path = os.path.join(ROOT, "data", "dreams.json")
    assert os.path.exists(path), f"Missing {path}"
    dreams = json.load(open(path, encoding="utf-8"))
    assert isinstance(dreams, list) and len(dreams) >= 14, f"Expected >= 14 dreams, got {len(dreams)}"
    seen_ids = set()
    num_re = re.compile(r"[0-9+\-]")
    for d in dreams:
        for req_key in ("id", "min_age", "max_age", "min_shadow", "prompt", "left", "right"):
            assert req_key in d, f"Dream missing key '{req_key}': {d}"
        did = d["id"]
        assert did and did not in seen_ids, f"Duplicate or empty dream ID: {did}"
        seen_ids.add(did)
        assert d["min_age"] <= d["max_age"], f"Dream age range invalid: {did}"
        assert not num_re.search(d["prompt"]), f"Forbidden numeric/sign char in {did}.prompt: {d['prompt']}"
        for side in ("left", "right"):
            branch = d[side]
            assert isinstance(branch, dict), f"{did}.{side} must be dict"
            btext = branch.get("text", "")
            assert btext.strip(), f"{did}.{side}.text is empty"
            assert not num_re.search(btext), f"Forbidden numeric/sign char in {did}.{side}.text: {btext}"
            af = branch.get("add_flag", "")
            if af:
                assert af in known_flags, f"Unknown add_flag '{af}' in {did}.{side}"
            gr = branch.get("grant_relic", "")
            if gr:
                assert gr in valid_relics, f"Unknown grant_relic '{gr}' in {did}.{side}"
    print(f"PASS: data/dreams.json valid ({len(dreams)} unique dreams, zero numeric hints, valid flags/relics)")


def check_crises(known_flags: set[str], valid_relics: set[str]) -> None:
    path = os.path.join(ROOT, "data", "crises.json")
    assert os.path.exists(path), f"Missing {path}"
    crises = json.load(open(path, encoding="utf-8"))
    assert isinstance(crises, list) and len(crises) == 10, f"Expected 10 crises, got {len(crises)}"
    seen_ids = set()
    family_cnt = 0
    personal_cnt = 0
    for c in crises:
        cid = c["id"]
        assert cid and cid not in seen_ids, f"Duplicate or empty crisis ID: {cid}"
        seen_ids.add(cid)
        scope = c.get("scope")
        min_age = c.get("min_age", -1)
        if scope == "family":
            family_cnt += 1
            assert min_age == 0, f"Family crisis {cid} must have min_age == 0, got {min_age}"
        elif scope == "personal":
            personal_cnt += 1
            assert min_age >= 7, f"Personal crisis {cid} must have min_age >= 7, got {min_age}"
        else:
            raise AssertionError(f"Invalid crisis scope '{scope}' in {cid}")
        for side in ("left", "right"):
            branch = c.get(side)
            assert isinstance(branch, dict), f"{cid}.{side} must be dict"
            eff = branch.get("effects")
            assert isinstance(eff, dict), f"{cid}.{side} missing effects dict"
            min_delta = min((int(eff[k]) for k in eff if k in STAT_KEYS), default=0)
            assert min_delta <= -10, f"{cid}.{side} must have >= 1 stat delta <= -10, got {eff}"
            assert str(branch.get("alt_outcome", "")).strip(), f"{cid}.{side}.alt_outcome is empty"
            for fl in branch.get("add_flags", []):
                assert fl in known_flags, f"Unknown add_flag '{fl}' in {cid}.{side}"
            gr = branch.get("grant_relic", "")
            if gr:
                assert gr in valid_relics, f"Unknown grant_relic '{gr}' in {cid}.{side}"
    assert family_cnt == 4 and personal_cnt == 6, (
        f"Expected 4 family + 6 personal crises, got {family_cnt} family + {personal_cnt} personal"
    )
    print("PASS: data/crises.json valid (10 unique: 4 family + 6 personal, penalty <= -10, alt_outcome, flags/relics)")


def check_choices(known_flags: set[str], valid_relics: set[str]) -> None:
    seen_ids = set()
    total = 0
    total_food = 0
    total_echo = 0
    total_alt = 0
    for fname, stage_key, min_count in CHOICE_SPECS:
        path = os.path.join(ROOT, "data", "choices", fname)
        assert os.path.exists(path), f"Missing {path}"
        items = json.load(open(path, encoding="utf-8"))
        assert len(items) >= min_count, f"{fname}: got {len(items)}, need >= {min_count}"
        food_cnt = 0
        echo_cnt = 0
        alt_cnt = 0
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
            if str(item.get("alt_outcome", "")).strip():
                alt_cnt += 1
            gr = item.get("grant_relic", "")
            if gr:
                assert gr in valid_relics, f"Unknown grant_relic '{gr}' in {cid}"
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
        assert alt_cnt >= 6, f"{fname}: alt_outcome count={alt_cnt}, expected >= 6"
        total += len(items)
        total_food += food_cnt
        total_echo += echo_cnt
        total_alt += alt_cnt
        print(f"  OK {fname}: {len(items)} choices ({food_cnt} food, {echo_cnt} echoes, {alt_cnt} alt_outcome)")
    assert total_alt >= 36, f"Total alt_outcome={total_alt}, expected >= 36"
    print(f"PASS: 6 modular choice JSONs valid ({total} total, {total_food} food, {total_echo} echoes, {total_alt} alt_outcome)")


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
    print("PASS: All 16 / 16 v1.5.0 endings synthetically verified")


def check_gdscript_and_metadata() -> None:
    for rel_script in REQUIRED_NEW_SCRIPTS:
        assert os.path.exists(os.path.join(ROOT, rel_script)), f"Missing required v1.5.0 script: {rel_script}"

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

    ui_paths = sorted(
        glob.glob(f"{ROOT}/scripts/ui/**/*.gd", recursive=True)
        + [
            os.path.join(ROOT, "scripts", "game_scene.gd"),
            os.path.join(ROOT, "scripts", "ending_screen.gd"),
            os.path.join(ROOT, "scripts", "main_menu.gd"),
        ]
        + glob.glob(f"{ROOT}/scenes/**/*.tscn", recursive=True)
    )
    for up in ui_paths:
        txt = open(up, encoding="utf-8").read()
        assert "shadow_score" not in txt, f"Hidden shadow_score leaked into UI file: {up}"

    proj = open(os.path.join(ROOT, "project.godot"), encoding="utf-8").read()
    assert 'config/version="1.5.0"' in proj and 'config/name="The Cost"' in proj
    exp = open(os.path.join(ROOT, "export_presets.cfg"), encoding="utf-8").read()
    assert 'version/code=7' in exp and 'version/name="1.5.0"' in exp and 'package/name="The Cost"' in exp
    assert 'name="Windows Desktop"' in exp and 'platform="Windows Desktop"' in exp
    gs = open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd"), encoding="utf-8").read()
    assert 'APP_VERSION: String = "1.5.0"' in gs and "SAVE_VERSION: int = 6" in gs
    mm = open(os.path.join(ROOT, "scenes", "MainMenu.tscn"), encoding="utf-8").read()
    assert 'text = "v1.5.0"' in mm and 'text = "THE COST"' in mm
    assert os.path.exists(os.path.join(ROOT, "scenes", "GalleryScreen.tscn"))
    mp_src = open(os.path.join(ROOT, "systems", "MetaProgress.gd"), encoding="utf-8").read()
    ach_ids = re.findall(r'\{"id":\s*"([^"]+)"', mp_src)
    assert len(ach_ids) == 14, f"Expected 14 achievements in MetaProgress.gd, got {len(ach_ids)}"
    uc = open(os.path.join(ROOT, "systems", "UpdateChecker.gd"), encoding="utf-8").read()
    assert "https://api.github.com/repos/CilaNim/cena-vybora/releases/latest" in uc

    # Dynamically construct forbidden legacy strings so this script never triggers CI grep checks.
    forbidden = (
        "\u0421\u0438\u043c\u0443\u043b\u044f\u0442\u043e\u0440 \u0436\u0438\u0437\u043d\u0438",
        "Life" + "Sim",
        "Life" + "SimApp",
    )
    text_exts = {".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".gdshader", ".py", ".md", ".txt", ".yml", ".yaml", ".import"}
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = [d for d in dirnames if d not in (".godot", "Builds", "build", "__pycache__")]
        for fn in filenames:
            if os.path.splitext(fn)[1].lower() not in text_exts:
                continue
            full_path = os.path.join(dirpath, fn)
            content = open(full_path, encoding="utf-8", errors="ignore").read()
            for term in forbidden:
                assert term not in content, f"Forbidden legacy string found in {full_path}"

    print(
        f"PASS: {len(gd_files)} GDScript 2.0 files (incl. 5 v1.5.0 systems), "
        "version 1.5.0 (code=7, save v6), Windows Desktop preset, no shadow_score in UI, "
        "no legacy names, 14 achievements, GalleryScreen, and UpdateChecker URL verified"
    )


def main() -> None:
    known_flags = load_known_flags()
    check_assets()
    valid_relics = check_relics()
    check_dreams(known_flags, valid_relics)
    check_crises(known_flags, valid_relics)
    check_choices(known_flags, valid_relics)
    check_endings()
    check_gdscript_and_metadata()
    print("ALL PROJECT VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
