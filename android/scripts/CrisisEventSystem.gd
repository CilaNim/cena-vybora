class_name CrisisEventSystem
extends RefCounted

## Rare high-stakes annual crisis events loaded from res://data/crises.json.

const CRISES_PATH: String = "res://data/crises.json"
const CRISIS_ANNUAL_CHANCE: float = 0.01
const CRISIS_COOLDOWN_YEARS: int = 5

var crises: Array[Dictionary] = []
var crises_by_id: Dictionary = {}
var last_crisis_age: int = -10
var seen_crisis_ids: Array[String] = []

var _rng := RandomNumberGenerator.new()


func _init(custom_path: String = "") -> void:
	_rng.randomize()
	_load_crises(custom_path if not custom_path.is_empty() else CRISES_PATH)


func _load_crises(path: String) -> void:
	crises.clear()
	crises_by_id.clear()
	if not FileAccess.file_exists(path):
		push_warning("Crises file not found: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var items: Array = []
	if parsed is Array:
		items = parsed
	elif parsed is Dictionary:
		var raw_list: Variant = (parsed as Dictionary).get("crises", (parsed as Dictionary).get("items", []))
		if raw_list is Array:
			items = raw_list
	for raw in items:
		if raw is Dictionary:
			var c: Dictionary = (raw as Dictionary).duplicate(true)
			var cid: String = str(c.get("id", ""))
			if cid.is_empty() or crises_by_id.has(cid):
				continue
			crises.append(c)
			crises_by_id[cid] = c


func reset() -> void:
	last_crisis_age = -10
	seen_crisis_ids.clear()


func check_yearly_crisis(age: int, forced_roll: float = -1.0) -> Dictionary:
	if age - last_crisis_age < CRISIS_COOLDOWN_YEARS:
		return {}
	var roll: float = forced_roll if forced_roll >= 0.0 else _rng.randf()
	if roll >= CRISIS_ANNUAL_CHANCE:
		return {}

	var eligible_any: Array[Dictionary] = []
	var eligible_family: Array[Dictionary] = []
	var eligible_personal: Array[Dictionary] = []

	for c in crises:
		var cid: String = str(c.get("id", ""))
		if cid.is_empty() or (cid in seen_crisis_ids):
			continue
		var min_age: int = int(c.get("min_age", 0))
		var max_age: int = int(c.get("max_age", 100))
		if age < min_age or age > max_age:
			continue
		eligible_any.append(c)
		var scope: String = str(c.get("scope", ""))
		if scope == "family":
			eligible_family.append(c)
		elif scope == "personal":
			eligible_personal.append(c)

	var pool: Array[Dictionary] = []
	if age <= 6:
		pool = eligible_family
	else:
		pool = eligible_personal if not eligible_personal.is_empty() else eligible_any

	if pool.is_empty():
		return {}

	var chosen: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	var chosen_id: String = str(chosen.get("id", ""))
	seen_crisis_ids.append(chosen_id)
	last_crisis_age = age
	return chosen.duplicate(true)


func export_state() -> Dictionary:
	return {
		"last_crisis_age": last_crisis_age,
		"seen_crisis_ids": seen_crisis_ids.duplicate(),
	}


func import_state(data: Dictionary) -> void:
	last_crisis_age = int(data.get("last_crisis_age", -10))
	seen_crisis_ids.clear()
	var raw_seen: Variant = data.get("seen_crisis_ids", [])
	if raw_seen is Array:
		for item in raw_seen:
			var cid: String = str(item)
			if not cid.is_empty() and not (cid in seen_crisis_ids):
				seen_crisis_ids.append(cid)
