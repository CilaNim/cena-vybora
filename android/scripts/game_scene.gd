extends Control

## Primary 2-card weekly / yearly dilemma, dream, crisis, and relic screen for 'The Cost' v1.5.0.

const CHOICE_CARD_SCENE: PackedScene = preload("res://scenes/ui/ChoiceCard.tscn")
const WALK_PAUSE_SEC: float = 0.24
const MISSED_ANIM_TOTAL_SEC: float = 0.75
const DREAM_EXIT_SEC: float = 0.35
const CRISIS_SHAKE_SEC: float = 0.30
const CARD_FADE_IN_SEC: float = 0.20

const STAGE_BACKGROUNDS: Dictionary = {
	"infant": "bg_nursery",
	"child": "bg_schoolyard",
	"teen": "bg_schoolyard",
	"young": "bg_city_day",
	"adult": "bg_home_evening",
	"elder": "bg_finale_sunset",
}

@onready var stage_layer: Control = $StageLayer
@onready var parallax_stage: ParallaxStage = $StageLayer/ParallaxStage
@onready var hero_sprite: HeroSprite = $StageLayer/HeroSprite
@onready var relic_bar: HBoxContainer = $StageLayer/RelicBar
@onready var delta_toast_label: Label = $StageLayer/DeltaToastLabel
@onready var hud_bar: HudBar = $HudSafeArea/HudBar
@onready var stage_banner: PanelContainer = $StageBanner
@onready var stage_banner_label: Label = $StageBanner/BannerLabel

@onready var dialog_panel: PanelContainer = $DialogPanel
@onready var event_title_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventTitleLabel
@onready var event_meta_label: Label = $DialogPanel/DialogSafeArea/VBox/HeaderRow/EventMetaLabel
@onready var choices_row: HBoxContainer = $DialogPanel/DialogSafeArea/VBox/ChoicesRow
@onready var or_label: Label = $DialogPanel/DialogSafeArea/VBox/ChoicesRow/OrDivider/OrPill/OrLabel
@onready var last_log_label: Label = $DialogPanel/DialogSafeArea/VBox/BottomRow/LastLogLabel
@onready var skip_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/SkipButton
@onready var mode_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/ModeButton
@onready var bottom_log_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/BottomLogButton
@onready var bottom_menu_button: Button = $DialogPanel/DialogSafeArea/VBox/BottomRow/BottomMenuButton

@onready var ghost_label_overlay: Label = $GhostLabelOverlay

@onready var echo_overlay: Control = $EchoOverlay
@onready var echo_title_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoTitleLabel
@onready var echo_body_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoBodyLabel
@onready var echo_delta_label: Label = $EchoOverlay/Center/EchoCard/VBox/EchoDeltaLabel
@onready var echo_ok_button: Button = $EchoOverlay/Center/EchoCard/VBox/EchoOkButton

@onready var relic_overflow_overlay: Control = $RelicOverflowOverlay
@onready var new_relic_icon: TextureRect = $RelicOverflowOverlay/Center/OverflowCard/VBox/NewRelicRow/NewRelicIcon
@onready var new_relic_name: Label = $RelicOverflowOverlay/Center/OverflowCard/VBox/NewRelicRow/NewRelicInfo/NewRelicName
@onready var new_relic_passive: Label = $RelicOverflowOverlay/Center/OverflowCard/VBox/NewRelicRow/NewRelicInfo/NewRelicPassive
@onready var overflow_slots_grid: GridContainer = $RelicOverflowOverlay/Center/OverflowCard/VBox/SlotsGrid
@onready var overflow_decline_button: Button = $RelicOverflowOverlay/Center/OverflowCard/VBox/DeclineButton

@onready var pause_overlay: Control = $PauseOverlay
@onready var pause_title_label: Label = $PauseOverlay/Center/PauseCard/VBox/PauseTitleLabel
@onready var pause_mode_button: Button = $PauseOverlay/Center/PauseCard/VBox/PauseModeButton
@onready var pause_grain_button: Button = $PauseOverlay/Center/PauseCard/VBox/PauseGrainButton
@onready var pause_sound_button: Button = $PauseOverlay/Center/PauseCard/VBox/PauseSoundButton
@onready var pause_resume_button: Button = $PauseOverlay/Center/PauseCard/VBox/PauseResumeButton
@onready var pause_menu_button: Button = $PauseOverlay/Center/PauseCard/VBox/PauseMenuButton

