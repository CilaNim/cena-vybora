class_name WeekGenerator
extends RefCounted

## Generates exactly 10 unique weekly choices with 12-week anti-duplication, food guarantee, and delayed echoes.

const CHOICES_PER_WEEK: int = 10
const RECENT_WEEKS_MEMORY: int = 12

var recent_weeks_ids: Array[Array] = []
var last_week_ids: Array[String] = []
var delayed_echoes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func reset() -> void:
	recent_weeks_ids.clear()
	last_week_ids.clear()
	delayed_echoes.clear()


func schedule_echo(echo_data: Dictionary, current_total_weeks: int, source_title: String) -> void:
	if echo_data.is_empty():
		return
	var min_delay: int = maxi(4, int(echo_data.get("delay_min_weeks", 6)))
	var max_delay: int = maxi(min_delay, mini(50, int(echo_data.get("delay_max_weeks", min_delay + 12))))
	var due_week: int = current_total_weeks + _rng.randi_range(min_delay, max_delay)
	delayed_echoes.append({
		"due_week": due_week,
		"source": source_title,
		"title": str(echo_data.get("title", "Отголосок прошлого")),
		"log_note": str(echo_data.get("log_note", source_title)),
		"effects": (echo_data.get("effects", {}) as Dictionary).duplicate(true),
		"nutrition": (echo_data.get("nutrition", {}) as Dictionary).duplicate(true) if echo_data.get("nutrition") is Dictionary else {},
		"add_flags": echo_data.get("add_flags", []).duplicate() if echo_data.get("add_flags") is Array else [],
		"fatal_chance": clampf(float(echo_data.get("fatal_chance", 0.0)), 0.0, 1.0),
		"fatal_reason": str(echo_data.get("fatal_reason", "")),
	})


func pop_due_echo(current_total_weeks: int) -> Dictionary:
	for i in range(delayed_echoes.size()):
		var entry: Dictionary = delayed_echoes[i]
		if current_total_weeks >= int(entry.get("due_week", 999999)):
			delayed_echoes.remove_at(i)
			return entry
	return {}


