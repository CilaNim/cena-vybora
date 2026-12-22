# Skill: Mobile Landscape UX, Safe Area & Android Export (Godot 4.3+)

Unified reference merged and deduplicated from:
- `haxqer/godot-skill` (`game_ui.md`, `export_targets.md`)
- `c3-hoge-fuga-piyo/godot-safe-area-rect` (`safe_area_rect.gd`)
- `lunsokhasovan/notchz` (`Notchz.gd`)
- `dulvui/godot-android-export` (`README.md`)

## 1. Landscape Stretch & Multi-Aspect Strategy

- Base virtual viewport: `640 x 360` (16:9 landscape, `window/handheld/orientation=0`).
- `window/stretch/mode="canvas_items"`, `window/stretch/aspect="expand"`.
  - On 20:9 phones (e.g., `2400x1080`), Godot expands the logical width to `800 x 360` with zero black bars.
  - Background layers must fill/tile dynamically across the expanded width.
  - UI panels anchor inward from screen edges (`PRESET_FULL_RECT` / `PRESET_BOTTOM_WIDE` / `PRESET_TOP_WIDE`) instead of hardcoded coordinates.

## 2. Display Safe Area (`MarginContainer` Pattern)

Use `DisplayServer.get_display_safe_area()` converted from physical window pixels to logical viewport coordinates so HUD and bottom choices never collide with camera cutouts, punch-holes, or Android gesture bars:

```gdscript
class_name SafeAreaMarginContainer
extends MarginContainer

@export var base_left: int = 8
@export var base_top: int = 6
@export var base_right: int = 8
@export var base_bottom: int = 6

func apply_safe_area() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	var win_pos: Vector2i = DisplayServer.window_get_position()
	var vp_size: Vector2 = get_viewport_rect().size
	if win_size.x <= 0 or win_size.y <= 0 or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		_set_margins(base_left, base_top, base_right, base_bottom)
		return
	var scale_x: float = vp_size.x / float(win_size.x)
	var scale_y: float = vp_size.y / float(win_size.y)
	var inset_l: float = maxf(0.0, float(safe.position.x - win_pos.x) * scale_x)
	var inset_t: float = maxf(0.0, float(safe.position.y - win_pos.y) * scale_y)
	var inset_r: float = maxf(0.0, float((win_pos.x + win_size.x) - safe.end.x) * scale_x)
	var inset_b: float = maxf(0.0, float((win_pos.y + win_size.y) - safe.end.y) * scale_y)
	# Cap desktop multi-monitor artifacts safely while preserving mobile insets.
	if not OS.has_feature("mobile"):
		inset_l = 0.0
		inset_t = 0.0
		inset_r = 0.0
		inset_b = 0.0
	_set_margins(
		base_left + int(ceilf(inset_l)),
		base_top + int(ceilf(inset_t)),
		base_right + int(ceilf(inset_r)),
		base_bottom + int(ceilf(inset_b))
	)
```

- Recompute on `_ready()`, `get_viewport().size_changed`, and `NOTIFICATION_WM_SIZE_CHANGED`.
- On mobile, never assume cutouts exist only at the top — in landscape, notches and gesture bars appear on left, right, and bottom edges.

## 3. Touch UI & Input Ergonomics

- Enable both `input_devices/pointing/emulate_touch_from_mouse=true` and `emulate_mouse_from_touch=true` for seamless desktop/mobile verification.
- Minimum comfortable tap target height in `640x360` logical space: `>= 52–68 px` for primary choice cards, `>= 28–32 px` for secondary icon toggles.
- Never rely on hover-only tooltips to communicate consequences — show preview icons and `[Цена]` directly on the card face.
- Use `mouse_filter = Control.MOUSE_FILTER_IGNORE` on passive overlays, banners, and parallax containers so touch events always reach active buttons.
- Disable default grey Godot theme; bind a palette-locked `Theme` resource (`game_theme.tres`) with crisp `StyleBoxFlat` borders and readable `normal` / `hover` / `pressed` / `focus` states.

## 4. Android Export Preset Checklist (`export_presets.cfg`)

- Renderer: `gl_compatibility` (maximum Android GPU support, lightweight 2D shader footprint).
- Architectures: `arm64-v8a=true`, `armeabi-v7a=true`.
- Package name: reverse-DNS ASCII (`com.cenavybora.game`).
- Orientation: landscape (`display/window/handheld/orientation=0`).
- Screen options: `immersive_mode=true`, `support_small/normal/large/xlarge=true`.
- Exclude dev directories: `exclude_filter="skills/*,tools/*,tests/*"`.
- Keep keystore secrets out of git; inject debug/release signing via environment or Godot Editor export settings.
- Permissions: leave internet/storage permissions off for a purely offline narrative game (minimal Play Store privacy surface).
- Verify exported builds on both 16:9 and 20:9 aspect ratios with simulated display cutouts.
