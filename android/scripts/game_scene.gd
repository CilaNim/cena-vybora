extends Control

## Primary weekly 10-choice gameplay screen for 'The Cost' v1.3.0.

const CHOICE_CARD_SCENE: PackedScene = preload("res://scenes/ui/ChoiceCard.tscn")
const WALK_TRANSITION_SEC: float = 0.24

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
@onready var echo_panel: PanelContainer = $StageLayer/EchoPanel
@onready var echo_label: Label = $StageLayer/EchoPanel/EchoLabel
@onready var hud_bar: HudBar = $HudSafeArea/HudBar
@onready var stage_banner: PanelContainer = $StageBanner
@onready var stage_banner_label: Label = $StageBanner/BannerLabel

@onready var event_title_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventTitleLabel
@onready var event_meta_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventMetaLabel
@onready var choices_grid: GridContainer = $DialogPanel/DialogSafeArea/VBox/ChoicesScroll/ChoicesGrid

@onready var stat_tooltip_popup: StatTooltipPopup = $StatTooltipPopup
@onready var history_popup: HistoryPopup = $HistoryPopup

var _is_transitioning: bool = false
var _banner_tween: Tween = null
var _echo_tween: Tween = null
var _active_choices: Array[WeekChoiceData] = []


func _ready() -> void:
	GameState.stats_changed.connect(_on_stats_changed)
	GameState.nutrition_changed.connect(_on_nutrition_changed)
	GameState.time_changed.connect(_on_time_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.week_choices_changed.connect(_on_week_choices_changed)
	GameState.echo_triggered.connect(_on_echo_triggered)
	GameState.ending_triggered.connect(_on_ending_triggered)

	hud_bar.stat_pressed.connect(func(sk: String) -> void: stat_tooltip_popup.show_stat(sk))
	hud_bar.nutrition_pressed.connect(func() -> void: stat_tooltip_popup.show_nutrition())
	hud_bar.history_pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		history_popup.open_popup()
	)

	stage_banner.visible = false
	stage_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	echo_panel.visible = false
	echo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hud_bar.update_stats(GameState.stats)
	hud_bar.update_nutrition(GameState.get_nutrition_snapshot())
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage)
	_apply_stage_visuals(GameState.current_stage, GameState.age)

	if GameState.is_game_over:
		get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")
		return
	if GameState.current_choices.size() != WeekGenerator.CHOICES_PER_WEEK:
		GameState.start_new_game()
	else:
		_on_week_choices_changed(GameState.current_choices)


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning or stat_tooltip_popup.visible or history_popup.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		var slot: int = -1
		match ke.keycode:
			KEY_1, KEY_KP_1: slot = 0
			KEY_2, KEY_KP_2: slot = 1
			KEY_3, KEY_KP_3: slot = 2
			KEY_4, KEY_KP_4: slot = 3
			KEY_5, KEY_KP_5: slot = 4
			KEY_6, KEY_KP_6: slot = 5
			KEY_7, KEY_KP_7: slot = 6
			KEY_8, KEY_KP_8: slot = 7
			KEY_9, KEY_KP_9: slot = 8
			KEY_0, KEY_KP_0: slot = 9
		if slot >= 0 and slot < _active_choices.size():
			get_viewport().set_input_as_handled()
			_on_choice_selected(_active_choices[slot])


func _apply_stage_visuals(stage_key: String, target_age: int) -> void:
	var bg_name: String = str(STAGE_BACKGROUNDS.get(stage_key, "bg_city_day"))
	if stage_key == "adult" and target_age >= 45:
		bg_name = "bg_crisis_night"
	parallax_stage.set_background(bg_name)
	hero_sprite.set_stage(stage_key, target_age)


func _on_stats_changed(new_stats: Dictionary) -> void:
	hud_bar.update_stats(new_stats)


func _on_nutrition_changed(snapshot: Dictionary) -> void:
	hud_bar.update_nutrition(snapshot)


func _on_time_changed(target_age: int, target_week: int, stage_key: String) -> void:
	hud_bar.update_time(target_age, target_week, stage_key)
	event_meta_label.text = "%d лет • Неделя %d" % [target_age, target_week]


func _on_stage_changed(stage_key: String, stage_name: String, target_age: int) -> void:
	_apply_stage_visuals(stage_key, target_age)
	AudioManager.play_sfx("sfx_stage_up", -5.0)
	_show_stage_banner("%s · %d лет" % [stage_name, target_age])


func _on_week_choices_changed(choices: Array[WeekChoiceData]) -> void:
	_active_choices = choices.duplicate()
	_apply_stage_visuals(GameState.current_stage, GameState.age)
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage)
	event_title_label.text = "Выбери 1 из 10 действий на неделю (1–9, 0)"
	event_meta_label.text = "%d лет • Неделя %d" % [GameState.age, GameState.week]

	for ch in choices_grid.get_children():
		ch.queue_free()
	for idx in range(_active_choices.size()):
		var card: ChoiceCard = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
		card.setup(_active_choices[idx], idx)
		card.choice_selected.connect(_on_choice_selected)
		choices_grid.add_child(card)


func _on_choice_selected(choice: WeekChoiceData) -> void:
	if _is_transitioning or choice == null:
		return
	_is_transitioning = true
	AudioManager.play_sfx("sfx_week_tick", -5.0)
	for child in choices_grid.get_children():
		if child is Button:
			(child as Button).disabled = true

	parallax_stage.set_scrolling(true)
	hero_sprite.set_walking(true)
	await get_tree().create_timer(WALK_TRANSITION_SEC).timeout
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)

	GameState.apply_choice(choice)
	_is_transitioning = false


func _on_echo_triggered(echo_entry: Dictionary) -> void:
	if _echo_tween != null and _echo_tween.is_valid():
		_echo_tween.kill()
	echo_label.text = "%s — %s" % [
		str(echo_entry.get("title", "Эхо")),
		str(echo_entry.get("consequence_note", "")),
	]
	echo_panel.modulate.a = 0.0
	echo_panel.visible = true
	_echo_tween = create_tween()
	_echo_tween.tween_property(echo_panel, "modulate:a", 1.0, 0.2)
	_echo_tween.tween_interval(3.0)
	_echo_tween.tween_property(echo_panel, "modulate:a", 0.0, 0.45)
	_echo_tween.tween_callback(func() -> void: echo_panel.visible = false)


func _on_ending_triggered(_ending: Dictionary) -> void:
	get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")


func _show_stage_banner(banner_text: String) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	stage_banner_label.text = banner_text
	stage_banner.modulate.a = 0.0
	stage_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(stage_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(1.2)
	_banner_tween.tween_property(stage_banner, "modulate:a", 0.0, 0.4)
	_banner_tween.tween_callback(func() -> void: stage_banner.visible = false)
