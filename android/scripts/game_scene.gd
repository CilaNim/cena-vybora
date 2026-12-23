extends Control

## Primary 2-card weekly / yearly dilemma screen for 'The Cost' v1.4.0.

const CHOICE_CARD_SCENE: PackedScene = preload("res://scenes/ui/ChoiceCard.tscn")
const FADE_OUT_SEC: float = 0.18
const WALK_PAUSE_SEC: float = 0.24

const STAGE_BACKGROUNDS: Dictionary = {
	"infant": "bg_nursery",
	"child": "bg_schoolyard",
	"teen": "bg_schoolyard",
	"young": "bg_city_day",
	"adult": "bg_home_evening",
	"elder": "bg_finale_sunset",
}

@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var delta_toast_label: Label = $StageLayer/DeltaToastLabel
@onready var hud_bar: HudBar = $HudSafeArea/HudBar
@onready var stage_banner: PanelContainer = $StageBanner
@onready var stage_banner_label: Label = $StageBanner/BannerLabel

@onready var event_title_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventTitleLabel
@onready var event_meta_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventMetaLabel
@onready var choices_row: HBoxContainer = $DialogPanel/DialogSafeArea/VBox/ChoicesRow
@onready var last_log_label: Label = $DialogPanel/DialogSafeArea/VBox/BottomRow/LastLogLabel
@onready var skip_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/SkipButton
@onready var mode_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/ModeButton
@onready var bottom_log_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/BottomLogButton
@onready var bottom_menu_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/BottomMenuButton

@onready var echo_overlay: Control = $EchoOverlay
@onready var echo_title_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoTitleLabel
@onready var echo_body_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoBodyLabel
@onready var echo_delta_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoDeltaLabel
@onready var echo_ok_button: Button = $EchoOverlay/Center/EchoCard/VBox/EchoOkButton

@onready var stat_tooltip_popup: StatTooltipPopup = $StatTooltipPopup
@onready var history_popup: HistoryPopup = $HistoryPopup

var _is_transitioning: bool = false
var _banner_tween: Tween = null
var _delta_tween: Tween = null
var _active_choices: Array[WeekChoiceData] = []
var _left_card: ChoiceCard = null
var _right_card: ChoiceCard = null


func _ready() -> void:
	GameState.stats_changed.connect(_on_stats_changed)
	GameState.nutrition_changed.connect(_on_nutrition_changed)
	GameState.time_changed.connect(_on_time_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.week_choices_changed.connect(_on_week_choices_changed)
	GameState.choice_resolved.connect(_on_choice_resolved)
	GameState.echo_triggered.connect(_on_echo_triggered)
	GameState.mode_changed.connect(_on_mode_changed)
	GameState.skip_stopped.connect(_on_skip_stopped)
	GameState.achievement_unlocked.connect(_on_achievement_unlocked)
	GameState.ending_triggered.connect(_on_ending_triggered)

	hud_bar.stat_pressed.connect(func(sk: String) -> void: stat_tooltip_popup.show_stat(sk))
	hud_bar.nutrition_pressed.connect(func() -> void: stat_tooltip_popup.show_nutrition())
	hud_bar.history_pressed.connect(_open_history)
	skip_button.pressed.connect(_on_skip_pressed)
	mode_button.pressed.connect(_on_mode_toggle_pressed)
	bottom_log_button.pressed.connect(_open_history)
	bottom_menu_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)
	echo_ok_button.pressed.connect(_dismiss_echo_overlay)

	stage_banner.visible = false
	stage_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	delta_toast_label.visible = false
	echo_overlay.visible = false

	hud_bar.update_stats(GameState.stats)
	hud_bar.update_nutrition(GameState.get_nutrition_snapshot())
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage, GameState.is_fast_mode, GameState.generation)
	hud_bar.update_avatar(GameState.age, GameState.nutrition_system.bmi, GameState.generation)
	_apply_mode_ui()
	_apply_stage_visuals(GameState.current_stage, GameState.age)
	_update_last_log_line()

	if GameState.is_game_over:
		get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")
		return
	if GameState.current_choices.size() != WeekGenerator.VISIBLE_PAIR_SIZE:
		GameState.start_new_game()
	else:
		_on_week_choices_changed(GameState.current_choices)


