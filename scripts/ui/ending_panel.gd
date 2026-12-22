class_name EndingPanel
extends Control

## End-of-run summary overlay displaying the ending title, text, final stats, and decision ledger.

signal restart_requested

const STAT_ORDER: Array[String] = ["health", "wealth", "bonds", "integrity", "freedom"]

var _card: PanelContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _body_label: Label = null
var _stats_row: HBoxContainer = null
var _notes_box: VBoxContainer = null


func _ready() -> void:
	_build_layout()


func _build_layout() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0941176, 0.0784314, 0.145098, 0.86)
	add_child(dim)

	var safe := SafeAreaMarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.base_left = 18
	safe.base_top = 12
	safe.base_right = 18
	safe.base_bottom = 12
	add_child(safe)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	safe.add_child(_card)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	_card.add_child(inner)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", Color("#feae34"))
	inner.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	inner.add_child(_subtitle_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 16)
	_body_label.add_theme_color_override("font_color", Color("#e4e8f0"))
	inner.add_child(_body_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color("#3a4466")
	inner.add_child(sep)

	_stats_row = HBoxContainer.new()
	_stats_row.add_theme_constant_override("separation", 12)
	inner.add_child(_stats_row)

	var notes_header := Label.new()
	notes_header.text = "Следы решений:"
	notes_header.add_theme_font_size_override("font_size", 16)
	notes_header.add_theme_color_override("font_color", Color("#e4a672"))
	inner.add_child(notes_header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)

	_notes_box = VBoxContainer.new()
	_notes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_box.add_theme_constant_override("separation", 2)
	scroll.add_child(_notes_box)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	inner.add_child(btn_row)

	var restart_btn := Button.new()
	restart_btn.text = "Начать заново"
	restart_btn.custom_minimum_size = Vector2(160, 34)
	restart_btn.pressed.connect(_on_restart_pressed)
	btn_row.add_child(restart_btn)


func show_ending(ending: Dictionary, final_stats: Dictionary, notes: Array[String]) -> void:
	if _card == null:
		return
	var is_good: bool = str(ending.get("tone", "good")) == "good"
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#262b44")
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.border_color = Color("#63c74d") if is_good else Color("#e43b44")
	card_style.content_margin_left = 14
	card_style.content_margin_right = 14
	card_style.content_margin_top = 10
	card_style.content_margin_bottom = 10
	_card.add_theme_stylebox_override("panel", card_style)

	_title_label.text = str(ending.get("title", "Финал"))
	_title_label.add_theme_color_override("font_color", Color("#feae34") if is_good else Color("#e43b44"))
	_subtitle_label.text = str(ending.get("subtitle", ""))
	_body_label.text = str(ending.get("text", ""))

	for child in _stats_row.get_children():
		child.queue_free()
	for key in STAT_ORDER:
		var lbl := Label.new()
		lbl.text = "%s: %d" % [str(GameState.STAT_LABELS.get(key, key)), int(final_stats.get(key, 0))]
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		_stats_row.add_child(lbl)

	for child in _notes_box.get_children():
		child.queue_free()
	if notes.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "— Решения ещё не зафиксированы."
		empty_lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		_notes_box.add_child(empty_lbl)
	else:
		for note in notes:
			var note_lbl := Label.new()
			note_lbl.text = "— %s" % note
			note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note_lbl.add_theme_font_size_override("font_size", 16)
			note_lbl.add_theme_color_override("font_color", Color("#e4e8f0"))
			_notes_box.add_child(note_lbl)

	visible = true


func _on_restart_pressed() -> void:
	AudioManager.play_sfx("sfx_click")
	restart_requested.emit()
