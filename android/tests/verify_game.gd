extends SceneTree

## Headless Godot 4.3 verification suite for 'The Cost' v1.4.0:
## 10-in-memory -> 2-on-screen WeekGenerator, Fast yearly mode, Skip/Auto-Play,
## 15 BMI avatars, New Game+ generations, MetaProgress (16 endings + 14 achievements), LifeGraph, and save v5/migration.

const TEST_META_CFG: String = "user://test_meta_save.cfg"
const TEST_RUN_META_CFG: String = "user://test_run_meta.cfg"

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
	_test_two_stage_generator(gs)
	_test_nutrition_system()
	_test_avatar_display()
	_test_life_graph()
	_test_meta_progress()
	_test_fast_skip_ngp_and_save_v5(gs)
	gs.clear_save()
	_finish()


func _remove_user_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _test_scenes() -> void:
	for path in [
		"res://scenes/MainMenu.tscn",
		"res://scenes/GameScene.tscn",
		"res://scenes/EndingScreen.tscn",
		"res://scenes/GalleryScreen.tscn",
		"res://scenes/ui/ChoiceCard.tscn",
	]:
		var packed: PackedScene = load(path) as PackedScene
		_assert(packed != null, "Failed to load %s" % path)
		if packed != null:
			var inst: Node = packed.instantiate()
			_assert(inst != null, "Failed to instantiate %s" % path)
			inst.queue_free()
	print("PASS: All 5 scenes load and instantiate cleanly")


func _test_update_checker() -> void:
	_assert(UpdateChecker.is_newer_version("android-v1.4.1", "1.4.0"), "1.4.1 > 1.4.0")
	_assert(UpdateChecker.is_newer_version("v1.5.0", "1.4.9"), "1.5.0 > 1.4.9")
	_assert(UpdateChecker.is_newer_version("2.0.0", "1.9.9"), "2.0.0 > 1.9.9")
	_assert(not UpdateChecker.is_newer_version("android-v1.4.0", "1.4.0"), "1.4.0 == 1.4.0 must be false")
	_assert(not UpdateChecker.is_newer_version("1.3.0", "1.4.0"), "1.3.0 < 1.4.0 must be false")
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


