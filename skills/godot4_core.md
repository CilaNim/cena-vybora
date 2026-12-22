# Skill: Godot 4.3+ Core Architecture & GDScript 2.0

Unified reference merged and deduplicated from:
- `BlueBirdBack/godot-cursorrules` (`.cursorrules`)
- `haxqer/godot-skill` (`gdscript_conventions.md`, `architecture_templates.md`, `godot3_to_4.md`)
- `vl4dt/godot-skills` (`godot-architecture`, `godot-gdscript-patterns`, `godot-save-systems`)

## 1. Strict GDScript 2.0 Rules (Godot 4.3+)

- **Static typing everywhere:** type all member vars, parameters, return values, arrays (`Array[StoryEventData]`), and local variables where helpful (`var total: int = 0`).
- **Godot 4 annotations & syntax only:**
  - `@onready var label: Label = $Label` (never `onready var`)
  - `@export var base_padding: int = 8` (never `export var`)
  - `await get_tree().create_timer(0.4).timeout` (never `yield`)
  - `scene.instantiate()` (never `scene.instance()`)
  - `signal_name.emit(arg)` (never `emit_signal("...")`)
  - `CharacterBody2D` (never `KinematicBody2D`)
  - `super()` in overridden lifecycle methods when extending custom classes.
- **Naming conventions:**
  - Files & folders: `snake_case` (`game_state.gd`, `choice_card.gd`).
  - Scene nodes & `class_name`: `PascalCase` (`ParallaxStage`, `HeroSprite`, `ChoiceCard`).
  - Variables, functions, signals: `snake_case`; signals in past tense (`stats_changed`, `flag_set`, `ending_triggered`).
  - Constants: `ALL_CAPS_SNAKE_CASE`.
  - Enums: `PascalCase` type, `ALL_CAPS_SNAKE_CASE` values.

## 2. Scene Composition & Node Architecture

- **Composition over deep inheritance:** build focused scenes (`ChoiceCard.tscn`, `HudBar`) and compose them in `Main.tscn`.
- **Call down, signal up:** parent controllers call methods on children; children emit typed signals up without reaching into siblings or parent paths.
- **Autoload singletons (minimal, explicit):**
  - `GameState`: authoritative run state, stats clamped to `0..100`, flags dictionary, story/ending loading, persistence.
  - `AudioManager`: preloaded sound effects, pooled `AudioStreamPlayer` playback, mute toggle.
- **Resource data models:** use `class_name ... extends Resource` (`ChoiceData`, `StoryEventData`) to pass typed, validated structures from JSON loaders to UI nodes.
- **No dangling nodes or silent failures:** verify `FileAccess`, `JSON.parse_string`, and resource loads with `push_error()` rather than empty `pass` blocks.

## 3. Typed Signal Checklist

```gdscript
signal stats_changed(stats: Dictionary)
signal flag_set(flag_name: String)
signal event_changed(event: StoryEventData)
signal chapter_changed(chapter: int, chapter_name: String, age: int)
signal ending_triggered(ending: Dictionary)
```

- Pass lightweight data (IDs, Dictionaries, Resource references), never transient UI nodes.
- Connect signals in `_ready()` for dynamic children (`ChoiceCard.pressed.connect(...)`).
- Disconnect or rely on `queue_free()` lifecycle cleanly for dynamic children.

## 4. Resource Loading & Memory

- `preload()` for small, always-present scenes, icons, and SFX.
- `load()` for chapter-specific parallax layers or dynamic assets cached in a dictionary.
- Guard missing assets with explicit errors and non-crashing fallbacks.

## 5. JSON Persistence (`user://save.json`)

- Store saves in `user://save.json` (cross-platform writable path on Linux, Windows, Android).
- Include `"version": 1` for future migration safety.
- Atomic / backup mindset: verify JSON serialization succeeds before writing; validate parsed dictionary keys and types on load; clamp numeric stats to `0..100` on restore so corrupted saves cannot break invariants.
- Support `has_save()`, `save_game()`, `load_game()`, and `clear_save()`.
- On Android, avoid writing to `res://` (read-only inside APK/PCK); read story data from `res://data/*.json`, write player progress strictly to `user://`.

## 6. Godot 3 → 4 Anti-Pattern Audit

| Forbidden (Godot 3) | Required (Godot 4.3+) |
|---|---|
| `yield(timer, "timeout")` | `await timer.timeout` |
| `onready var x = $X` | `@onready var x: Node = $X` |
| `export var n = 1` | `@export var n: int = 1` |
| `emit_signal("sig", a)` | `sig.emit(a)` |
| `connect("sig", self, "_fn")` | `sig.connect(_fn)` |
| `scene.instance()` | `scene.instantiate()` |
| `KinematicBody2D` | `CharacterBody2D` |
| `File.new()` | `FileAccess.open(path, mode)` |
| `OS.get_window_safe_area()` | `DisplayServer.get_display_safe_area()` |
| `JSON.parse(s).result` | `JSON.parse_string(s)` |
