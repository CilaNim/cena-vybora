class_name EndingResolver
extends RefCounted

## Priority resolver for all 16 endings loaded from res://data/endings.json (v1.3.0).

const ENDINGS_PATH: String = "res://data/endings.json"

var endings_by_id: Dictionary = {}
var endings_ordered: Array[Dictionary] = []


func _init() -> void:
	load_endings()


func load_endings() -> void:
	endings_by_id.clear()
	endings_ordered.clear()
	if not FileAccess.file_exists(ENDINGS_PATH):
		push_error("Missing endings file: %s" % ENDINGS_PATH)
		return
	var raw: String = FileAccess.get_file_as_string(ENDINGS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Array):
		push_error("Invalid JSON array in %s" % ENDINGS_PATH)
		return
	for entry in parsed:
		if entry is Dictionary:
			var eid: String = str(entry.get("id", ""))
			if not eid.is_empty():
				endings_by_id[eid] = entry
				endings_ordered.append(entry)


func resolve_ending_id(
	stats: Dictionary,
	flags: Dictionary,
	age: int = 70,
	nutrition_quality: float = 55.0,
	success_modifier: float = 1.0,
	death_cause: String = "old_age"
) -> String:
	var h: int = int(stats.get("health", 0))
	var mind: int = int(stats.get("mind", 0))
	var mor: int = int(stats.get("morality", 0))
	var money: int = int(stats.get("money", 0))
	var bonds: int = int(stats.get("bonds", 0))

	var has_fixed: bool = bool(flags.get("fixed_old_wrong", false))
	var has_married: bool = bool(flags.get("married", false))
	var has_child: bool = bool(flags.get("has_child", false))
	var has_shady: bool = bool(flags.get("took_shady_loan", false)) or bool(flags.get("shady_past", false))
	var has_biz: bool = bool(flags.get("owns_business", false)) or bool(flags.get("has_career_start", false))
	var has_burned: bool = bool(flags.get("burned_out", false))

	if h <= 0 or death_cause == "health_zero":
		return "early_death"
	if death_cause == "fatal":
		return "fatal_incident"
	if has_fixed and mor >= 55:
		return "redemption"
	if age >= 72 and h >= 60 and nutrition_quality >= 65.0:
		return "healthy_longevity"
	if bonds >= 72 and (has_married or has_child):
		return "family_person"
	if success_modifier >= 1.15 and mind <= 40:
		return "genius_on_edge"
	if money >= 78 and mor >= 50 and not has_shady and has_biz:
		return "self_made"
	if money >= 78 and (bonds <= 40 or mind <= 38):
		return "golden_cage"
	if money >= 68 and mor <= 38:
		return "price_of_ambition"
	if bonds <= 30 and mor <= 38:
		return "outcast"
	if bonds <= 36 and money >= 40:
		return "lone_wolf"
	if has_burned and h <= 40:
		return "burned_out"
	if mind <= 32:
		return "shadow_mind"
	if mor >= 68 and money >= 30 and money <= 75 and not has_shady:
		return "honest_worker"
	if mor >= 74 and money <= 44:
		return "clean_hands"
	return "ordinary_life"


func get_ending_payload(ending_id: String, age: int = 70, death_cause_text: String = "") -> Dictionary:
	var raw: Dictionary = endings_by_id.get(ending_id, endings_by_id.get("ordinary_life", {}))
	var payload: Dictionary = raw.duplicate(true)
	if ending_id == "early_death":
		if age < 12 and raw.has("text_childhood"):
			payload["text"] = str(raw["text_childhood"])
		elif age < 18 and raw.has("text_youth"):
			payload["text"] = str(raw["text_youth"])
		elif raw.has("text_adult"):
			payload["text"] = str(raw["text_adult"])
	if not death_cause_text.is_empty():
		payload["death_cause_text"] = death_cause_text
	return payload
