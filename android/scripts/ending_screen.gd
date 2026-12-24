extends Control

## Ending screen v1.5.0: LifeGraph (stats/body), missed turn summary, generation badge, NG+ child run, GalleryScreen link, and key log.

@onready var parallax_stage: ParallaxStage = $ParallaxStage
@onready var card: PanelContainer = $SafeArea/Card
@onready var title_label: Label = $SafeArea/Card/VBox/HeaderRow/TitleLabel
@onready var progress_label: Label = $SafeArea/Card/VBox/HeaderRow/ProgressLabel
@onready var subtitle_label: Label = $SafeArea/Card/VBox/SubtitleLabel
@onready var cause_label: Label = $SafeArea/Card/VBox/CauseLabel
@onready var body_label: Label = $SafeArea/Card/VBox/BodyLabel
@onready var nutrition_summary_label: Label = $SafeArea/Card/VBox/NutritionSummaryLabel
@onready var stats_row: HBoxContainer = $SafeArea/Card/VBox/StatsRow
@onready var missed_turn_block: PanelContainer = $SafeArea/Card/VBox/MissedTurnBlock
@onready var missed_turn_label: Label = $SafeArea/Card/VBox/MissedTurnBlock/VBox/MissedTurnLabel
@onready var graph_stats_btn: Button = $SafeArea/Card/VBox/MiddleRow/GraphColumn/GraphHeader/GraphStatsButton
@onready var graph_body_btn: Button = $SafeArea/Card/VBox/MiddleRow/GraphColumn/GraphHeader/GraphBodyButton
@onready var life_graph: LifeGraph = $SafeArea/Card/VBox/MiddleRow/GraphColumn/LifeGraph
@onready var key_notes_box: VBoxContainer = $SafeArea/Card/VBox/MiddleRow/LogColumn/Scroll/KeyNotesBox
@onready var menu_button: Button = $SafeArea/Card/VBox/ButtonRow/MenuButton
@onready var gallery_button: Button = $SafeArea/Card/VBox/ButtonRow/GalleryButton
@onready var new_life_button: Button = $SafeArea/Card/VBox/ButtonRow/NewLifeButton
@onready var child_gen_button: Button = $SafeArea/Card/VBox/ButtonRow/ChildGenButton


func _ready() -> void:
	new_life_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		GameState.start_new_game()
		get_tree().change_scene_to_file("res://scenes/GameScene.tscn")
	)
	child_gen_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_stage_up")
		GameState.start_child_generation()
		get_tree().change_scene_to_file("res://scenes/GameScene.tscn")
	)
	gallery_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		GameState.gallery_return_scene = "res://scenes/EndingScreen.tscn"
		get_tree().change_scene_to_file("res://scenes/GalleryScreen.tscn")
	)
	menu_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)
	graph_stats_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -6.0)
		_set_graph_mode("stats")
	)
	graph_body_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -6.0)
		_set_graph_mode("body")
	)

	var ending: Dictionary = GameState.get_current_ending_payload()
	if ending.is_empty():
		ending = GameState.ending_resolver.get_ending_payload("ordinary_life", GameState.age, GameState.death_cause_text)
	_populate(ending)


func _set_graph_mode(mode: String) -> void:
	life_graph.set_graph_mode(mode)
	graph_stats_btn.text = ("• Статы" if mode == "stats" else "Статы")
	graph_body_btn.text = ("• Тело" if mode == "body" else "Тело")


func _populate(ending: Dictionary) -> void:
	var is_good: bool = str(ending.get("tone", "good")) == "good"
	parallax_stage.set_background(str(ending.get("bg", "bg_finale_sunset")))
	AudioManager.play_sfx(str(ending.get("sfx", "sfx_ending_good" if is_good else "sfx_ending_bad")), -3.0)

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14902, 0.168627, 0.266667, 0.95)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color("#63c74d") if is_good else Color("#e43b44")
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", st)

	title_label.text = str(ending.get("title", "Финал"))
	title_label.add_theme_color_override("font_color", Color("#feae34") if is_good else Color("#e43b44"))
	progress_label.text = "Концовки %d/%d · Дост. %d/%d · Пок. %d" % [
		GameState.get_unlocked_count(),
		GameState.get_total_endings_count(),
		GameState.meta_progress.get_unlocked_achievements_count(),
		GameState.meta_progress.get_total_achievements_count(),
		GameState.generation,
	]
	subtitle_label.text = str(ending.get("subtitle", ""))

	var cause_text: String = str(ending.get("death_cause_text", GameState.death_cause_text))
	if cause_text.is_empty():
		cause_text = "Итог жизненного пути"
	cause_label.text = "Поколение %d · Прожито: %d л. (%d нед.) · Причина: %s" % [
		GameState.generation,
		GameState.age,
		GameState.total_weeks,
		cause_text,
	]
	body_label.text = str(ending.get("text", ""))

	var nut: Dictionary = GameState.get_nutrition_snapshot()
	nutrition_summary_label.text = "Рост: %d см | Вес: %.1f кг (ИМТ %.1f) | Питание: %d%% | Успех: x%.2f" % [
		int(round(float(nut.get("height_cm", 50.0)))),
		float(nut.get("weight_kg", 3.4)),
		float(nut.get("bmi", 13.6)),
		int(round(float(nut.get("nutrition_quality", 65.0)))),
		float(nut.get("success_modifier", 1.0)),
	]

	for ch in stats_row.get_children():
		ch.queue_free()
	for sk in GameState.STAT_KEYS:
		var lbl := Label.new()
		lbl.text = "%s: %d" % [str(GameState.STAT_LABELS[sk]), int(GameState.stats.get(sk, 0))]
		lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		stats_row.add_child(lbl)

	var top_missed: Dictionary = MissedBranchTracker.pick_top_missed_turn(GameState.missed_turns)
	if top_missed.is_empty():
		missed_turn_block.visible = false
	else:
		missed_turn_block.visible = true
		missed_turn_label.text = MissedBranchTracker.format_ending_text(top_missed)

	var history_points: Array[Dictionary] = GameState.yearly_history
	life_graph.set_data(history_points)
	_set_graph_mode("stats")

	for ch in key_notes_box.get_children():
		ch.queue_free()
	var key_items: Array[Dictionary] = GameState.get_key_history_items(8)
	if key_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "— Решения ещё не зафиксированы."
		empty_lbl.add_theme_color_override("font_color", Color("#8b9bb4"))
		key_notes_box.add_child(empty_lbl)
	else:
		for item in key_items:
			var nl := Label.new()
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.text = "— [%d л., Н.%d] %s" % [int(item.get("age", 0)), int(item.get("week", 1)), str(item.get("consequence_note", item.get("title", "")))]
			nl.add_theme_color_override("font_color", Color("#e43b44") if bool(item.get("is_echo", false)) else (Color("#feae34") if bool(item.get("is_heavy", false)) else Color("#e4e8f0")))
			key_notes_box.add_child(nl)

	var can_child: bool = GameState.can_start_child_generation()
	child_gen_button.visible = can_child
	if can_child:
		child_gen_button.text = "За ребёнка (Пок. %d)" % (GameState.generation + 1)
