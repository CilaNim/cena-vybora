class_name HudBar
extends PanelContainer

## Interactive top HUD: 5 clickable stat buttons, compact age/week counter, History button, and mute toggle.

signal stat_pressed(stat_key: String)
signal history_pressed
signal mute_toggled(is_muted: bool)

const ICON_HISTORY: Texture2D = preload("res://assets/sprites/icon_history.png")

const STAT_META: Array[Dictionary] = [
	{"key": "health", "icon": preload("res://assets/sprites/icon_health.png"), "color": Color("#63c74d")},
	{"key": "wealth", "icon": preload("res://assets/sprites/icon_wealth.png"), "color": Color("#feae34")},
	{"key": "bonds", "icon": preload("res://assets/sprites/icon_bonds.png"), "color": Color("#e4a672")},
	{"key": "integrity", "icon": preload("res://assets/sprites/icon_integrity.png"), "color": Color("#e4e8f0")},
	{"key": "freedom", "icon": preload("res://assets/sprites/icon_freedom.png"), "color": Color("#2ce8f5")},
]

var _bars: Dictionary = {}
var _values: Dictionary = {}
var _time_label: Label = null
var _mute_button: Button = null


func _ready() -> void:
	_build_layout()
	update_stats(GameState.stats)
	update_time(GameState.age, GameState.week)


func _build_layout() -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.0941176, 0.0784314, 0.145098, 0.90)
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

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	add_child(hbox)

	for meta in STAT_META:
		var stat_key: String = str(meta["key"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78, 24)
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b_norm := StyleBoxFlat.new()
		b_norm.bg_color = Color(0.14902, 0.168627, 0.266667, 0.85)
		b_norm.border_width_left = 1
		b_norm.border_width_top = 1
		b_norm.border_width_right = 1
		b_norm.border_width_bottom = 1
		b_norm.border_color = Color("#3a4466")
		b_norm.content_margin_left = 3
		b_norm.content_margin_right = 3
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
		icon_rect.custom_minimum_size = Vector2(14, 14)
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
		bar.custom_minimum_size = Vector2(30, 8)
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
		val_label.custom_minimum_size = Vector2(24, 0)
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
	_time_label.text = "0л·Н1"
	_time_label.add_theme_color_override("font_color", Color("#feae34"))
	_time_label.add_theme_font_size_override("font_size", 16)
	hbox.add_child(_time_label)

	var hist_btn := Button.new()
	hist_btn.text = "Журн."
	hist_btn.icon = ICON_HISTORY
	hist_btn.custom_minimum_size = Vector2(76, 24)
	hist_btn.focus_mode = Control.FOCUS_NONE
	hist_btn.add_theme_font_size_override("font_size", 16)
	hist_btn.pressed.connect(func() -> void: history_pressed.emit())
	hbox.add_child(hist_btn)

	_mute_button = Button.new()
	_mute_button.text = "ЗВ"
	_mute_button.custom_minimum_size = Vector2(30, 24)
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.add_theme_font_size_override("font_size", 16)
	_mute_button.pressed.connect(_on_mute_pressed)
	hbox.add_child(_mute_button)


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


func update_time(target_age: int, target_week: int) -> void:
	if _time_label != null:
		_time_label.text = "%dл·Н%d" % [target_age, target_week]


func _on_stat_btn_pressed(stat_key: String) -> void:
	AudioManager.play_sfx("sfx_stat_info", -6.0)
	stat_pressed.emit(stat_key)


func _on_mute_pressed() -> void:
	var muted: bool = AudioManager.toggle_mute()
	if _mute_button != null:
		_mute_button.text = "—" if muted else "ЗВ"
	mute_toggled.emit(muted)
