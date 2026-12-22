class_name ChoiceData
extends Resource

## Immutable choice payload parsed from res://data/story_events.json.

@export var id: String = ""
@export var label: String = ""
@export var preview_up: Array[String] = []
@export var preview_down: Array[String] = []
@export var is_heavy: bool = false
@export var delta: Dictionary = {}
@export var set_flags: Array[String] = []
@export var consequence_note: String = ""


static func from_dict(raw: Dictionary) -> ChoiceData:
	var item := ChoiceData.new()
	item.id = str(raw.get("id", ""))
	item.label = str(raw.get("label", ""))
	item.is_heavy = bool(raw.get("is_heavy", false))
	item.consequence_note = str(raw.get("consequence_note", ""))

	var raw_up: Array = raw.get("preview_up", [])
	for stat_key in raw_up:
		item.preview_up.append(str(stat_key))

	var raw_down: Array = raw.get("preview_down", [])
	for stat_key in raw_down:
		item.preview_down.append(str(stat_key))

	var raw_delta: Dictionary = raw.get("delta", {})
	for stat_key in raw_delta.keys():
		item.delta[str(stat_key)] = int(raw_delta[stat_key])

	var raw_flags: Array = raw.get("set_flags", [])
	for flag_name in raw_flags:
		item.set_flags.append(str(flag_name))

	return item
