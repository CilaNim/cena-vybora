class_name AdaptiveStoryEngine
extends RefCounted

## Weighted adaptive event selector with delayed echo queue and 25-item anti-repeat ring buffer.

const EVENTS_PATH: String = "res://data/weekly_events.json"
const RECENT_LIMIT: int = 25

var all_events: Array[StoryEventData] = []
var events_by_id: Dictionary = {}
var pending_echoes: Array[Dictionary] = []
var recent_event_ids: Array[String] = []
var seen_once_ids: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()
	load_events()


func load_events() -> void:
	all_events.clear()
	events_by_id.clear()
	if not FileAccess.file_exists(EVENTS_PATH):
		push_error("Missing weekly events file: %s" % EVENTS_PATH)
		return
	var raw: String = FileAccess.get_file_as_string(EVENTS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Array):
		push_error("Invalid JSON array in %s" % EVENTS_PATH)
		return
	for entry in parsed:
		if entry is Dictionary:
			var ev: StoryEventData = StoryEventData.from_dict(entry)
			all_events.append(ev)
			events_by_id[ev.id] = ev


func reset() -> void:
	pending_echoes.clear()
	recent_event_ids.clear()
	seen_once_ids.clear()


func schedule_echo(event_id: String, current_total_weeks: int, source_title: String = "") -> void:
	if event_id.is_empty() or not events_by_id.has(event_id):
		return
	for existing in pending_echoes:
		if str(existing.get("event_id", "")) == event_id:
			return
	var delay: int = _rng.randi_range(4, 12)
	pending_echoes.append({
		"event_id": event_id,
		"trigger_week_abs": current_total_weeks + delay,
		"source_title": source_title,
	})


func mark_seen(ev: StoryEventData) -> void:
	if ev == null:
		return
	recent_event_ids.append(ev.id)
	while recent_event_ids.size() > RECENT_LIMIT:
		recent_event_ids.remove_at(0)
	if ev.one_shot:
		seen_once_ids[ev.id] = true


func pick_next_event(stage: String, age: int, total_weeks: int, stats: Dictionary, flags: Dictionary) -> StoryEventData:
	# 1. Check due delayed echo callbacks first.
	for i in range(pending_echoes.size()):
		var item: Dictionary = pending_echoes[i]
		if total_weeks >= int(item.get("trigger_week_abs", 999999)):
			var echo_id: String = str(item.get("event_id", ""))
			pending_echoes.remove_at(i)
			if events_by_id.has(echo_id):
				var echo_ev: StoryEventData = events_by_id[echo_id]
				if not (echo_ev.one_shot and seen_once_ids.has(echo_ev.id)):
					mark_seen(echo_ev)
					return echo_ev

	# 2. Filter regular events strictly (honoring recent ring buffer).
	var candidates: Array[StoryEventData] = _collect_candidates(stage, age, stats, flags, true)
	if candidates.is_empty():
		candidates = _collect_candidates(stage, age, stats, flags, false)
	if candidates.is_empty():
		# Final safety fallback within stage ignoring one_shot and ring buffer.
		for ev in all_events:
			if not ev.is_echo and ev.stages.has(stage):
				candidates.append(ev)
	if candidates.is_empty():
		return all_events[0] if not all_events.is_empty() else null

	# 3. Weighted draw boosting crisis stats (< 30) and active flag callbacks.
	var total_weight: int = 0
	var weights: Array[int] = []
	for ev in candidates:
		var w: int = maxi(1, ev.weight)
		if not ev.require_flags.is_empty():
			w += 10
		if not ev.stat_conditions.is_empty():
			for skey in ev.stat_conditions.keys():
				if int(stats.get(str(skey), 50)) < 30:
					w += 14
		weights.append(w)
		total_weight += w

	var roll: int = _rng.randi_range(1, maxi(1, total_weight))
	var acc: int = 0
	var chosen: StoryEventData = candidates[0]
	for idx in range(candidates.size()):
		acc += weights[idx]
		if roll <= acc:
			chosen = candidates[idx]
			break

	mark_seen(chosen)
	return chosen


func _collect_candidates(stage: String, age: int, stats: Dictionary, flags: Dictionary, enforce_recent: bool) -> Array[StoryEventData]:
	var out: Array[StoryEventData] = []
	for ev in all_events:
		if ev.is_echo:
			continue
		if not ev.stages.has(stage):
			continue
		if age < ev.min_age or age > ev.max_age:
			continue
		if ev.one_shot and seen_once_ids.has(ev.id):
			continue
		if enforce_recent and recent_event_ids.has(ev.id):
			continue
		if not _flags_ok(ev, flags):
			continue
		if not _stats_ok(ev, stats):
			continue
		out.append(ev)
	return out


func _flags_ok(ev: StoryEventData, flags: Dictionary) -> bool:
	for req in ev.require_flags:
		if not bool(flags.get(req, false)):
			return false
	for forb in ev.forbid_flags:
		if bool(flags.get(forb, false)):
			return false
	return true


func _stats_ok(ev: StoryEventData, stats: Dictionary) -> bool:
	for skey in ev.stat_conditions.keys():
		var rule: Variant = ev.stat_conditions[skey]
		if not (rule is Dictionary):
			continue
		var val: int = int(stats.get(str(skey), 50))
		if rule.has("min") and val < int(rule["min"]):
			return false
		if rule.has("max") and val > int(rule["max"]):
			return false
	return true


func export_state() -> Dictionary:
	return {
		"pending_echoes": pending_echoes.duplicate(true),
		"recent_event_ids": recent_event_ids.duplicate(),
		"seen_once_ids": seen_once_ids.duplicate(),
	}


func import_state(data: Dictionary) -> void:
	reset()
	var echoes: Variant = data.get("pending_echoes", [])
	if echoes is Array:
		for e in echoes:
			if e is Dictionary:
				pending_echoes.append(e.duplicate(true))
	var recent: Variant = data.get("recent_event_ids", [])
	if recent is Array:
		for rid in recent:
			recent_event_ids.append(str(rid))
		while recent_event_ids.size() > RECENT_LIMIT:
			recent_event_ids.remove_at(0)
	var seen: Variant = data.get("seen_once_ids", {})
	if seen is Dictionary:
		for k in seen.keys():
			if bool(seen[k]):
				seen_once_ids[str(k)] = true
