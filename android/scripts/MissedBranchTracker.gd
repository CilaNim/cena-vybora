class_name MissedBranchTracker
extends RefCounted

## Tracks significant unchosen branches for the ending summary ("the road not taken").

const HEAVY_STATS_THRESHOLD: int = 18


static func compute_effects_abs_sum(effects: Dictionary) -> int:
	var total: int = 0
	for k in effects.keys():
		var val: Variant = effects[k]
		if val is int or val is float:
			total += absi(int(val))
	return total


static func evaluate_priority(card: Dictionary) -> int:
	if card.is_empty():
		return 0
	if str(card.get("category", "")) == "crisis":
		return 3
	if bool(card.get("important", false)) or float(card.get("weight", 1.0)) >= 1.5:
		return 2
	var raw_eff: Variant = card.get("effects", {})
	var eff: Dictionary = raw_eff if raw_eff is Dictionary else {}
	if compute_effects_abs_sum(eff) >= HEAVY_STATS_THRESHOLD:
		return 1
	return 0


static func card_to_dict(choice: WeekChoiceData) -> Dictionary:
	if choice == null:
		return {}
	return {
		"id": choice.id,
		"title": choice.title,
		"category": choice.category,
		"important": choice.important,
		"weight": choice.weight,
		"effects": choice.effects.duplicate(true),
		"alt_outcome": choice.alt_outcome,
	}


static func build_record(age: int, chosen_title: String, rejected_card: Dictionary) -> Dictionary:
	var prio: int = evaluate_priority(rejected_card)
	if prio == 0:
		return {}
	var raw_eff: Variant = rejected_card.get("effects", {})
	var eff: Dictionary = raw_eff if raw_eff is Dictionary else {}
	var eff_sum: int = compute_effects_abs_sum(eff)
	return {
		"age": age,
		"chosen_title": chosen_title.strip_edges(),
		"missed_id": str(rejected_card.get("id", "")),
		"missed_title": str(rejected_card.get("title", "")).strip_edges(),
		"alt_outcome": str(rejected_card.get("alt_outcome", "")).strip_edges(),
		"priority": prio,
		"effect_sum": eff_sum,
	}


static func pick_top_missed_turn(missed_turns: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var best_prio: int = -1
	var best_sum: int = -1
	for entry in missed_turns:
		if entry.is_empty():
			continue
		var prio: int = int(entry.get("priority", 0))
		var eff_sum: int = int(entry.get("effect_sum", 0))
		if best.is_empty() or prio > best_prio or (prio == best_prio and eff_sum >= best_sum):
			best = entry.duplicate(true)
			best_prio = prio
			best_sum = eff_sum
	return best


static func format_ending_text(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	var age: int = int(entry.get("age", 0))
	var chosen_title: String = str(entry.get("chosen_title", "")).strip_edges()
	var missed_title: String = str(entry.get("missed_title", "")).strip_edges()
	var alt_outcome: String = str(entry.get("alt_outcome", "")).strip_edges()
	return ("В %d лет вы выбрали «%s», отказавшись от «%s». %s" % [
		age,
		chosen_title,
		missed_title,
		alt_outcome,
	]).strip_edges()
