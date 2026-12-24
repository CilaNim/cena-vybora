class_name WeekGenerator
extends RefCounted

## Two-stage generator (v1.4.0):
## Step 1: builds current_week_pool (EXACT 10 unique choices in memory, keeping 2-3 food cards).
## Step 2: picks visible_pair (EXACT 2 unique contrasting choices drawn from current_week_pool).

const BUFFER_POOL_SIZE: int = 10
const CHOICES_PER_WEEK: int = 2
const VISIBLE_PAIR_SIZE: int = 2
const RECENT_CHOICE_MEMORY: int = 20
const CONTRAST_CHANCE: float = 0.72

var current_week_pool: Array[WeekChoiceData] = []
var visible_pair: Array[WeekChoiceData] = []
var recent_choice_ids: Array[String] = []
var last_week_ids: Array[String] = []
var weeks_since_food: int = 0
var delayed_echoes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func reset() -> void:
	current_week_pool.clear()
	visible_pair.clear()
	recent_choice_ids.clear()
	last_week_ids.clear()
	weeks_since_food = 0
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


func schedule_raw_echo(
	title: String,
	log_note: String,
	effects: Dictionary,
	delay_min_weeks: int,
	delay_max_weeks: int,
	current_total_weeks: int,
	source_title: String,
	nutrition: Dictionary = {},
	add_flags: Array = []
) -> void:
	schedule_echo({
		"title": title,
		"log_note": log_note,
		"effects": effects.duplicate(true),
		"delay_min_weeks": delay_min_weeks,
		"delay_max_weeks": delay_max_weeks,
		"nutrition": nutrition.duplicate(true),
		"add_flags": add_flags.duplicate(),
		"fatal_chance": 0.0,
		"fatal_reason": "",
	}, current_total_weeks, source_title)


func pop_due_echo(current_total_weeks: int) -> Dictionary:
	for i in range(delayed_echoes.size()):
		var entry: Dictionary = delayed_echoes[i]
		if current_total_weeks >= int(entry.get("due_week", 999999)):
			delayed_echoes.remove_at(i)
			return entry
	return {}


func pop_all_due_echoes(current_total_weeks: int) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	var remaining: Array[Dictionary] = []
	for entry in delayed_echoes:
		if current_total_weeks >= int(entry.get("due_week", 999999)):
			due.append(entry)
		else:
			remaining.append(entry)
	delayed_echoes = remaining
	return due


func generate_week(
	db: EventDatabase,
	stage: String,
	age: int,
	stats: Dictionary,
	flags: Dictionary,
	nutrition_quality: float,
	is_fast_mode: bool = false
) -> Array[WeekChoiceData]:
	current_week_pool = build_week_pool_10(db, stage, age, stats, flags, nutrition_quality)
	visible_pair = pick_random_pair_2(current_week_pool, stats, nutrition_quality, is_fast_mode)

	var saw_food: bool = false
	var ids_this_turn: Array[String] = []
	for item in visible_pair:
		ids_this_turn.append(item.id)
		recent_choice_ids.append(item.id)
		if item.is_food():
			saw_food = true
	weeks_since_food = 0 if saw_food else (weeks_since_food + 1)

	last_week_ids = ids_this_turn
	while recent_choice_ids.size() > RECENT_CHOICE_MEMORY:
		recent_choice_ids.pop_front()

	return visible_pair


func _build_week_pool(
	db: EventDatabase,
	stage: String,
	age: int,
	stats: Dictionary,
	flags: Dictionary,
	nutrition_quality: float
) -> Array[WeekChoiceData]:
	return build_week_pool_10(db, stage, age, stats, flags, nutrition_quality)


