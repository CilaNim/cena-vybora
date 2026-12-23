extends SceneTree

## Headless Godot 4.3 verification suite for 'The Cost' v1.3.0.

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
	_test_event_database_and_generator(gs)
	_test_nutrition_system()
	_test_save_load_and_gameplay(gs)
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
	_assert(UpdateChecker.is_newer_version("android-v1.3.1", "1.3.0"), "1.3.1 > 1.3.0")
	_assert(UpdateChecker.is_newer_version("v1.4.0", "1.3.9"), "1.4.0 > 1.3.9")
	_assert(UpdateChecker.is_newer_version("2.0.0", "1.9.9"), "2.0.0 > 1.9.9")
	_assert(not UpdateChecker.is_newer_version("android-v1.3.0", "1.3.0"), "1.3.0 == 1.3.0 must be false")
	_assert(not UpdateChecker.is_newer_version("1.2.0", "1.3.0"), "1.2.0 < 1.3.0 must be false")
	print("PASS: UpdateChecker SemVer comparisons")


func _test_ending_resolver(gs: Node) -> void:
	var r: EndingResolver = gs.ending_resolver
	_assert(r.endings_ordered.size() == 16, "Expected 16 endings")
	var cases: Array = [
		["early_death", {"health": 0, "mind": 50, "morality": 50, "money": 50, "bonds": 50}, {}, 30, 55.0, 1.0, "health_zero"],
		["fatal_incident", {"health": 50, "mind": 50, "morality": 50, "money": 50, "bonds": 50}, {}, 25, 55.0, 1.0, "fatal"],
		["redemption", {"health": 50, "mind": 50, "morality": 60, "money": 50, "bonds": 50}, {"fixed_old_wrong": true}, 60, 55.0, 1.0, "old_age"],
		["healthy_longevity", {"health": 68, "mind": 60, "morality": 60, "money": 50, "bonds": 55}, {}, 76, 74.0, 1.1, "old_age"],
		["family_person", {"health": 55, "mind": 60, "morality": 60, "money": 55, "bonds": 76}, {"married": true}, 68, 55.0, 1.0, "old_age"],
		["genius_on_edge", {"health": 55, "mind": 35, "morality": 55, "money": 60, "bonds": 50}, {}, 62, 75.0, 1.18, "old_age"],
		["self_made", {"health": 55, "mind": 60, "morality": 60, "money": 82, "bonds": 55}, {"owns_business": true}, 66, 55.0, 1.0, "old_age"],
		["golden_cage", {"health": 55, "mind": 50, "morality": 60, "money": 82, "bonds": 34}, {}, 66, 55.0, 1.0, "old_age"],
		["price_of_ambition", {"health": 55, "mind": 50, "morality": 30, "money": 72, "bonds": 50}, {}, 66, 55.0, 1.0, "old_age"],
		["outcast", {"health": 55, "mind": 50, "morality": 30, "money": 30, "bonds": 25}, {}, 66, 55.0, 1.0, "old_age"],
		["lone_wolf", {"health": 55, "mind": 50, "morality": 55, "money": 48, "bonds": 30}, {}, 66, 55.0, 1.0, "old_age"],
		["burned_out", {"health": 35, "mind": 50, "morality": 55, "money": 48, "bonds": 55}, {"burned_out": true}, 66, 55.0, 1.0, "old_age"],
		["shadow_mind", {"health": 55, "mind": 28, "morality": 55, "money": 48, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"],
		["honest_worker", {"health": 55, "mind": 55, "morality": 72, "money": 50, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"],
		["clean_hands", {"health": 55, "mind": 55, "morality": 78, "money": 25, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"],
		["ordinary_life", {"health": 55, "mind": 55, "morality": 55, "money": 50, "bonds": 55}, {}, 66, 55.0, 1.0, "old_age"],
	]
	for c in cases:
		var got: String = r.resolve_ending_id(c[1], c[2], int(c[3]), float(c[4]), float(c[5]), str(c[6]))
		_assert(got == str(c[0]), "EndingResolver expected %s, got %s" % [str(c[0]), got])
	var t_child: String = str(r.get_ending_payload("early_death", 6).get("text", ""))
	var t_adult: String = str(r.get_ending_payload("early_death", 35).get("text", ""))
	_assert(t_child != t_adult and not t_child.is_empty(), "early_death age variants must differ")
	print("PASS: Real GDScript EndingResolver verifies all 16 / 16 endings + age variants")


func _test_event_database_and_generator(gs: Node) -> void:
	var db: EventDatabase = gs.event_db
	_assert(db.get_total_count() >= 320, "Expected >= 320 choices in DB, got %d" % db.get_total_count())
	var stage_ages: Dictionary = {
		"infant": 1,
		"child": 5,
		"teen": 14,
		"young": 21,
		"adult": 38,
		"elder": 68,
	}
	var wg := WeekGenerator.new()
	var total_weeks_tested: int = 0
	for stage_key in stage_ages.keys():
		_assert(db.get_food_count(stage_key) >= 8, "Stage %s needs >= 8 food choices" % stage_key)
		wg.reset()
		var age_val: int = int(stage_ages[stage_key])
		var prev_ids: Dictionary = {}
		for w_idx in range(90):
			var week_cards: Array[WeekChoiceData] = wg.generate_week(db, stage_key, age_val, gs.stats, gs.flags, 55.0)
			_assert(week_cards.size() == 10, "Week must have exact 10 choices in %s (got %d)" % [stage_key, week_cards.size()])
			var seen_in_week: Dictionary = {}
			var food_count: int = 0
			for card in week_cards:
				_assert(not seen_in_week.has(card.id), "Duplicate choice ID %s in single week (%s)" % [card.id, stage_key])
				seen_in_week[card.id] = true
				if card.is_food():
					food_count += 1
			_assert(food_count >= 1, "Week must contain at least 1 food card in %s" % stage_key)
			_assert(wg.recent_weeks_ids.size() <= 12, "recent_weeks_ids exceeded 12")
			if stage_key == "adult" and w_idx == 1:
				var overlap: int = 0
				for cid in seen_in_week.keys():
					if prev_ids.has(cid):
						overlap += 1
				_assert(overlap == 0, "Expected 0 overlap between consecutive adult weeks, got %d" % overlap)
			prev_ids = seen_in_week
			total_weeks_tested += 1

	# Delayed echo test
	wg.reset()
	wg.schedule_echo({"delay_min_weeks": 5, "delay_max_weeks": 5, "title": "Гастрит", "log_note": "Боли", "effects": {"health": -8}}, 10, "Фастфуд")
	_assert(wg.pop_due_echo(14).is_empty(), "Echo must not fire before due_week 15")
	var fired: Dictionary = wg.pop_due_echo(15)
	_assert(not fired.is_empty() and str(fired.get("title", "")) == "Гастрит", "Echo must fire at due_week 15")
	print("PASS: EventDatabase (%d choices) & WeekGenerator (exact 10 unique + food across %d weeks, echoes)" % [db.get_total_count(), total_weeks_tested])


func _test_nutrition_system() -> void:
	var good := NutritionSystem.new()
	good.reset(0.0)
	_assert(is_equal_approx(good.height_cm, 50.0) and is_equal_approx(good.weight_kg, 3.4), "Initial height/weight mismatch")
	var bad := NutritionSystem.new()
	bad.reset(0.0)
	var saw_bad_echo: bool = false

	for age_val in range(0, 22):
		for w_idx in range(12):
			good.apply_week(age_val, age_val * 12 + w_idx, 12, {"quality_delta": 14.0, "weight_delta_kg": 0.08, "height_bonus_cm": 0.05, "success_bonus": 0.01})
			var b_res: Dictionary = bad.apply_week(age_val, age_val * 12 + w_idx, 12, {"quality_delta": -18.0, "weight_delta_kg": 0.15, "height_bonus_cm": -0.06, "success_bonus": -0.01})
			if b_res.get("echo") is Dictionary:
				saw_bad_echo = true

	_assert(good.nutrition_quality > 70.0, "Good nutrition quality must exceed 70 (got %.1f)" % good.nutrition_quality)
	_assert(bad.nutrition_quality < 35.0, "Bad nutrition quality must drop below 35 (got %.1f)" % bad.nutrition_quality)
	_assert(good.success_modifier >= 1.15, "Good nutrition must grant >= 1.15 success modifier (got %.2f)" % good.success_modifier)
	_assert(bad.success_modifier <= 0.85, "Bad nutrition must apply <= 0.85 success modifier (got %.2f)" % bad.success_modifier)
	_assert(bad.malnutrition_penalty_cm >= 3.0 and bad.malnutrition_penalty_cm <= 12.0, "Malnutrition penalty must be 3..12 cm (got %.2f)" % bad.malnutrition_penalty_cm)
	_assert(good.height_cm > bad.height_cm + 3.0, "Good nutrition height must exceed malnourished height by > 3 cm")
	_assert(saw_bad_echo, "Sustained malnutrition must emit delayed echo")

	var expected_bmi: float = good.weight_kg / ((good.height_cm / 100.0) * (good.height_cm / 100.0))
	_assert(absf(good.bmi - expected_bmi) < 0.01, "BMI calculation mismatch")

	# Elder shrink check past 65
	var pre_elder_h: float = good.height_cm
	for e_age in range(65, 76):
		for w_idx in range(12):
			good.apply_week(e_age, e_age * 12 + w_idx, 12, {})
	_assert(good.elder_shrink_cm > 0.5 and good.elder_shrink_cm <= 3.0, "Elder shrink must be within (0.5..3.0] cm (got %.2f)" % good.elder_shrink_cm)
	_assert(good.height_cm < pre_elder_h, "Height must gently decrease after age 65")
	print("PASS: NutritionSystem (good=%.1f cm x%.2f vs bad=%.1f cm x%.2f, pen=%.1f cm, shrink=%.1f cm)" % [
		good.height_cm, good.success_modifier, bad.height_cm, bad.success_modifier, bad.malnutrition_penalty_cm, good.elder_shrink_cm
	])


func _test_save_load_and_gameplay(gs: Node) -> void:
	gs.set_pace_mode("full")
	gs.start_new_game()
	_assert(gs.current_choices.size() == 10, "New game must emit exact 10 choices")
	var first_card: WeekChoiceData = gs.current_choices[0]
	var res: Dictionary = gs.apply_choice(first_card)
	_assert(not bool(res.get("ended", false)), "First infant choice should not end life")
	_assert(gs.history.size() == 1, "History must record first decision")
	_assert(gs.week == 2 and gs.age == 0 and gs.total_weeks == 1, "Clock must advance to week 2")
	var saved_stats: Dictionary = gs.stats.duplicate()
	var saved_h: float = gs.nutrition_system.height_cm

	gs.stats["health"] = 1
	gs.history.clear()
	gs.age = 44
	gs.nutrition_system.height_cm = 99.0
	_assert(gs.load_game(), "load_game must succeed")
	_assert(gs.age == 0 and gs.week == 2 and gs.pace_mode == "full", "Time/pace restore mismatch")
	_assert(gs.history.size() == 1, "History restore mismatch")
	_assert(gs.current_choices.size() == 10, "Restored choices must keep exact 10 items")
	_assert(absf(gs.nutrition_system.height_cm - saved_h) < 0.01, "Nutrition height restore mismatch")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == int(saved_stats[k]), "Stat restore mismatch: %s" % k)

	# Verify health <= 0 triggers early_death immediately
	var killer := WeekChoiceData.from_dict({
		"id": "test_lethal",
		"stage": "infant",
		"category": "risk",
		"min_age": 0,
		"max_age": 100,
		"title": "Тест истощения",
		"pro_text": "",
		"con_text": "",
		"effects": {"health": -100},
		"weight": 1.0,
	})
	var kill_res: Dictionary = gs.apply_choice(killer)
	_assert(bool(kill_res.get("ended", false)) and str(kill_res.get("ending_id", "")) == "early_death", "Zero health must trigger early_death")
	gs.set_pace_mode("fast")
	gs.clear_save()
	print("PASS: Save/load v3 roundtrip & early_death flow verified")


func _finish() -> void:
	if _failures.is_empty():
		print("ALL VERIFICATION CHECKS PASSED.")
		quit(0)
	else:
		print("VERIFICATION FAILED (%d errors)." % _failures.size())
		quit(1)