func _test_two_stage_generator(gs: Node) -> void:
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
	var contrast_hits: int = 0
	var food_weeks: int = 0
	var max_gap_without_food: int = 0
	var pools_with_food: int = 0

	for stage_key in stage_ages.keys():
		_assert(db.get_food_count(stage_key) >= 8, "Stage %s needs >= 8 food choices" % stage_key)
		wg.reset()
		var age_val: int = int(stage_ages[stage_key])
		var gap: int = 0
		for _w in range(100):
			var prev_recent: Array[String] = wg.recent_choice_ids.duplicate()
			var pair: Array[WeekChoiceData] = wg.generate_week(db, stage_key, age_val, gs.stats, gs.flags, 55.0)
			_assert(wg.current_week_pool.size() == 10, "current_week_pool must have EXACT 10 items in %s (got %d)" % [stage_key, wg.current_week_pool.size()])
			var pool_ids: Dictionary = {}
			var pool_food: int = 0
			for p in wg.current_week_pool:
				_assert(not pool_ids.has(p.id), "Duplicate in current_week_pool in %s: %s" % [stage_key, p.id])
				pool_ids[p.id] = true
				if p.is_food():
					pool_food += 1
			if pool_food >= 2:
				pools_with_food += 1
			_assert(pair.size() == 2, "Week must have EXACT 2 choices in %s (got %d)" % [stage_key, pair.size()])
			_assert(pair[0].id != pair[1].id, "Both choices in %s must have different IDs (%s)" % [stage_key, pair[0].id])
			_assert(pool_ids.has(pair[0].id) and pool_ids.has(pair[1].id), "visible_pair must come strictly from current_week_pool")
			_assert(wg.recent_choice_ids.size() <= 20, "recent_choice_ids must not exceed 20")
			for c in pair:
				_assert(not prev_recent.has(c.id), "Anti-duplicate violated in %s for %s" % [stage_key, c.id])
			if pair[0].get_contrast_group() != pair[1].get_contrast_group():
				contrast_hits += 1
			if pair[0].is_food() or pair[1].is_food():
				food_weeks += 1
				gap = 0
			else:
				gap += 1
				max_gap_without_food = maxi(max_gap_without_food, gap)
			total_weeks_tested += 1

	var contrast_ratio: float = float(contrast_hits) / float(total_weeks_tested)
	var food_ratio: float = float(food_weeks) / float(total_weeks_tested)
	var pool_food_ratio: float = float(pools_with_food) / float(total_weeks_tested)
	_assert(contrast_ratio >= 0.50, "Contrast pair ratio too low: %.2f" % contrast_ratio)
	_assert(max_gap_without_food <= 3, "Gap without food exceeded 3 weeks: %d" % max_gap_without_food)
	_assert(food_ratio >= 0.25 and food_ratio <= 0.70, "Food ratio out of target band: %.2f" % food_ratio)
	_assert(pool_food_ratio >= 0.85, "Buffer pool food coverage too low: %.2f" % pool_food_ratio)

	# Delayed echoes: single pop & batch pop_all_due_echoes
	wg.reset()
	wg.schedule_echo({"delay_min_weeks": 5, "delay_max_weeks": 5, "title": "Гастрит", "log_note": "Боли", "effects": {"health": -8}}, 10, "Фастфуд")
	_assert(wg.pop_due_echo(14).is_empty(), "Echo must not fire before due_week 15")
	var fired: Dictionary = wg.pop_due_echo(15)
	_assert(not fired.is_empty() and str(fired.get("title", "")) == "Гастрит", "Echo must fire at due_week 15")

	wg.schedule_raw_echo("Эхо 1", "Тест 1", {"money": -5}, 5, 5, 0, "Тест")
	wg.schedule_raw_echo("Эхо 2", "Тест 2", {"mind": -3}, 20, 20, 0, "Тест")
	wg.schedule_raw_echo("Эхо 3", "Тест 3", {"bonds": 4}, 40, 40, 30, "Тест") # due 70
	var due_batch: Array[Dictionary] = wg.pop_all_due_echoes(52)
	_assert(due_batch.size() == 2, "pop_all_due_echoes(52) must return 2 due echoes, got %d" % due_batch.size())
	_assert(wg.delayed_echoes.size() == 1, "1 future echo must remain queued")
	print("PASS: WeekGenerator v1.4.0 (%d wks, pool=10->pair=2, pool_food>=2=%.0f%%, contrast=%.0f%%, food=%.0f%%, max_gap=%d)" % [
		total_weeks_tested, pool_food_ratio * 100.0, contrast_ratio * 100.0, food_ratio * 100.0, max_gap_without_food
	])


func _test_nutrition_system() -> void:
	var good := NutritionSystem.new()
	good.reset(0.0)
	var bad := NutritionSystem.new()
	bad.reset(0.0)
	var saw_bad_echo: bool = false

	for age_val in range(0, 22):
		for w_idx in range(12):
			good.apply_week(age_val, age_val * 12 + w_idx, 12, {"quality_delta": 14.0, "weight_delta_kg": 0.08, "height_bonus_cm": 0.05, "success_bonus": 0.01})
			var b_res: Dictionary = bad.apply_week(age_val, age_val * 12 + w_idx, 12, {"quality_delta": -18.0, "weight_delta_kg": 0.15, "height_bonus_cm": -0.06, "success_bonus": -0.01})
			if b_res.get("echo") is Dictionary:
				saw_bad_echo = true

	_assert(good.nutrition_quality > 70.0 and bad.nutrition_quality < 35.0, "Nutrition quality split failed")
	_assert(good.success_modifier >= 1.15 and bad.success_modifier <= 0.85, "Success modifier split failed")
	_assert(bad.malnutrition_penalty_cm >= 3.0 and bad.malnutrition_penalty_cm <= 12.0, "Malnutrition penalty out of 3..12 cm")
	_assert(good.height_cm > bad.height_cm + 3.0, "Good vs bad height spread too small")
	_assert(saw_bad_echo, "Sustained malnutrition must emit echo")

	var yearly := NutritionSystem.new()
	yearly.reset_with_potential(182.0)
	_assert(absf(yearly.genetic_potential_cm - 182.0) < 0.01, "reset_with_potential failed")
	for y in range(20):
		yearly.apply_year(y, y * 52, {"quality_delta": 10.0, "weight_delta_kg": 0.2, "height_bonus_cm": 0.1, "success_bonus": 0.02})
	_assert(yearly.height_cm >= 175.0, "Yearly growth curve should reach adult height, got %.1f" % yearly.height_cm)
	print("PASS: NutritionSystem (good=%.1f cm x%.2f vs bad=%.1f cm x%.2f, yearly=%.1f cm)" % [
		good.height_cm, good.success_modifier, bad.height_cm, bad.success_modifier, yearly.height_cm
	])