@onready var stat_tooltip_popup: StatTooltipPopup = $StatTooltipPopup
@onready var history_popup: HistoryPopup = $HistoryPopup
@onready var atmosphere_controller: AtmosphereController = $AtmosphereController

var _is_transitioning: bool = false
var _interaction_mode: String = "normal" # "normal" | "dream" | "crisis"
var _banner_tween: Tween = null
var _delta_tween: Tween = null
var _shake_tween: Tween = null
var _stage_base_pos: Vector2 = Vector2.ZERO
var _dialog_base_pos: Vector2 = Vector2.ZERO
var _active_choices: Array[WeekChoiceData] = []
var _active_dream: Dictionary = {}
var _active_crisis: Dictionary = {}
var _left_card: ChoiceCard = null
var _right_card: ChoiceCard = null
var _relic_slot_buttons: Array[Button] = []
var _relic_slot_icons: Array[TextureRect] = []
var _italic_font: FontVariation = null


func _ready() -> void:
	_stage_base_pos = stage_layer.position
	_dialog_base_pos = dialog_panel.position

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
	GameState.dream_triggered.connect(_show_dream)
	GameState.dream_resolved.connect(_on_dream_resolved)
	GameState.crisis_triggered.connect(_show_crisis)
	GameState.crisis_resolved.connect(_on_crisis_resolved)
	GameState.relics_changed.connect(_on_relics_changed)
	GameState.relic_overflow_requested.connect(_show_relic_overflow)
	GameState.relic_acquired.connect(_on_relic_acquired)

	hud_bar.stat_pressed.connect(func(sk: String) -> void: stat_tooltip_popup.show_stat(sk))
	hud_bar.nutrition_pressed.connect(func() -> void: stat_tooltip_popup.show_nutrition())
	hud_bar.history_pressed.connect(_open_history)
	skip_button.pressed.connect(_on_skip_pressed)
	mode_button.pressed.connect(_on_mode_toggle_pressed)
	bottom_log_button.pressed.connect(_open_history)
	bottom_menu_button.pressed.connect(_toggle_pause)
	echo_ok_button.pressed.connect(_dismiss_echo_overlay)

	overflow_decline_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		relic_overflow_overlay.visible = false
		GameState.resolve_relic_overflow(-1)
	)

	pause_mode_button.pressed.connect(_on_pause_mode_pressed)
	pause_grain_button.pressed.connect(_on_pause_grain_pressed)
	pause_sound_button.pressed.connect(_on_pause_sound_pressed)
	pause_resume_button.pressed.connect(_close_pause)
	pause_menu_button.pressed.connect(func() -> void:
		AudioManager.play_sfx("sfx_click", -5.0)
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)

	stage_banner.visible = false
	stage_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	delta_toast_label.visible = false
	ghost_label_overlay.visible = false
	ghost_label_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	echo_overlay.visible = false
	relic_overflow_overlay.visible = false
	pause_overlay.visible = false
	pause_title_label.text = "ПАУЗА · v%s" % GameState.APP_VERSION

	_build_relic_bar()
	_refresh_relic_bar()

	atmosphere_controller.enable_film_grain = GameState.meta_progress.enable_film_grain
	atmosphere_controller.update_for_state(GameState.age, int(GameState.stats.get("mind", 70)))
	atmosphere_controller.apply_immediate()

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

	if not GameState.active_crisis.is_empty():
		_show_crisis(GameState.active_crisis)
	elif not GameState.active_dream.is_empty():
		_show_dream(GameState.active_dream)
	elif GameState.current_choices.size() != WeekGenerator.VISIBLE_PAIR_SIZE:
		GameState.start_new_game()
	else:
		_on_week_choices_changed(GameState.current_choices)

	if GameState.relic_inventory != null and not GameState.relic_inventory.pending_relic_id.is_empty():
		_show_relic_overflow(GameState.relic_inventory.pending_relic_id, GameState.relic_inventory.equipped)


func _get_italic_font() -> FontVariation:
	if _italic_font == null:
		_italic_font = FontVariation.new()
		var base_theme: Theme = ThemeDB.get_project_theme()
		if base_theme != null and base_theme.default_font != null:
			_italic_font.base_font = base_theme.default_font
		_italic_font.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
	return _italic_font


