class_name HudBar
extends PanelContainer

## Compact 2-row interactive HUD with aging BMI pixel avatar, 5 clickable stat bars, and nutrition strip.

signal stat_pressed(stat_key: String)
signal nutrition_pressed
signal history_pressed
signal mute_toggled(is_muted: bool)

const ICON_HISTORY: Texture2D = preload("res://assets/sprites/icon_history.png")
const ICON_FOOD: Texture2D = preload("res://assets/sprites/icon_food.png")

const STAT_META: Array[Dictionary] = [
	{"key": "health", "icon": preload("res://assets/sprites/icon_health.png"), "color": Color("#63c74d")},
	{"key": "mind", "icon": preload("res://assets/sprites/icon_mind.png"), "color": Color("#2ce8f5")},
	{"key": "morality", "icon": preload("res://assets/sprites/icon_integrity.png"), "color": Color("#e4e8f0")},
	{"key": "money", "icon": preload("res://assets/sprites/icon_wealth.png"), "color": Color("#feae34")},
	{"key": "bonds", "icon": preload("res://assets/sprites/icon_bonds.png"), "color": Color("#e4a672")},
]

var _avatar: AvatarDisplay = null
var _bars: Dictionary = {}
var _values: Dictionary = {}
var _time_label: Label = null
var _mute_button: Button = null
var _nutrition_label: Label = null
var _stage_label: Label = null


func _ready() -> void:
	_build_layout()
	update_stats(GameState.stats)
	update_nutrition(GameState.get_nutrition_snapshot())
	update_time(GameState.age, GameState.week, GameState.current_stage, GameState.is_fast_mode, GameState.generation)
	update_avatar(GameState.age, GameState.nutrition_system.bmi, GameState.generation)