func build_week_pool_10(
	db: EventDatabase,
	stage: String,
	age: int,
	stats: Dictionary,
	flags: Dictionary,
	nutrition_quality: float
) -> Array[WeekChoiceData]:
	var pool: Array[WeekChoiceData] = []
	var picked_ids: Dictionary = {}
	var recent_set: Dictionary = _array_to_set(recent_choice_ids)
	var last_set: Dictionary = _array_to_set(last_week_ids)

	var stage_pool: Array[WeekChoiceData] = db.get_stage_choices(stage)
	var eligible: Array[WeekChoiceData] = []
	var eligible_food: Array[WeekChoiceData] = []
	for item in stage_pool:
		if _is_eligible(item, age, stats, flags):
			eligible.append(item)
			if item.is_food():
				eligible_food.append(item)

	# Keep 2-3 food choices in the 10-card memory buffer when available.
	var food_target: int = mini(eligible_food.size(), 3 if nutrition_quality < 45.0 else 2)
	for tier in [0, 1, 2]:
		if _count_food(pool) >= food_target:
			break
		var exclude: Dictionary = recent_set if tier == 0 else (last_set if tier == 1 else {})
		var cands: Array[WeekChoiceData] = _filter_pool(eligible_food, exclude, picked_ids)
		_fill_weighted(cands, pool, picked_ids, food_target - _count_food(pool), stats, nutrition_quality)

	# Fill remaining slots up to BUFFER_POOL_SIZE (10) from eligible -> stage -> full DB.
	var tiers: Array[Array] = [
		_filter_pool(eligible, recent_set, picked_ids),
		_filter_pool(eligible, last_set, picked_ids),
		_filter_pool(eligible, {}, picked_ids),
		_filter_pool(stage_pool, {}, picked_ids),
		_filter_pool(db.all_choices, {}, picked_ids),
	]
	for raw_tier in tiers:
		if pool.size() >= BUFFER_POOL_SIZE:
			break
		var cands: Array[WeekChoiceData] = []
		for entry in raw_tier:
			var item: WeekChoiceData = entry as WeekChoiceData
			if item != null and not picked_ids.has(item.id):
				cands.append(item)
		_fill_weighted(cands, pool, picked_ids, BUFFER_POOL_SIZE - pool.size(), stats, nutrition_quality)

	# Final safety guard in case eligible sets overlapped weirdly.
	if pool.size() < BUFFER_POOL_SIZE:
		for item in db.all_choices:
			if pool.size() >= BUFFER_POOL_SIZE:
				break
			if not picked_ids.has(item.id):
				pool.append(item)
				picked_ids[item.id] = true

	return pool


func _pick_visible_pair(
	pool: Array[WeekChoiceData],
	stats: Dictionary,
	nutrition_quality: float,
	is_fast_mode: bool
) -> Array[WeekChoiceData]:
	return pick_random_pair_2(pool, stats, nutrition_quality, is_fast_mode)


