class_name HudBar
extends PanelContainer

## Top HUD showing all 5 bounded stats (0..100), chapter/age readout, and audio toggle.

signal mute_toggled(is_muted: bool)

const STAT_META: Array[Dictionary] = [
	{"key": "health", "icon": preload("res://assets/sprites/icon_health.png"), "color": Color("#63c74d")},
	{"key": "wealth", "icon": preload("res://assets/sprites/icon_wealth.png"), "color": Color("#feae34")},
	{"key": "bonds", "icon": preload("res://assets/sprites/icon_bonds.png"), "color": Color("#e4a672")},
	{"key": "integrity", "icon": preload("res://assets/sprites/icon_integrity.png"), "color": Color("#e4e8f0")},
	{"key": "freedom", "icon": preload("res://assets/sprites/icon_freedom.png"), "color": Color("#2ce8f5")},
]

var _bars: Dictionary = {}
var _values: Dictionary = {}
var _chapter_label: Label = null
var _mute_button: Button = null


func _ready() -> void:
	_build_layout()
	update_stats(GameState.stats)
	update_chapter(1, GameState.get_chapter_name(1), 18)


func _build_layout() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0941176, 0.0784314, 0.145098, 0.88)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 2
	style.border_color = Color("#3a4466")
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(hbox)

	for meta in STAT_META:
		var stat_key: String = str(meta["key"])
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 3)
		item.tooltip_text = str(GameState.STAT_LABELS.get(stat_key, stat_key))
		hbox.add_child(item)

		var icon_rect := TextureRect.new()
		icon_rect.texture = meta["icon"]
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.custom_minimum_size = Vector2(16, 16)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		item.add_child(icon_rect)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.step = 1.0
		bar.value = 50.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(38, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var bg_box := StyleBoxFlat.new()
		bg_box.bg_color = Color("#262b44")
		bg_box.border_width_left = 1
		bg_box.border_width_top = 1
		bg_box.border_width_right = 1
		bg_box.border_width_bottom = 1
		bg_box.border_color = Color("#181425")
		bar.add_theme_stylebox_override("background", bg_box)

		var fill_box := StyleBoxFlat.new()
		fill_box.bg_color = meta["color"]
		bar.add_theme_stylebox_override("fill", fill_box)
		item.add_child(bar)

		var val_label := Label.new()
		val_label.custom_minimum_size = Vector2(24, 0)
		val_label.text = "50"
		val_label.add_theme_color_override("font_color", Color("#e4e8f0"))
		val_label.add_theme_font_size_override("font_size", 16)
		item.add_child(val_label)

		_bars[stat_key] = bar
		_values[stat_key] = val_label

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(spacer)

	_chapter_label = Label.new()
	_chapter_label.text = "Гл.1 · 18 л."
	_chapter_label.add_theme_color_override("font_color", Color("#feae34"))
	_chapter_label.add_theme_font_size_override("font_size", 16)
	hbox.add_child(_chapter_label)

	_mute_button = Button.new()
	_mute_button.text = "ЗВ"
	_mute_button.custom_minimum_size = Vector2(34, 22)
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.add_theme_font_size_override("font_size", 16)
	_mute_button.pressed.connect(_on_mute_pressed)
	hbox.add_child(_mute_button)


func update_stats(new_stats: Dictionary) -> void:
	for meta in STAT_META:
		var stat_key: String = str(meta["key"])
		var value: int = clampi(int(new_stats.get(stat_key, 0)), 0, 100)
		if _bars.has(stat_key):
			var bar: ProgressBar = _bars[stat_key]
			bar.value = float(value)
		if _values.has(stat_key):
			var lbl: Label = _values[stat_key]
			lbl.text = str(value)
			if stat_key == "health" and value <= 20:
				lbl.add_theme_color_override("font_color", Color("#e43b44"))
			else:
				lbl.add_theme_color_override("font_color", Color("#e4e8f0"))


func update_chapter(chapter_num: int, _chapter_name: String, age: int) -> void:
	if _chapter_label != null:
		_chapter_label.text = "Гл.%d · %dл" % [chapter_num, age]


func _on_mute_pressed() -> void:
	var muted: bool = AudioManager.toggle_mute()
	if _mute_button != null:
		_mute_button.text = "—" if muted else "ЗВ"
	mute_toggled.emit(muted)