func _build_layout() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.0941176, 0.0784314, 0.145098, 0.94)
	panel_style.border_width_left = 1
	panel_style.border_width_top = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color("#3a4466")
	panel_style.content_margin_left = 4
	panel_style.content_margin_right = 4
	panel_style.content_margin_top = 2
	panel_style.content_margin_bottom = 2
	add_theme_stylebox_override("panel", panel_style)

	var outer_hbox := HBoxContainer.new()
	outer_hbox.add_theme_constant_override("separation", 5)
	add_child(outer_hbox)

	_avatar = AvatarDisplay.new()
	_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_avatar.avatar_pressed.connect(func() -> void: nutrition_pressed.emit())
	outer_hbox.add_child(_avatar)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 2)
	outer_hbox.add_child(root_vbox)

	# Row 1: 5 clickable stat sliders + time/gen + History + Mute
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 3)
	root_vbox.add_child(hbox)

	for meta in STAT_META:
		var stat_key: String = str(meta["key"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(66, 22)
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b_norm := StyleBoxFlat.new()
		b_norm.bg_color = Color(0.14902, 0.168627, 0.266667, 0.90)
		b_norm.border_width_left = 1
		b_norm.border_width_top = 1
		b_norm.border_width_right = 1
		b_norm.border_width_bottom = 1
		b_norm.border_color = Color("#3a4466")
		b_norm.content_margin_left = 2
		b_norm.content_margin_right = 2
		b_norm.content_margin_top = 1
		b_norm.content_margin_bottom = 1
		btn.add_theme_stylebox_override("normal", b_norm)
		var b_hov := b_norm.duplicate() as StyleBoxFlat
		b_hov.border_color = Color("#feae34")
		btn.add_theme_stylebox_override("hover", b_hov)
		btn.add_theme_stylebox_override("pressed", b_hov)
		btn.pressed.connect(func() -> void: _on_stat_btn_pressed(stat_key))
		hbox.add_child(btn)

		var inner := HBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.add_theme_constant_override("separation", 2)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(inner)

		var icon_rect := TextureRect.new()
		icon_rect.texture = meta["icon"]
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.custom_minimum_size = Vector2(13, 13)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon_rect)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.step = 1.0
		bar.value = 50.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(22, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_box := StyleBoxFlat.new()
		bg_box.bg_color = Color("#181425")
		bar.add_theme_stylebox_override("background", bg_box)
		var fill_box := StyleBoxFlat.new()
		fill_box.bg_color = meta["color"]
		bar.add_theme_stylebox_override("fill", fill_box)
		inner.add_child(bar)

		var val_label := Label.new()
		val_label.custom_minimum_size = Vector2(21, 0)
		val_label.text = "50"
		val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_label.add_theme_color_override("font_color", Color("#e4e8f0"))
		val_label.add_theme_font_size_override("font_size", 16)
		val_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(val_label)

		_bars[stat_key] = bar
		_values[stat_key] = val_label

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(spacer)

	_time_label = Label.new()
	_time_label.text = "П1·0л·Н1"
	_time_label.add_theme_color_override("font_color", Color("#feae34"))
	_time_label.add_theme_font_size_override("font_size", 16)
	hbox.add_child(_time_label)

	var hist_btn := Button.new()
	hist_btn.text = "Лог"
	hist_btn.icon = ICON_HISTORY
	hist_btn.custom_minimum_size = Vector2(58, 22)
	hist_btn.focus_mode = Control.FOCUS_NONE
	hist_btn.add_theme_font_size_override("font_size", 16)
	hist_btn.pressed.connect(func() -> void: history_pressed.emit())
	hbox.add_child(hist_btn)

	_mute_button = Button.new()
	_mute_button.text = "ЗВ"
	_mute_button.custom_minimum_size = Vector2(28, 22)
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.add_theme_font_size_override("font_size", 16)
	_mute_button.pressed.connect(_on_mute_pressed)
	hbox.add_child(_mute_button)

	# Row 2: Clickable Nutrition / Body metrics strip + Stage badge
	var nut_btn := Button.new()
	nut_btn.custom_minimum_size = Vector2(0, 19)
	nut_btn.focus_mode = Control.FOCUS_NONE
	var n_norm := StyleBoxFlat.new()
	n_norm.bg_color = Color(0.14902, 0.168627, 0.266667, 0.78)
	n_norm.border_width_left = 1
	n_norm.border_width_top = 1
	n_norm.border_width_right = 1
	n_norm.border_width_bottom = 1
	n_norm.border_color = Color("#3a4466")
	n_norm.content_margin_left = 4
	n_norm.content_margin_right = 4
	n_norm.content_margin_top = 0
	n_norm.content_margin_bottom = 0
	nut_btn.add_theme_stylebox_override("normal", n_norm)
	var n_hov := n_norm.duplicate() as StyleBoxFlat
	n_hov.border_color = Color("#63c74d")
	nut_btn.add_theme_stylebox_override("hover", n_hov)
	nut_btn.add_theme_stylebox_override("pressed", n_hov)
	nut_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_stat_info", -6.0)
		nutrition_pressed.emit()
	)
	root_vbox.add_child(nut_btn)

	var nut_row := HBoxContainer.new()
	nut_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	nut_row.add_theme_constant_override("separation", 4)
	nut_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nut_btn.add_child(nut_row)

	var food_icon := TextureRect.new()
	food_icon.texture = ICON_FOOD
	food_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	food_icon.custom_minimum_size = Vector2(13, 13)
	food_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	food_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	food_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	food_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nut_row.add_child(food_icon)

	_nutrition_label = Label.new()
	_nutrition_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nutrition_label.text = "50 см | 3.4 кг | Пит: 65% | x1.00"
	_nutrition_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_nutrition_label.add_theme_color_override("font_color", Color("#e4e8f0"))
	_nutrition_label.add_theme_font_size_override("font_size", 16)
	_nutrition_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nut_row.add_child(_nutrition_label)

	_stage_label = Label.new()
	_stage_label.text = "Младенчество"
	_stage_label.add_theme_color_override("font_color", Color("#e4a672"))
	_stage_label.add_theme_font_size_override("font_size", 16)
	_stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nut_row.add_child(_stage_label)


func update_stats(new_stats: Dictionary) -> void:
	for meta in STAT_META:
		var stat_key: String = str(meta["key"])
		var value: int = clampi(int(new_stats.get(stat_key, 0)), 0, 100)
		if _bars.has(stat_key):
			(_bars[stat_key] as ProgressBar).value = float(value)
		if _values.has(stat_key):
			var lbl: Label = _values[stat_key]
			lbl.text = str(value)
			lbl.add_theme_color_override("font_color", Color("#e43b44") if value < 30 else Color("#e4e8f0"))


func update_nutrition(snapshot: Dictionary) -> void:
	if _nutrition_label == null:
		return
	var h: int = int(round(float(snapshot.get("height_cm", 50.0))))
	var w: float = float(snapshot.get("weight_kg", 3.4))
	var q: int = int(round(float(snapshot.get("nutrition_quality", 65.0))))
	var s: float = float(snapshot.get("success_modifier", 1.0))
	_nutrition_label.text = "Рост %d см | Вес %.1f | Пит %d%% | x%.2f" % [h, w, q, s]
	var col: Color = Color("#63c74d") if q > 70 else (Color("#e43b44") if q < 35 else Color("#e4e8f0"))
	_nutrition_label.add_theme_color_override("font_color", col)


func update_avatar(target_age: int, target_bmi: float, generation: int = 1) -> void:
	if _avatar != null:
		_avatar.update_avatar(target_age, target_bmi, generation)


func update_time(target_age: int, target_week: int, stage_key: String = "", is_fast_mode: bool = false, generation: int = 1) -> void:
	if _time_label != null:
		var gen_prefix: String = ("П%d·" % generation) if generation >= 2 else ""
		if is_fast_mode:
			_time_label.text = "%sГод %d" % [gen_prefix, target_age]
		else:
			_time_label.text = "%s%dл·Н%d" % [gen_prefix, target_age, target_week]
	if _stage_label != null and not stage_key.is_empty():
		_stage_label.text = GameState.get_stage_name(stage_key)


func _on_stat_btn_pressed(stat_key: String) -> void:
	AudioManager.play_sfx("sfx_stat_info", -6.0)
	stat_pressed.emit(stat_key)


func _on_mute_pressed() -> void:
	var muted: bool = AudioManager.toggle_mute()
	if _mute_button != null:
		_mute_button.text = "—" if muted else "ЗВ"
	mute_toggled.emit(muted)
