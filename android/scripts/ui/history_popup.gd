class_name HistoryPopup
extends Control

## Scrollable journal of every weekly choice and echo with filters (Все / Еда / Эхо и Цена / По этапу).

var _filter_mode: String = "all" # "all" | "food" | "heavy" | "stage"
var _selected_stage: String = "infant"
var _reverse_order: bool = true

var _list_box: VBoxContainer = null
var _count_label: Label = null
var _stage_bar: HBoxContainer = null
var _italic_font: FontVariation = null


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _get_italic_font() -> FontVariation:
	if _italic_font == null:
		_italic_font = FontVariation.new()
		var base_theme: Theme = ThemeDB.get_project_theme()
		if base_theme != null and base_theme.default_font != null:
			_italic_font.base_font = base_theme.default_font
		_italic_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
	return _italic_font


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0941176, 0.0784314, 0.145098, 0.86)
	add_child(dim)

	var safe := SafeAreaMarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.base_left = 12
	safe.base_top = 8
	safe.base_right = 12
	safe.base_bottom = 8
	add_child(safe)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#262b44")
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color("#feae34")
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", style)
	safe.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "Лог жизни"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("#feae34"))
	header.add_child(title)

	_count_label = Label.new()
	_count_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	header.add_child(_count_label)

	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.custom_minimum_size = Vector2(88, 24)
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vbox.add_child(tabs)

	for spec in [
		{"id": "all", "text": "Все"},
		{"id": "food", "text": "Еда"},
		{"id": "heavy", "text": "Эхо / Цена"},
		{"id": "stage", "text": "По этапу"},
	]:
		var t_btn := Button.new()
		t_btn.text = str(spec["text"])
		t_btn.custom_minimum_size = Vector2(0, 24)
		var fid: String = str(spec["id"])
		t_btn.pressed.connect(func() -> void: _set_filter(fid))
		tabs.add_child(t_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(sp)

	var order_btn := Button.new()
	order_btn.text = "Сначала новые"
	order_btn.custom_minimum_size = Vector2(126, 24)
	order_btn.pressed.connect(func() -> void:
		_reverse_order = not _reverse_order
		order_btn.text = "Сначала новые" if _reverse_order else "Сначала старые"
		_refresh()
	)
	tabs.add_child(order_btn)

	_stage_bar = HBoxContainer.new()
	_stage_bar.add_theme_constant_override("separation", 4)
	_stage_bar.visible = false
	vbox.add_child(_stage_bar)
	for sk in GameState.STAGE_ORDER:
		var s_btn := Button.new()
		s_btn.text = GameState.get_stage_name(sk)
		s_btn.custom_minimum_size = Vector2(0, 22)
		var stage_key: String = sk
		s_btn.pressed.connect(func() -> void:
			_selected_stage = stage_key
			_refresh()
		)
		_stage_bar.add_child(s_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)


func open_popup() -> void:
	_selected_stage = GameState.current_stage
	_refresh()
	visible = true


func close_popup() -> void:
	AudioManager.play_sfx("sfx_click", -6.0)
	visible = false


func _set_filter(fid: String) -> void:
	AudioManager.play_sfx("sfx_click", -6.0)
	_filter_mode = fid
	_stage_bar.visible = (_filter_mode == "stage")
	_refresh()


func _refresh() -> void:
	for ch in _list_box.get_children():
		ch.queue_free()

	var filtered: Array[Dictionary] = []
	for item in GameState.history:
		if _filter_mode == "food":
			if str(item.get("category", "")) != "food":
				continue
		elif _filter_mode == "heavy":
			var is_special_heavy: bool = bool(item.get("is_heavy", false)) or bool(item.get("is_echo", false)) or bool(item.get("is_dream", false)) or str(item.get("category", "")) == "crisis"
			if not is_special_heavy and (item.get("set_flags", []) as Array).is_empty():
				continue
		elif _filter_mode == "stage":
			if str(item.get("stage", "")) != _selected_stage:
				continue
		filtered.append(item)

	if _reverse_order:
		filtered.reverse()

	_count_label.text = "Записей: %d" % filtered.size()
	if filtered.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Записей в этом разделе пока нет."
		empty_lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		_list_box.add_child(empty_lbl)
		return

	for item in filtered:
		_list_box.add_child(_build_entry_card(item))


func _build_entry_card(item: Dictionary) -> PanelContainer:
	var row := PanelContainer.new()
	var is_dream: bool = bool(item.get("is_dream", false))
	var is_crisis: bool = str(item.get("category", "")) == "crisis"
	var is_echo: bool = bool(item.get("is_echo", false))
	var is_food: bool = str(item.get("category", "")) == "food"
	var is_heavy: bool = bool(item.get("is_heavy", false))

	var border_color := Color("#3a4466")
	var title_color := Color("#e4e8f0")
	var tag: String = ""
	if is_dream:
		border_color = Color("#EAEAEA")
		title_color = Color("#EAEAEA")
		tag = " [Сон]"
	elif is_crisis:
		border_color = Color("#8B2635")
		title_color = Color("#e43b44")
		tag = " [Кризис]"
	elif is_echo:
		border_color = Color("#e43b44")
		title_color = Color("#e43b44")
		tag = " [Эхо]"
	elif is_food:
		border_color = Color("#63c74d")
		title_color = Color("#63c74d")
		tag = " [Еда]"
	elif is_heavy:
		border_color = Color("#feae34")
		title_color = Color("#feae34")
		tag = " [Цена]"

	var st := StyleBoxFlat.new()
	st.bg_color = Color("#181425")
	st.border_width_left = 2
	st.border_width_bottom = 1
	st.border_color = border_color
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	row.add_theme_stylebox_override("panel", st)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	row.add_child(v)

	var top := Label.new()
	top.text = "%d лет, Н.%d · %s%s" % [int(item.get("age", 0)), int(item.get("week", 1)), str(item.get("title", "")), tag]
	top.add_theme_color_override("font_color", title_color)
	if is_dream:
		top.add_theme_font_override("font", _get_italic_font())
	top.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(top)

	var delta_parts: Array[String] = []
	var d_dict: Dictionary = item.get("delta", {})
	for sk in GameState.STAT_KEYS:
		var dv: int = int(d_dict.get(sk, 0))
		if dv > 0:
			delta_parts.append("+%d %s" % [dv, str(GameState.STAT_LABELS[sk])])
		elif dv < 0:
			delta_parts.append("%d %s" % [dv, str(GameState.STAT_LABELS[sk])])

	var n_raw: Variant = item.get("nutrition_delta", {})
	if n_raw is Dictionary:
		var nd: Dictionary = n_raw
		var qd: float = float(nd.get("quality_delta", 0.0))
		var wd: float = float(nd.get("weight_delta_kg", 0.0))
		if absf(qd) >= 0.5:
			delta_parts.append("%s%.0f%% Пит." % ["+" if qd > 0.0 else "", qd])
		if absf(wd) >= 0.15:
			delta_parts.append("%s%.1f кг" % ["+" if wd > 0.0 else "", wd])

	if not delta_parts.is_empty():
		var delta_lbl := Label.new()
		delta_lbl.text = " | ".join(delta_parts)
		delta_lbl.add_theme_color_override("font_color", Color("#2ce8f5"))
		delta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(delta_lbl)

	var set_flags: Array = item.get("set_flags", [])
	for fl in set_flags:
		var desc: String = str(GameState.FLAG_DESCRIPTIONS.get(str(fl), ""))
		if not desc.is_empty():
			var fl_lbl := Label.new()
			fl_lbl.text = "След: %s" % desc
			fl_lbl.add_theme_color_override("font_color", Color("#e4a672"))
			fl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(fl_lbl)

	return row
