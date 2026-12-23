class_name WeekGenerator
extends RefCounted

## Generates exactly 2 unique contrasting weekly choices from the full pool (v1.4.0).
## Keeps a 20-choice anti-duplicate memory (10 past weeks) and schedules food ~every 2-3 weeks.

const CHOICES_PER_WEEK: int = 2
const RECENT_CHOICE_MEMORY: int = 20
const CONTRAST_CHANCE: float = 0.68

var recent_choice_ids: Array[String] = []
var last_week_ids: Array[String] = []
var weeks_since_food: int = 0
var delayed_echoes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func reset() -> void:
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

	# Guarantee food roughly once every 2-3 weeks (or sooner when nutrition is poor).
	var need_food_slot: bool = false
	if not eligible_food.is_empty():
		if weeks_since_food >= 2:
			need_food_slot = true
		elif nutrition_quality < 40.0 and weeks_since_food >= 1:
			need_food_slot = true
		elif weeks_since_food == 1 and _rng.randf() < 0.35:
			need_food_slot = true

	if need_food_slot:
		var food_choice: WeekChoiceData = _pick_from_tiers(
			[
				_filter_food_only(eligible_food, recent_set, picked_ids),
				_filter_food_only(eligible_food, last_set, picked_ids),
				_filter_food_only(eligible_food, {}, picked_ids),
			],
			stats,
			nutrition_quality
		)
		if food_choice != null:
			picked.append(food_choice)
			picked_ids[food_choice.id] = true

	# Pick first slot if not filled by the food guarantee.
	if picked.is_empty():
		var first_choice: WeekChoiceData = _pick_from_tiers(
			[
				_filter_pool(eligible, recent_set, picked_ids),
				_filter_pool(eligible, last_set, picked_ids),
				_filter_pool(eligible, {}, picked_ids),
				_filter_pool(stage_pool, {}, picked_ids),
				_filter_pool(db.all_choices, {}, picked_ids),
			],
			stats,
			nutrition_quality
		)
		if first_choice != null:
			picked.append(first_choice)
			picked_ids[first_choice.id] = true

	# Pick second slot with ~68% chance to contrast category & dilemma axis.
	var want_contrast: bool = _rng.randf() < CONTRAST_CHANCE
	var first_item: WeekChoiceData = picked[0] if not picked.is_empty() else null
	var second_tiers: Array[Array] = []
	if want_contrast and first_item != null:
		second_tiers.append(_filter_contrast(eligible, recent_set, picked_ids, first_item, true))
		second_tiers.append(_filter_contrast(eligible, recent_set, picked_ids, first_item, false))
		second_tiers.append(_filter_contrast(eligible, last_set, picked_ids, first_item, false))
	second_tiers.append(_filter_pool(eligible, recent_set, picked_ids))
	second_tiers.append(_filter_pool(eligible, last_set, picked_ids))
	second_tiers.append(_filter_pool(eligible, {}, picked_ids))
	second_tiers.append(_filter_pool(stage_pool, {}, picked_ids))
	second_tiers.append(_filter_pool(db.all_choices, {}, picked_ids))

	var second_choice: WeekChoiceData = _pick_from_tiers(second_tiers, stats, nutrition_quality)
	if second_choice != null:
		picked.append(second_choice)
		picked_ids[second_choice.id] = true

	# Randomize left/right order so guaranteed food doesn't always sit on the left.
	if picked.size() == 2 and _rng.randf() < 0.5:
		var tmp: WeekChoiceData = picked[0]
		picked[0] = picked[1]
		picked[1] = tmp

	var saw_food: bool = false
	var ids_this_week: Array[String] = []
	for item in picked:
		ids_this_week.append(item.id)
		recent_choice_ids.append(item.id)
		if item.is_food():
			saw_food = true
	weeks_since_food = 0 if saw_food else (weeks_since_food + 1)

	last_week_ids = ids_this_week
	while recent_choice_ids.size() > RECENT_CHOICE_MEMORY:
		recent_choice_ids.pop_front()

	return picked


func _filter_food_only(pool: Array[WeekChoiceData], exclude_set: Dictionary, picked_ids: Dictionary) -> Array[WeekChoiceData]:
	var out: Array[WeekChoiceData] = []
	for item in pool:
		if item.is_food() and not picked_ids.has(item.id) and not exclude_set.has(item.id):
			out.append(item)
	return out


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
	return {
		"recent_choice_ids": recent_choice_ids.duplicate(),
		"last_week_ids": last_week_ids.duplicate(),
		"weeks_since_food": weeks_since_food,
		"delayed_echoes": delayed_echoes.duplicate(true),
	}


func import_state(data: Dictionary) -> void:
	recent_choice_ids.clear()
	var raw_recent: Variant = data.get("recent_choice_ids", [])
	if raw_recent is Array and not (raw_recent as Array).is_empty():
		for cid in raw_recent:
			recent_choice_ids.append(str(cid))
	else:
		# Backward compatibility migration from v1.3.0 recent_weeks_ids nested array.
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
