class_name AvatarDisplay
extends PanelContainer

## Crisp 64x64 pixel-art portrait widget (Nearest filter) aging across 5 stages and 3 BMI builds.

signal avatar_pressed

const AVATAR_TEXTURES: Dictionary = {
	"infant_thin": preload("res://assets/pixel_art/avatars/avatar_infant_thin.png"),
	"infant_normal": preload("res://assets/pixel_art/avatars/avatar_infant_normal.png"),
	"infant_heavy": preload("res://assets/pixel_art/avatars/avatar_infant_heavy.png"),
	"child_thin": preload("res://assets/pixel_art/avatars/avatar_child_thin.png"),
	"child_normal": preload("res://assets/pixel_art/avatars/avatar_child_normal.png"),
	"child_heavy": preload("res://assets/pixel_art/avatars/avatar_child_heavy.png"),
	"teen_thin": preload("res://assets/pixel_art/avatars/avatar_teen_thin.png"),
	"teen_normal": preload("res://assets/pixel_art/avatars/avatar_teen_normal.png"),
	"teen_heavy": preload("res://assets/pixel_art/avatars/avatar_teen_heavy.png"),
	"adult_thin": preload("res://assets/pixel_art/avatars/avatar_adult_thin.png"),
	"adult_normal": preload("res://assets/pixel_art/avatars/avatar_adult_normal.png"),
	"adult_heavy": preload("res://assets/pixel_art/avatars/avatar_adult_heavy.png"),
	"elder_thin": preload("res://assets/pixel_art/avatars/avatar_elder_thin.png"),
	"elder_normal": preload("res://assets/pixel_art/avatars/avatar_elder_normal.png"),
	"elder_heavy": preload("res://assets/pixel_art/avatars/avatar_elder_heavy.png"),
}

var _portrait: TextureRect = null
var _gen_label: Label = null
var _current_key: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(46, 46)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#181425")
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 2
	st.border_color = Color("#feae34")
	st.content_margin_left = 1
	st.content_margin_top = 1
	st.content_margin_right = 1
	st.content_margin_bottom = 1
	add_theme_stylebox_override("panel", st)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(func() -> void:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "sfx_stat_info", -6.0)
		avatar_pressed.emit()
	)
	add_child(btn)

	_portrait = TextureRect.new()
	_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)

	_gen_label = Label.new()
	_gen_label.text = "П1"
	_gen_label.add_theme_color_override("font_color", Color("#fee761"))
	_gen_label.add_theme_color_override("font_shadow_color", Color("#181425"))
	_gen_label.add_theme_constant_override("shadow_offset_x", 1)
	_gen_label.add_theme_constant_override("shadow_offset_y", 1)
	_gen_label.add_theme_font_size_override("font_size", 16)
	_gen_label.position = Vector2(2, 26)
	_gen_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gen_label)

	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.get("nutrition_system") != null:
		update_avatar(int(gs.get("age")), float(gs.get("nutrition_system").bmi), int(gs.get("generation")))


static func get_avatar_stage(target_age: int) -> String:
	if target_age <= 2:
		return "infant"
	if target_age <= 11:
		return "child"
	if target_age <= 17:
		return "teen"
	if target_age <= 59:
		return "adult"
	return "elder"


static func get_build_for_bmi(target_bmi: float, target_age: int = 20) -> String:
	if target_age < 6:
		return "normal"
	if target_bmi < 18.5:
		return "thin"
	if target_bmi > 28.0:
		return "heavy"
	return "normal"


func get_current_key() -> String:
	return _current_key


func update_avatar(target_age: int, target_bmi: float, generation: int = 1) -> void:
	var stage_key: String = get_avatar_stage(target_age)
	var build_key: String = get_build_for_bmi(target_bmi, target_age)
	var full_key: String = "%s_%s" % [stage_key, build_key]
	if full_key != _current_key:
		_current_key = full_key
		if _portrait != null and AVATAR_TEXTURES.has(full_key):
			_portrait.texture = AVATAR_TEXTURES[full_key]
	if _gen_label != null:
		_gen_label.text = "П%d" % maxi(1, generation)
		_gen_label.visible = generation >= 2
