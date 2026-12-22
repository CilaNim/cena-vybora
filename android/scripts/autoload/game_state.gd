extends Node

## Authoritative run state for 'The Cost' v1.1.0: 0..65+ weekly adaptive loop, history, tooltips, and persistence.

signal stats_changed(stats: Dictionary)
signal flag_set(flag_name: String)
signal time_changed(age: int, week: int, stage: String)
signal stage_changed(stage: String, stage_name: String, age: int)
signal event_changed(event: StoryEventData)
signal ending_triggered(ending: Dictionary)

const APP_VERSION: String = "1.2.0"
const SAVE_PATH: String = "user://save.json"
const META_PATH: String = "user://meta.json"
const SAVE_VERSION: int = 2
const FINALE_AGE: int = 65

const STAT_KEYS: Array[String] = ["health", "wealth", "bonds", "integrity", "freedom"]
const STAT_LABELS: Dictionary = {
	"health": "Здоровье",
	"wealth": "Деньги",
	"bonds": "Связи",
	"integrity": "Совесть",
	"freedom": "Свобода",
}
const START_STATS: Dictionary = {
	"health": 75,
	"wealth": 20,
	"bonds": 70,
	"integrity": 60,
	"freedom": 35,
}

const STAGE_ORDER: Array[String] = ["infancy", "childhood", "teen", "adult", "middle", "elder"]
const STAGE_NAMES: Dictionary = {
	"infancy": "Младенчество",
	"childhood": "Детство",
	"teen": "Юность",
	"adult": "Зрелость",
	"middle": "Кризис",
	"elder": "Старость",
}

