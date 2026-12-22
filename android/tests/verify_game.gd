extends SceneTree

## Headless Godot 4.3 verification suite for 'The Cost' v1.1.0.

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
	_assert(gs != null and am != null, "Autoloads GameState and AudioManager required")
	if gs == null or am == null:
		_finish()
		return

	_test_scenes()
	_test_update_checker()
	_test_ending_resolver(gs)
	_test_adaptive_engine_and_echoes(gs)
	_test_save_load_and_meta(gs)
	gs.clear_save()
	_finish()


func _test_scenes() -> void:
	for path in [
		"res://scenes/MainMenu.tscn",
		"res://scenes/GameScene.tscn",
		"res://scenes/EndingScreen.tscn",
		"res://scenes/ui/ChoiceCard.tscn",
	]:
		var packed: PackedScene = load(path) as PackedScene
		_assert(packed != null, "Failed to load %s" % path)
		if packed != null:
			var inst: Node = packed.instantiate()
			_assert(inst != null, "Failed to instantiate %s" % path)
			inst.queue_free()
	print("PASS: All 4 scenes load and instantiate cleanly")


func _test_update_checker() -> void:
	_assert(UpdateChecker.is_newer_version("v1.1.1", "1.1.0"), "1.1.1 > 1.1.0")
	_assert(UpdateChecker.is_newer_version("1.2.0", "1.1.9"), "1.2.0 > 1.1.9")
	_assert(UpdateChecker.is_newer_version("2.0.0", "1.9.9"), "2.0.0 > 1.9.9")
	_assert(not UpdateChecker.is_newer_version("v1.1.0", "1.1.0"), "1.1.0 == 1.1.0 must be false")
	_assert(not UpdateChecker.is_newer_version("1.0.9", "1.1.0"), "1.0.9 < 1.1.0 must be false")
	print("PASS: UpdateChecker SemVer comparisons")


func _test_ending_resolver(gs: Node) -> void:
	var r: EndingResolver = gs.ending_resolver
	_assert(r.endings_ordered.size() == 16, "Expected 16 endings")
	var cases: Array = [
		["too_soon", {"health": 0, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {}],
		["redemption", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 60, "freedom": 50}, {"fixed_old_wrong": true}],
		["beacon", {"health": 60, "wealth": 50, "bonds": 80, "integrity": 80, "freedom": 50}, {}],
		["self_made", {"health": 60, "wealth": 80, "bonds": 55, "integrity": 60, "freedom": 70}, {"low_childhood_wealth": true}],
		["golden_cage", {"health": 30, "wealth": 82, "bonds": 35, "integrity": 55, "freedom": 40}, {}],
		["price_of_fame", {"health": 60, "wealth": 72, "bonds": 50, "integrity": 30, "freedom": 55}, {}],
		["burned_out", {"health": 28, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {"burned_out": true}],
		["broken_trust", {"health": 50, "wealth": 50, "bonds": 30, "integrity": 40, "freedom": 50}, {"betrayed_friend": true, "refused_to_apologize": true}],
		["borrowed_life", {"health": 50, "wealth": 50, "bonds": 60, "integrity": 55, "freedom": 30}, {"lived_for_others": true}],
		["lone_wolf", {"health": 60, "wealth": 50, "bonds": 30, "integrity": 55, "freedom": 78}, {}],
		["family_pillar", {"health": 50, "wealth": 50, "bonds": 76, "integrity": 50, "freedom": 50}, {"stayed_for_family": true}],
		["quiet_harbor", {"health": 60, "wealth": 50, "bonds": 70, "integrity": 60, "freedom": 50}, {}],
		["clean_hands", {"health": 50, "wealth": 38, "bonds": 50, "integrity": 80, "freedom": 50}, {}],
		["wanderer", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 72}, {"left_home_early": true}],
		["fresh_start", {"health": 50, "wealth": 45, "bonds": 50, "integrity": 60, "freedom": 50}, {"honest_bankruptcy": true}],
		["ordinary_peace", {"health": 50, "wealth": 50, "bonds": 50, "integrity": 50, "freedom": 50}, {}],
	]
	for c in cases:
		var got: String = r.resolve_ending_id(c[1], c[2])
		_assert(got == str(c[0]), "EndingResolver expected %s, got %s" % [str(c[0]), got])
	var t_child: String = str(r.get_ending_payload("too_soon", 6).get("text", ""))
	var t_adult: String = str(r.get_ending_payload("too_soon", 35).get("text", ""))
	_assert(t_child != t_adult and not t_child.is_empty(), "too_soon age variants must differ")
	print("PASS: Real GDScript EndingResolver verifies all 16 / 16 endings + age variants")


func _test_adaptive_engine_and_echoes(gs: Node) -> void:
	gs.set_pace_mode("fast")
	gs.start_new_game()
	gs.story_engine.schedule_echo("echo_artem_betrayal", 0, "Test")
	_assert(gs.story_engine.pending_echoes.size() == 1, "Echo must be queued")
	var due_ev: StoryEventData = gs.story_engine.pick_next_event("adult", 20, 20, gs.stats, gs.flags)
	_assert(due_ev != null and due_ev.id == "echo_artem_betrayal", "Due echo must fire first")

	for _i in range(40):
		var ev: StoryEventData = gs.story_engine.pick_next_event("adult", 25, _i + 30, gs.stats, gs.flags)
		_assert(ev != null, "Engine returned null")
	_assert(gs.story_engine.recent_event_ids.size() <= 25, "Ring buffer exceeded 25")

	# Confirm stage transitions across 0..65 in fast mode (12 weeks/yr)
	var stages_seen: Dictionary = {}
	for age_val in [0, 5, 14, 25, 50, 62]:
		stages_seen[gs.get_stage_for_age(age_val)] = true
	_assert(stages_seen.size() == 6, "All 6 life stages must be mapped")
	print("PASS: AdaptiveStoryEngine echoes, ring buffer (<=25), and 6 life stages")


func _test_save_load_and_meta(gs: Node) -> void:
	gs.set_pace_mode("full")
	gs.start_new_game()
	_assert(gs.current_event != null, "Initial event missing")
	var c: ChoiceData = gs.current_event.choices[0]
	gs.apply_choice(c)
	_assert(gs.history.size() == 1, "History must record first decision")
	_assert(gs.week == 2 and gs.age == 0, "Week must advance to 2")
	var saved_stats: Dictionary = gs.stats.duplicate()

	gs.stats["health"] = 1
	gs.history.clear()
	gs.age = 40
	_assert(gs.load_game(), "load_game must succeed")
	_assert(gs.age == 0 and gs.week == 2 and gs.pace_mode == "full", "Time/pace restore mismatch")
	_assert(gs.history.size() == 1, "History restore mismatch")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == int(saved_stats[k]), "Stat restore mismatch: %s" % k)
	gs.set_pace_mode("fast")
	gs.clear_save()
	print("PASS: Save/load roundtrip preserves time, pace_mode, stats, and history")


func _finish() -> void:
	if _failures.is_empty():
		print("ALL VERIFICATION CHECKS PASSED.")
		quit(0)
	else:
		print("VERIFICATION FAILED (%d errors)." % _failures.size())
		quit(1)
