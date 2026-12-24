class_name MetaProgress
extends RefCounted

## Permanent cross-run progression stored in user://meta_save.cfg (ConfigFile).
## Tracks 16 endings (with date/generation/age), 14 achievements, generations, and fast mode preference.

const META_CFG_PATH: String = "user://meta_save.cfg"
const LEGACY_META_JSON_PATH: String = "user://meta.json"

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "iron_regimen", "title": "Железный режим", "desc": "Держать качество питания > 80% пять лет подряд."},
	{"id": "giant_height", "title": "Рост великана", "desc": "Вырасти до 184 см и выше."},
	{"id": "tycoon", "title": "Магнат", "desc": "Накопить Деньги ≥ 95 в любой момент жизни."},
	{"id": "clean_conscience", "title": "Чистая совесть", "desc": "Завершить жизнь с Моралью ≥ 85 без серых схем."},
	{"id": "dark_path", "title": "Тёмный путь", "desc": "Завершить жизнь с Моралью ≤ 25 или серым прошлым."},
	{"id": "dynasty", "title": "Династия", "desc": "Дойти до 3-го поколения в семейной линии."},
	{"id": "marathon", "title": "Марафонец", "desc": "Дожить до 90 лет и старше."},
	{"id": "speedrun_fate", "title": "Спидран судьбы", "desc": "Завершить жизнь в Быстром режиме (по годам)."},
	{"id": "echo_survivor", "title": "Переживший эхо", "desc": "Пережить 3 отложенных «Эхо» за одну жизнь."},
	{"id": "family_circle", "title": "Большая семья", "desc": "Брак, дети и Связи ≥ 75 одновременно."},
	{"id": "peak_success", "title": "На пике формы", "desc": "Разогнать множитель успеха до x1.25 и выше."},
	{"id": "all_stages", "title": "Полный круг", "desc": "Дойти до старости (60+ лет)."},
	{"id": "collector_half", "title": "Полпути к истине", "desc": "Открыть 8 из 16 концовок."},
	{"id": "collector_all", "title": "Все грани цены", "desc": "Открыть все 16 из 16 концовок."},
]

var unlocked_endings: Dictionary = {} # id -> {"date": String, "generation": int, "age": int}
var unlocked_achievements: Dictionary = {} # id -> {"date": String, "generation": int}
var max_generation: int = 1
var total_runs: int = 0
var is_fast_mode: bool = false
var lineage_relics: Array[Dictionary] = []
var lineage_parent_generation: int = 1
var lineage_parent_death_age: int = 0
var enable_film_grain: bool = true
var _cfg_path: String = META_CFG_PATH


func _init(custom_path: String = "") -> void:
	if not custom_path.is_empty():
		_cfg_path = custom_path
	load_meta()


func load_meta() -> void:
	unlocked_endings.clear()
	unlocked_achievements.clear()
	max_generation = 1
	total_runs = 0
	is_fast_mode = false
	lineage_relics.clear()
	lineage_parent_generation = 1
	lineage_parent_death_age = 0
	enable_film_grain = true

	var cfg := ConfigFile.new()
	var err: Error = cfg.load(_cfg_path)
	if err == OK:
		max_generation = maxi(1, int(cfg.get_value("meta", "max_generation", 1)))
		total_runs = maxi(0, int(cfg.get_value("meta", "total_runs", 0)))
		is_fast_mode = bool(cfg.get_value("meta", "is_fast_mode", false))
		enable_film_grain = bool(cfg.get_value("meta", "enable_film_grain", true))

		if cfg.has_section("lineage"):
			lineage_parent_generation = maxi(1, int(cfg.get_value("lineage", "parent_generation", 1)))
			lineage_parent_death_age = maxi(0, int(cfg.get_value("lineage", "parent_death_age", 0)))
			var raw_relics: Variant = cfg.get_value("lineage", "relics", [])
			if raw_relics is Array:
				for entry in raw_relics:
					if lineage_relics.size() >= 2:
						break
					if entry is Dictionary:
						var rid: String = str((entry as Dictionary).get("id", ""))
						if not rid.is_empty():
							lineage_relics.append({
								"id": rid,
								"inherited": true,
								"parent_generation": maxi(1, int((entry as Dictionary).get("parent_generation", lineage_parent_generation))),
								"parent_death_age": maxi(0, int((entry as Dictionary).get("parent_death_age", lineage_parent_death_age))),
							})
					elif entry is String and not str(entry).is_empty():
						lineage_relics.append({
							"id": str(entry),
							"inherited": true,
							"parent_generation": lineage_parent_generation,
							"parent_death_age": lineage_parent_death_age,
						})

		if cfg.has_section("endings"):
			for eid in cfg.get_section_keys("endings"):
				var val: Variant = cfg.get_value("endings", eid, {})
				if val is Dictionary:
					unlocked_endings[eid] = (val as Dictionary).duplicate(true)
				else:
					unlocked_endings[eid] = {"date": str(val), "generation": 1, "age": 0}

		if cfg.has_section("achievements"):
			for aid in cfg.get_section_keys("achievements"):
				var val: Variant = cfg.get_value("achievements", aid, {})
				if val is Dictionary:
					unlocked_achievements[aid] = (val as Dictionary).duplicate(true)
				else:
					unlocked_achievements[aid] = {"date": str(val), "generation": 1}
		return

	# Migrate legacy user://meta.json when default path is missing.
	if _cfg_path == META_CFG_PATH and FileAccess.file_exists(LEGACY_META_JSON_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_META_JSON_PATH))
		if parsed is Dictionary:
			var raw_unlocked: Variant = (parsed as Dictionary).get("unlocked_endings", [])
			if raw_unlocked is Array:
				for eid in raw_unlocked:
					var key: String = str(eid)
					if not key.is_empty():
						unlocked_endings[key] = {"date": _today_str(), "generation": 1, "age": 0}
			save_meta()