func _test_avatar_display() -> void:
	_assert(AvatarDisplay.AVATAR_TEXTURES.size() == 15, "Expected 15 avatar textures")
	for k in AvatarDisplay.AVATAR_TEXTURES.keys():
		var tex: Texture2D = AvatarDisplay.AVATAR_TEXTURES[k] as Texture2D
		_assert(tex != null, "Avatar texture null: %s" % str(k))
		if tex != null:
			_assert(tex.get_width() == 64 and tex.get_height() == 64, "Avatar %s must be 64x64" % str(k))
	_assert(AvatarDisplay.get_avatar_stage(1) == "infant", "age 1 -> infant")
	_assert(AvatarDisplay.get_avatar_stage(7) == "child", "age 7 -> child")
	_assert(AvatarDisplay.get_avatar_stage(15) == "teen", "age 15 -> teen")
	_assert(AvatarDisplay.get_avatar_stage(35) == "adult", "age 35 -> adult")
	_assert(AvatarDisplay.get_avatar_stage(65) == "elder", "age 65 -> elder")
	_assert(AvatarDisplay.get_build_for_bmi(16.0, 2) == "normal", "age < 6 -> normal")
	_assert(AvatarDisplay.get_build_for_bmi(17.0, 25) == "thin", "bmi < 18.5 -> thin")
	_assert(AvatarDisplay.get_build_for_bmi(22.0, 25) == "normal", "bmi 22 -> normal")
	_assert(AvatarDisplay.get_build_for_bmi(30.5, 25) == "heavy", "bmi > 28 -> heavy")
	print("PASS: AvatarDisplay (15 64x64 textures, 5 age stages x 3 BMI builds)")


func _test_life_graph() -> void:
	var lg := LifeGraph.new()
	var empty_pts: Array[Dictionary] = []
	lg.set_data(empty_pts)
	_assert(lg.get_graph_mode() == "stats", "Default LifeGraph mode must be stats")
	lg.set_graph_mode("body")
	_assert(lg.get_graph_mode() == "body", "LifeGraph mode must switch to body")
	var one_pt: Array[Dictionary] = [{"age": 0, "health": 78, "mind": 70, "money": 28, "height_cm": 50.0, "weight_kg": 3.4}]
	lg.set_data(one_pt)
	var many_pts: Array[Dictionary] = []
	for i in range(70):
		many_pts.append({"age": i, "health": clampi(80 - i / 2, 10, 100), "mind": 65, "money": mini(100, 20 + i), "height_cm": minf(180.0, 50.0 + i * 6.5), "weight_kg": minf(82.0, 3.4 + i * 3.2)})
	lg.set_data(many_pts)
	lg.set_graph_mode("stats")
	lg.free()
	print("PASS: LifeGraph handles 0, 1, and 70 data points in stats/body modes")