func _build_relic_bar() -> void:
	for ch in relic_bar.get_children():
		ch.queue_free()
	_relic_slot_buttons.clear()
	_relic_slot_icons.clear()

	for idx in range(RelicInventory.MAX_RELIC_SLOTS):
		var btn := Button.new()
		btn.name = "RelicSlot%d" % idx
		btn.custom_minimum_size = Vector2(32, 32)
		btn.focus_mode = Control.FOCUS_NONE
		var slot_idx: int = idx
		btn.pressed.connect(func() -> void: _on_relic_slot_pressed(slot_idx))

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(center)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(24, 24)
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(icon_rect)

		relic_bar.add_child(btn)
		_relic_slot_buttons.append(btn)
		_relic_slot_icons.append(icon_rect)


func _refresh_relic_bar() -> void:
	var equipped: Array[Dictionary] = GameState.relic_inventory.equipped if GameState.relic_inventory != null else []
	for idx in range(_relic_slot_buttons.size()):
		var btn: Button = _relic_slot_buttons[idx]
		var icon_rect: TextureRect = _relic_slot_icons[idx]
		var st := StyleBoxFlat.new()
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 2

		if idx < equipped.size() and GameState.relic_inventory != null:
			var slot_entry: Dictionary = equipped[idx]
			var info: Dictionary = GameState.relic_inventory.format_tooltip(slot_entry)
			var icon_path: String = str(info.get("icon", ""))
			if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
				icon_rect.texture = load(icon_path) as Texture2D
			else:
				icon_rect.texture = null
			icon_rect.visible = (icon_rect.texture != null)
			var tip_parts: Array[String] = [str(info.get("name", ""))]
			var passive_txt: String = str(info.get("passive_text", ""))
			if not passive_txt.is_empty():
				tip_parts.append(passive_txt)
			var lineage_txt: String = str(info.get("lineage_text", ""))
			if not lineage_txt.is_empty():
				tip_parts.append(lineage_txt)
			btn.tooltip_text = "\n".join(tip_parts)
			st.bg_color = Color("#262b44")
			st.border_color = Color("#feae34") if bool(info.get("inherited", false)) else Color("#2ce8f5")
		else:
			icon_rect.texture = null
			icon_rect.visible = false
			btn.tooltip_text = "Пустой слот реликвии"
			st.bg_color = Color(0.0941176, 0.0784314, 0.145098, 0.85)
			st.border_color = Color("#3a4466")

		btn.add_theme_stylebox_override("normal", st)
		var hov := st.duplicate() as StyleBoxFlat
		if idx < equipped.size():
			hov.border_color = Color("#fee761")
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", hov)


func _on_relic_slot_pressed(slot_idx: int) -> void:
	if GameState.relic_inventory == null:
		return
	if slot_idx < 0 or slot_idx >= GameState.relic_inventory.equipped.size():
		return
	AudioManager.play_sfx("sfx_stat_info", -6.0)
	stat_tooltip_popup.show_relic(GameState.relic_inventory.equipped[slot_idx])


func _on_relics_changed(_equipped: Array[Dictionary]) -> void:
	_refresh_relic_bar()


func _on_relic_acquired(_relic_id: String, relic_def: Dictionary) -> void:
	var r_name: String = str(relic_def.get("name", _relic_id))
	if not r_name.is_empty():
		_show_banner("Реликвия: %s" % r_name)


