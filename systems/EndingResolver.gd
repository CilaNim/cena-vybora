class_name EndingResolver
extends RefCounted

## Priority resolver for all 16 endings loaded from res://data/endings.json.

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


func resolve_ending_id(stats: Dictionary, flags: Dictionary) -> String:
	var h: int = int(stats.get("health", 0))
	var w: int = int(stats.get("wealth", 0))
	var b: int = int(stats.get("bonds", 0))
	var i: int = int(stats.get("integrity", 0))
	var f: int = int(stats.get("freedom", 0))

	var has_fixed: bool = bool(flags.get("fixed_old_wrong", false))
	var has_refused: bool = bool(flags.get("refused_to_apologize", false))
	var has_low_start: bool = bool(flags.get("low_childhood_wealth", false))
	var has_shady: bool = bool(flags.get("took_shady_loan", false))
	var has_burned: bool = bool(flags.get("burned_out", false))
	var has_others: bool = bool(flags.get("lived_for_others", false))
	var has_stayed: bool = bool(flags.get("stayed_for_family", false))
	var has_betrayed: bool = bool(flags.get("betrayed_friend", false))
	var has_left: bool = bool(flags.get("left_home_early", false))
	var has_bankrupt: bool = bool(flags.get("honest_bankruptcy", false))

	# 1. Early death
	if h <= 0:
		return "too_soon"
	# 2. Redemption
	if has_fixed and i >= 55:
		return "redemption"
	# 3. Beacon
	if b >= 78 and i >= 78 and not has_refused:
		return "beacon"
	# 4. Self made
	if has_low_start and w >= 78 and f >= 65 and not has_shady:
		return "self_made"
	# 5. Golden cage
	if w >= 78 and (b <= 40 or h <= 35):
		return "golden_cage"
	# 6. Price of fame
	if w >= 68 and i <= 38:
		return "price_of_fame"
	# 7. Burned out
	if h <= 32 and has_burned:
		return "burned_out"
	# 8. Broken trust (explicit betrayal path before general high-bond fallbacks)
	if has_betrayed and has_refused and b <= 35:
		return "broken_trust"
	# 9. Borrowed life
	if f <= 35 and has_others:
		return "borrowed_life"
	# 10. Lone wolf
	if f >= 72 and b <= 38:
		return "lone_wolf"
	# 11. Family pillar
	if has_stayed and b >= 72 and w >= 45:
		return "family_pillar"
	# 12. Quiet harbor
	if b >= 65 and h >= 55 and i >= 55:
		return "quiet_harbor"
	# 13. Clean hands
	if i >= 75 and w <= 42:
		return "clean_hands"
	# 14. Wanderer
	if has_left and f >= 68 and w <= 55:
		return "wanderer"
	# 15. Fresh start
	if has_bankrupt and h >= 45:
		return "fresh_start"
	# 16. Ordinary peace
	return "ordinary_peace"


func get_ending_payload(ending_id: String, age: int = 65) -> Dictionary:
	var raw: Dictionary = endings_by_id.get(ending_id, endings_by_id.get("ordinary_peace", {}))
	var payload: Dictionary = raw.duplicate(true)
	if ending_id == "too_soon":
		if age < 12 and raw.has("text_childhood"):
			payload["text"] = str(raw["text_childhood"])
		elif age < 18 and raw.has("text_youth"):
			payload["text"] = str(raw["text_youth"])
		elif raw.has("text_adult"):
			payload["text"] = str(raw["text_adult"])
	return payload
