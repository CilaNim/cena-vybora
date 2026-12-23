extends Control

## Main menu for 'The Cost' v1.3.0 with pace selector, endings gallery, version badge, and UpdateChecker.

@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var version_label: Label = $TopSafeArea/TopRow/VersionLabel
@onready var continue_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/ContinueButton
@onready var new_game_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/NewGameButton
@onready var gallery_button: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/ActionRow/GalleryButton
@onready var pace_fast_btn: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/PaceRow/PaceFastButton
@onready var pace_full_btn: Button = $MenuPanel/MenuSafeArea/CenterBox/Card/VBox/PaceRow/PaceFullButton
@onready var gallery_popup: EndingsGalleryPopup = $EndingsGalleryPopup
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
	gallery_button.text = "Концовки (%d/%d)" % [GameState.get_unlocked_count(), GameState.get_total_endings_count()]

	continue_button.pressed.connect(_on_continue_pressed)
	new_game_button.pressed.connect(_on_new_game_pressed)
	gallery_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click")
		gallery_popup.open_popup()
	)
	pace_fast_btn.pressed.connect(func() -> void: _set_pace("fast"))
	pace_full_btn.pressed.connect(func() -> void: _set_pace("full"))
	_update_pace_buttons()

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


func _set_pace(mode: String) -> void:
	AudioManager.play_sfx("sfx_click")
	GameState.set_pace_mode(mode)
	_update_pace_buttons()


func _update_pace_buttons() -> void:
	var is_fast: bool = GameState.pace_mode != "full"
	pace_fast_btn.text = ("• Быстрый (12 нед./год)" if is_fast else "Быстрый (12 нед./год)")
	pace_full_btn.text = ("• Полный (52 нед./год)" if not is_fast else "Полный (52 нед./год)")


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