func _show_relic_overflow(pending_relic_id: String, equipped: Array[Dictionary]) -> void:
	if GameState.relic_inventory == null or pending_relic_id.is_empty():
		relic_overflow_overlay.visible = false
		return
	var def: Dictionary = GameState.relic_inventory.get_relic_def(pending_relic_id)
	var icon_path: String = str(def.get("icon", ""))
	new_relic_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		new_relic_icon.texture = load(icon_path) as Texture2D
	else:
		new_relic_icon.texture = null
	new_relic_icon.visible = (new_relic_icon.texture != null)
	new_relic_name.text = str(def.get("name", pending_relic_id))
	new_relic_passive.text = str(def.get("passive_text", ""))

	for ch in overflow_slots_grid.get_children():
		ch.queue_free()

	for idx in range(equipped.size()):
		var slot_entry: Dictionary = equipped[idx]
		var slot_info: Dictionary = GameState.relic_inventory.format_tooltip(slot_entry)
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(215, 32)
		slot_btn.text = "Заменить: %s" % str(slot_info.get("name", ""))
		slot_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		slot_btn.tooltip_text = str(slot_info.get("passive_text", ""))
		var replace_idx: int = idx
		slot_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("sfx_click", -5.0)
			relic_overflow_overlay.visible = false
			GameState.resolve_relic_overflow(replace_idx)
		)
		overflow_slots_grid.add_child(slot_btn)

	relic_overflow_overlay.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if pause_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var pk: InputEventKey = event as InputEventKey
			if pk.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_close_pause()
		return
	if echo_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var ek: InputEventKey = event as InputEventKey
			if ek.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				get_viewport().set_input_as_handled()
				_dismiss_echo_overlay()
		return
	if relic_overflow_overlay.visible:
		return
	if stat_tooltip_popup.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			stat_tooltip_popup.close_popup()
		return
	if history_popup.visible:
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			history_popup.close_popup()
		return
	if _is_transitioning:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_toggle_pause()
		elif ke.keycode in [KEY_1, KEY_KP_1, KEY_A, KEY_LEFT]:
			if _interaction_mode == "dream" and _left_card != null:
				get_viewport().set_input_as_handled()
				_on_dream_choice_selected("left", 0)
			elif _interaction_mode == "crisis" and _left_card != null:
				get_viewport().set_input_as_handled()
				_on_crisis_choice_selected("left", 0)
			elif _interaction_mode == "normal" and _active_choices.size() >= 1:
				get_viewport().set_input_as_handled()
				_on_choice_selected(_active_choices[0], 0)
		elif ke.keycode in [KEY_2, KEY_KP_2, KEY_D, KEY_RIGHT]:
			if _interaction_mode == "dream" and _right_card != null:
				get_viewport().set_input_as_handled()
				_on_dream_choice_selected("right", 1)
			elif _interaction_mode == "crisis" and _right_card != null:
				get_viewport().set_input_as_handled()
				_on_crisis_choice_selected("right", 1)
			elif _interaction_mode == "normal" and _active_choices.size() >= 2:
				get_viewport().set_input_as_handled()
				_on_choice_selected(_active_choices[1], 1)


func _open_history() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	history_popup.open_popup()


func _dismiss_echo_overlay() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	echo_overlay.visible = false


func _toggle_pause() -> void:
	if pause_overlay.visible:
		_close_pause()
		return
	AudioManager.play_sfx("sfx_click", -5.0)
	_refresh_pause_buttons()
	pause_overlay.visible = true


func _close_pause() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	pause_overlay.visible = false


func _refresh_pause_buttons() -> void:
	pause_title_label.text = "ПАУЗА · v%s" % GameState.APP_VERSION
	pause_mode_button.text = "Быстрый (+1 год)" if GameState.is_fast_mode else "Обычный (+1 нед.)"
	pause_mode_button.disabled = (_interaction_mode != "normal")
	pause_grain_button.text = "Зернистость: ВКЛ" if GameState.meta_progress.enable_film_grain else "Зернистость: ВЫКЛ"
	pause_sound_button.text = "Звук: ВЫКЛ" if AudioManager.is_muted else "Звук: ВКЛ"


func _on_pause_mode_pressed() -> void:
	if _interaction_mode != "normal":
		return
	AudioManager.play_sfx("sfx_click", -5.0)
	GameState.set_fast_mode(not GameState.is_fast_mode)
	_refresh_pause_buttons()


func _on_pause_grain_pressed() -> void:
	AudioManager.play_sfx("sfx_click", -5.0)
	var next_enabled: bool = not GameState.meta_progress.enable_film_grain
	GameState.meta_progress.set_film_grain(next_enabled)
	atmosphere_controller.set_film_grain_enabled(next_enabled)
	_refresh_pause_buttons()


func _on_pause_sound_pressed() -> void:
	AudioManager.toggle_mute()
	if not AudioManager.is_muted:
		AudioManager.play_sfx("sfx_click", -5.0)
	_refresh_pause_buttons()


func _on_skip_pressed() -> void:
	if _is_transitioning or _interaction_mode != "normal" or echo_overlay.visible or pause_overlay.visible or relic_overflow_overlay.visible or GameState.is_fast_mode:
		return
	AudioManager.play_sfx("sfx_click", -5.0)
	GameState.skip_until_event(52)


func _on_mode_toggle_pressed() -> void:
	if _is_transitioning or _interaction_mode != "normal":
		return
	AudioManager.play_sfx("sfx_click", -5.0)
	GameState.set_fast_mode(not GameState.is_fast_mode)


