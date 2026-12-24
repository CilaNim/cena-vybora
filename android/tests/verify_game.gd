extends SceneTree

## Headless Godot 4.3 verification suite for 'The Cost' v1.5.0:
## 10-in-memory -> 2-on-screen WeekGenerator, Fast yearly mode, Skip/Auto-Play,
## 15 BMI avatars, New Game+ generations, MetaProgress (16 endings + 14 achievements), LifeGraph,
## MissedBranchTracker, ShadowDreamSystem, RelicInventory, AtmosphereController, AudioManager Music bus,
## CrisisEventSystem, and save v6 / legacy v3 migration.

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

	# Disable random 1% crises during unrelated deterministic tests.
	gs.crisis_system.last_crisis_age = 999

	_test_scenes()
	_test_update_checker()
	_test_ending_resolver(gs)
	_test_two_stage_generator(gs)
	_test_nutrition_system()
	_test_avatar_display()
	_test_life_graph()
	_test_meta_progress()
	_test_missed_branch_tracker(gs)
	_test_shadow_dream_system(gs)
	_test_relic_inventory(gs)
	_test_atmosphere_and_audio(am)
	_test_crisis_event_system(gs)
	_test_fast_skip_ngp_and_save_v6(gs)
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
	_assert(UpdateChecker.is_newer_version("android-v1.5.1", "1.5.0"), "1.5.1 > 1.5.0")
	_assert(UpdateChecker.is_newer_version("v1.6.0", "1.5.0"), "1.6.0 > 1.5.0")
	_assert(UpdateChecker.is_newer_version("2.0.0", "1.9.9"), "2.0.0 > 1.9.9")
	_assert(not UpdateChecker.is_newer_version("android-v1.5.0", "1.5.0"), "1.5.0 == 1.5.0 must be false")
	_assert(not UpdateChecker.is_newer_version("1.4.0", "1.5.0"), "1.4.0 < 1.5.0 must be false")
	print("PASS: UpdateChecker SemVer comparisons (v1.5.0)")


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
	print("PASS: WeekGenerator v1.5.0 (%d wks, pool=10->pair=2, pool_food>=2=%.0f%%, contrast=%.0f%%, food=%.0f%%, max_gap=%d)" % [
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


func _test_missed_branch_tracker(_gs: Node) -> void:
	_assert(MissedBranchTracker.format_ending_text({}).is_empty(), "Empty missed turn must format to empty string")
	_assert(MissedBranchTracker.pick_top_missed_turn([]).is_empty(), "Empty missed list must return empty dict")

	var normal_card: Dictionary = {
		"id": "n1", "title": "Прогулка", "category": "daily", "important": false, "weight": 1.0,
		"effects": {"mind": 4, "health": -3}, "alt_outcome": "Ничего особого.",
	}
	var border_low: Dictionary = {
		"id": "b0", "title": "Грань 17", "category": "daily", "important": false, "weight": 1.0,
		"effects": {"mind": 10, "health": -7}, "alt_outcome": "Мало.",
	}
	var heavy_card: Dictionary = {
		"id": "h1", "title": "Тяжёлый труд", "category": "work", "important": false, "weight": 1.0,
		"effects": {"money": 10, "health": -8}, "alt_outcome": "Спина напомнила бы о себе.",
	}
	var important_card: Dictionary = {
		"id": "i1", "title": "Переезд", "category": "family", "important": true, "weight": 1.0,
		"effects": {"bonds": 4}, "alt_outcome": "Всё пошло бы иначе.",
	}
	var weight_imp_card: Dictionary = {
		"id": "i2", "title": "Шанс", "category": "work", "important": false, "weight": 1.5,
		"effects": {"money": 5}, "alt_outcome": "Доход был бы выше.",
	}
	var crisis_card: Dictionary = {
		"id": "c1", "title": "Пожар", "category": "crisis", "important": true, "weight": 2.0,
		"effects": {"health": -16, "mind": -10}, "alt_outcome": "Дом сгорел бы дотла.",
	}

	_assert(MissedBranchTracker.evaluate_priority(normal_card) == 0, "Normal card priority must be 0")
	_assert(MissedBranchTracker.build_record(20, "Отдых", normal_card).is_empty(), "Priority 0 must not produce record")
	_assert(MissedBranchTracker.evaluate_priority(border_low) == 0, "abs sum 17 must be priority 0")
	_assert(MissedBranchTracker.evaluate_priority(heavy_card) == 1, "abs sum 18 must be priority 1")
	_assert(MissedBranchTracker.evaluate_priority(important_card) == 2, "important card must be priority 2")
	_assert(MissedBranchTracker.evaluate_priority(weight_imp_card) == 2, "weight>=1.5 must be priority 2")
	_assert(MissedBranchTracker.evaluate_priority(crisis_card) == 3, "crisis card must be priority 3")

	# Tie-break: priority -> effect_sum -> latest entry
	var entries: Array[Dictionary] = [
		MissedBranchTracker.build_record(18, "Работа", heavy_card),
		MissedBranchTracker.build_record(22, "Остаться", important_card),
	]
	_assert(str(MissedBranchTracker.pick_top_missed_turn(entries).get("missed_id", "")) == "i1", "important must beat heavy_stats")

	entries.append({
		"age": 30, "chosen_title": "Тишина", "missed_id": "i_big", "missed_title": "Спор",
		"alt_outcome": "Потеряли бы друзей.", "priority": 2, "effect_sum": 25,
	})
	entries.append({
		"age": 34, "chosen_title": "Свет", "missed_id": "i_big_late", "missed_title": "Тень",
		"alt_outcome": "Поздно менять.", "priority": 2, "effect_sum": 25,
	})
	_assert(str(MissedBranchTracker.pick_top_missed_turn(entries).get("missed_id", "")) == "i_big_late", "Equal priority & effect_sum must pick latest")

	entries.append(MissedBranchTracker.build_record(40, "Спасти фото", crisis_card))
	var top: Dictionary = MissedBranchTracker.pick_top_missed_turn(entries)
	_assert(int(top.get("priority", 0)) == 3 and str(top.get("missed_id", "")) == "c1", "crisis must beat important")

	var formatted: String = MissedBranchTracker.format_ending_text(top)
	var expected: String = "В 40 лет вы выбрали «Спасти фото», отказавшись от «Пожар». Дом сгорел бы дотла."
	_assert(formatted == expected, "MissedBranchTracker template mismatch: got '%s'" % formatted)
	print("PASS: MissedBranchTracker (priorities 0..3, sum>=18, tie-break, exact Russian template)")


func _test_shadow_dream_system(gs: Node) -> void:
	var orig_meta: MetaProgress = gs.meta_progress
	_remove_user_file(TEST_RUN_META_CFG)
	gs.meta_progress = MetaProgress.new(TEST_RUN_META_CFG)
	gs._sync_meta_state()

	var sds := ShadowDreamSystem.new()
	_assert(sds.dreams.size() == 14, "Expected 14 dreams loaded, got %d" % sds.dreams.size())

	# Milestones: 3, 7, 18, 26, 60 (gaps 4, 11, 8, 34 -> all >= 4-year cooldown)
	var seen_ids: Dictionary = {}
	var milestones: Array[Array] = [[2, 3], [6, 7], [17, 18], [25, 26], [59, 60]]
	for pair in milestones:
		var m_prev: int = int(pair[0])
		var m_age: int = int(pair[1])
		var hit: Dictionary = sds.check_dream_trigger(m_prev, m_age, 0.0, 0.99)
		_assert(not hit.is_empty(), "Milestone dream must trigger at %d->%d" % [m_prev, m_age])
		var hid: String = str(hit.get("id", ""))
		_assert(not seen_ids.has(hid), "Duplicate dream ID triggered: %s" % hid)
		seen_ids[hid] = true
		_assert(m_age in sds.triggered_milestones, "Milestone %d must be recorded" % m_age)

	# 4-year cooldown check
	sds.reset()
	var d_first: Dictionary = sds.check_dream_trigger(2, 3, 50.0, 0.1)
	_assert(not d_first.is_empty(), "Age 3 milestone must fire")
	var d_cd_block: Dictionary = sds.check_dream_trigger(3, 6, 50.0, 0.1)
	_assert(d_cd_block.is_empty(), "Dream at age 6 must be blocked by 4-year cooldown from age 3")
	var d_after_cd: Dictionary = sds.check_dream_trigger(6, 7, 50.0, 0.1)
	_assert(not d_after_cd.is_empty(), "Age 7 milestone must fire once cooldown == 4")

	# Periodic 5-year trigger when shadow_score >= 20.0
	sds.reset()
	sds.last_dream_age = -10
	_assert(sds.check_dream_trigger(34, 35, 19.0, 0.1).is_empty(), "shadow_score < 20 must not trigger periodic dream")
	_assert(sds.check_dream_trigger(34, 35, 25.0, 0.9).is_empty(), "forced_roll 0.9 must not trigger periodic dream")
	var periodic_hit: Dictionary = sds.check_dream_trigger(34, 35, 25.0, 0.1)
	_assert(not periodic_hit.is_empty(), "forced_roll 0.1 with shadow_score >= 20 must trigger periodic dream")
	var periodic_id: String = str(periodic_hit.get("id", ""))
	_assert(sds.check_dream_trigger(37, 38, 80.0, 0.01).is_empty(), "Cooldown must block dream 3 years after periodic dream")
	var next_periodic: Dictionary = sds.check_dream_trigger(39, 40, 80.0, 0.1)
	_assert(not next_periodic.is_empty() and str(next_periodic.get("id", "")) != periodic_id, "Zero duplicate dream IDs after cooldown")

	# Shadow score clamping 0..100 & scaling positive deltas by shadow_gain_mult
	gs.set_fast_mode(false)
	gs.start_new_game()
	gs.crisis_system.last_crisis_age = 999
	gs.shadow_score = 0.0
	gs.relic_inventory.reset()
	gs.apply_shadow_delta(-15.0)
	_assert(is_equal_approx(gs.shadow_score, 0.0), "shadow_score must clamp at 0")
	gs.apply_shadow_delta(150.0)
	_assert(is_equal_approx(gs.shadow_score, 100.0), "shadow_score must clamp at 100")

	gs.shadow_score = 10.0
	_assert(gs.relic_inventory.try_add_relic("broken_charm") == "added", "broken_charm should add")
	gs.apply_shadow_delta(20.0) # 0.75x => +15.0 -> 25.0
	_assert(is_equal_approx(gs.shadow_score, 25.0), "Positive shadow delta must scale by shadow_gain_mult (expected 25.0, got %.2f)" % gs.shadow_score)
	gs.apply_shadow_delta(-4.0) # negative unscaled -> 21.0
	_assert(is_equal_approx(gs.shadow_score, 21.0), "Negative shadow delta must not scale (expected 21.0, got %.2f)" % gs.shadow_score)

	# apply_dream_choice() logs is_dream == true and clears active_dream
	gs.stats["health"] = 80
	gs.active_dream = gs.shadow_dream_system.dreams[0].duplicate(true)
	var dream_log: Dictionary = gs.apply_dream_choice("left")
	_assert(bool(dream_log.get("is_dream", false)), "apply_dream_choice must log is_dream == true")
	_assert(gs.active_dream.is_empty(), "apply_dream_choice must clear active_dream")
	_assert(bool(gs.get_last_history_entry().get("is_dream", false)), "Last history entry must have is_dream == true")

	gs.meta_progress = orig_meta
	gs._sync_meta_state()
	_remove_user_file(TEST_RUN_META_CFG)
	gs.clear_save()
	print("PASS: ShadowDreamSystem (14 dreams, 5 milestones, periodic shadow>=20, 4y cooldown, clamping, scaling, apply_dream_choice)")


func _test_relic_inventory(gs: Node) -> void:
	var orig_meta: MetaProgress = gs.meta_progress
	_remove_user_file(TEST_RUN_META_CFG)
	gs.meta_progress = MetaProgress.new(TEST_RUN_META_CFG)
	gs._sync_meta_state()

	var ri := RelicInventory.new()
	_assert(ri.ordered_ids.size() == 12, "Expected 12 relics loaded, got %d" % ri.ordered_ids.size())
	_assert(ri.try_add_relic("nonexistent") == "invalid", "Unknown relic must return invalid")
	_assert(ri.try_add_relic("old_photo") == "added", "Slot 1 add failed")
	_assert(ri.try_add_relic("old_photo") == "duplicate", "Duplicate relic must return duplicate")
	_assert(ri.try_add_relic("scratched_watch") == "added", "Slot 2 add failed")
	_assert(ri.try_add_relic("worn_diary") == "added", "Slot 3 add failed")
	_assert(ri.try_add_relic("gold_ring") == "added", "Slot 4 add failed")
	_assert(ri.equipped.size() == 4, "Equipped size must be capped at 4")

	# 5th triggers overflow -> replace
	_assert(ri.try_add_relic("copper_key") == "overflow", "5th relic must trigger overflow")
	_assert(ri.pending_relic_id == "copper_key", "pending_relic_id must be copper_key")
	_assert(ri.replace_slot_with_pending(1), "replace_slot_with_pending(1) must succeed")
	_assert(ri.pending_relic_id.is_empty(), "pending_relic_id must clear after replace")
	_assert(ri.equipped.size() == 4 and str(ri.equipped[1].get("id", "")) == "copper_key", "Slot 1 must now be copper_key")

	# 6th triggers overflow -> decline
	_assert(ri.try_add_relic("silver_spoon") == "overflow", "6th relic must trigger overflow")
	ri.decline_pending()
	_assert(ri.pending_relic_id.is_empty() and not ri.has_relic("silver_spoon"), "decline_pending must clear pending without equipping")

	# Passive modifiers wiring
	gs.set_fast_mode(false)
	gs.start_new_game()
	gs.crisis_system.last_crisis_age = 999
	gs.relic_inventory.reset()
	gs._sync_relic_bonuses()
	var base_success: float = gs.nutrition_system.success_modifier
	_assert(gs.grant_relic("scratched_watch", true) == "added", "Grant scratched_watch")
	_assert(gs.grant_relic("copper_key", true) == "added", "Grant copper_key")
	_assert(is_equal_approx(gs.nutrition_system.relic_success_bonus, 0.11), "Expected relic_success_bonus 0.11")
	_assert(absf((gs.nutrition_system.success_modifier - base_success) - 0.11) < 0.001, "success_modifier must reflect relic success_bonus (+0.11)")
	_assert(gs.grant_relic("old_photo", true) == "added", "Grant old_photo")
	_assert(gs.grant_relic("gold_ring", true) == "added", "Grant gold_ring")
	_assert(is_equal_approx(gs.relic_inventory.get_mind_loss_mult(), 0.85), "old_photo mind_loss_mult must be 0.85")
	_assert(gs._scale_stat_delta("mind", -20, "daily", false) == -17, "mind loss -20 * 0.85 must equal -17")
	_assert(is_equal_approx(gs.relic_inventory.get_good_echo_chance_bonus(), 0.12), "gold_ring good_echo_chance_bonus must be 0.12")

	var shadow_ri := RelicInventory.new()
	_assert(shadow_ri.try_add_relic("worn_diary") == "added", "Add worn_diary")
	_assert(is_equal_approx(shadow_ri.get_shadow_gain_mult(), 0.80), "worn_diary shadow_gain_mult must be 0.80")

	# NG+ inheritance persisted in TEST_RUN_META_CFG [lineage]
	gs.generation = 1
	gs.age = 72
	gs.stats["health"] = 50
	gs.flags["has_child"] = true
	gs._finish_life("old_age", "Тест наследия")

	var cfg := ConfigFile.new()
	_assert(cfg.load(TEST_RUN_META_CFG) == OK, "TEST_RUN_META_CFG must exist after _finish_life")
	_assert(cfg.has_section("lineage"), "[lineage] section must exist in meta cfg")
	var saved_lineage: Variant = cfg.get_value("lineage", "relics", [])
	_assert(saved_lineage is Array and (saved_lineage as Array).size() == 2, "Must inherit up to 2 relics")

	var reloaded_meta := MetaProgress.new(TEST_RUN_META_CFG)
	_assert(reloaded_meta.get_lineage_relics().size() == 2, "Reloaded MetaProgress must carry 2 lineage relics")
	gs.meta_progress = reloaded_meta
	gs.start_child_generation()
	gs.crisis_system.last_crisis_age = 999
	_assert(gs.generation == 2, "Child generation must be 2")
	_assert(gs.relic_inventory.equipped.size() == 2, "Child must start with 2 inherited relics")
	var expected_lineage_text: String = "Принадлежала родителю (Пок. %d), умершему в %d лет." % [1, 72]
	for slot in gs.relic_inventory.equipped:
		_assert(bool(slot.get("inherited", false)), "Inherited relic flag must be true")
		var tip: Dictionary = gs.relic_inventory.format_tooltip(slot)
		_assert(str(tip.get("lineage_text", "")) == expected_lineage_text, "Lineage tooltip mismatch: '%s'" % str(tip.get("lineage_text", "")))

	gs.meta_progress = orig_meta
	gs._sync_meta_state()
	_remove_user_file(TEST_RUN_META_CFG)
	gs.clear_save()
	print("PASS: RelicInventory (12 relics, 4-slot cap, overflow replace/decline, 4 modifiers, NG+ 2-relic [lineage] tooltip)")


func _test_atmosphere_and_audio(am: Node) -> void:
	var child_t: Dictionary = AtmosphereController.compute_targets(5, 70, true, false)
	_assert(is_equal_approx(float(child_t["warmth"]), 0.14) and is_equal_approx(float(child_t["saturation"]), 1.05) and is_equal_approx(float(child_t["vignette"]), 0.10) and is_equal_approx(float(child_t["sepia"]), 0.0), "Childhood atmosphere targets mismatch")

	var youth_t: Dictionary = AtmosphereController.compute_targets(25, 70, true, false)
	_assert(is_equal_approx(float(youth_t["warmth"]), 0.0) and is_equal_approx(float(youth_t["saturation"]), 1.0) and is_equal_approx(float(youth_t["vignette"]), 0.15) and is_equal_approx(float(youth_t["sepia"]), 0.0), "Youth atmosphere targets mismatch")

	var low_mind_t: Dictionary = AtmosphereController.compute_targets(25, 15, true, false)
	var exp_low_sat: float = lerpf(0.38, 0.55, 15.0 / 35.0)
	_assert(is_equal_approx(float(low_mind_t["warmth"]), -0.08) and absf(float(low_mind_t["saturation"]) - exp_low_sat) < 0.001 and is_equal_approx(float(low_mind_t["vignette"]), 0.42), "Low mind atmosphere targets mismatch")

	var elder_on: Dictionary = AtmosphereController.compute_targets(70, 70, true, false)
	var elder_off: Dictionary = AtmosphereController.compute_targets(70, 70, false, false)
	_assert(is_equal_approx(float(elder_on["sepia"]), 0.26) and is_equal_approx(float(elder_on["grain"]), 0.08), "Elder grain-on targets mismatch")
	_assert(is_equal_approx(float(elder_off["sepia"]), 0.26) and is_equal_approx(float(elder_off["grain"]), 0.0), "Elder grain-off targets mismatch")

	var dream_t: Dictionary = AtmosphereController.compute_targets(25, 70, true, true)
	_assert(is_equal_approx(float(dream_t["warmth"]), 0.0) and is_equal_approx(float(dream_t["saturation"]), 0.05) and is_equal_approx(float(dream_t["vignette"]), 0.50) and is_equal_approx(float(dream_t["dream_mix"]), 1.0) and is_equal_approx(float(dream_t["grain"]), 0.0), "Dream mode atmosphere targets mismatch")

	var ac := AtmosphereController.new()
	_assert(is_equal_approx(ac.get_card_appear_delay(70), 0.15), "Elder card appear delay must be 0.15")
	_assert(is_equal_approx(ac.get_card_appear_delay(25), 0.0), "Young card appear delay must be 0.0")
	ac.free()

	# AudioManager "Music" bus & effects
	var bus_idx: int = AudioServer.get_bus_index("Music")
	_assert(bus_idx >= 0, "AudioServer 'Music' bus must exist")
	if bus_idx >= 0:
		_assert(AudioServer.get_bus_effect_count(bus_idx) >= 2, "'Music' bus must have >= 2 effects")
		var eff0: AudioEffect = AudioServer.get_bus_effect(bus_idx, 0)
		var eff1: AudioEffect = AudioServer.get_bus_effect(bus_idx, 1)
		_assert(eff0 is AudioEffectLowPassFilter, "Effect 0 on 'Music' must be AudioEffectLowPassFilter")
		_assert(eff1 is AudioEffectReverb, "Effect 1 on 'Music' must be AudioEffectReverb")
		var lpf: AudioEffectLowPassFilter = eff0 as AudioEffectLowPassFilter
		var rev: AudioEffectReverb = eff1 as AudioEffectReverb

		am.update_music_atmosphere(25, 70, -1.0)
		_assert(is_equal_approx(am.get_music_cutoff_hz(), 19000.0) and is_equal_approx(am.get_music_reverb_wet(), 0.10), "Normal music atmosphere mismatch")
		_assert(lpf != null and is_equal_approx(lpf.cutoff_hz, 19000.0) and rev != null and is_equal_approx(rev.wet, 0.10), "Normal Music bus effect values mismatch")

		am.update_music_atmosphere(70, 70, -1.0)
		_assert(is_equal_approx(am.get_music_cutoff_hz(), 6500.0) and is_equal_approx(am.get_music_reverb_wet(), 0.22), "Elder music atmosphere mismatch")
		_assert(lpf != null and is_equal_approx(lpf.cutoff_hz, 6500.0) and rev != null and is_equal_approx(rev.wet, 0.22), "Elder Music bus effect values mismatch")

		am.update_music_atmosphere(25, 15, -1.0)
		var exp_low_cutoff: float = clampf(1400.0 + (15.0 / 35.0) * 1200.0, 1400.0, 2600.0)
		_assert(absf(am.get_music_cutoff_hz() - exp_low_cutoff) < 0.1 and is_equal_approx(am.get_music_reverb_wet(), 0.40), "Low-mind music atmosphere mismatch")
		_assert(lpf != null and absf(lpf.cutoff_hz - exp_low_cutoff) < 0.1 and rev != null and is_equal_approx(rev.wet, 0.40), "Low-mind Music bus effect values mismatch")

		# Restore default atmosphere
		am.update_music_atmosphere(25, 70, -1.0)

	print("PASS: AtmosphereController (all regimes, grain toggle, delay=0.15) and AudioManager Music bus (LPF + Reverb, 3 regimes)")


func _test_crisis_event_system(gs: Node) -> void:
	var orig_meta: MetaProgress = gs.meta_progress
	_remove_user_file(TEST_RUN_META_CFG)
	gs.meta_progress = MetaProgress.new(TEST_RUN_META_CFG)
	gs._sync_meta_state()

	var cs := CrisisEventSystem.new()
	_assert(cs.crises.size() == 10, "Expected 10 crises loaded, got %d" % cs.crises.size())

	# Validate penalty <= -10 on both branches of all 10 crises
	for c in cs.crises:
		var cid: String = str(c.get("id", ""))
		for side in ["left", "right"]:
			var eff: Dictionary = (c.get(side, {}) as Dictionary).get("effects", {})
			var min_dv: int = 0
			for sk in gs.STAT_KEYS:
				if eff.has(sk):
					min_dv = mini(min_dv, int(eff[sk]))
			_assert(min_dv <= -10, "Crisis %s.%s must have a stat penalty <= -10 (got %d)" % [cid, side, min_dv])

	# Ages 0..6 strictly family
	for test_age in [0, 3, 6]:
		cs.reset()
		var c_fam: Dictionary = cs.check_yearly_crisis(test_age, 0.005)
		_assert(not c_fam.is_empty() and str(c_fam.get("scope", "")) == "family", "Age %d crisis must be family" % test_age)

	# Age 7+ personal
	for test_age in [7, 25, 45]:
		cs.reset()
		var c_per: Dictionary = cs.check_yearly_crisis(test_age, 0.005)
		_assert(not c_per.is_empty() and str(c_per.get("scope", "")) == "personal", "Age %d crisis must be personal" % test_age)

	# Probability gate & 5-year cooldown
	cs.reset()
	_assert(cs.check_yearly_crisis(20, 0.02).is_empty(), "forced_roll 0.02 must not fire crisis")
	var fired: Dictionary = cs.check_yearly_crisis(20, 0.005)
	_assert(not fired.is_empty(), "forced_roll 0.005 must fire crisis")
	_assert(cs.check_yearly_crisis(24, 0.005).is_empty(), "5-year cooldown must block crisis 4 years later")
	_assert(not cs.check_yearly_crisis(25, 0.005).is_empty(), "Crisis must be eligible 5 years after previous")

	# apply_crisis_choice logs rejected branch with priority == 3 in missed_turns
	gs.set_fast_mode(false)
	gs.start_new_game()
	gs.crisis_system.reset()
	gs.stats["health"] = 85
	gs.stats["mind"] = 80
	gs.stats["money"] = 70
	gs.stats["bonds"] = 75
	gs.stats["morality"] = 70
	gs.age = 24
	gs.active_crisis = gs.crisis_system.crises[0].duplicate(true)
	var crisis_log: Dictionary = gs.apply_crisis_choice("left")
	_assert(not crisis_log.is_empty() and gs.active_crisis.is_empty(), "apply_crisis_choice must resolve and clear active_crisis")
	var found_p3: bool = false
	for mt in gs.missed_turns:
		if int(mt.get("priority", 0)) == 3:
			found_p3 = true
			break
	_assert(found_p3, "apply_crisis_choice must log rejected branch with priority == 3 in missed_turns")

	# Restore high last_crisis_age so subsequent deterministic tests stay crisis-free
	gs.crisis_system.last_crisis_age = 999
	gs.meta_progress = orig_meta
	gs._sync_meta_state()
	_remove_user_file(TEST_RUN_META_CFG)
	gs.clear_save()
	print("PASS: CrisisEventSystem (10 crises, family 0-6, personal 7+, roll gate, 5y cooldown, penalty<=-10, missed prio=3)")


func _test_fast_skip_ngp_and_save_v6(gs: Node) -> void:
	var orig_meta: MetaProgress = gs.meta_progress
	_remove_user_file(TEST_RUN_META_CFG)
	gs.meta_progress = MetaProgress.new(TEST_RUN_META_CFG)
	gs._sync_meta_state()

	_assert(gs.APP_VERSION == "1.5.0" and gs.SAVE_VERSION == 6, "Expected APP_VERSION 1.5.0 and SAVE_VERSION 6")

	# 1. Normal mode + save/load v6 full round-trip
	gs.set_fast_mode(false)
	gs.start_new_game()
	gs.crisis_system.last_crisis_age = 999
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

	# Populate v1.5.0 fields for v6 round-trip check
	gs.missed_turns.clear()
	gs.missed_turns.append({
		"age": 0, "chosen_title": "A", "missed_id": "m1", "missed_title": "B",
		"alt_outcome": "Иначе.", "priority": 2, "effect_sum": 19,
	})
	gs.shadow_score = 37.5
	gs.relic_inventory.reset()
	gs.relic_inventory.try_add_relic("old_photo")
	gs.relic_inventory.try_add_relic("copper_key")
	gs.shadow_dream_system.seen_dream_ids.clear()
	gs.shadow_dream_system.seen_dream_ids.append("dream_warm_curtain")
	gs.shadow_dream_system.last_dream_age = 3
	gs.shadow_dream_system.triggered_milestones.clear()
	gs.shadow_dream_system.triggered_milestones.append(3)
	gs.crisis_system.last_crisis_age = 14
	gs.crisis_system.seen_crisis_ids.clear()
	gs.crisis_system.seen_crisis_ids.append("crisis_sudden_move")
	gs.active_dream = gs.shadow_dream_system.dreams[1].duplicate(true)
	gs.active_crisis = gs.crisis_system.crises[1].duplicate(true)
	var saved_stats: Dictionary = gs.stats.duplicate()
	_assert(gs.save_game(), "save_game v6 must succeed")

	# Confirm serialized version == 6
	var raw_save: Variant = JSON.parse_string(FileAccess.get_file_as_string(gs.SAVE_PATH))
	_assert(raw_save is Dictionary and int((raw_save as Dictionary).get("version", 0)) == 6, "Saved JSON version must be 6")

	# Wipe in-memory state and reload
	gs.stats["health"] = 1
	gs.history.clear()
	gs.missed_turns.clear()
	gs.shadow_score = 0.0
	gs.relic_inventory.reset()
	gs.shadow_dream_system.reset()
	gs.crisis_system.reset()
	gs.active_dream = {}
	gs.active_crisis = {}

	_assert(gs.load_game(), "load_game v6 must succeed")
	_assert(gs.current_choices.size() == 2 and gs.history.size() == 1, "v6 restore mismatch")
	_assert(gs.week_generator.current_week_pool.size() == 10, "v6 pool restore mismatch")
	for k in gs.STAT_KEYS:
		_assert(int(gs.stats[k]) == int(saved_stats[k]), "Stat restore mismatch: %s" % k)
	_assert(gs.missed_turns.size() == 1 and str(gs.missed_turns[0].get("missed_id", "")) == "m1", "v6 missed_turns round-trip mismatch")
	_assert(is_equal_approx(gs.shadow_score, 37.5), "v6 shadow_score round-trip mismatch")
	_assert(gs.relic_inventory.has_relic("old_photo") and gs.relic_inventory.has_relic("copper_key"), "v6 relic_inventory round-trip mismatch")
	_assert(gs.shadow_dream_system.seen_dream_ids == ["dream_warm_curtain"] and gs.shadow_dream_system.last_dream_age == 3 and gs.shadow_dream_system.triggered_milestones == [3], "v6 shadow_dream_system round-trip mismatch")
	_assert(gs.crisis_system.last_crisis_age == 14 and gs.crisis_system.seen_crisis_ids == ["crisis_sudden_move"], "v6 crisis_system round-trip mismatch")
	_assert(str(gs.active_dream.get("id", "")) == str(gs.shadow_dream_system.dreams[1].get("id", "")), "v6 active_dream round-trip mismatch")
	_assert(str(gs.active_crisis.get("id", "")) == str(gs.crisis_system.crises[1].get("id", "")), "v6 active_crisis round-trip mismatch")

	# 2. skip_until_event() stops cleanly on active crisis / active dream / relic overflow
	var skip_crisis: Dictionary = gs.skip_until_event(52)
	_assert(int(skip_crisis.get("weeks_skipped", -1)) == 0 and str(skip_crisis.get("reason", "")) == "кризис" and not (skip_crisis.get("crisis", {}) as Dictionary).is_empty(), "skip_until_event must stop on active crisis")
	gs.active_crisis = {}

	var skip_dream: Dictionary = gs.skip_until_event(52)
	_assert(int(skip_dream.get("weeks_skipped", -1)) == 0 and str(skip_dream.get("reason", "")) == "сон" and not (skip_dream.get("dream", {}) as Dictionary).is_empty(), "skip_until_event must stop on active dream")
	gs.active_dream = {}

	gs.relic_inventory.pending_relic_id = "silver_spoon"
	var skip_relic: Dictionary = gs.skip_until_event(52)
	_assert(int(skip_relic.get("weeks_skipped", -1)) == 0 and str(skip_relic.get("reason", "")) == "найдена реликвия", "skip_until_event must stop on relic overflow")
	gs.relic_inventory.decline_pending()

	# Normal skip proceeds cleanly
	gs.crisis_system.last_crisis_age = 999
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
	gs.crisis_system.last_crisis_age = 999
	_assert(gs.current_choices.size() == 2 and gs.current_choices[0].id != gs.current_choices[1].id, "Migrated v3 choices must become exact 2 unique")
	_assert(gs.week_generator.current_week_pool.size() == 10, "Migrated v3 buffer pool must be 10")
	_assert(gs.week_generator.recent_choice_ids.has("teen_healthy_lunch"), "Migrated recent_choice_ids missing legacy ID")
	_assert(not gs.yearly_history.is_empty(), "Migrated v3 must seed yearly_history")

	# 4. Fast Mode (yearly step +52 weeks + batch due echoes + yearly_history)
	gs.set_fast_mode(true)
	gs.start_new_game()
	gs.crisis_system.last_crisis_age = 999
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
	gs.crisis_system.last_crisis_age = 999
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
	print("PASS: Normal/Fast mode, Skip stops (crisis/dream/relic), NG+ generation 2, save v6 round-trip, v3 migration, and early_death verified")


func _finish() -> void:
	if _failures.is_empty():
		print("ALL VERIFICATION CHECKS PASSED.")
		quit(0)
	else:
		print("VERIFICATION FAILED (%d errors)." % _failures.size())
		quit(1)