func generate_week(
	db: EventDatabase,
	stage: String,
	age: int,
	stats: Dictionary,
	flags: Dictionary,
	nutrition_quality: float
) -> Array[WeekChoiceData]:
	var picked: Array[WeekChoiceData] = []
	var picked_ids: Dictionary = {}
	var recent_set: Dictionary = _build_recent_set()
	var last_set: Dictionary = _array_to_set(last_week_ids)

	var stage_pool: Array[WeekChoiceData] = db.get_stage_choices(stage)
	var eligible: Array[WeekChoiceData] = []
	for item in stage_pool:
		if _is_eligible(item, age, stats, flags):
			eligible.append(item)

	var food_target: int = 2 if _count_food(eligible) >= 2 else (1 if _count_food(eligible) >= 1 else 0)
	if nutrition_quality < 40.0 and _count_food(eligible) >= 2:
		food_target = 2

	# Tiered food guarantee: prefer not in 12-week history, then not in last week, then any eligible food.
	for tier in [0, 1, 2]:
		if _count_food(picked) >= food_target:
			break
		var food_candidates: Array[WeekChoiceData] = []
		for item in eligible:
			if not item.is_food() or picked_ids.has(item.id):
				continue
			if tier == 0 and recent_set.has(item.id):
				continue
			if tier == 1 and last_set.has(item.id):
				continue
			food_candidates.append(item)
		_fill_weighted(food_candidates, picked, picked_ids, food_target - _count_food(picked), stats, nutrition_quality)

	# Fill remaining slots up to CHOICES_PER_WEEK using strict anti-duplicate tiers.
	var non_food_tiers: Array[Array] = [
		eligible,
		eligible,
		eligible,
		stage_pool,
		db.all_choices,
	]
	for t_idx in range(non_food_tiers.size()):
		if picked.size() >= CHOICES_PER_WEEK:
			break
		var source_list: Array = non_food_tiers[t_idx]
		var candidates: Array[WeekChoiceData] = []
		for entry in source_list:
			var item: WeekChoiceData = entry as WeekChoiceData
			if item == null or picked_ids.has(item.id):
				continue
			if t_idx == 0 and recent_set.has(item.id):
				continue
			if t_idx == 1 and last_set.has(item.id):
				continue
			candidates.append(item)
		_fill_weighted(candidates, picked, picked_ids, CHOICES_PER_WEEK - picked.size(), stats, nutrition_quality)

	# Shuffle slots so food choices are mixed organically across the 2x5 grid.
	for i in range(picked.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: WeekChoiceData = picked[i]
		picked[i] = picked[j]
		picked[j] = tmp

	var ids_this_week: Array[String] = []
	for item in picked:
		ids_this_week.append(item.id)
	last_week_ids = ids_this_week
	recent_weeks_ids.append(ids_this_week.duplicate())
	while recent_weeks_ids.size() > RECENT_WEEKS_MEMORY:
		recent_weeks_ids.pop_front()

	return picked


func _is_eligible(item: WeekChoiceData, age: int, stats: Dictionary, flags: Dictionary) -> bool:
	if age < item.min_age or age > item.max_age:
		return false
	for fl in item.required_flags:
		if not bool(flags.get(fl, false)):
			return false
	for fl in item.forbid_flags:
		if bool(flags.get(fl, false)):
			return false
	for stat_key in item.required_stats.keys():
		var rule: Variant = item.required_stats[stat_key]
		var val: int = int(stats.get(stat_key, 0))
		if rule is Dictionary:
			var rd: Dictionary = rule
			if rd.has("min") and val < int(rd["min"]):
				return false
			if rd.has("max") and val > int(rd["max"]):
				return false
	return true


func _compute_weight(item: WeekChoiceData, stats: Dictionary, nutrition_quality: float) -> float:
	var w: float = maxf(0.1, item.weight)
	if int(stats.get("health", 50)) < 35 and item.category == "health":
		w *= 1.8
	if int(stats.get("mind", 50)) < 35 and item.category == "mind":
		w *= 1.6
	if int(stats.get("money", 50)) < 25 and item.category == "money":
		w *= 1.7
	if int(stats.get("bonds", 50)) < 35 and item.category in ["family", "social"]:
		w *= 1.5
	if nutrition_quality < 40.0 and item.is_food():
		w *= 1.7
	return w


func _fill_weighted(
	candidates: Array[WeekChoiceData],
	picked: Array[WeekChoiceData],
	picked_ids: Dictionary,
	needed: int,
	stats: Dictionary,
	nutrition_quality: float
) -> void:
	if needed <= 0 or candidates.is_empty():
		return
	var pool: Array[WeekChoiceData] = candidates.duplicate()
	var added: int = 0
	while added < needed and not pool.is_empty():
		var total_w: float = 0.0
		for item in pool:
			total_w += _compute_weight(item, stats, nutrition_quality)
		var roll: float = _rng.randf() * total_w
		var chosen_idx: int = pool.size() - 1
		var acc: float = 0.0
		for i in range(pool.size()):
			acc += _compute_weight(pool[i], stats, nutrition_quality)
			if roll <= acc:
				chosen_idx = i
				break
		var chosen: WeekChoiceData = pool[chosen_idx]
		pool.remove_at(chosen_idx)
		if picked_ids.has(chosen.id):
			continue
		picked.append(chosen)
		picked_ids[chosen.id] = true
		added += 1


func _count_food(items: Array[WeekChoiceData]) -> int:
	var c: int = 0
	for item in items:
		if item.is_food():
			c += 1
	return c


func _build_recent_set() -> Dictionary:
	var s: Dictionary = {}
	for week_arr in recent_weeks_ids:
		for cid in week_arr:
			s[str(cid)] = true
	return s


func _array_to_set(arr: Array[String]) -> Dictionary:
	var s: Dictionary = {}
	for cid in arr:
		s[cid] = true
	return s


func export_state() -> Dictionary:
	var hist_copy: Array = []
	for week_arr in recent_weeks_ids:
		hist_copy.append(week_arr.duplicate())
	return {
		"recent_weeks_ids": hist_copy,
		"last_week_ids": last_week_ids.duplicate(),
		"delayed_echoes": delayed_echoes.duplicate(true),
	}


func import_state(data: Dictionary) -> void:
	recent_weeks_ids.clear()
	var raw_recent: Variant = data.get("recent_weeks_ids", [])
	if raw_recent is Array:
		for week_entry in raw_recent:
			if week_entry is Array:
				var converted: Array[String] = []
				for cid in week_entry:
					converted.append(str(cid))
				recent_weeks_ids.append(converted)

	last_week_ids.clear()
	var raw_last: Variant = data.get("last_week_ids", [])
	if raw_last is Array:
		for cid in raw_last:
			last_week_ids.append(str(cid))

	delayed_echoes.clear()
	var raw_echoes: Variant = data.get("delayed_echoes", [])
	if raw_echoes is Array:
		for e in raw_echoes:
			if e is Dictionary:
				delayed_echoes.append((e as Dictionary).duplicate(true))
