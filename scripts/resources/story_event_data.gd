class_name StoryEventData
extends Resource

## Story event data model parsed from res://data/story_events.json.

@export var id: String = ""
@export var chapter: int = 1
@export var age: int = 18
@export var bg: String = "bg_youth_dawn"
@export var title: String = ""
@export var text: String = ""
@export var require_flag: String = ""
@export var choices: Array[ChoiceData] = []


static func from_dict(raw: Dictionary) -> StoryEventData:
	var ev := StoryEventData.new()
	ev.id = str(raw.get("id", ""))
	ev.chapter = int(raw.get("chapter", 1))
	ev.age = int(raw.get("age", 18))
	ev.bg = str(raw.get("bg", "bg_youth_dawn"))
	ev.title = str(raw.get("title", ""))
	ev.text = str(raw.get("text", ""))

	var req: Variant = raw.get("require_flag", null)
	if req != null:
		ev.require_flag = str(req)

	var raw_choices: Array = raw.get("choices", [])
	for raw_choice in raw_choices:
		if raw_choice is Dictionary:
			ev.choices.append(ChoiceData.from_dict(raw_choice))

	return ev