func _apply_mode_ui() -> void:
	var fast: bool = GameState.is_fast_mode
	mode_button.text = "Режим: Год" if fast else "Режим: Нед."
	mode_button.disabled = false
	skip_button.disabled = fast
	skip_button.visible = not fast
	event_title_label.text = "Выбери ветвь на год" if fast else "Дилемма недели: выбери 1 из 2"
	event_title_label.add_theme_color_override("font_color", Color("#feae34"))
	event_meta_label.text = ("Быстрый режим · Год %d" % GameState.age) if fast else ("Обычный · %d л., Н.%d" % [GameState.age, GameState.week])
	event_meta_label.add_theme_color_override("font_color", Color("#8b9bb4"))
	or_label.add_theme_color_override("font_color", Color("#feae34"))


func _apply_stage_visuals(stage_key: String, target_age: int) -> void:
	var bg_name: String = str(STAGE_BACKGROUNDS.get(stage_key, "bg_city_day"))
	if stage_key == "adult" and target_age >= 45:
		bg_name = "bg_crisis_night"
	parallax_stage.set_background(bg_name)
	hero_sprite.set_stage(stage_key, target_age)
	hud_bar.update_avatar(target_age, GameState.nutrition_system.bmi, GameState.generation)


func _update_atmosphere() -> void:
	atmosphere_controller.update_for_state(GameState.age, int(GameState.stats.get("mind", 70)))


func _on_stats_changed(new_stats: Dictionary) -> void:
	hud_bar.update_stats(new_stats)
	_update_atmosphere()


func _on_nutrition_changed(snapshot: Dictionary) -> void:
	hud_bar.update_nutrition(snapshot)
	hud_bar.update_avatar(GameState.age, float(snapshot.get("bmi", 21.0)), GameState.generation)


func _on_time_changed(target_age: int, target_week: int, stage_key: String) -> void:
	hud_bar.update_time(target_age, target_week, stage_key, GameState.is_fast_mode, GameState.generation)
	hud_bar.update_avatar(target_age, GameState.nutrition_system.bmi, GameState.generation)
	if _interaction_mode == "normal":
		event_meta_label.text = ("Быстрый режим · Год %d" % target_age) if GameState.is_fast_mode else ("Обычный · %d л., Н.%d" % [target_age, target_week])
	_update_atmosphere()


func _on_mode_changed(_is_fast: bool) -> void:
	if _interaction_mode == "normal":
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
	_update_atmosphere()
	AudioManager.play_sfx("sfx_stage_up", -5.0)
	_show_banner("%s · %d лет" % [stage_name, target_age])


func _clear_cards() -> void:
	if _left_card != null and is_instance_valid(_left_card):
		_left_card.queue_free()
	_left_card = null
	if _right_card != null and is_instance_valid(_right_card):
		_right_card.queue_free()
	_right_card = null


func _fade_cards_in(delay: float) -> void:
	var in_tween := create_tween()
	if delay > 0.0:
		in_tween.tween_interval(delay)
	if _left_card != null and _right_card != null:
		in_tween.tween_property(_left_card, "modulate:a", 1.0, CARD_FADE_IN_SEC)
		in_tween.parallel().tween_property(_right_card, "modulate:a", 1.0, CARD_FADE_IN_SEC)
	elif _left_card != null:
		in_tween.tween_property(_left_card, "modulate:a", 1.0, CARD_FADE_IN_SEC)
	elif _right_card != null:
		in_tween.tween_property(_right_card, "modulate:a", 1.0, CARD_FADE_IN_SEC)


func _on_week_choices_changed(choices: Array[WeekChoiceData]) -> void:
	if not GameState.active_crisis.is_empty() or not GameState.active_dream.is_empty():
		return
	_interaction_mode = "normal"
	_active_dream = {}
	_active_crisis = {}
	_active_choices = choices.duplicate()
	_apply_stage_visuals(GameState.current_stage, GameState.age)
	hud_bar.update_time(GameState.age, GameState.week, GameState.current_stage, GameState.is_fast_mode, GameState.generation)
	_apply_mode_ui()
	_update_last_log_line()
	_clear_cards()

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

	var delay: float = atmosphere_controller.get_card_appear_delay(GameState.age)
	_fade_cards_in(delay)


