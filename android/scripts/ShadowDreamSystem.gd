class_name ShadowDreamSystem
extends RefCounted

## Manages milestone and hidden shadow-score dream sequences loaded from res://data/dreams.json.

const DREAMS_PATH: String = "res://data/dreams.json"
const MILESTONE_AGES: Array[int] = [3, 7, 18, 26, 60]
const SHADOW_TRIGGER_MIN: float = 20.0
const SHADOW_TRIGGER_CHANCE: float = 0.35
const COOLDOWN_YEARS: int = 4

var dreams: Array[Dictionary] = []
var dreams_by_id: Dictionary = {}
var seen_dream_ids: Array[String] = []
var last_dream_age: int = -10
var triggered_milestones: Array[int] = []

var _rng := RandomNumberGenerator.new()


func _init(custom_path: String = "") -> void:
	_rng.randomize()
	_load_dreams(custom_path if not custom_path.is_empty() else DREAMS_PATH)


func _load_dreams(path: String) -> void:
	dreams.clear()
	dreams_by_id.clear()
	if not FileAccess.file_exists(path):
		push_warning("Dreams file not found: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var items: Array = []
	if parsed is Array:
		items = parsed
	elif parsed is Dictionary:
		var raw_list: Variant = (parsed as Dictionary).get("dreams", (parsed as Dictionary).get("items", []))
		if raw_list is Array:
			items = raw_list
	for raw in items:
		if raw is Dictionary:
			var d: Dictionary = (raw as Dictionary).duplicate(true)
			var did: String = str(d.get("id", ""))
			if did.is_empty() or dreams_by_id.has(did):
				continue
			dreams.append(d)
			dreams_by_id[did] = d


func reset() -> void:
	seen_dream_ids.clear()
	last_dream_age = -10
	triggered_milestones.clear()


func check_dream_trigger(prev_age: int, new_age: int, shadow_score: float, forced_roll: float = -1.0) -> Dictionary:
	if new_age <= prev_age:
		return {}
	if new_age - last_dream_age < COOLDOWN_YEARS:
		return {}

	var crossed_milestone: int = -1
	for milestone in MILESTONE_AGES:
		if prev_age < milestone and new_age >= milestone and not (milestone in triggered_milestones):
			crossed_milestone = milestone
			break

	var should_trigger: bool = crossed_milestone >= 0
	if not should_trigger and shadow_score >= SHADOW_TRIGGER_MIN and new_age >= 5 and new_age % 5 == 0:
		var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
		if roll < SHADOW_TRIGGER_CHANCE:
			should_trigger = true

	if not should_trigger:
		return {}

	var eligible: Array[Dictionary] = []
	var shadow_preferred: Array[Dictionary] = []
	for d in dreams:
		var did: String = str(d.get("id", ""))
		if did.is_empty() or (did in seen_dream_ids):
			continue
		var min_age: int = int(d.get("min_age", 0))
		var max_age: int = int(d.get("max_age", 100))
		var min_shadow: float = float(d.get("min_shadow", 0.0))
		if new_age >= min_age and new_age <= max_age and shadow_score >= min_shadow:
			eligible.append(d)
			if min_shadow > 0.0:
				shadow_preferred.append(d)

	if eligible.is_empty():
		return {}

	var pool: Array[Dictionary] = shadow_preferred if (shadow_score >= SHADOW_TRIGGER_MIN and not shadow_preferred.is_empty()) else eligible
	var chosen: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	var chosen_id: String = str(chosen.get("id", ""))
	seen_dream_ids.append(chosen_id)
	last_dream_age = new_age
	if crossed_milestone >= 0 and not (crossed_milestone in triggered_milestones):
		triggered_milestones.append(crossed_milestone)
	return chosen.duplicate(true)


func export_state() -> Dictionary:
	return {
		"seen_dream_ids": seen_dream_ids.duplicate(),
		"last_dream_age": last_dream_age,
		"triggered_milestones": triggered_milestones.duplicate(),
	}


func import_state(data: Dictionary) -> void:
	seen_dream_ids.clear()
	var raw_seen: Variant = data.get("seen_dream_ids", [])
	if raw_seen is Array:
		for item in raw_seen:
			var did: String = str(item)
			if not did.is_empty() and not (did in seen_dream_ids):
				seen_dream_ids.append(did)

	last_dream_age = int(data.get("last_dream_age", -10))

	triggered_milestones.clear()
	var raw_ms: Variant = data.get("triggered_milestones", [])
	if raw_ms is Array:
		for item in raw_ms:
			var m: int = int(item)
			if not (m in triggered_milestones):
				triggered_milestones.append(m)
