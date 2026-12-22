extends SceneTree

## Headless verification suite for 'Цена Выбора' (Godot 4.3-stable).

const EXPECTED_FLAGS: Array[String] = [
	"left_home_early",
	"stayed_for_family",
	"betrayed_friend",
	"backed_friend",
	"took_shady_loan",
	"honest_bankruptcy",
	"lied_to_boss",
	"saved_stranger",
	"burned_out",
	"fixed_old_wrong",
	"refused_to_apologize",
	"lived_for_others",
]

const EXPECTED_ENDINGS: Array[String] = [
	"too_soon",
	"golden_cage",
	"quiet_atonement",
	"lived_for_others",
	"lone_horizon",
	"warm_evening",
	"ordinary_balance",
]

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame

	var gs: Node = root.get_node_or_null("GameState")
	var am: Node = root.get_node_or_null("AudioManager")
	_assert(gs != null, "Autoload GameState must exist")
	_assert(am != null, "Autoload AudioManager must exist")
	if gs == null or am == null:
		_finish()
		return

	_test_main_scene_and_ui()
	_test_story_and_endings_data(gs, am)
	_test_stat_clamping_and_immediate_collapse(gs)
	_test_save_load_roundtrip(gs)
	_test_all_seven_endings_reachable(gs)

	gs.clear_save()
	_finish()


func _test_main_scene_and_ui() -> void:
	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn must load cleanly")
	if main_packed == null:
		return
	var main_node: Node = main_packed.instantiate()
	root.add_child(main_node)
	_assert(main_node.get_node_or_null("StageLayer/ParallaxStage") != null, "ParallaxStage node missing")
	_assert(main_node.get_node_or_null("StageLayer/HeroSprite") != null, "HeroSprite node missing")
	_assert(main_node.get_node_or_null("HudSafeArea") is MarginContainer, "HudSafeArea must be MarginContainer")
	_assert(main_node.get_node_or_null("DialogPanel/DialogSafeArea") is MarginContainer, "DialogSafeArea must be MarginContainer")
	_assert(main_node.get_node_or_null("HudSafeArea/HudBar") != null, "HudBar node missing")

	var card_packed: PackedScene = load("res://scenes/ui/ChoiceCard.tscn") as PackedScene
	_assert(card_packed != null, "ChoiceCard.tscn must load cleanly")
	if card_packed != null:
		var card: Button = card_packed.instantiate() as Button
		_assert(card != null, "ChoiceCard root must be Button")
		card.queue_free()

	main_node.queue_free()
	print("PASS: Main.tscn and UI node checks")


func _test_story_and_endings_data(gs: Node, am: Node) -> void:
	var events: Array = gs.events
	_assert(events.size() == 18, "Expected 18 story events, got %d" % events.size())

	var chapters_seen: Dictionary = {}
	var flags_reachable: Dictionary = {}
	for ev in events:
		chapters_seen[ev.chapter] = true
		_assert(ev.title.length() > 0, "Event %s empty title" % ev.id)
		_assert(ev.text.length() >= 30 and ev.text.length() <= 220, "Event %s text length out of range: %d" % [ev.id, ev.text.length()])
		_assert(not ev.text.contains("Описание события"), "Placeholder text found in %s" % ev.id)
		_assert(not ev.text.contains("TODO"), "TODO found in %s" % ev.id)
		for layer in ["sky", "mid", "ground"]:
			var p: String = "res://assets/backgrounds/%s_%s.png" % [ev.bg, layer]
			_assert(ResourceLoader.exists(p), "Missing bg layer %s for %s" % [p, ev.id])
		_assert(ev.choices.size() >= 2 and ev.choices.size() <= 3, "Event %s must have 2-3 choices" % ev.id)
		for ch in ev.choices:
			for f in ch.set_flags:
				flags_reachable[f] = true
			var pos_keys: Array[String] = []
			var neg_keys: Array[String] = []
			for k in gs.STAT_KEYS:
				var d: int = int(ch.delta.get(k, 0))
				if d > 0:
					pos_keys.append(k)
				elif d < 0:
					neg_keys.append(k)
			pos_keys.sort()
			neg_keys.sort()
			var pu: Array[String] = ch.preview_up.duplicate()
			var pd: Array[String] = ch.preview_down.duplicate()
			pu.sort()
			pd.sort()
			_assert(pos_keys == pu, "Honest preview_up mismatch on %s/%s" % [ev.id, ch.id])
			_assert(neg_keys == pd, "Honest preview_down mismatch on %s/%s" % [ev.id, ch.id])

	for ch_num in [1, 2, 3, 4, 5]:
		_assert(chapters_seen.has(ch_num), "Chapter %d missing from story_events.json" % ch_num)

	for flag_name in EXPECTED_FLAGS:
		_assert(flags_reachable.has(flag_name), "Flag %s is not set by any choice" % flag_name)

	var endings: Dictionary = gs.endings
	_assert(endings.size() == 7, "Expected 7 endings, got %d" % endings.size())
	for eid in EXPECTED_ENDINGS:
		_assert(endings.has(eid), "Ending %s missing" % eid)
		if endings.has(eid):
			var end_dict: Dictionary = endings[eid]
			var bg: String = str(end_dict.get("bg", ""))
			var sfx: String = str(end_dict.get("sfx", ""))
			_assert(ResourceLoader.exists("res://assets/backgrounds/%s_sky.png" % bg), "Ending %s invalid bg %s" % [eid, bg])
			_assert(am.SFX_STREAMS.has(sfx), "Ending %s invalid sfx %s" % [eid, sfx])

	print("PASS: Story (18 events, 5 chapters, 12 flags, honest previews) & endings (7) checks")