func _show_dream(dream: Dictionary) -> void:
	if dream.is_empty():
		return
	_interaction_mode = "dream"
	_active_dream = dream.duplicate(true)
	_active_crisis = {}
	_active_choices.clear()
	atmosphere_controller.set_dream_mode(true)

	event_title_label.text = str(dream.get("prompt", "Сон"))
	event_title_label.add_theme_color_override("font_color", Color("#EAEAEA"))
	event_meta_label.text = "СОН"
	event_meta_label.add_theme_color_override("font_color", Color("#EAEAEA"))
	or_label.add_theme_color_override("font_color", Color("#EAEAEA"))
	skip_button.disabled = true
	mode_button.disabled = true

	_clear_cards()

	var left_branch: Dictionary = dream.get("left", {}) if dream.get("left", {}) is Dictionary else {}
	var right_branch: Dictionary = dream.get("right", {}) if dream.get("right", {}) is Dictionary else {}

	_left_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
	_left_card.setup_dream(left_branch, 0)
	_left_card.special_selected.connect(_on_dream_choice_selected)
	_left_card.modulate.a = 0.0
	choices_row.add_child(_left_card)
	choices_row.move_child(_left_card, 0)

	_right_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
	_right_card.setup_dream(right_branch, 1)
	_right_card.special_selected.connect(_on_dream_choice_selected)
	_right_card.modulate.a = 0.0
	choices_row.add_child(_right_card)

	_fade_cards_in(0.0)


func _on_dream_choice_selected(side: String, _slot_index: int) -> void:
	if _is_transitioning or _interaction_mode != "dream":
		return
	_is_transitioning = true
	if _left_card != null and is_instance_valid(_left_card):
		_left_card.disabled = true
	if _right_card != null and is_instance_valid(_right_card):
		_right_card.disabled = true
	atmosphere_controller.set_dream_mode(false)
	await get_tree().create_timer(DREAM_EXIT_SEC).timeout
	if not is_inside_tree():
		return
	_interaction_mode = "normal"
	GameState.apply_dream_choice(side)
	_is_transitioning = false


func _on_dream_resolved(_dream_id: String, _side: String, _log_entry: Dictionary) -> void:
	_update_last_log_line()


func _show_crisis(crisis: Dictionary) -> void:
	if crisis.is_empty():
		return
	_interaction_mode = "crisis"
	_active_crisis = crisis.duplicate(true)
	_active_dream = {}
	_active_choices.clear()

	AudioManager.play_sfx("sfx_crisis_hit", -2.0)
	_play_crisis_shake()

	var c_title: String = str(crisis.get("title", "Кризис"))
	var c_prompt: String = str(crisis.get("prompt", ""))
	event_title_label.text = ("КРИЗИС: %s — %s" % [c_title, c_prompt]) if not c_prompt.is_empty() else ("КРИЗИС: %s" % c_title)
	event_title_label.add_theme_color_override("font_color", Color("#e43b44"))
	event_meta_label.text = "КРИЗИС"
	event_meta_label.add_theme_color_override("font_color", Color("#e43b44"))
	or_label.add_theme_color_override("font_color", Color("#e43b44"))
	skip_button.disabled = true
	mode_button.disabled = true

	_clear_cards()

	var left_branch: Dictionary = crisis.get("left", {}) if crisis.get("left", {}) is Dictionary else {}
	var right_branch: Dictionary = crisis.get("right", {}) if crisis.get("right", {}) is Dictionary else {}

	_left_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
	_left_card.setup_crisis(left_branch, 0)
	_left_card.special_selected.connect(_on_crisis_choice_selected)
	_left_card.modulate.a = 0.0
	choices_row.add_child(_left_card)
	choices_row.move_child(_left_card, 0)

	_right_card = CHOICE_CARD_SCENE.instantiate() as ChoiceCard
	_right_card.setup_crisis(right_branch, 1)
	_right_card.special_selected.connect(_on_crisis_choice_selected)
	_right_card.modulate.a = 0.0
	choices_row.add_child(_right_card)

	_fade_cards_in(0.0)


