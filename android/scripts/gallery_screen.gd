extends Control

## Full-screen Gallery & Achievements screen (16/16 endings + 14 achievements).

@onready var parallax_stage: ParallaxStage = $ParallaxStage
@onready var meta_label: Label = $SafeArea/Card/VBox/HeaderRow/MetaLabel
@onready var back_button: Button = $SafeArea/Card/VBox/HeaderRow/BackButton
@onready var endings_tab_btn: Button = $SafeArea/Card/VBox/TabsRow/EndingsTabButton
@onready var ach_tab_btn: Button = $SafeArea/Card/VBox/TabsRow/AchievementsTabButton
@onready var items_grid: GridContainer = $SafeArea/Card/VBox/Scroll/ItemsGrid

var _active_tab: String = "endings" # "endings" | "achievements"


func _ready() -> void:
	parallax_stage.set_background("bg_finale_sunset")
	back_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		var dest: String = GameState.gallery_return_scene
		if dest.is_empty():
			dest = "res://scenes/MainMenu.tscn"
		get_tree().change_scene_to_file(dest)
	)
	endings_tab_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -6.0)
		_active_tab = "endings"
		_refresh()
	)
	ach_tab_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -6.0)
		_active_tab = "achievements"
		_refresh()
	)
	_refresh()


func _refresh() -> void:
	var mp: MetaProgress = GameState.meta_progress
	endings_tab_btn.text = "%sКонцовки (%d/%d)" % [
		"• " if _active_tab == "endings" else "",
		mp.get_unlocked_endings_count(),
		GameState.get_total_endings_count(),
	]
	ach_tab_btn.text = "%sДостижения (%d/%d)" % [
		"• " if _active_tab == "achievements" else "",
		mp.get_unlocked_achievements_count(),
		mp.get_total_achievements_count(),
	]
	meta_label.text = "Пок. макс: %d · Попыток: %d" % [mp.max_generation, mp.total_runs]

	for ch in items_grid.get_children():
		ch.queue_free()

	if _active_tab == "endings":
		_populate_endings()
	else:
		_populate_achievements()


func _populate_endings() -> void:
	var mp: MetaProgress = GameState.meta_progress
	for entry in GameState.ending_resolver.endings_ordered:
		var eid: String = str(entry.get("id", ""))
		var unlocked: bool = mp.is_ending_unlocked(eid)
		var is_good: bool = str(entry.get("tone", "good")) == "good"
		var meta: Dictionary = mp.get_ending_meta(eid)

		var panel := _make_card_panel((Color("#63c74d") if is_good else Color("#e43b44")) if unlocked else Color("#3a4466"))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		panel.add_child(vb)

		var ord_num: int = int(entry.get("order", 0))
		var title := Label.new()
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text = "%02d. %s" % [ord_num, str(entry.get("title", "")) if unlocked else "??? [Закрыто]"]
		title.add_theme_color_override("font_color", (Color("#feae34") if is_good else Color("#e43b44")) if unlocked else Color("#8b9bb4"))
		vb.add_child(title)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if unlocked:
			var sub: String = str(entry.get("subtitle", ""))
			desc.text = "%s — %s" % [sub, str(entry.get("text", ""))]
			desc.add_theme_color_override("font_color", Color("#e4e8f0"))
		else:
			desc.text = "Как открыть: %s" % str(entry.get("hint", ""))
			desc.add_theme_color_override("font_color", Color("#5a6988"))
		vb.add_child(desc)

		if unlocked:
			var footer := Label.new()
			footer.text = "Открыто: %s · Пок. %d" % [str(meta.get("date", "—")), int(meta.get("generation", 1))]
			footer.add_theme_color_override("font_color", Color("#2ce8f5"))
			vb.add_child(footer)

		items_grid.add_child(panel)


func _populate_achievements() -> void:
	var mp: MetaProgress = GameState.meta_progress
	for entry in MetaProgress.ACHIEVEMENTS:
		var aid: String = str(entry.get("id", ""))
		var unlocked: bool = mp.is_achievement_unlocked(aid)
		var meta: Dictionary = mp.get_achievement_meta(aid)

		var panel := _make_card_panel(Color("#feae34") if unlocked else Color("#3a4466"))
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		panel.add_child(vb)

		var title := Label.new()
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text = "%s %s" % ["[✓]" if unlocked else "[ ]", str(entry.get("title", ""))]
		title.add_theme_color_override("font_color", Color("#feae34") if unlocked else Color("#8b9bb4"))
		vb.add_child(title)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text = str(entry.get("desc", ""))
		desc.add_theme_color_override("font_color", Color("#e4e8f0") if unlocked else Color("#5a6988"))
		vb.add_child(desc)

		if unlocked:
			var footer := Label.new()
			footer.text = "Получено: %s · Пок. %d" % [str(meta.get("date", "—")), int(meta.get("generation", 1))]
			footer.add_theme_color_override("font_color", Color("#63c74d"))
			vb.add_child(footer)

		items_grid.add_child(panel)


func _make_card_panel(border_color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#181425")
	st.border_width_left = 2
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 2
	st.border_color = border_color
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", st)
	return panel