func _unhandled_input(event: InputEvent) -> void:
	if echo_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var ek: InputEventKey = event as InputEventKey
			if ek.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				get_viewport().set_input_as_handled()
				_dismiss_echo_overlay()
		return
	if _is_transitioning or stat_tooltip_popup.visible or history_popup.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode in [KEY_1, KEY_KP_1, KEY_A, KEY_LEFT] and _active_choices.size() >= 1:
			get_viewport().set_input_as_handled()
			_on_choice_selected(_active_choices[0], 0)
		elif ke.keycode in [KEY_2, KEY_KP_2, KEY_D, KEY_RIGHT] and _active_choices.size() >= 2:
			get_viewport().set_input_as_handled()
			_on_choice_selected(_active_choices[1], 1)


func _open_history() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	history_popup.open_popup()


func _dismiss_echo_overlay() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	echo_overlay.visible = false


func _on_skip_pressed() -> void:
	if _is_transitioning or echo_overlay.visible or GameState.is_fast_mode:
		return
	AudioManager.play_sfx("sfx_click", -5.0)
	GameState.skip_until_event(52)


func _on_mode_toggle_pressed() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	GameState.set_fast_mode(not GameState.is_fast_mode)


func _apply_mode_ui() -> void:
	var fast: bool = GameState.is_fast_mode
	mode_button.text = "Режим: Год" if fast else "Режим: Нед."
	skip_button.disabled = fast
	skip_button.visible = not fast
	event_title_label.text = "Выбери ветвь на год" if fast else "Дилемма недели: выбери 1 из 2"
	event_meta_label.text = ("Быстрый режим · Год %d" % GameState.age) if fast else ("Обычный · %d л., Н.%d" % [GameState.age, GameState.week])


func _apply_stage_visuals(stage_key: String, target_age: int) -> void:
	var bg_name: String = str(STAGE_BACKGROUNDS.get(stage_key, "bg_city_day"))
	if stage_key == "adult" and target_age >= 45:
		bg_name = "bg_crisis_night"
	parallax_stage.set_background(bg_name)
	hero_sprite.set_stage(stage_key, target_age)
	hud_bar.update_avatar(target_age, GameState.nutrition_system.bmi, GameState.generation)


func _on_stats_changed(new_stats: Dictionary) -> void:
	hud_bar.update_stats(new_stats)


func _on_nutrition_changed(snapshot: Dictionary) -> void:
	hud_bar.update_nutrition(snapshot)
	hud_bar.update_avatar(GameState.age, float(snapshot.get("bmi", 21.0)), GameState.generation)


func _on_time_changed(target_age: int, target_week: int, stage_key: String) -> void:
	hud_bar.update_time(target_age, target_week, stage_key, GameState.is_fast_mode, GameState.generation)
	hud_bar.update_avatar(target_age, GameState.nutrition_system.bmi, GameState.generation)
	event_meta_label.text = ("Быстрый режим · Год %d" % target_age) if GameState.is_fast_mode else ("Обычный · %d л., Н.%d" % [target_age, target_week])


func _on_mode_changed(_is_fast: bool) -> void:
	_apply_mode_ui()
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage, GameState.is_fast_mode, GameState.generation)
	_show_banner("Быстрый режим (1 год = 1 выбор)" if _is_fast else "Обычный режим (по неделям)")


func _on_skip_stopped(weeks_skipped: int, reason: String) -> void:
	if weeks_skipped > 0:
		_show_banner("Пропущено %d нед. · Стоп: %s" % [weeks_skipped, reason])
	else:
		_show_banner("Остановка: %s" % reason)


func _on_achievement_unlocked(achievement: Dictionary) -> void:
	var title: String = str(achievement.get("title", ""))
	if not title.is_empty():
		_show_banner("Достижение: %s" % title)


func _on_stage_changed(stage_key: String, stage_name: String, target_age: int) -> void:
	_apply_stage_visuals(stage_key, target_age)
	AudioManager.play_sfx("sfx_stage_up", -5.0)
	_show_banner("%s · %d лет" % [stage_name, target_age])