func pick_random_pair_2(
	pool: Array[WeekChoiceData],
	stats: Dictionary,
	nutrition_quality: float,
	is_fast_mode: bool = false
) -> Array[WeekChoiceData]:
	var pair: Array[WeekChoiceData] = []
	if pool.is_empty():
		return pair
	var picked_ids: Dictionary = {}
	var recent_set: Dictionary = _array_to_set(recent_choice_ids)

	var pool_food: Array[WeekChoiceData] = []
	for item in pool:
		if item.is_food():
			pool_food.append(item)

	# Food shows up roughly every 2-3 weeks in normal mode, or slightly more often in fast yearly mode.
	var need_food_slot: bool = false
	if not pool_food.is_empty():
		if is_fast_mode and weeks_since_food >= 1:
			need_food_slot = true
		elif weeks_since_food >= 2:
			need_food_slot = true
		elif nutrition_quality < 40.0 and weeks_since_food >= 1:
			need_food_slot = true
		elif weeks_since_food == 1 and _rng.randf() < 0.35:
			need_food_slot = true

	if need_food_slot:
		var food_first: WeekChoiceData = _pick_from_tiers(
			[
				_filter_pool(pool_food, recent_set, picked_ids),
				_filter_pool(pool, recent_set, picked_ids),
				_filter_pool(pool_food, {}, picked_ids),
			],
			stats,
			nutrition_quality
		)
		if food_first != null:
			pair.append(food_first)
			picked_ids[food_first.id] = true

	if pair.is_empty():
		var first_choice: WeekChoiceData = _pick_from_tiers(
			[
				_filter_pool(pool, recent_set, picked_ids),
				_filter_pool(pool, {}, picked_ids),
			],
			stats,
			nutrition_quality
		)
		if first_choice != null:
			pair.append(first_choice)
			picked_ids[first_choice.id] = true

	var want_contrast: bool = is_fast_mode or (_rng.randf() < CONTRAST_CHANCE)
	var second_tiers: Array[Array] = []
	if want_contrast and not pair.is_empty():
		var anchor: WeekChoiceData = pair[0]
		second_tiers.append(_filter_contrast(pool, recent_set, picked_ids, anchor, true))
		second_tiers.append(_filter_contrast(pool, recent_set, picked_ids, anchor, false))
	second_tiers.append(_filter_pool(pool, recent_set, picked_ids))
	if want_contrast and not pair.is_empty():
		var anchor_fb: WeekChoiceData = pair[0]
		second_tiers.append(_filter_contrast(pool, {}, picked_ids, anchor_fb, true))
		second_tiers.append(_filter_contrast(pool, {}, picked_ids, anchor_fb, false))
	second_tiers.append(_filter_pool(pool, {}, picked_ids))

	var second_choice: WeekChoiceData = _pick_from_tiers(second_tiers, stats, nutrition_quality)
	if second_choice != null:
		pair.append(second_choice)
		picked_ids[second_choice.id] = true

	if pair.size() == 2 and _rng.randf() < 0.5:
		var tmp: WeekChoiceData = pair[0]
		pair[0] = pair[1]
		pair[1] = tmp

	return pair


func pick_calm_auto_choice() -> WeekChoiceData:
	# Prefer safest non-food, non-fatal, non-heavy option from current_week_pool (memory buffer).
	var safe_calm: Array[WeekChoiceData] = []
	var safe_any: Array[WeekChoiceData] = []
	for item in current_week_pool:
		if item.fatal_chance > 0.0:
			continue
		if not item.is_heavy() and not item.is_food() and not item.has_echo():
			safe_calm.append(item)
		if not item.has_echo():
			safe_any.append(item)
	if not safe_calm.is_empty():
		return safe_calm[_rng.randi_range(0, safe_calm.size() - 1)]
	if not safe_any.is_empty():
		return safe_any[_rng.randi_range(0, safe_any.size() - 1)]
	if not visible_pair.is_empty():
		return visible_pair[0]
	return null


func _filter_pool(pool: Array[WeekChoiceData], exclude_set: Dictionary, picked_ids: Dictionary) -> Array[WeekChoiceData]:
	var out: Array[WeekChoiceData] = []
	for item in pool:
		if not picked_ids.has(item.id) and not exclude_set.has(item.id):
			out.append(item)
	return out


func _filter_contrast(
	pool: Array[WeekChoiceData],
	exclude_set: Dictionary,
	picked_ids: Dictionary,
	anchor: WeekChoiceData,
	strict_group: bool
) -> Array[WeekChoiceData]:
	var out: Array[WeekChoiceData] = []
	var anchor_group: String = anchor.get_contrast_group()
	for item in pool:
		if picked_ids.has(item.id) or exclude_set.has(item.id):
			continue
		if strict_group:
			if item.get_contrast_group() != anchor_group:
				out.append(item)
		else:
			if item.category != anchor.category:
				out.append(item)
	return out


func _count_food(items: Array[WeekChoiceData]) -> int:
	var count: int = 0
	for item in items:
		if item.is_food():
			count += 1
	return count


func _pick_from_tiers(tiers: Array[Array], stats: Dictionary, nutrition_quality: float) -> WeekChoiceData:
	for raw_tier in tiers:
		if raw_tier.is_empty():
			continue
		var candidates: Array[WeekChoiceData] = []
		for entry in raw_tier:
			if entry is WeekChoiceData:
				candidates.append(entry as WeekChoiceData)
		if not candidates.is_empty():
			return _weighted_pick(candidates, stats, nutrition_quality)
	return null


