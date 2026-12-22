class_name StoryEventData
extends Resource

## Adaptive weekly story event parsed from res://data/weekly_events.json.

@export var id: String = ""
@export var stages: Array[String] = []
@export var min_age: int = 0
@export var max_age: int = 99
@export var weight: int = 10
@export var is_echo: bool = false
@export var one_shot: bool = false
@export var require_flags: Array[String] = []
@export var forbid_flags: Array[String] = []
@export var stat_conditions: Dictionary = {}
@export var bg: String = "bg_nursery"
@export var title: String = ""
@export var text: String = ""
@export var choices: Array[ChoiceData] = []


static func from_dict(raw: Dictionary) -> StoryEventData:
	var ev := StoryEventData.new()
	ev.id = str(raw.get("id", ""))
	ev.min_age = int(raw.get("min_age", 0))
	ev.max_age = int(raw.get("max_age", 99))
	ev.weight = int(raw.get("weight", 10))
	ev.is_echo = bool(raw.get("is_echo", false))
	ev.one_shot = bool(raw.get("one_shot", false))
	ev.bg = str(raw.get("bg", "bg_nursery"))
	ev.title = str(raw.get("title", ""))
	ev.text = str(raw.get("text", ""))

	for st in raw.get("stages", []):
		ev.stages.append(str(st))
	for fl in raw.get("require_flags", []):
		ev.require_flags.append(str(fl))
	for fl in raw.get("forbid_flags", []):
		ev.forbid_flags.append(str(fl))

	var raw_cond: Variant = raw.get("stat_conditions", {})
	if raw_cond is Dictionary:
		ev.stat_conditions = raw_cond.duplicate(true)

	for raw_choice in raw.get("choices", []):
		if raw_choice is Dictionary:
			ev.choices.append(ChoiceData.from_dict(raw_choice))

	return ev
