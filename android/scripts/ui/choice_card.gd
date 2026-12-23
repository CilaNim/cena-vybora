class_name ChoiceCard
extends Button

## Compact weekly choice card for the 2x5 grid: hotkey, food badge, title, green pro, red/amber con, and stat icons.

signal choice_selected(choice: WeekChoiceData)

const ICON_FOOD: Texture2D = preload("res://assets/sprites/icon_food.png")
const STAT_ICONS: Dictionary = {
	"health": preload("res://assets/sprites/icon_health.png"),
	"mind": preload("res://assets/sprites/icon_mind.png"),
	"morality": preload("res://assets/sprites/icon_integrity.png"),
	"money": preload("res://assets/sprites/icon_wealth.png"),
	"bonds": preload("res://assets/sprites/icon_bonds.png"),
}

var _choice: WeekChoiceData = null
var _slot_index: int = 0

@onready var _key_label: Label = $Margin/VBox/TopRow/KeyLabel
@onready var _food_icon: TextureRect = $Margin/VBox/TopRow/FoodIcon
@onready var _title_label: Label = $Margin/VBox/TopRow/TitleLabel
@onready var _pro_label: Label = $Margin/VBox/MetaRow/ProLabel
@onready var _con_label: Label = $Margin/VBox/MetaRow/ConLabel
@onready var _icons_row: HBoxContainer = $Margin/VBox/MetaRow/IconsRow


func _ready() -> void:
	text = ""
	custom_minimum_size = Vector2(0, 38)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	pressed.connect(_on_pressed)
	if _choice != null:
		_render_choice()


func setup(choice: WeekChoiceData, slot_index: int = 0) -> void:
	_choice = choice
	_slot_index = slot_index
	if is_node_ready():
		_render_choice()


func _render_choice() -> void:
	if _choice == null or _title_label == null:
		return

	var key_text: String = "0" if _slot_index == 9 else str(_slot_index + 1)
	_key_label.text = "[%s]" % key_text
	_food_icon.visible = _choice.is_food()
	_food_icon.texture = ICON_FOOD if _choice.is_food() else null
	_title_label.text = _choice.title
	tooltip_text = "%s\n%s | %s" % [_choice.title, _choice.pro_text, _choice.con_text]

	_pro_label.text = _choice.pro_text
	_con_label.text = _choice.con_text
	_con_label.add_theme_color_override(
		"font_color",
		Color("#feae34") if _choice.is_heavy() else Color("#e43b44")
	)

	for ch in _icons_row.get_children():
		ch.queue_free()
	var shown: int = 0
	for sk in _choice.get_affected_stats():
		if shown >= 3:
			break
		if STAT_ICONS.has(sk):
			var tex_rect := TextureRect.new()
			tex_rect.texture = STAT_ICONS[sk]
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tex_rect.custom_minimum_size = Vector2(11, 11)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_icons_row.add_child(tex_rect)
			shown += 1

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#262b44") if not _choice.is_food() else Color("#243331")
	style.border_width_left = 2
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 2
	if _choice.fatal_chance > 0.0:
		style.border_color = Color("#e43b44")
	elif _choice.is_heavy():
		style.border_color = Color("#feae34")
	elif _choice.is_food():
		style.border_color = Color("#63c74d")
	else:
		style.border_color = Color("#3a4466")
	add_theme_stylebox_override("normal", style)

	var hov := style.duplicate() as StyleBoxFlat
	hov.bg_color = Color("#3a4466")
	hov.border_color = Color("#fee761")
	add_theme_stylebox_override("hover", hov)
	add_theme_stylebox_override("pressed", hov)


func _on_pressed() -> void:
	if _choice != null:
		choice_selected.emit(_choice)
