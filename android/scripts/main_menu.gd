extends Control

## Main menu for 'The Cost' v1.5.0: Normal/Fast mode toggle, meta progress summary, GalleryScreen link, and UpdateChecker.

@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var version_label: Label = $TopSafeArea/TopRow/VersionLabel
@onready var progress_label: Label = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ProgressLabel
@onready var continue_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/ContinueButton
@onready var new_game_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/NewGameButton
@onready var gallery_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/GalleryButton
@onready var pace_normal_btn: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/PaceRow/PaceNormalButton
@onready var pace_fast_btn: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/PaceRow/PaceFastButton
@onready var update_dialog: UpdateDialog = $UpdateDialog
@onready var update_checker: UpdateChecker = $UpdateChecker


func _ready() -> void:
	_setup_font_fallbacks()
	version_label.text = "v%s" % GameState.APP_VERSION
	parallax_stage.set_background("bg_schoolyard")
	parallax_stage.set_scrolling(true)
	hero_sprite.set_stage("teen")
	hero_sprite.set_walking(true)

	continue_button.visible = GameState.has_save()
	var mp: MetaProgress = GameState.meta_progress
	progress_label.text = "Концовки: %d/%d · Достижения: %d/%d · Пок. макс: %d" % [
		mp.get_unlocked_endings_count(),
		GameState.get_total_endings_count(),
		mp.get_unlocked_achievements_count(),
		mp.get_total_achievements_count(),
		mp.max_generation,
	]

	continue_button.pressed.connect(_on_continue_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)
	gallery_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		GameState.gallery_return_scene = "res://scenes/MainMenu.tscn"
		get_tree().change_scene_to_file("res://scenes/GalleryScreen.tscn")
	)
	pace_normal_btn.pressed.connect(func() -> void: _set_fast_mode(false))
	pace_fast_btn.pressed.connect(func() -> void: _set_fast_mode(true))
	_update_mode_buttons()

	update_checker.update_available.connect(_on_update_available)
	update_checker.check_for_updates(GameState.APP_VERSION)


func _setup_font_fallbacks() -> void:
	var sys_fallback := SystemFont.new()
	sys_fallback.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "FreeMono", "Monospace"])
	sys_fallback.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	sys_fallback.hinting = TextServer.HINTING_NONE
	var base_theme: Theme = ThemeDB.get_project_theme()
	if base_theme != null and base_theme.default_font is FontFile:
		(base_theme.default_font as FontFile).fallbacks = [sys_fallback]


func _set_fast_mode(fast: bool) -> void:
	AudioManager.play_sfx("sfx_click")
	GameState.set_fast_mode(fast)
	_update_mode_buttons()


func _update_mode_buttons() -> void:
	var fast: bool = GameState.is_fast_mode
	pace_normal_btn.text = ("• Обычный (По неделям)" if not fast else "Обычный (По неделям)")
	pace_fast_btn.text = ("• Быстрый (По годам)" if fast else "Быстрый (По годам)")


func _on_new_game_pressed() -> void:
	AudioManager.play_sfx("sfx_click")
	GameState.start_new_game()
	get_tree().change_scene_to_file("res://scenes/GameScene.tscn")


func _on_continue_pressed() -> void:
	AudioManager.play_sfx("sfx_click")
	if not GameState.continue_saved_game():
		GameState.start_new_game()
	if GameState.is_game_over:
		get_tree().change_scene_to_file("res://scenes/EndingScreen.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/GameScene.tscn")


func _on_update_available(version: String, changelog: String, download_url: String) -> void:
	update_dialog.show_update(version, changelog, download_url)