func _fill_weighted(
	candidates: Array[WeekChoiceData],
	target: Array[WeekChoiceData],
	picked_ids: Dictionary,
	needed: int,
	stats: Dictionary,
	nutrition_quality: float
) -> void:
	if needed <= 0 or candidates.is_empty():
		return
	var local: Array[WeekChoiceData] = candidates.duplicate()
	var added: int = 0
	while added < needed and not local.is_empty():
		var chosen: WeekChoiceData = _weighted_pick(local, stats, nutrition_quality)
		local.erase(chosen)
		if picked_ids.has(chosen.id):
			continue
		target.append(chosen)
		picked_ids[chosen.id] = true
		added += 1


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


func _weighted_pick(candidates: Array[WeekChoiceData], stats: Dictionary, nutrition_quality: float) -> WeekChoiceData:
	var total_w: float = 0.0
	for item in candidates:
		total_w += _compute_weight(item, stats, nutrition_quality)
	var roll: float = _rng.randf() * total_w
	var acc: float = 0.0
	for item in candidates:
		acc += _compute_weight(item, stats, nutrition_quality)
		if roll <= acc:
			return item
	return candidates[candidates.size() - 1]


func _array_to_set(arr: Array[String]) -> Dictionary:
	var s: Dictionary = {}
	for cid in arr:
		s[cid] = true
	return s


func export_state() -> Dictionary:
	var pool_ids: Array[String] = []
	for item in current_week_pool:
		pool_ids.append(item.id)
	var pair_ids: Array[String] = []
	for item in visible_pair:
		pair_ids.append(item.id)
	return {
		"current_week_pool_ids": pool_ids,
		"visible_pair_ids": pair_ids,
		"recent_choice_ids": recent_choice_ids.duplicate(),
		"last_week_ids": last_week_ids.duplicate(),
		"weeks_since_food": weeks_since_food,
		"delayed_echoes": delayed_echoes.duplicate(true),
	}


func import_state(data: Dictionary, db: EventDatabase = null) -> void:
	recent_choice_ids.clear()
	var raw_recent: Variant = data.get("recent_choice_ids", [])
	if raw_recent is Array and not (raw_recent as Array).is_empty():
		for cid in raw_recent:
			recent_choice_ids.append(str(cid))
	else:
		var raw_nested: Variant = data.get("recent_weeks_ids", [])
		if raw_nested is Array:
			for week_entry in raw_nested:
				if week_entry is Array:
					for cid in week_entry:
						recent_choice_ids.append(str(cid))
	while recent_choice_ids.size() > RECENT_CHOICE_MEMORY:
		recent_choice_ids.pop_front()

	last_week_ids.clear()
	var raw_last: Variant = data.get("last_week_ids", [])
	if raw_last is Array:
		for cid in raw_last:
			last_week_ids.append(str(cid))

	weeks_since_food = maxi(0, int(data.get("weeks_since_food", 0)))

	delayed_echoes.clear()
	var raw_echoes: Variant = data.get("delayed_echoes", [])
	if raw_echoes is Array:
		for e in raw_echoes:
			if e is Dictionary:
				delayed_echoes.append((e as Dictionary).duplicate(true))

	current_week_pool.clear()
	visible_pair.clear()
	if db != null:
		var raw_pool: Variant = data.get("current_week_pool_ids", [])
		if raw_pool is Array:
			for cid in raw_pool:
				var it: WeekChoiceData = db.get_choice_by_id(str(cid))
				if it != null:
					current_week_pool.append(it)
		var raw_pair: Variant = data.get("visible_pair_ids", [])
		if raw_pair is Array:
			for cid in raw_pair:
				var it2: WeekChoiceData = db.get_choice_by_id(str(cid))
				if it2 != null:
					visible_pair.append(it2)