func _play_crisis_shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	stage_layer.position = _stage_base_pos
	dialog_panel.position = _dialog_base_pos

	var steps: int = 6
	var step_sec: float = CRISIS_SHAKE_SEC / float(steps)
	_shake_tween = create_tween()
	for _i in range(steps - 1):
		var offset := Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
		_shake_tween.tween_property(stage_layer, "position", _stage_base_pos + offset, step_sec)
		_shake_tween.parallel().tween_property(dialog_panel, "position", _dialog_base_pos + offset, step_sec)
	_shake_tween.tween_property(stage_layer, "position", _stage_base_pos, step_sec)
	_shake_tween.parallel().tween_property(dialog_panel, "position", _dialog_base_pos, step_sec)


func _on_crisis_choice_selected(side: String, slot_index: int) -> void:
	if _is_transitioning or _interaction_mode != "crisis":
		return
	var chosen_card: ChoiceCard = _left_card if slot_index == 0 else _right_card
	var other_card: ChoiceCard = _right_card if slot_index == 0 else _left_card
	AudioManager.play_sfx("sfx_week_tick", -5.0)
	await _play_missed_branch_animation(chosen_card, other_card)
	if not is_inside_tree():
		return
	_interaction_mode = "normal"
	GameState.apply_crisis_choice(side)
	_is_transitioning = false


func _on_crisis_resolved(_crisis_id: String, _side: String, _log_entry: Dictionary) -> void:
	_update_last_log_line()


func _play_missed_branch_animation(chosen_card: ChoiceCard, other_card: ChoiceCard) -> void:
	_is_transitioning = true
	if _left_card != null and is_instance_valid(_left_card):
		_left_card.disabled = true
	if _right_card != null and is_instance_valid(_right_card):
		_right_card.disabled = true
	if chosen_card != null and is_instance_valid(chosen_card):
		chosen_card.set_selected_highlight(true)

	var anim_tween := create_tween()
	anim_tween.set_parallel(true)
	if chosen_card != null and is_instance_valid(chosen_card):
		anim_tween.tween_property(chosen_card, "position:y", chosen_card.position.y - 6.0, 0.20)
	if other_card != null and is_instance_valid(other_card):
		anim_tween.tween_property(other_card, "modulate", Color(0.55, 0.55, 0.62, 0.35), 0.25)
		anim_tween.tween_property(other_card, "position:y", other_card.position.y + 8.0, 0.25)
		ghost_label_overlay.global_position = other_card.global_position
		ghost_label_overlay.size = other_card.size
		ghost_label_overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)
		ghost_label_overlay.visible = true
		anim_tween.tween_property(ghost_label_overlay, "modulate:a", 0.9, 0.20)

	parallax_stage.set_scrolling(true)
	hero_sprite.set_walking(true)
	await get_tree().create_timer(WALK_PAUSE_SEC).timeout
	if not is_inside_tree():
		return
	parallax_stage.set_scrolling(false)
	hero_sprite.set_walking(false)

	var remaining: float = maxf(0.0, MISSED_ANIM_TOTAL_SEC - WALK_PAUSE_SEC)
	if remaining > 0.0:
		await get_tree().create_timer(remaining).timeout
		if not is_inside_tree():
			return
	ghost_label_overlay.visible = false


func _on_choice_selected(choice: WeekChoiceData, slot_index: int) -> void:
	if _is_transitioning or choice == null or _interaction_mode != "normal":
		return
	AudioManager.play_sfx("sfx_week_tick", -5.0)
	var chosen_card: ChoiceCard = _left_card if slot_index == 0 else _right_card
	var other_card: ChoiceCard = _right_card if slot_index == 0 else _left_card
	var rejected_choice: WeekChoiceData = null
	if slot_index == 0 and _active_choices.size() >= 2:
		rejected_choice = _active_choices[1]
	elif slot_index == 1 and _active_choices.size() >= 1:
		rejected_choice = _active_choices[0]

	await _play_missed_branch_animation(chosen_card, other_card)
	if not is_inside_tree():
		return
	GameState.apply_choice(choice, rejected_choice)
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
		last_log_label.remove_theme_font_override("font")
		last_log_label.add_theme_color_override("font_color", Color("#8b9bb4"))
		last_log_label.text = "Лог: Начало пути."
		return
	var is_dream: bool = bool(last_entry.get("is_dream", false))
	if is_dream:
		last_log_label.add_theme_font_override("font", _get_italic_font())
		last_log_label.add_theme_color_override("font_color", Color("#EAEAEA"))
	else:
		last_log_label.remove_theme_font_override("font")
		last_log_label.add_theme_color_override("font_color", Color("#8b9bb4"))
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
