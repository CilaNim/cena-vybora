class_name WeekChoiceData
extends Resource

## Typed weekly choice card loaded from res://data/choices/stage_*.json (v1.4.0).

const CATEGORY_LABELS: Dictionary = {
	"food": "Еда",
	"health": "Здоровье",
	"study": "Учёба",
	"work": "Работа",
	"family": "Семья",
	"social": "Общение",
	"bonds": "Связи",
	"money": "Деньги",
	"morality": "Мораль",
	"mind": "Рассудок",
	"risk": "Риск",
	"crisis": "Кризис",
	"daily": "Быт",
}

@export var id: String = ""
@export var stage: String = ""
@export var category: String = "daily"
@export var min_age: int = 0
@export var max_age: int = 100
@export var title: String = ""
@export var pro_text: String = ""
@export var con_text: String = ""
@export var effects: Dictionary = {}
@export var nutrition: Dictionary = {}
@export var weight: float = 1.0
@export var important: bool = false
@export var required_stats: Dictionary = {}
@export var required_flags: Array[String] = []
@export var forbid_flags: Array[String] = []
@export var add_flags: Array[String] = []
@export var remove_flags: Array[String] = []
@export var fatal_chance: float = 0.0
@export var fatal_reason: String = ""
@export var log_note: String = ""
@export var alt_outcome: String = ""
@export var shadow_delta: float = 0.0
@export var grant_relic: String = ""
@export var echo: Dictionary = {}


static func from_dict(raw: Dictionary) -> WeekChoiceData:
	var item := WeekChoiceData.new()
	item.id = str(raw.get("id", ""))
	item.stage = str(raw.get("stage", ""))
	item.category = str(raw.get("category", "daily"))
	item.min_age = int(raw.get("min_age", 0))
	item.max_age = int(raw.get("max_age", 100))
	item.title = str(raw.get("title", ""))
	item.pro_text = str(raw.get("pro_text", ""))
	item.con_text = str(raw.get("con_text", ""))

	var raw_eff: Variant = raw.get("effects", {})
	if raw_eff is Dictionary:
		item.effects = (raw_eff as Dictionary).duplicate(true)

	var raw_nut: Variant = raw.get("nutrition", null)
	if raw_nut is Dictionary:
		item.nutrition = (raw_nut as Dictionary).duplicate(true)

	item.weight = maxf(0.1, float(raw.get("weight", 1.0)))
	item.important = bool(raw.get("important", false))

	var raw_req_stats: Variant = raw.get("required_stats", {})
	if raw_req_stats is Dictionary:
		item.required_stats = (raw_req_stats as Dictionary).duplicate(true)

	item.required_flags = _to_string_array(raw.get("required_flags", []))
	item.forbid_flags = _to_string_array(raw.get("forbid_flags", []))
	item.add_flags = _to_string_array(raw.get("add_flags", []))
	item.remove_flags = _to_string_array(raw.get("remove_flags", []))
	item.fatal_chance = clampf(float(raw.get("fatal_chance", 0.0)), 0.0, 1.0)
	item.fatal_reason = str(raw.get("fatal_reason", ""))
	item.log_note = str(raw.get("log_note", item.title))
	item.alt_outcome = str(raw.get("alt_outcome", ""))
	item.shadow_delta = float(raw.get("shadow_delta", 0.0))
	item.grant_relic = str(raw.get("grant_relic", ""))

	var raw_echo: Variant = raw.get("echo", null)
	if raw_echo is Dictionary:
		item.echo = (raw_echo as Dictionary).duplicate(true)

	return item


static func _to_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		for entry in raw:
			var s: String = str(entry)
			if not s.is_empty():
				result.append(s)
	return result


func is_food() -> bool:
	return category == "food"


func has_echo() -> bool:
	return not echo.is_empty()


func is_important() -> bool:
	return important or weight <= 0.75 or has_echo() or fatal_chance > 0.0 or not add_flags.is_empty()


func is_heavy() -> bool:
	return has_echo() or fatal_chance > 0.0 or category == "risk" or not add_flags.is_empty()


func has_nutrition() -> bool:
	return not nutrition.is_empty()


func get_category_label() -> String:
	return str(CATEGORY_LABELS.get(category, "Быт"))


func get_contrast_group() -> String:
	if category in ["risk", "money"]:
		return "gain_risk"
	if category in ["food", "health"]:
		return "body_care"
	if category in ["morality", "family", "bonds", "social"]:
		return "people_ethics"
	if category in ["work", "study"]:
		return "growth_career"
	return "daily_mind"


func get_food_tags() -> Array[String]:
	var tags: Array[String] = []
	if nutrition.is_empty():
		return tags
	var hb: float = float(nutrition.get("height_bonus_cm", 0.0))
	var wd: float = float(nutrition.get("weight_delta_kg", 0.0))
	var sb: float = float(nutrition.get("success_bonus", 0.0))
	if absf(hb) >= 0.02:
		tags.append("Рост %s" % ("+" if hb > 0.0 else "−"))
	if absf(wd) >= 0.05:
		tags.append("Вес %s" % ("+" if wd > 0.0 else "−"))
	if absf(sb) >= 0.005:
		tags.append("Успех %s" % ("+" if sb > 0.0 else "−"))
	return tags


func get_affected_stats() -> Array[String]:
	var keys: Array[String] = []
	for k in effects.keys():
		var val: int = int(effects[k])
		if val != 0:
			keys.append(str(k))
	return keys
