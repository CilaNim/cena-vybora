class_name StatTooltipPopup
extends Control

## Modal tooltip opened by tapping any HUD stat bar or the nutrition/body metrics strip.

const STAT_ICONS: Dictionary = {
	"health": preload("res://assets/sprites/icon_health.png"),
	"mind": preload("res://assets/sprites/icon_mind.png"),
	"morality": preload("res://assets/sprites/icon_integrity.png"),
	"money": preload("res://assets/sprites/icon_wealth.png"),
	"bonds": preload("res://assets/sprites/icon_bonds.png"),
	"nutrition": preload("res://assets/sprites/icon_food.png"),
}

var _icon_rect: TextureRect = null
var _title_label: Label = null
var _val_label: Label = null
var _stage_label: Label = null
var _desc_label: Label = null
var _effect_label: Label = null


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0941176, 0.0784314, 0.145098, 0.72)
	backdrop.gui_input.connect(_on_backdrop_input)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#262b44")
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color("#2ce8f5")
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	_icon_rect = TextureRect.new()
	_icon_rect.custom_minimum_size = Vector2(16, 16)
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_icon_rect)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_color_override("font_color", Color("#feae34"))
	head.add_child(_title_label)

	_val_label = Label.new()
	_val_label.add_theme_color_override("font_color", Color("#e4e8f0"))
	head.add_child(_val_label)

	_stage_label = Label.new()
	_stage_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	vbox.add_child(_stage_label)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_color_override("font_color", Color("#e4e8f0"))
	vbox.add_child(_desc_label)

	_effect_label = Label.new()
	_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effect_label.add_theme_color_override("font_color", Color("#e4a672"))
	vbox.add_child(_effect_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(btn_row)

	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.custom_minimum_size = Vector2(110, 28)
	close_btn.pressed.connect(close_popup)
	btn_row.add_child(close_btn)


func show_stat(stat_key: String) -> void:
	var info: Dictionary = GameState.get_stat_tooltip(stat_key)
	var val: int = int(info.get("value", 0))
	_icon_rect.custom_minimum_size = Vector2(16, 16)
	_icon_rect.texture = STAT_ICONS.get(stat_key, null)
	_icon_rect.visible = (_icon_rect.texture != null)
	_title_label.text = str(info.get("label", stat_key))
	_val_label.text = "%d / 100" % val
	_val_label.add_theme_color_override("font_color", Color("#e43b44") if val < 30 else (Color("#63c74d") if val > 70 else Color("#e4e8f0")))
	_stage_label.text = "Этап: %s" % str(info.get("stage_name", ""))
	_stage_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	_desc_label.text = str(info.get("desc", ""))
	_effect_label.text = str(info.get("effect", ""))
	_effect_label.add_theme_color_override("font_color", Color("#e4a672"))
	_effect_label.visible = true
	visible = true


func show_nutrition() -> void:
	var info: Dictionary = GameState.get_nutrition_tooltip()
	_icon_rect.custom_minimum_size = Vector2(16, 16)
	_icon_rect.texture = STAT_ICONS.get("nutrition", null)
	_icon_rect.visible = (_icon_rect.texture != null)
	_title_label.text = str(info.get("title", "Тело и питание"))
	_val_label.text = str(info.get("value", ""))
	var nq: float = GameState.nutrition_system.nutrition_quality
	_val_label.add_theme_color_override("font_color", Color("#e43b44") if nq < 35.0 else (Color("#63c74d") if nq > 70.0 else Color("#e4e8f0")))
	_stage_label.text = str(info.get("stage_name", ""))
	_stage_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	_desc_label.text = str(info.get("desc", ""))
	_effect_label.text = str(info.get("effect", ""))
	_effect_label.add_theme_color_override("font_color", Color("#e4a672"))
	_effect_label.visible = true
	visible = true


func show_relic(slot_entry: Dictionary) -> void:
	if GameState.relic_inventory == null:
		return
	var info: Dictionary = GameState.relic_inventory.format_tooltip(slot_entry)
	var icon_path: String = str(info.get("icon", ""))
	_icon_rect.custom_minimum_size = Vector2(24, 24)
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_icon_rect.texture = load(icon_path) as Texture2D
	else:
		_icon_rect.texture = null
	_icon_rect.visible = (_icon_rect.texture != null)

	var is_inherited: bool = bool(info.get("inherited", false))
	_title_label.text = str(info.get("name", ""))
	_val_label.text = "Наследие" if is_inherited else "Реликвия"
	_val_label.add_theme_color_override("font_color", Color("#feae34") if is_inherited else Color("#2ce8f5"))

	_stage_label.text = str(info.get("passive_text", ""))
	_stage_label.add_theme_color_override("font_color", Color("#63c74d"))

	_desc_label.text = str(info.get("description", ""))

	var lineage_text: String = str(info.get("lineage_text", ""))
	_effect_label.text = lineage_text
	_effect_label.add_theme_color_override("font_color", Color("#feae34"))
	_effect_label.visible = not lineage_text.is_empty()
	visible = true


func close_popup() -> void:
	AudioManager.play_sfx("sfx_click", -6.0)
	visible = false


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close_popup()
	elif event is InputEventScreenTouch and event.pressed:
		close_popup()