func save_meta() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "max_generation", max_generation)
	cfg.set_value("meta", "total_runs", total_runs)
	cfg.set_value("meta", "is_fast_mode", is_fast_mode)
	cfg.set_value("meta", "enable_film_grain", enable_film_grain)

	cfg.set_value("lineage", "relics", lineage_relics.duplicate(true))
	cfg.set_value("lineage", "parent_generation", lineage_parent_generation)
	cfg.set_value("lineage", "parent_death_age", lineage_parent_death_age)

	for eid in unlocked_endings.keys():
		cfg.set_value("endings", str(eid), unlocked_endings[eid])
	for aid in unlocked_achievements.keys():
		cfg.set_value("achievements", str(aid), unlocked_achievements[aid])

	var err: Error = cfg.save(_cfg_path)
	if err != OK:
		push_error("Cannot save meta progress: %s (err=%d)" % [_cfg_path, err])
		return false
	return true


func unlock_ending(ending_id: String, generation: int, age: int) -> bool:
	if ending_id.is_empty():
		return false
	var is_new: bool = not unlocked_endings.has(ending_id)
	if is_new:
		unlocked_endings[ending_id] = {
			"date": _today_str(),
			"generation": maxi(1, generation),
			"age": maxi(0, age),
		}
		if unlocked_endings.size() >= 8:
			unlock_achievement("collector_half", generation)
		if unlocked_endings.size() >= 16:
			unlock_achievement("collector_all", generation)
		save_meta()
	return is_new


func is_ending_unlocked(ending_id: String) -> bool:
	return unlocked_endings.has(ending_id)


func get_ending_meta(ending_id: String) -> Dictionary:
	var raw: Variant = unlocked_endings.get(ending_id, {})
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


func unlock_achievement(achievement_id: String, generation: int) -> bool:
	if achievement_id.is_empty() or unlocked_achievements.has(achievement_id):
		return false
	unlocked_achievements[achievement_id] = {
		"date": _today_str(),
		"generation": maxi(1, generation),
	}
	save_meta()
	return true


func is_achievement_unlocked(achievement_id: String) -> bool:
	return unlocked_achievements.has(achievement_id)


func get_achievement_meta(achievement_id: String) -> Dictionary:
	var raw: Variant = unlocked_achievements.get(achievement_id, {})
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


func get_achievement_def(achievement_id: String) -> Dictionary:
	for entry in ACHIEVEMENTS:
		if str(entry.get("id", "")) == achievement_id:
			return entry
	return {}


func record_generation(gen: int) -> void:
	if gen > max_generation:
		max_generation = gen
	if gen >= 3:
		unlock_achievement("dynasty", gen)
	save_meta()


func increment_runs() -> void:
	total_runs += 1
	save_meta()


func set_fast_mode(fast: bool) -> void:
	is_fast_mode = fast
	save_meta()


func save_lineage_relics(relics: Array[Dictionary], parent_gen: int, parent_death_age: int) -> void:
	lineage_relics.clear()
	lineage_parent_generation = maxi(1, parent_gen)
	lineage_parent_death_age = maxi(0, parent_death_age)
	for entry in relics:
		if lineage_relics.size() >= 2:
			break
		var rid: String = str(entry.get("id", ""))
		if not rid.is_empty():
			lineage_relics.append({
				"id": rid,
				"inherited": true,
				"parent_generation": maxi(1, int(entry.get("parent_generation", lineage_parent_generation))),
				"parent_death_age": maxi(0, int(entry.get("parent_death_age", lineage_parent_death_age))),
			})
	save_meta()


func get_lineage_relics() -> Array[Dictionary]:
	return lineage_relics.duplicate(true)


func set_film_grain(enabled: bool) -> void:
	enable_film_grain = enabled
	save_meta()


func get_unlocked_endings_count() -> int:
	return unlocked_endings.size()


func get_unlocked_endings_list() -> Array[String]:
	var arr: Array[String] = []
	for k in unlocked_endings.keys():
		arr.append(str(k))
	return arr


func get_unlocked_achievements_count() -> int:
	return unlocked_achievements.size()


func get_total_achievements_count() -> int:
	return ACHIEVEMENTS.size()


func _today_str() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]