const ALL_FLAGS: Array[String] = [
	"low_childhood_wealth",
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

const FLAG_DESCRIPTIONS: Dictionary = {
	"low_childhood_wealth": "Вырос при нехватке денег в детстве",
	"left_home_early": "Рано уехал из дома и начал сам",
	"stayed_for_family": "Остался рядом ради семьи",
	"betrayed_friend": "Присвоил чужую работу и предал друга",
	"backed_friend": "Помнят как человека, который прикрыл друга",
	"took_shady_loan": "Взял деньги или сделки на серых условиях",
	"honest_bankruptcy": "Честно закрыл дело без долгов и схем",
	"lied_to_boss": "Скрыл ошибку, отложив проверку",
	"saved_stranger": "Помог незнакомому человеку без выгоды",
	"burned_out": "Накопил тяжёлое переутомление",
	"fixed_old_wrong": "Вернулся к старой ошибке и закрыл её",
	"refused_to_apologize": "Отказался признавать прошлую вину",
	"lived_for_others": "Часто выбирал чужие ожидания вместо себя",
}

const STAT_STAGE_DESC: Dictionary = {
	"health": {
		"infancy": "Запас сил организма и переносимость болезней в первые годы.",
		"childhood": "Выносливость, зрение, травмы и режим сна в школьные годы.",
		"teen": "Устойчивость к ночным сменам, стрессу и нагрузкам перед выпуском.",
		"adult": "Твой физический и нервный ресурс под нагрузками работы и быта.",
		"middle": "Критичный запас сердца и сна. Восстанавливать его всё дороже.",
		"elder": "Способность вставать без боли и сохранять ясную голову.",
	},
	"wealth": {
		"infancy": "Материальный достаток семьи: жильё, тепло, лекарства и еда.",
		"childhood": "Возможности семьи купить обувь, кружки и закрыть быт.",
		"teen": "Твои первые подработки и подушка перед самостоятельной жизнью.",
		"adult": "Личный доход, накопления и способность решать проблемы без серых долгов.",
		"middle": "Финансовый буфер перед пенсией, защищающий от обвалов и сокращений.",
		"elder": "Средства на лекарства, тихую жизнь и помощь молодым.",
	},
	"bonds": {
		"infancy": "Привязанность к родителям и ощущение защиты дома.",
		"childhood": "Доверие дома и первые друзья во дворе и классе.",
		"teen": "Люди, на которых можно опереться после школы и с кем делишь доверие.",
		"adult": "Отношения с партнёром, семьёй и проверенными друзьями.",
		"middle": "Кто действительно останется рядом после кризисов и ссор.",
		"elder": "Тепло за общим столом и живые номера в телефоне.",
	},
	"integrity": {
		"infancy": "Первые привычки беречь чужое и принимать простые правила.",
		"childhood": "Честность перед родителями, классом и самим собой.",
		"teen": "Готовность не списывать, не врать и отвечать за свой шаг.",
		"adult": "Чистота репутации и способность не продаваться за быстрый чек.",
		"middle": "Груз старых поступков и смелость закрыть их без оправданий.",
		"elder": "Спокойствие перед прошлым, которое больше не перепишешь.",
	},
	"freedom": {
		"infancy": "Первое упрямое «сам» и готовность пробовать новое.",
		"childhood": "Собственный голос в выборе друзей, секций и границ.",
		"teen": "Право выбрать свой путь после школы, а не чужой сценарий.",
		"adult": "Независимость от начальства, кредитов и чужого одобрения.",
		"middle": "Свобода сменить курс и не тянуть чужую ношу по инерции.",
		"elder": "Возможность жить в своём ритме и принимать собственные решения.",
	},
}

var story_engine: AdaptiveStoryEngine = null
var ending_resolver: EndingResolver = null

var stats: Dictionary = {}
var flags: Dictionary = {}
var history: Array[Dictionary] = []
var unlocked_endings: Array[String] = []

var age: int = 0
var week: int = 1
var total_weeks: int = 0
var pace_mode: String = "fast" # "fast" = 12 weeks/yr, "full" = 52 weeks/yr
var current_stage: String = "infancy"
var current_event: StoryEventData = null
var is_game_over: bool = false
var current_ending_id: String = ""


func _ready() -> void:
	story_engine = AdaptiveStoryEngine.new()
	ending_resolver = EndingResolver.new()
	_load_meta()
	_reset_state_fields()


func get_weeks_per_year() -> int:
	return 52 if pace_mode == "full" else 12


func set_pace_mode(mode: String) -> void:
	pace_mode = "full" if mode == "full" else "fast"
	_save_meta()


func get_stage_for_age(target_age: int) -> String:
	if target_age <= 2:
		return "infancy"
	if target_age <= 11:
		return "childhood"
	if target_age <= 17:
		return "teen"
	if target_age <= 44:
		return "adult"
	if target_age <= 59:
		return "middle"
	return "elder"


func get_stage_name(stage_key: String) -> String:
	return str(STAGE_NAMES.get(stage_key, stage_key))


func get_stat_tooltip(stat_key: String) -> Dictionary:
	var val: int = int(stats.get(stat_key, 0))
	var stage_map: Dictionary = STAT_STAGE_DESC.get(stat_key, {})
	var stage_desc: String = str(stage_map.get(current_stage, ""))
	var band: String = ""
	if val < 30:
		if stat_key == "health":
			band = "Низкое (< 30): частые кризисы и риск досрочного обрыва жизни (0 = финал)."
		elif stat_key == "wealth":
			band = "Низкое (< 30): дефицит, выше шанс кризисных событий нехватки денег."
		elif stat_key == "bonds":
			band = "Низкое (< 30): изоляция, меньше поддержки и риск одиночных концовок."
		elif stat_key == "integrity":
			band = "Низкое (< 30): трещины в репутации, открывает жёсткие финалы цены успеха."
		else:
			band = "Низкое (< 30): жизнь по чужим правилам, риск концовки «Чужая жизнь»."
	elif val <= 70:
		band = "Среднее (30–70): рабочий баланс без острых перекосов и автоматических кризисов."
	else:
		band = "Высокое (> 70): сильная опора, открывает профильные позитивные или полярные концовки."
	return {
		"key": stat_key,
		"label": str(STAT_LABELS.get(stat_key, stat_key)),
		"value": val,
		"stage_name": get_stage_name(current_stage),
		"desc": stage_desc,
		"effect": band,
	}


func _reset_state_fields() -> void:
	stats = {}
	for key in STAT_KEYS:
		stats[key] = int(START_STATS[key])
	flags = {}
	for fl in ALL_FLAGS:
		flags[fl] = false
	flags["low_childhood_wealth"] = int(stats["wealth"]) <= 35
	history.clear()
	age = 0
	week = 1
	total_weeks = 0
	current_stage = "infancy"
	current_event = null
	is_game_over = false
	current_ending_id = ""
	if story_engine != null:
		story_engine.reset()


func start_new_game() -> void:
	clear_save()
	_reset_state_fields()
	stats_changed.emit(stats.duplicate())
	time_changed.emit(age, week, current_stage)
	stage_changed.emit(current_stage, get_stage_name(current_stage), age)
	_pick_and_emit_event()
	save_game()


func continue_saved_game() -> bool:
	if not load_game():
		return false
	stats_changed.emit(stats.duplicate())
	time_changed.emit(age, week, current_stage)
	if is_game_over and not current_ending_id.is_empty():
		ending_triggered.emit(ending_resolver.get_ending_payload(current_ending_id, age))
		return true
	if current_event != null:
		event_changed.emit(current_event)
	else:
		_pick_and_emit_event()
	return true


func apply_choice(choice: ChoiceData) -> Dictionary:
	if is_game_over or choice == null or current_event == null:
		return {"ended": is_game_over, "ending_id": current_ending_id, "stage_changed": false}

	var applied_delta: Dictionary = {}
	for key in STAT_KEYS:
		var dv: int = int(choice.delta.get(key, 0))
		applied_delta[key] = dv
		stats[key] = clampi(int(stats.get(key, 0)) + dv, 0, 100)

	var newly_set_flags: Array[String] = []
	for fl in choice.set_flags:
		if not fl.is_empty():
			flags[fl] = true
			newly_set_flags.append(fl)
			flag_set.emit(fl)

	for fl in choice.remove_flags:
		if not fl.is_empty():
			flags[fl] = false

	if age <= 11 and int(stats["wealth"]) <= 35:
		flags["low_childhood_wealth"] = true

	if not choice.follow_up_event_id.is_empty():
		story_engine.schedule_echo(choice.follow_up_event_id, total_weeks, current_event.title)

	history.append({
		"age": age,
		"week": week,
		"stage": current_stage,
		"stage_name": get_stage_name(current_stage),
		"event_id": current_event.id,
		"title": current_event.title,
		"choice_label": choice.label,
		"is_heavy": choice.is_heavy,
		"delta": applied_delta,
		"set_flags": newly_set_flags,
		"consequence_note": choice.consequence_note,
	})

	stats_changed.emit(stats.duplicate())

	# Check immediate death at any age.
	if int(stats["health"]) <= 0:
		_trigger_ending("too_soon")
		save_game()
		return {"ended": true, "ending_id": "too_soon", "stage_changed": false}

	# Advance time by 1 week (52/yr full, 12/yr fast).
	var prev_stage: String = current_stage
	total_weeks += 1
	week += 1
	if week > get_weeks_per_year():
		week = 1
		age += 1

	current_stage = get_stage_for_age(age)
	time_changed.emit(age, week, current_stage)

	# Finale reached at age 65.
	if age >= FINALE_AGE:
		var final_id: String = ending_resolver.resolve_ending_id(stats, flags)
		_trigger_ending(final_id)
		save_game()
		return {"ended": true, "ending_id": final_id, "stage_changed": false}

	var did_stage_change: bool = current_stage != prev_stage
	if did_stage_change:
		stage_changed.emit(current_stage, get_stage_name(current_stage), age)

	_pick_and_emit_event()
	save_game()
	return {"ended": false, "ending_id": "", "stage_changed": did_stage_change}


func _pick_and_emit_event() -> void:
	current_event = story_engine.pick_next_event(current_stage, age, total_weeks, stats, flags)
	if current_event != null:
		event_changed.emit(current_event)


func _trigger_ending(ending_id: String) -> void:
	is_game_over = true
	current_ending_id = ending_id
	if not unlocked_endings.has(ending_id):
		unlocked_endings.append(ending_id)
		_save_meta()
	ending_triggered.emit(ending_resolver.get_ending_payload(ending_id, age))


func get_key_history_items(max_items: int = 7) -> Array[Dictionary]:
	var heavy: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for item in history:
		if bool(item.get("is_heavy", false)) or not (item.get("set_flags", []) as Array).is_empty():
			heavy.append(item)
		else:
			others.append(item)
	var picked: Array[Dictionary] = []
	var start_idx: int = maxi(0, heavy.size() - max_items)
	for i in range(start_idx, heavy.size()):
		picked.append(heavy[i])
	var rem: int = max_items - picked.size()
	if rem > 0 and not others.is_empty():
		var o_start: int = maxi(0, others.size() - rem)
		for i in range(o_start, others.size()):
			picked.append(others[i])
	return picked


func get_current_ending_payload() -> Dictionary:
	return ending_resolver.get_ending_payload(current_ending_id, age)


func get_unlocked_count() -> int:
	return unlocked_endings.size()


func get_total_endings_count() -> int:
	return ending_resolver.endings_ordered.size()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"app_version": APP_VERSION,
		"pace_mode": pace_mode,
		"age": age,
		"week": week,
		"total_weeks": total_weeks,
		"current_stage": current_stage,
		"current_event_id": current_event.id if current_event != null else "",
		"stats": stats.duplicate(),
		"flags": flags.duplicate(),
		"history": history.duplicate(true),
		"engine_state": story_engine.export_state(),
		"is_game_over": is_game_over,
		"current_ending_id": current_ending_id,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write save file: %s" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (parsed is Dictionary):
		push_error("Corrupted save file: %s" % SAVE_PATH)
		return false
	var data: Dictionary = parsed
	_reset_state_fields()

	pace_mode = "full" if str(data.get("pace_mode", pace_mode)) == "full" else "fast"
	age = maxi(0, int(data.get("age", 0)))
	week = clampi(int(data.get("week", 1)), 1, get_weeks_per_year())
	total_weeks = maxi(0, int(data.get("total_weeks", 0)))
	current_stage = get_stage_for_age(age)
	is_game_over = bool(data.get("is_game_over", false))
	current_ending_id = str(data.get("current_ending_id", ""))

	var saved_stats: Variant = data.get("stats", {})
	if saved_stats is Dictionary:
		for key in STAT_KEYS:
			if saved_stats.has(key):
				stats[key] = clampi(int(saved_stats[key]), 0, 100)

	var saved_flags: Variant = data.get("flags", {})
	if saved_flags is Dictionary:
		for fl in ALL_FLAGS:
			flags[fl] = bool(saved_flags.get(fl, false))

	var saved_hist: Variant = data.get("history", [])
	if saved_hist is Array:
		for entry in saved_hist:
			if entry is Dictionary:
				history.append(entry.duplicate(true))

	var eng_state: Variant = data.get("engine_state", {})
	if eng_state is Dictionary:
		story_engine.import_state(eng_state)

	var ev_id: String = str(data.get("current_event_id", ""))
	if not ev_id.is_empty() and story_engine.events_by_id.has(ev_id):
		current_event = story_engine.events_by_id[ev_id]
	return true


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _save_meta() -> void:
	var meta: Dictionary = {
		"unlocked_endings": unlocked_endings.duplicate(),
		"pace_mode": pace_mode,
	}
	var file: FileAccess = FileAccess.open(META_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(meta, "\t"))
		file.close()


func _load_meta() -> void:
	unlocked_endings.clear()
	if not FileAccess.file_exists(META_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if not (parsed is Dictionary):
		return
	var raw_unlocked: Variant = parsed.get("unlocked_endings", [])
	if raw_unlocked is Array:
		for eid in raw_unlocked:
			var s: String = str(eid)
			if not unlocked_endings.has(s):
				unlocked_endings.append(s)
	var saved_pace: String = str(parsed.get("pace_mode", "fast"))
	pace_mode = "full" if saved_pace == "full" else "fast"
