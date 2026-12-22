extends Control

## Primary weekly adaptive gameplay screen for 'The Cost' v1.1.0.

const CHOICE_CARD_SCENE: PackedScene = preload("res://scenes/ui/ChoiceCard.tscn")
const WALK_TRANSITION_SEC: float = 0.52

@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var hud_bar: HudBar = $HudSafeArea/HudBar
@onready var stage_banner: PanelContainer = $StageBanner
@onready var stage_banner_label: Label = $StageBanner/BannerLabel

@onready var event_title_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventTitleLabel
@onready var event_meta_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventMetaLabel
@onready var event_text_label: Label = $DialogPanel/DialogSafeArea/VBox/EventTextLabel
@onready var choices_row: HBoxContainer = $DialogPanel/DialogSafeArea/VBox/ChoicesRow

@onready var stat_tooltip_popup: StatTooltipPopup = $StatTooltipPopup
@onready var history_popup: HistoryPopup = $HistoryPopup

var _is_transitioning: bool = false
var _banner_tween: Tween = null


func _ready() -> void:
	GameState.stats_changed.connect(_on_stats_changed)
	GameState.time_changed.connect(_on_time_changed)
	GameState.stage_changed.connect(_on_stage_changed)
	GameState.event_changed.connect(_on_event_changed)
	GameState.ending_triggered.connect(_on_ending_triggered)

	hud_bar.stat_pressed.connect(func(sk: String) -> void: stat_tooltip_popup.show_stat(sk))
	hud_bar.history_pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		history_popup.open_popup()
	)

	stage_banner.visible = false
	stage_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_bar.update_stats(GameState.stats)
	hud_bar.update_time(GameState.age, GameState.week)

	if GameState.is_game_over:
		get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")
		return
	if GameState.current_event == null:
		GameState.start_new_game()
	else:
		_on_event_changed(GameState.current_event)


func _on_stats_changed(new_stats: Dictionary) -> void:
	hud_bar.update_stats(new_stats)


func _on_time_changed(target_age: int, target_week: int, _stage_key: String) -> void:
	hud_bar.update_time(target_age, target_week)


func _on_stage_changed(stage_key: String, stage_name: String, target_age: int) -> void:
	hero_sprite.set_stage(stage_key)
	AudioManager.play_sfx("sfx_stage_up", -5.0)
	_show_stage_banner("%s · %d лет" % [stage_name, target_age])


func _on_event_changed(event: StoryEventData) -> void:
	if event == null:
		return
	parallax_stage.set_background(event.bg)
	hero_sprite.set_stage(GameState.current_stage)
	hud_bar.update_time(GameState.age, GameState.week)
	event_title_label.text = event.title
	event_meta_label.text = "Возраст: %d лет • Неделя %d" % [GameState.age, GameState.week]
	event_text_label.text = event.text
	_rebuild_choices(event.choices)


func _rebuild_choices(choices: Array[ChoiceData]) -> void:
	for child in choices_row.get_children():
		child.queue_free()
	for choice in choices:
		var card: ChoiceCard = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
		card.setup(choice)
		card.choice_selected.connect(_on_choice_selected)
		choices_row.add_child(card)


func _on_choice_selected(choice: ChoiceData) -> void:
	if _is_transitioning or choice == null:
		return
	_is_transitioning = true
	AudioManager.play_sfx("sfx_week_tick", -5.0)
	for child in choices_row.get_children():
		if child is Button:
			(child as Button).disabled = true

	parallax_stage.set_scrolling(true)
	hero_sprite.set_walking(true)
	await get_tree().create_timer(WALK_TRANSITION_SEC).timeout
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)

	GameState.apply_choice(choice)
	_is_transitioning = false


func _on_ending_triggered(_ending: Dictionary) -> void:
	get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")


func _show_stage_banner(banner_text: String) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	stage_banner_label.text = banner_text
	stage_banner.modulate.a = 0.0
	stage_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(stage_banner, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(1.3)
	_banner_tween.tween_property(stage_banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: stage_banner.visible = false)
