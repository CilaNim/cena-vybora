extends Control

## Main scene controller coordinating parallax stage, aging hero, safe-area HUD, choices, and overlays.

const CHOICE_CARD_SCENE: PackedScene = preload("res://scenes/ui/ChoiceCard.tscn")
const WALK_TRANSITION_SEC: float = 0.72

@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var hud_bar: HudBar = $HudSafeArea/HudBar
@onready var chapter_banner: PanelContainer = $ChapterBanner
@onready var chapter_banner_label: Label = $ChapterBanner/BannerLabel

@onready var dialog_panel: PanelContainer = $DialogPanel
@onready var event_title_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventTitleLabel
@onready var event_meta_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventMetaLabel
@onready var event_text_label: Label = $DialogPanel/DialogSafeArea/VBox/EventTextLabel
@onready var choices_row: HBoxContainer = $DialogPanel/DialogSafeArea/VBox/ChoicesRow

@onready var title_overlay: Control = $TitleOverlay
@onready var continue_button: Button = $TitleOverlay/TitleSafeArea/CenterBox/Card/VBox/Buttons/ContinueButton
@onready var new_game_button: Button = $TitleOverlay/TitleSafeArea/CenterBox/Card/VBox/Buttons/NewGameButton
@onready var ending_panel: EndingPanel = $EndingPanel

var _is_transitioning: bool = false
var _banner_tween: Tween = null


func _ready() -> void:
	_setup_font_fallbacks()
	GameState.stats_changed.connect(_on_stats_changed)
	GameState.event_changed.connect(_on_event_changed)
	GameState.chapter_changed.connect(_on_chapter_changed)
	GameState.ending_triggered.connect(_on_ending_triggered)

	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	ending_panel.restart_requested.connect(_on_restart_requested)

	chapter_banner.visible = false
	chapter_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_panel.visible = false
	dialog_panel.visible = false
	hud_bar.visible = false
	title_overlay.visible = true
	continue_button.visible = GameState.has_save()

	parallax_stage.set_background("bg_youth_dawn")
	parallax_stage.set_scrolling(true)
	hero_sprite.set_age(18)
	hero_sprite.set_walking(true)


func _setup_font_fallbacks() -> void:
	# Ensure crisp Cyrillic rendering without anti-aliasing even if a glyph falls back to OS fonts.
	var sys_fallback := SystemFont.new()
	sys_fallback.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "FreeMono", "Monospace"])
	sys_fallback.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	sys_fallback.hinting = TextServer.HINTING_NONE
	var base_theme: Theme = ThemeDB.get_project_theme()
	if base_theme != null and base_theme.default_font is FontFile:
		var ff: FontFile = base_theme.default_font
		ff.fallbacks = [sys_fallback]


func _on_new_game_pressed() -> void:
	AudioManager.play_sfx("sfx_click")
	title_overlay.visible = false
	ending_panel.visible = false
	hud_bar.visible = true
	dialog_panel.visible = true
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)
	GameState.start_new_game()


func _on_continue_pressed() -> void:
	AudioManager.play_sfx("sfx_click")
	title_overlay.visible = false
	ending_panel.visible = false
	hud_bar.visible = true
	dialog_panel.visible = true
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)
	if not GameState.continue_saved_game():
		GameState.start_new_game()


func _on_restart_requested() -> void:
	ending_panel.visible = false
	hud_bar.visible = true
	dialog_panel.visible = true
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)
	GameState.start_new_game()


func _on_stats_changed(new_stats: Dictionary) -> void:
	hud_bar.update_stats(new_stats)


func _on_chapter_changed(chapter_num: int, chapter_name: String, age: int) -> void:
	hud_bar.update_chapter(chapter_num, chapter_name, age)
	AudioManager.play_sfx("sfx_chapter", -5.0)
	_show_chapter_banner("Глава %d · %s (%d лет)" % [chapter_num, chapter_name, age])


func _on_event_changed(event: StoryEventData) -> void:
	if event == null:
		return
	parallax_stage.set_background(event.bg)
	hero_sprite.set_age(event.age)
	hud_bar.update_chapter(event.chapter, GameState.get_chapter_name(event.chapter), event.age)
	event_title_label.text = event.title
	event_meta_label.text = "%s · %d лет" % [GameState.get_chapter_name(event.chapter), event.age]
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
	AudioManager.play_sfx("sfx_click")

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


func _on_ending_triggered(ending: Dictionary) -> void:
	dialog_panel.visible = false
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)
	parallax_stage.set_background(str(ending.get("bg", "bg_finale_sunset")))
	if str(ending.get("id", "")) != "too_soon":
		hero_sprite.set_age(63)
	var sfx_name: String = str(ending.get("sfx", "sfx_ending_good"))
	AudioManager.play_sfx(sfx_name, -3.0)
	ending_panel.show_ending(ending, GameState.stats, GameState.consequence_notes)


func _show_chapter_banner(banner_text: String) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	chapter_banner_label.text = banner_text
	chapter_banner.modulate.a = 0.0
	chapter_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(chapter_banner, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(1.35)
	_banner_tween.tween_property(chapter_banner, "modulate:a", 0.0, 0.45)
	_banner_tween.tween_callback(func() -> void: chapter_banner.visible = false)