func _test_meta_progress() -> void:
	_remove_user_file(TEST_META_CFG)
	var mp := MetaProgress.new(TEST_META_CFG)
	_assert(mp.get_total_achievements_count() == 14, "Expected 14 achievements, got %d" % mp.get_total_achievements_count())
	var ids: Array[String] = [
		"early_death", "fatal_incident", "redemption", "healthy_longevity",
		"family_person", "genius_on_edge", "self_made", "golden_cage",
		"price_of_ambition", "outcast", "lone_wolf", "burned_out",
		"shadow_mind", "honest_worker", "clean_hands", "ordinary_life",
	]
	for i in range(8):
		mp.unlock_ending(ids[i], 1, 50 + i)
	_assert(mp.is_achievement_unlocked("collector_half"), "8/16 endings must unlock collector_half")
	for i in range(8, 16):
		mp.unlock_ending(ids[i], 2, 60 + i)
	_assert(mp.is_achievement_unlocked("collector_all"), "16/16 endings must unlock collector_all")
	mp.record_generation(3)
	_assert(mp.is_achievement_unlocked("dynasty"), "Generation 3 must unlock dynasty")
	mp.set_fast_mode(true)

	var reloaded := MetaProgress.new(TEST_META_CFG)
	_assert(reloaded.get_unlocked_endings_count() == 16, "Reloaded endings count must be 16")
	_assert(reloaded.max_generation == 3 and reloaded.is_fast_mode, "Reloaded meta flags mismatch")
	_assert(reloaded.is_achievement_unlocked("collector_all") and reloaded.is_achievement_unlocked("dynasty"), "Reloaded achievements mismatch")
	_remove_user_file(TEST_META_CFG)
	print("PASS: MetaProgress (user://meta_save.cfg, 16/16 endings, 14 achievements, persistence)")


