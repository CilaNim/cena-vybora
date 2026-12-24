class_name RelicInventory
extends RefCounted

## Manages collectible relics (max 4 equipped, up to 2 inherited across NG+ generations).

const MAX_RELIC_SLOTS: int = 4
const MAX_INHERITED_RELICS: int = 2
const RELICS_PATH: String = "res://data/relics.json"

var catalog: Dictionary = {}
var ordered_ids: Array[String] = []
var equipped: Array[Dictionary] = []
var pending_relic_id: String = ""

var _rng := RandomNumberGenerator.new()


func _init(custom_path: String = "") -> void:
	_rng.randomize()
	_load_catalog(custom_path if not custom_path.is_empty() else RELICS_PATH)


func _load_catalog(path: String) -> void:
	catalog.clear()
	ordered_ids.clear()
	if not FileAccess.file_exists(path):
		push_warning("Relics file not found: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var items: Array = []
	if parsed is Array:
		items = parsed
	elif parsed is Dictionary:
		var raw_list: Variant = (parsed as Dictionary).get("relics", (parsed as Dictionary).get("items", []))
		if raw_list is Array:
			items = raw_list
	for raw in items:
		if raw is Dictionary:
			var r: Dictionary = (raw as Dictionary).duplicate(true)
			var rid: String = str(r.get("id", ""))
			if rid.is_empty() or catalog.has(rid):
				continue
			catalog[rid] = r
			ordered_ids.append(rid)


func reset() -> void:
	equipped.clear()
	pending_relic_id = ""


func get_relic_def(relic_id: String) -> Dictionary:
	if not catalog.has(relic_id):
		return {}
	return (catalog[relic_id] as Dictionary).duplicate(true)


func has_relic(relic_id: String) -> bool:
	for slot in equipped:
		if str(slot.get("id", "")) == relic_id:
			return true
	return false


func try_add_relic(relic_id: String) -> String:
	if relic_id.is_empty() or not catalog.has(relic_id):
		return "invalid"
	if has_relic(relic_id):
		return "duplicate"
	if equipped.size() >= MAX_RELIC_SLOTS:
		pending_relic_id = relic_id
		return "overflow"
	equipped.append({
		"id": relic_id,
		"inherited": false,
		"parent_generation": 0,
		"parent_death_age": 0,
	})
	return "added"


func replace_slot_with_pending(slot_index: int) -> bool:
	if pending_relic_id.is_empty() or not catalog.has(pending_relic_id):
		return false
	if slot_index < 0 or slot_index >= equipped.size():
		return false
	if has_relic(pending_relic_id):
		pending_relic_id = ""
		return false
	equipped[slot_index] = {
		"id": pending_relic_id,
		"inherited": false,
		"parent_generation": 0,
		"parent_death_age": 0,
	}
	pending_relic_id = ""
	return true


func decline_pending() -> void:
	pending_relic_id = ""


func get_total_success_bonus() -> float:
	var total: float = 0.0
	for slot in equipped:
		var mods: Dictionary = _get_slot_modifiers(slot)
		total += float(mods.get("success_bonus", 0.0))
	return clampf(total, -0.25, 0.35)


func get_mind_loss_mult() -> float:
	var mult: float = 1.0
	for slot in equipped:
		var mods: Dictionary = _get_slot_modifiers(slot)
		mult *= float(mods.get("mind_loss_mult", 1.0))
	return clampf(mult, 0.45, 1.5)


func get_shadow_gain_mult() -> float:
	var mult: float = 1.0
	for slot in equipped:
		var mods: Dictionary = _get_slot_modifiers(slot)
		mult *= float(mods.get("shadow_gain_mult", 1.0))
	return clampf(mult, 0.35, 1.5)


func get_good_echo_chance_bonus() -> float:
	var total: float = 0.0
	for slot in equipped:
		var mods: Dictionary = _get_slot_modifiers(slot)
		total += float(mods.get("good_echo_chance_bonus", 0.0))
	return clampf(total, 0.0, 0.45)


func _get_slot_modifiers(slot: Dictionary) -> Dictionary:
	var rid: String = str(slot.get("id", ""))
	if not catalog.has(rid):
		return {}
	var raw_mods: Variant = (catalog[rid] as Dictionary).get("modifiers", {})
	if raw_mods is Dictionary:
		return raw_mods as Dictionary
	return {}


func build_lineage_inheritance(parent_gen: int, parent_death_age: int) -> Array[Dictionary]:
	var pool: Array[String] = []
	for slot in equipped:
		var rid: String = str(slot.get("id", ""))
		if not rid.is_empty() and catalog.has(rid) and not (rid in pool):
			pool.append(rid)

	# Shuffle Fisher-Yates so runs with >2 relics pass a fair random subset to the child.
	for i in range(pool.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: String = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var inherited: Array[Dictionary] = []
	var limit: int = mini(MAX_INHERITED_RELICS, pool.size())
	for idx in range(limit):
		inherited.append({
			"id": pool[idx],
			"inherited": true,
			"parent_generation": maxi(1, parent_gen),
			"parent_death_age": maxi(0, parent_death_age),
		})
	return inherited


func load_inherited(entries: Array[Dictionary]) -> void:
	reset()
	for entry in entries:
		if equipped.size() >= MAX_INHERITED_RELICS:
			break
		var rid: String = str(entry.get("id", ""))
		if rid.is_empty() or not catalog.has(rid) or has_relic(rid):
			continue
		equipped.append({
			"id": rid,
			"inherited": true,
			"parent_generation": maxi(1, int(entry.get("parent_generation", 1))),
			"parent_death_age": maxi(0, int(entry.get("parent_death_age", 0))),
		})


func format_tooltip(slot_entry: Dictionary) -> Dictionary:
	var rid: String = str(slot_entry.get("id", ""))
	var def: Dictionary = get_relic_def(rid)
	var inherited: bool = bool(slot_entry.get("inherited", false))
	var lineage_text: String = ""
	if inherited:
		lineage_text = "Принадлежала родителю (Пок. %d), умершему в %d лет." % [
			maxi(1, int(slot_entry.get("parent_generation", 1))),
			maxi(0, int(slot_entry.get("parent_death_age", 0))),
		]
	return {
		"id": rid,
		"name": str(def.get("name", rid)),
		"icon": str(def.get("icon", "")),
		"description": str(def.get("description", "")),
		"passive_text": str(def.get("passive_text", "")),
		"inherited": inherited,
		"lineage_text": lineage_text,
	}


func export_state() -> Dictionary:
	return {
		"equipped": equipped.duplicate(true),
		"pending_relic_id": pending_relic_id,
	}


func import_state(data: Dictionary) -> void:
	equipped.clear()
	var raw_eq: Variant = data.get("equipped", [])
	if raw_eq is Array:
		for raw_slot in raw_eq:
			if equipped.size() >= MAX_RELIC_SLOTS:
				break
			if not (raw_slot is Dictionary):
				continue
			var slot: Dictionary = raw_slot as Dictionary
			var rid: String = str(slot.get("id", ""))
			if rid.is_empty() or not catalog.has(rid) or has_relic(rid):
				continue
			equipped.append({
				"id": rid,
				"inherited": bool(slot.get("inherited", false)),
				"parent_generation": maxi(0, int(slot.get("parent_generation", 0))),
				"parent_death_age": maxi(0, int(slot.get("parent_death_age", 0))),
			})

	var raw_pending: String = str(data.get("pending_relic_id", ""))
	if not raw_pending.is_empty() and catalog.has(raw_pending) and not has_relic(raw_pending):
		pending_relic_id = raw_pending
	else:
		pending_relic_id = ""
