class_name ChoiceCard
extends Button

## Touch-friendly choice card displaying honest stat trend icons (NO numeric spoilers) and [Цена] tag.

signal choice_selected(choice: ChoiceData)

const ICON_UP: Texture2D = preload("res://assets/sprites/icon_arrow_up.png")
const ICON_DOWN: Texture2D = preload("res://assets/sprites/icon_arrow_down.png")

var _choice: ChoiceData = null
@onready var _label_node: Label = $Margin/VBox/ChoiceLabel
@onready var _preview_flow: HFlowContainer = $Margin/VBox/PreviewFlow


func _ready() -> void:
	text = ""
	custom_minimum_size = Vector2(0, 68)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	pressed.connect(_on_pressed)
	if _choice != null:
		_render_choice()


func setup(choice: ChoiceData) -> void:
	_choice = choice
	if is_node_ready():
		_render_choice()


func _render_choice() -> void:
	if _choice == null or _label_node == null or _preview_flow == null:
		return

	_label_node.text = _choice.label
	for child in _preview_flow.get_children():
		child.queue_free()

	if _choice.is_heavy:
		var heavy_badge := Label.new()
		heavy_badge.text = "[Цена]"
		heavy_badge.add_theme_color_override("font_color", Color("#feae34"))
		heavy_badge.add_theme_font_size_override("font_size", 16)
		_preview_flow.add_child(heavy_badge)

	for stat_key in _choice.preview_up:
		_add_preview_chip(stat_key, true)

	for stat_key in _choice.preview_down:
		_add_preview_chip(stat_key, false)

	if _choice.is_heavy:
		var heavy_style := StyleBoxFlat.new()
		heavy_style.bg_color = Color("#3a4466")
		heavy_style.border_width_left = 1
		heavy_style.border_width_top = 1
		heavy_style.border_width_right = 1
		heavy_style.border_width_bottom = 2
		heavy_style.border_color = Color("#feae34")
		add_theme_stylebox_override("normal", heavy_style)
	else:
		remove_theme_stylebox_override("normal")


func _add_preview_chip(stat_key: String, is_up: bool) -> void:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 1)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var arrow := TextureRect.new()
	arrow.texture = ICON_UP if is_up else ICON_DOWN
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.custom_minimum_size = Vector2(12, 12)
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(arrow)

	var short_label: Label = Label.new()
	short_label.text = str(GameState.STAT_LABELS.get(stat_key, stat_key))
	short_label.add_theme_color_override("font_color", Color("#63c74d") if is_up else Color("#e43b44"))
	short_label.add_theme_font_size_override("font_size", 16)
	short_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(short_label)

	_preview_flow.add_child(chip)


func _on_pressed() -> void:
	if _choice != null:
		choice_selected.emit(_choice)
