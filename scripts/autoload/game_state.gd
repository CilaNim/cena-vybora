extends Node

## Authoritative run state, bounded stats, responsibility flags, JSON story loader, and save system.

signal stats_changed(stats: Dictionary)
signal flag_set(flag_name: String)
signal event_changed(event: StoryEventData)
signal chapter_changed(chapter: int, chapter_name: String, age: int)
signal ending_triggered(ending: Dictionary)

const SAVE_PATH: String = "user://save.json"
const SAVE_VERSION: int = 1
const STORY_PATH: String = "res://data/story_events.json"
const ENDINGS_PATH: String = "res://data/endings.json"

const STAT_KEYS: Array[String] = ["health", "wealth", "bonds", "integrity", "freedom"]
const STAT_LABELS: Dictionary = {
	"health": "Здоровье",
	"wealth": "Деньги",
	"bonds": "Связи",
	"integrity": "Совесть",
	"freedom": "Свобода",
}
const START_STATS: Dictionary = {
	"health": 55,
	"wealth": 45,
	"bonds": 55,
	"integrity": 60,
	"freedom": 50,
}

const CHAPTER_NAMES: Dictionary = {
	1: "Юность",
	2: "Карьера",
	3: "Дом",
	4: "Кризис",
	5: "Итоги",
}

const ALL_FLAGS: Array[String] = [
	"left_home_early",
	"stayed_for_family",
	"betrayed_friend",
	"backed_friend",
	"took_shady_loan",
	"honest_bankruptcy",
	"lied_to_boss",
	"saved_stranger",
	"burned_out",
	"fixed_old_wrong",
	"refused_to_apologize",
	"lived_for_others",
]

var stats: Dictionary = {}
var flags: Dictionary = {}
var events: Array[StoryEventData] = []
var endings: Dictionary = {}
var consequence_notes: Array[String] = []

var current_event_index: int = 0
var current_chapter: int = 0
var current_age: int = 18
var is_game_over: bool = false
var current_ending_id: String = ""


func _ready() -> void:
	_load_narrative_data()
	_reset_state_fields()


func _load_narrative_data() -> void:
	events.clear()
	endings.clear()

	if not FileAccess.file_exists(STORY_PATH):
		push_error("Missing story data file: %s" % STORY_PATH)
	else:
		var raw_story: String = FileAccess.get_file_as_string(STORY_PATH)
		var parsed_story: Variant = JSON.parse_string(raw_story)
		if parsed_story is Array:
			for entry in parsed_story:
				if entry is Dictionary:
					events.append(StoryEventData.from_dict(entry))
		else:
			push_error("Failed to parse JSON array in %s" % STORY_PATH)

	if not FileAccess.file_exists(ENDINGS_PATH):
		push_error("Missing endings data file: %s" % ENDINGS_PATH)
	else:
		var raw_endings: String = FileAccess.get_file_as_string(ENDINGS_PATH)
		var parsed_endings: Variant = JSON.parse_string(raw_endings)
		if parsed_endings is Array:
			for entry in parsed_endings:
				if entry is Dictionary:
					var eid: String = str(entry.get("id", ""))
					if not eid.is_empty():
						endings[eid] = entry
		else:
			push_error("Failed to parse JSON array in %s" % ENDINGS_PATH)


func _reset_state_fields() -> void:
	stats = {}
	for key in STAT_KEYS:
		stats[key] = int(START_STATS[key])
	flags = {}
	for flag_name in ALL_FLAGS:
		flags[flag_name] = false
	consequence_notes = []
	current_event_index = 0
	current_chapter = 0
	current_age = 18
	is_game_over = false
	current_ending_id = ""


func start_new_game() -> void:
	clear_save()
	_reset_state_fields()
	stats_changed.emit(stats.duplicate())
	_present_current_eligible_event()


func continue_saved_game() -> bool:
	if not load_game():
		return false
	stats_changed.emit(stats.duplicate())
	if is_game_over and endings.has(current_ending_id):
		ending_triggered.emit(endings[current_ending_id])
		return true
	_present_current_eligible_event()
	return true


func get_current_event() -> StoryEventData:
	if current_event_index < 0 or current_event_index >= events.size():
		return null
	return events[current_event_index]


func get_chapter_name(chapter_num: int) -> String:
	return str(CHAPTER_NAMES.get(chapter_num, "Глава %d" % chapter_num))


