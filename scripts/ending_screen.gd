extends Control

## Ending screen displaying X/16 unlocked progress, epilogue, 5-7 key decisions, stats, and gallery.

@onready var parallax_stage: ParallaxStage = $ParallaxStage
@onready var card: PanelContainer = $SafeArea/Card
@onready var title_label: Label = $SafeArea/Card/VBox/HeaderRow/TitleLabel
@onready var progress_label: Label = $SafeArea/Card/VBox/HeaderRow/ProgressLabel
@onready var subtitle_label: Label = $SafeArea/Card/VBox/SubtitleLabel
@onready var body_label: Label = $SafeArea/Card/VBox/BodyLabel
@onready var stats_row: HBoxContainer = $SafeArea/Card/VBox/StatsRow
@onready var key_notes_box: VBoxContainer = $SafeArea/Card/VBox/Scroll/KeyNotesBox
@onready var new_life_button: Button = $SafeArea/Card/VBox/ButtonRow/NewLifeButton
@onready var gallery_button: Button = $SafeArea/Card/VBox/ButtonRow/GalleryButton
@onready var menu_button: Button = $SafeArea/Card/VBox/ButtonRow/MenuButton
@onready var gallery_popup: EndingsGalleryPopup = $EndingsGalleryPopup


func _ready() -> void:
	new_life_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		GameState.start_new_game()
		get_tree().change_scene_to_file("res://scenes/GameScene.tscn")
	)
	gallery_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		gallery_popup.open_popup()
	)
	menu_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)

	var ending: Dictionary = GameState.get_current_ending_payload()
	if ending.is_empty():
		ending = GameState.ending_resolver.get_ending_payload("ordinary_peace", GameState.age)
	_populate(ending)


func _populate(ending: Dictionary) -> void:
	var is_good: bool = str(ending.get("tone", "good")) == "good"
	parallax_stage.set_background(str(ending.get("bg", "bg_finale_sunset")))
	AudioManager.play_sfx(str(ending.get("sfx", "sfx_ending_good" if is_good else "sfx_ending_bad")), -3.0)

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14902, 0.168627, 0.266667, 0.94)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color("#63c74d") if is_good else Color("#e43b44")
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", st)

	title_label.text = str(ending.get("title", "Финал"))
	title_label.add_theme_color_override("font_color", Color("#feae34") if is_good else Color("#e43b44"))
	progress_label.text = "Открыто %d / %d" % [GameState.get_unlocked_count(), GameState.get_total_endings_count()]
	subtitle_label.text = str(ending.get("subtitle", ""))
	body_label.text = str(ending.get("text", ""))

	for ch in stats_row.get_children():
		ch.queue_free()
	for sk in GameState.STAT_KEYS:
		var lbl := Label.new()
		lbl.text = "%s: %d" % [str(GameState.STAT_LABELS[sk]), int(GameState.stats.get(sk, 0))]
		lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		stats_row.add_child(lbl)

	for ch in key_notes_box.get_children():
		ch.queue_free()
	var key_items: Array[Dictionary] = GameState.get_key_history_items(7)
	if key_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "— Решения ещё не зафиксированы."
		empty_lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		key_notes_box.add_child(empty_lbl)
	else:
		for item in key_items:
			var nl := Label.new()
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.text = "— [%d л., Н.%d] %s" % [int(item.get("age", 0)), int(item.get("week", 1)), str(item.get("consequence_note", item.get("choice_label", "")))]
			nl.add_theme_color_override("font_color", Color("#feae34") if bool(item.get("is_heavy", false)) else Color("#e4e8f0"))
			key_notes_box.add_child(nl)
