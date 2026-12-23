class_name EventDatabase
extends RefCounted

## Loads and indexes all 6 modular weekly choice JSON pools from res://data/choices/.

const STAGE_FILES: Dictionary = {
	"infant": "res://data/choices/stage_0_infant.json",
	"child": "res://data/choices/stage_1_child.json",
	"teen": "res://data/choices/stage_2_teen.json",
	"young": "res://data/choices/stage_3_young.json",
	"adult": "res://data/choices/stage_4_adult.json",
	"elder": "res://data/choices/stage_5_elder.json",
}

var choices_by_stage: Dictionary = {}
var choices_by_id: Dictionary = {}
var all_choices: Array[WeekChoiceData] = []


func _init() -> void:
	load_all()


func load_all() -> void:
	choices_by_stage.clear()
	choices_by_id.clear()
	all_choices.clear()

	for stage_key in STAGE_FILES.keys():
		var path: String = str(STAGE_FILES[stage_key])
		var list: Array[WeekChoiceData] = []
		if not FileAccess.file_exists(path):
			push_error("Missing choice pool file: %s" % path)
			choices_by_stage[stage_key] = list
			continue
		var raw: String = FileAccess.get_file_as_string(path)
		var parsed: Variant = JSON.parse_string(raw)
		if not (parsed is Array):
			push_error("Invalid JSON array in %s" % path)
			choices_by_stage[stage_key] = list
			continue
		for entry in parsed:
			if entry is Dictionary:
				var item: WeekChoiceData = WeekChoiceData.from_dict(entry)
				if item.id.is_empty():
					continue
				if choices_by_id.has(item.id):
					push_warning("Duplicate choice ID skipped: %s" % item.id)
					continue
				choices_by_id[item.id] = item
				list.append(item)
				all_choices.append(item)
		choices_by_stage[stage_key] = list


func get_stage_choices(stage_key: String) -> Array[WeekChoiceData]:
	var result: Array[WeekChoiceData] = []
	var stored: Variant = choices_by_stage.get(stage_key, [])
	if stored is Array:
		for item in stored:
			if item is WeekChoiceData:
				result.append(item)
	return result


func get_choice_by_id(choice_id: String) -> WeekChoiceData:
	return choices_by_id.get(choice_id, null) as WeekChoiceData


func get_total_count() -> int:
	return all_choices.size()


func get_food_count(stage_key: String) -> int:
	var count: int = 0
	for item in get_stage_choices(stage_key):
		if item.is_food():
			count += 1
	return count