func _test_stat_clamping_and_immediate_collapse(gs: Node) -> void:
	gs.start_new_game()
	var extreme_up := ChoiceData.from_dict({
		"id": "clamp_up",
		"label": "Test up",
		"delta": {"health": 500, "wealth": 500, "bonds": 500, "integrity": 500, "freedom": 500},
		"set_flags": [],
		"consequence_note": "Clamp up check.",
	})
	gs.apply_choice(extreme_up)
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == 100, "Stat %s failed upper clamp: %s" % [k, str(gs.stats[k])])

	var lethal := ChoiceData.from_dict({
		"id": "lethal_drop",
		"label": "Test lethal",
		"delta": {"health": -250, "wealth": -250, "bonds": -250, "integrity": -250, "freedom": -250},
		"set_flags": [],
		"consequence_note": "Collapse check.",
	})
	var res: Dictionary = gs.apply_choice(lethal)
	_assert(bool(res.get("ended", false)) and str(res.get("ending_id", "")) == "too_soon", "Health <= 0 must trigger immediate too_soon ending")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == 0, "Stat %s failed lower clamp: %s" % [k, str(gs.stats[k])])

	print("PASS: Stat clamping [0..100] and immediate too_soon collapse")


func _test_save_load_roundtrip(gs: Node) -> void:
	gs.start_new_game()
	var ev0: StoryEventData = gs.get_current_event()
	gs.apply_choice(ev0.choices[0]) # leave -> sets left_home_early
	var saved_stats: Dictionary = gs.stats.duplicate()
	var saved_idx: int = gs.current_event_index
	var saved_notes: Array[String] = gs.consequence_notes.duplicate()

	_assert(gs.has_save(), "Save file must exist after applying choice")
	gs.stats["wealth"] = 1
	gs.flags["left_home_early"] = false
	gs.current_event_index = 0
	gs.consequence_notes.clear()

	var loaded: bool = gs.load_game()
	_assert(loaded, "load_game() must return true")
	_assert(gs.current_event_index == saved_idx, "Loaded event index mismatch")
	_assert(bool(gs.flags.get("left_home_early", false)), "Loaded flag left_home_early mismatch")
	_assert(gs.consequence_notes == saved_notes, "Loaded consequence_notes mismatch")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == int(saved_stats[k]), "Loaded stat %s mismatch" % k)

	gs.clear_save()
	_assert(not gs.has_save(), "clear_save() must remove save file")
	print("PASS: JSON save/load/clear roundtrip")


func _test_all_seven_endings_reachable(gs: Node) -> void:
	var found: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222

	for _run in range(4000):
		gs.start_new_game()
		var safety: int = 0
		while not gs.is_game_over and safety < 30:
			var ev: StoryEventData = gs.get_current_event()
			if ev == null:
				break
			var pick: int = rng.randi_range(0, ev.choices.size() - 1)
			gs.apply_choice(ev.choices[pick])
			safety += 1
		if gs.is_game_over and not gs.current_ending_id.is_empty():
			found[gs.current_ending_id] = true
		if found.size() == EXPECTED_ENDINGS.size():
			break

	for eid in EXPECTED_ENDINGS:
		_assert(found.has(eid), "Ending %s was NOT reached in GameState simulation!" % eid)
	print("PASS: All %d / 7 endings reached via real GameState playthroughs" % found.size())


func _finish() -> void:
	if _failures.is_empty():
		print("ALL VERIFICATION CHECKS PASSED.")
		quit(0)
	else:
		print("VERIFICATION FAILED (%d errors)." % _failures.size())
		quit(1)