func apply_choice(choice: ChoiceData) -> Dictionary:
	if is_game_over or choice == null:
		return {"ended": is_game_over, "ending_id": current_ending_id, "chapter_changed": false}

	for key in STAT_KEYS:
		var delta_val: int = int(choice.delta.get(key, 0))
		stats[key] = clampi(int(stats.get(key, 0)) + delta_val, 0, 100)

	for flag_name in choice.set_flags:
		if not flag_name.is_empty():
			flags[flag_name] = true
			flag_set.emit(flag_name)

	if not choice.consequence_note.is_empty():
		consequence_notes.append(choice.consequence_note)

	stats_changed.emit(stats.duplicate())

	# Immediate collapse ending when health hits 0 mid-game.
	if int(stats["health"]) <= 0:
		_trigger_ending("too_soon")
		save_game()
		return {"ended": true, "ending_id": "too_soon", "chapter_changed": false}

	var prev_chapter: int = current_chapter
	current_event_index += 1
	_advance_to_next_eligible_index()

	if current_event_index >= events.size():
		var ending_id: String = evaluate_ending_id()
		_trigger_ending(ending_id)
		save_game()
		return {"ended": true, "ending_id": ending_id, "chapter_changed": false}

	var next_event: StoryEventData = events[current_event_index]
	current_age = next_event.age
	var ch_changed: bool = next_event.chapter != prev_chapter
	current_chapter = next_event.chapter
	save_game()
	if ch_changed:
		chapter_changed.emit(current_chapter, get_chapter_name(current_chapter), current_age)
	event_changed.emit(next_event)
	return {"ended": false, "ending_id": "", "chapter_changed": ch_changed}


func _present_current_eligible_event() -> void:
	_advance_to_next_eligible_index()
	if current_event_index >= events.size():
		_trigger_ending(evaluate_ending_id())
		return
	var ev: StoryEventData = events[current_event_index]
	current_age = ev.age
	var ch_changed: bool = ev.chapter != current_chapter
	current_chapter = ev.chapter
	if ch_changed:
		chapter_changed.emit(current_chapter, get_chapter_name(current_chapter), current_age)
	event_changed.emit(ev)


func _advance_to_next_eligible_index() -> void:
	while current_event_index < events.size():
		var ev: StoryEventData = events[current_event_index]
		if ev.require_flag.is_empty() or bool(flags.get(ev.require_flag, false)):
			return
		current_event_index += 1


func evaluate_ending_id() -> String:
	var h: int = int(stats.get("health", 0))
	var w: int = int(stats.get("wealth", 0))
	var b: int = int(stats.get("bonds", 0))
	var i: int = int(stats.get("integrity", 0))
	var f: int = int(stats.get("freedom", 0))

	if h <= 0:
		return "too_soon"
	if w >= 65 and (f <= 44 or b <= 44) and (i <= 58 or bool(flags.get("refused_to_apologize", false)) or bool(flags.get("took_shady_loan", false))):
		return "golden_cage"
	if bool(flags.get("fixed_old_wrong", false)) and i >= 62 and b >= 45:
		return "quiet_atonement"
	if bool(flags.get("lived_for_others", false)) and (f <= 46 or (b >= 65 and f <= 50)):
		return "lived_for_others"
	if f >= 68 and b <= 42:
		return "lone_horizon"
	if b >= 65 and i >= 55 and h >= 35:
		return "warm_evening"
	return "ordinary_balance"


func _trigger_ending(ending_id: String) -> void:
	is_game_over = true
	current_ending_id = ending_id
	var payload: Dictionary = endings.get(ending_id, endings.get("ordinary_balance", {}))
	ending_triggered.emit(payload)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"stats": stats.duplicate(),
		"flags": flags.duplicate(),
		"consequence_notes": consequence_notes.duplicate(),
		"current_event_index": current_event_index,
		"current_chapter": current_chapter,
		"current_age": current_age,
		"is_game_over": is_game_over,
		"current_ending_id": current_ending_id,
	}
	var serialized: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot open save file for writing: %s" % SAVE_PATH)
		return false
	file.store_string(serialized)
	file.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_error("Corrupted save file at %s" % SAVE_PATH)
		return false

	var data: Dictionary = parsed
	_reset_state_fields()

	var saved_stats: Variant = data.get("stats", {})
	if saved_stats is Dictionary:
		for key in STAT_KEYS:
			if saved_stats.has(key):
				stats[key] = clampi(int(saved_stats[key]), 0, 100)

	var saved_flags: Variant = data.get("flags", {})
	if saved_flags is Dictionary:
		for flag_name in ALL_FLAGS:
			flags[flag_name] = bool(saved_flags.get(flag_name, false))

	var saved_notes: Variant = data.get("consequence_notes", [])
	if saved_notes is Array:
		for note in saved_notes:
			consequence_notes.append(str(note))

	current_event_index = clampi(int(data.get("current_event_index", 0)), 0, events.size())
	current_chapter = int(data.get("current_chapter", 0))
	current_age = int(data.get("current_age", 18))
	is_game_over = bool(data.get("is_game_over", false))
	current_ending_id = str(data.get("current_ending_id", ""))
	return true


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