func _test_fast_skip_ngp_and_save_v5(gs: Node) -> void:
	var orig_meta: MetaProgress = gs.meta_progress
	_remove_user_file(TEST_RUN_META_CFG)
	gs.meta_progress = MetaProgress.new(TEST_RUN_META_CFG)
	gs._sync_meta_state()

	# 1. Normal mode + save/load v5
	gs.set_fast_mode(false)
	gs.start_new_game()
	_assert(gs.current_choices.size() == 2, "New game must emit exact 2 choices")
	_assert(gs.week_generator.current_week_pool.size() == 10, "New game buffer pool must have 10 items")
	_assert(gs.current_choices[0].id != gs.current_choices[1].id, "New game pair must differ")

	var safe_first: WeekChoiceData = null
	for cand in gs.current_choices:
		if cand.fatal_chance <= 0.0:
			safe_first = cand
			break
	if safe_first == null:
		safe_first = gs.week_generator.pick_calm_auto_choice()
	var res: Dictionary = gs.apply_choice(safe_first)
	_assert(not bool(res.get("ended", false)), "First infant choice should not end life")
	_assert(gs.history.size() == 1 and gs.week == 2 and gs.age == 0, "History/time advance mismatch")
	var saved_stats: Dictionary = gs.stats.duplicate()

	gs.stats["health"] = 1
	gs.history.clear()
	_assert(gs.load_game(), "load_game v5 must succeed")
	_assert(gs.current_choices.size() == 2 and gs.history.size() == 1, "v5 restore mismatch")
	_assert(gs.week_generator.current_week_pool.size() == 10, "v5 pool restore mismatch")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == int(saved_stats[k]), "Stat restore mismatch: %s" % k)

	# 2. Skip / Auto-Play in Normal mode
	var skip_res: Dictionary = gs.skip_until_event(52)
	_assert(int(skip_res.get("weeks_skipped", 0)) >= 1, "skip_until_event must skip >= 1 week")
	_assert(not str(skip_res.get("reason", "")).is_empty(), "skip_until_event must report stop reason")

	# 3. Legacy v3 migration
	var legacy_v3: Dictionary = {
		"version": 3,
		"pace_mode": "fast",
		"age": 14,
		"week": 3,
		"total_weeks": 170,
		"current_choice_ids": ["teen_healthy_lunch", "teen_fastfood_combo", "teen_skip_breakfast"],
		"stats": {"health": 70, "mind": 60, "morality": 65, "money": 30, "bonds": 65},
		"flags": {},
		"history": [],
		"week_generator": {"recent_weeks_ids": [["teen_healthy_lunch", "teen_fastfood_combo"]]},
		"nutrition": {"height_cm": 158.0, "weight_kg": 49.0, "nutrition_quality": 62.0},
	}
	var f3: FileAccess = FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f3.store_string(JSON.stringify(legacy_v3))
	f3.close()
	_assert(gs.load_game(), "Legacy v3 save migration must succeed")
	_assert(gs.current_choices.size() == 2 and gs.current_choices[0].id != gs.current_choices[1].id, "Migrated v3 choices must become exact 2 unique")
	_assert(gs.week_generator.current_week_pool.size() == 10, "Migrated v3 buffer pool must be 10")
	_assert(gs.week_generator.recent_choice_ids.has("teen_healthy_lunch"), "Migrated recent_choice_ids missing legacy ID")
	_assert(not gs.yearly_history.is_empty(), "Migrated v3 must seed yearly_history")

	# 4. Fast Mode (yearly step +52 weeks + batch due echoes + yearly_history)
	gs.set_fast_mode(true)
	gs.start_new_game()
	gs.week_generator.schedule_raw_echo("Годовое эхо 1", "Тест 1", {"money": -4}, 6, 6, gs.total_weeks, "Тест")
	gs.week_generator.schedule_raw_echo("Годовое эхо 2", "Тест 2", {"mind": 3}, 15, 15, gs.total_weeks, "Тест")
	gs.week_generator.schedule_raw_echo("Будущее эхо", "Тест 3", {"bonds": 2}, 30, 30, 40, "Тест")
	var fast_choice := WeekChoiceData.from_dict({
		"id": "test_fast_year",
		"stage": "infant",
		"category": "daily",
		"min_age": 0,
		"max_age": 100,
		"title": "Спокойный год",
		"pro_text": "",
		"con_text": "",
		"effects": {"mind": 3},
		"weight": 1.0,
	})
	var fast_res: Dictionary = gs.apply_choice(fast_choice)
	_assert(not bool(fast_res.get("ended", false)), "First fast-mode year should not end life")
	_assert(gs.age == 1 and gs.total_weeks == 52 and gs.week == 1, "Fast mode must advance +1 year (+52 wks)")
	_assert((fast_res.get("echoes", []) as Array).size() == 2, "Fast mode must pop all matured echoes (2)")
	_assert(gs.week_generator.delayed_echoes.size() == 1, "1 future echo must remain queued after fast-mode year")
	_assert(gs.yearly_history.size() >= 2, "Fast mode must append yearly_history points")

	# 5. New Game+ (start_child_generation)
	gs.stats["money"] = 80
	gs.stats["morality"] = 80
	gs.flags["has_child"] = true
	gs.flags["has_debt"] = true
	gs.nutrition_system.height_cm = 186.0
	gs.nutrition_system.nutrition_quality = 75.0
	_assert(gs.can_start_child_generation(), "can_start_child_generation must be true with has_child")
	gs.start_child_generation()
	_assert(gs.generation == 2 and gs.age == 0, "NG+ must start at generation 2, age 0")
	_assert(int(gs.stats["money"]) >= 30 and int(gs.stats["money"]) <= 50, "Inherited money out of expected 20-40%%+14 band: %d" % int(gs.stats["money"]))
	_assert(int(gs.stats["morality"]) == 69, "Inherited morality expected 69, got %d" % int(gs.stats["morality"]))
	_assert(gs.nutrition_system.genetic_potential_cm >= 178.0, "Inherited height potential should increase")
	_assert(gs.week_generator.delayed_echoes.size() >= 1 and gs.week_generator.delayed_echoes.size() <= 2, "NG+ must queue 1-2 hereditary echoes")

	# 6. Zero health -> early_death + speedrun_fate achievement (since fast mode is active)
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
	_assert(gs.meta_progress.is_achievement_unlocked("speedrun_fate"), "Fast-mode finish must unlock speedrun_fate")

	gs.meta_progress = orig_meta
	gs._sync_meta_state()
	_remove_user_file(TEST_RUN_META_CFG)
	gs.clear_save()
	print("PASS: Normal/Fast mode, Skip/Auto-Play, NG+ generation 2, save v5, v3 migration, and early_death verified")


func _finish() -> void:
	if _failures.is_empty():
		print("ALL VERIFICATION CHECKS PASSED.")
		quit(0)
	else:
		print("VERIFICATION FAILED (%d errors)." % _failures.size())
		quit(1)
