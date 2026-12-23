class_name ChoiceCard
extends Button

## Large dilemma choice card for the v1.4.0 2-card weekly screen.

signal choice_selected(choice: WeekChoiceData, slot_index: int)

const ICON_FOOD: Texture2D = preload("res://assets/sprites/icon_food.png")
const STAT_ICONS: Dictionary = {
	"health": preload("res://assets/sprites/icon_health.png"),
	"mind": preload("res://assets/sprites/icon_mind.png"),
	"morality": preload("res://assets/sprites/icon_integrity.png"),
	"money": preload("res://assets/sprites/icon_wealth.png"),
	"bonds": preload("res://assets/sprites/icon_bonds.png"),
}

const CATEGORY_ICONS: Dictionary = {
	"food": preload("res://assets/sprites/icon_food.png"),
	"health": preload("res://assets/sprites/icon_health.png"),
	"mind": preload("res://assets/sprites/icon_mind.png"),
	"study": preload("res://assets/sprites/icon_mind.png"),
	"work": preload("res://assets/sprites/icon_wealth.png"),
	"money": preload("res://assets/sprites/icon_wealth.png"),
	"morality": preload("res://assets/sprites/icon_integrity.png"),
	"family": preload("res://assets/sprites/icon_bonds.png"),
	"social": preload("res://assets/sprites/icon_bonds.png"),
	"bonds": preload("res://assets/sprites/icon_bonds.png"),
	"risk": preload("res://assets/sprites/icon_arrow_down.png"),
	"daily": preload("res://assets/sprites/icon_history.png"),
}

var _choice: WeekChoiceData = null
var _slot_index: int = 0
var _is_fast_mode: bool = false
var _normal_style: StyleBoxFlat = null

@onready var _cat_icon: TextureRect = $Margin/VBox/TopRow/CategoryIcon
@onready var _cat_label: Label = $Margin/VBox/TopRow/CategoryLabel
@onready var _key_label: Label = $Margin/VBox/TopRow/KeyLabel
@onready var _title_label: Label = $Margin/VBox/TitleLabel
@onready var _context_label: Label = $Margin/VBox/ContextLabel
@onready var _pro_label: Label = $Margin/VBox/ProLabel
@onready var _con_label: Label = $Margin/VBox/ConLabel
@onready var _tags_row: HFlowContainer = $Margin/VBox/TagsRow


func _ready() -> void:
	text = ""
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	pressed.connect(_on_pressed)
	if _choice != null:
		_render_choice()


func setup(choice: WeekChoiceData, slot_index: int = 0, is_fast_mode: bool = false) -> void:
	_choice = choice
	_slot_index = slot_index
	_is_fast_mode = is_fast_mode
	if is_node_ready():
		_render_choice()


func set_selected_highlight(is_chosen: bool) -> void:
	if _normal_style == null:
		return
	var st := _normal_style.duplicate() as StyleBoxFlat
	if is_chosen:
		st.bg_color = Color("#3a4466")
		st.border_color = Color("#fee761")
		st.border_width_left = 3
		st.border_width_top = 2
		st.border_width_right = 2
		st.border_width_bottom = 3
	add_theme_stylebox_override("normal", st)
	add_theme_stylebox_override("disabled", st)


func _render_choice() -> void:
	if _choice == null or _title_label == null:
		return

	_cat_icon.texture = CATEGORY_ICONS.get(_choice.category, ICON_FOOD)
	_cat_label.text = _choice.get_category_label()
	_cat_label.add_theme_color_override(
		"font_color",
		Color("#63c74d") if _choice.is_food() else (Color("#e43b44") if _choice.category == "risk" else Color("#2ce8f5"))
	)
	_key_label.text = "[1 / A / ←]" if _slot_index == 0 else "[2 / D / →]"

	_title_label.text = _choice.title
	var ctx_text: String = _choice.log_note.strip_edges()
	if ctx_text.is_empty() or ctx_text == _choice.title.strip_edges():
		ctx_text = _build_default_context()
	_context_label.text = ctx_text

	_pro_label.text = "Плюс: %s" % _choice.pro_text if not _choice.pro_text.is_empty() else ""
	_con_label.text = "Цена: %s" % _choice.con_text if not _choice.con_text.is_empty() else ""
	_con_label.add_theme_color_override(
		"font_color",
		Color("#feae34") if _choice.is_heavy() else Color("#e43b44")
	)

	for ch in _tags_row.get_children():
		ch.queue_free()

	if _is_fast_mode:
		_add_tag("Ветвь на год", Color("#2ce8f5"))

	for sk in _choice.get_affected_stats():
		if STAT_ICONS.has(sk):
			var tex_rect := TextureRect.new()
			tex_rect.texture = STAT_ICONS[sk]
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tex_rect.custom_minimum_size = Vector2(12, 12)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tags_row.add_child(tex_rect)

	if _choice.is_food():
		for ft in _choice.get_food_tags():
			_add_tag(ft, Color("#63c74d"))

	if _choice.has_echo():
		_add_tag("Может оставить Эхо", Color("#feae34"))

	if _choice.fatal_chance > 0.0:
		_add_tag("Опасно", Color("#e43b44"))

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#243331") if _choice.is_food() else Color("#262b44")
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 3
	if _choice.fatal_chance > 0.0:
		style.border_color = Color("#e43b44")
	elif _choice.has_echo() or _choice.is_heavy():
		style.border_color = Color("#feae34")
	elif _choice.is_food():
		style.border_color = Color("#63c74d")
	else:
		style.border_color = Color("#3a4466")
	_normal_style = style
	add_theme_stylebox_override("normal", style)

	var hov := style.duplicate() as StyleBoxFlat
	hov.bg_color = Color("#3a4466")
	hov.border_color = Color("#fee761")
	add_theme_stylebox_override("hover", hov)
	add_theme_stylebox_override("pressed", hov)
	add_theme_stylebox_override("disabled", style)


func _build_default_context() -> String:
	if _choice.is_food():
		return "Влияет на рацион, рост и самочувствие."
	if _choice.category == "risk":
		return "Высокая ставка с необратимым исходом."
	if _choice.category == "study":
		return "Вложение сил в будущие возможности."
	if _choice.category == "work":
		return "Шаг в карьере и графике жизни."
	if _choice.category in ["family", "social", "bonds"]:
		return "Решение о доверии и людях рядом."
	if _choice.category == "health":
		return "Влияет на запас сил и выносливость."
	return "Этап: %s" % GameState.get_stage_name(GameState.current_stage)


func _add_tag(label_text: String, color: Color) -> void:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.0941176, 0.0784314, 0.145098, 0.90)
	pst.border_width_left = 1
	pst.border_width_top = 1
	pst.border_width_right = 1
	pst.border_width_bottom = 1
	pst.border_color = color
	pst.content_margin_left = 4
	pst.content_margin_right = 4
	pst.content_margin_top = 0
	pst.content_margin_bottom = 0
	pill.add_theme_stylebox_override("panel", pst)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	_tags_row.add_child(pill)


func _on_pressed() -> void:
	if _choice != null:
		choice_selected.emit(_choice, _slot_index)
