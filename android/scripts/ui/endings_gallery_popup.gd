class_name EndingsGalleryPopup
extends Control

## Modal gallery showing progress X / 16 and descriptions/hints for all 16 endings.

var _count_label: Label = null
var _list_box: VBoxContainer = null


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0941176, 0.0784314, 0.145098, 0.88)
	add_child(dim)

	var safe := SafeAreaMarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.base_left = 14
	safe.base_top = 10
	safe.base_right = 14
	safe.base_bottom = 10
	add_child(safe)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#262b44")
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color("#3a4466")
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", st)
	safe.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)

	_count_label = Label.new()
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.add_theme_color_override("font_color", Color("#feae34"))
	head.add_child(_count_label)

	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.custom_minimum_size = Vector2(96, 26)
	close_btn.pressed.connect(close_popup)
	head.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)


func open_popup() -> void:
	_refresh()
	visible = true


func close_popup() -> void:
	AudioManager.play_sfx("sfx_click", -6.0)
	visible = false


func _refresh() -> void:
	for ch in _list_box.get_children():
		ch.queue_free()

	var total: int = GameState.get_total_endings_count()
	_count_label.text = "Галерея концовок: открыто %d / %d" % [GameState.get_unlocked_count(), total]

	for entry in GameState.ending_resolver.endings_ordered:
		var eid: String = str(entry.get("id", ""))
		var unlocked: bool = GameState.unlocked_endings.has(eid)
		var is_good: bool = str(entry.get("tone", "good")) == "good"

		var row := PanelContainer.new()
		var rst := StyleBoxFlat.new()
		rst.bg_color = Color("#181425")
		rst.border_width_left = 2
		rst.border_color = (Color("#63c74d") if is_good else Color("#e43b44")) if unlocked else Color("#3a4466")
		rst.content_margin_left = 8
		rst.content_margin_right = 8
		rst.content_margin_top = 4
		rst.content_margin_bottom = 4
		row.add_theme_stylebox_override("panel", rst)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		row.add_child(v)

		var title := Label.new()
		var ord_num: int = int(entry.get("order", 0))
		title.text = "%02d. %s" % [ord_num, str(entry.get("title", "")) if unlocked else "???"]
		title.add_theme_color_override("font_color", (Color("#feae34") if is_good else Color("#e43b44")) if unlocked else Color("#8b9bb4"))
		v.add_child(title)

		var body := Label.new()
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.text = str(entry.get("text", "")) if unlocked else "Условие: %s" % str(entry.get("hint", ""))
		body.add_theme_color_override("font_color", Color("#e4e8f0") if unlocked else Color("#5a6988"))
		v.add_child(body)

		_list_box.add_child(row)