func _on_week_choices_changed(choices: Array[WeekChoiceData]) -> void:
	_active_choices = choices.duplicate()
	_apply_stage_visuals(GameState.current_stage, GameState.age)
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage, GameState.is_fast_mode, GameState.generation)
	_apply_mode_ui()
	_update_last_log_line()

	if _left_card != null:
		_left_card.queue_free()
		_left_card = null
	if _right_card != null:
		_right_card.queue_free()
		_right_card = null

	if _active_choices.size() >= 1:
		_left_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
		_left_card.setup(_active_choices[0], 0, GameState.is_fast_mode)
		_left_card.choice_selected.connect(_on_choice_selected)
		_left_card.modulate.a = 0.0
		choices_row.add_child(_left_card)
		choices_row.move_child(_left_card, 0)

	if _active_choices.size() >= 2:
		_right_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
		_right_card.setup(_active_choices[1], 1, GameState.is_fast_mode)
		_right_card.choice_selected.connect(_on_choice_selected)
		_right_card.modulate.a = 0.0
		choices_row.add_child(_right_card)

	var in_tween := create_tween()
	in_tween.set_parallel(true)
	if _left_card != null:
		in_tween.tween_property(_left_card, "modulate:a", 1.0, 0.2)
	if _right_card != null:
		in_tween.tween_property(_right_card, "modulate:a", 1.0, 0.2)


func _on_choice_selected(choice: WeekChoiceData, slot_index: int) -> void:
	if _is_transitioning or choice == null:
		return
	_is_transitioning = true
	AudioManager.play_sfx("sfx_week_tick", -5.0)

	var chosen_card: ChoiceCard = _left_card if slot_index == 0 else _right_card
	var other_card: ChoiceCard = _right_card if slot_index == 0 else _left_card
	if _left_card != null:
		_left_card.disabled = true
	if _right_card != null:
		_right_card.disabled = true
	if chosen_card != null:
		chosen_card.set_selected_highlight(true)

	var out_tween := create_tween()
	out_tween.set_parallel(true)
	if other_card != null:
		out_tween.tween_property(other_card, "modulate:a", 0.14, FADE_OUT_SEC)
	parallax_stage.set_scrolling(true)
	hero_sprite.set_walking(true)
	await get_tree().create_timer(WALK_PAUSE_SEC).timeout
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)

	GameState.apply_choice(choice)
	_is_transitioning = false


func _on_choice_resolved(delta: Dictionary, nutrition_delta: Dictionary) -> void:
	var parts: Array[String] = _format_delta_parts(delta, nutrition_delta)
	if parts.is_empty():
		return
	if _delta_tween != null and _delta_tween.is_valid():
		_delta_tween.kill()
	delta_toast_label.text = "  ".join(parts)
	delta_toast_label.modulate.a = 1.0
	delta_toast_label.visible = true
	_delta_tween = create_tween()
	_delta_tween.tween_interval(1.1)
	_delta_tween.tween_property(delta_toast_label, "modulate:a", 0.0, 0.5)
	_delta_tween.tween_callback(func() -> void: delta_toast_label.visible = false)


func _on_echo_triggered(echo_entry: Dictionary) -> void:
	echo_title_label.text = str(echo_entry.get("title", "Эхо прошлого"))
	echo_body_label.text = str(echo_entry.get("consequence_note", ""))
	var d_raw: Variant = echo_entry.get("delta", {})
	var parts: Array[String] = _format_delta_parts(d_raw if d_raw is Dictionary else {}, {})
	echo_delta_label.text = " | ".join(parts) if not parts.is_empty() else ""
	echo_overlay.visible = true


func _format_delta_parts(delta: Dictionary, nut_delta: Dictionary) -> Array[String]:
	var parts: Array[String] = []
	for sk in GameState.STAT_KEYS:
		var dv: int = int(delta.get(sk, 0))
		if dv > 0:
			parts.append("+%d %s" % [dv, str(GameState.STAT_LABELS[sk])])
		elif dv < 0:
			parts.append("%d %s" % [dv, str(GameState.STAT_LABELS[sk])])
	var hd: float = float(nut_delta.get("height_delta_cm", 0.0))
	if hd >= 0.05:
		parts.append("+%.2f см рост" % hd)
	var wd: float = float(nut_delta.get("weight_delta_kg", 0.0))
	if absf(wd) >= 0.15:
		parts.append("%s%.1f кг" % ["+" if wd > 0.0 else "", wd])
	return parts


func _update_last_log_line() -> void:
	var last_entry: Dictionary = GameState.get_last_history_entry()
	if last_entry.is_empty():
		last_log_label.text = "Лог: Начало пути."
		return
	last_log_label.text = "[%dл·Н%d] %s" % [
		int(last_entry.get("age", 0)),
		int(last_entry.get("week", 1)),
		str(last_entry.get("title", "")),
	]


func _on_ending_triggered(_ending: Dictionary) -> void:
	get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")


func _show_banner(banner_text: String) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	stage_banner_label.text = banner_text
	stage_banner.modulate.a = 0.0
	stage_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(stage_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(1.6)
	_banner_tween.tween_property(stage_banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: stage_banner.visible = false)
