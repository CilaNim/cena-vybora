extends Node

## Authoritative run state for 'The Cost' v1.5.0:
## 10-in-memory -> 2-on-screen generator, Fast (yearly) mode, Skip/Auto-Play,
## NG+ generations, MetaProgress (16 endings + 14 achievements), yearly life graph history,
## missed branches, hidden shadow score, dreams, crises, and relics.

signal stats_changed(stats: Dictionary)
signal nutrition_changed(snapshot: Dictionary)
signal flag_set(flag_name: String)
signal time_changed(age: int, week: int, stage: String)
signal stage_changed(stage: String, stage_name: String, age: int)
signal week_choices_changed(choices: Array[WeekChoiceData])
signal choice_resolved(delta: Dictionary, nutrition_delta: Dictionary)
signal echo_triggered(echo_entry: Dictionary)
signal mode_changed(is_fast: bool)
signal skip_stopped(weeks_skipped: int, reason: String)
signal achievement_unlocked(achievement: Dictionary)
signal ending_triggered(ending: Dictionary)
signal dream_triggered(dream: Dictionary)
signal dream_resolved(dream_id: String, side: String, log_entry: Dictionary)
signal crisis_triggered(crisis: Dictionary)
signal crisis_resolved(crisis_id: String, side: String, log_entry: Dictionary)
signal relics_changed(equipped: Array[Dictionary])
signal relic_overflow_requested(pending_relic_id: String, equipped: Array[Dictionary])
signal relic_acquired(relic_id: String, relic_def: Dictionary)

const APP_VERSION: String = "1.5.0"
const SAVE_PATH: String = "user://save.json"
const SAVE_VERSION: int = 6
const HARD_CAP_AGE: int = 95
const NORMAL_WEEKS_PER_YEAR: int = 52

const STAT_KEYS: Array[String] = ["health", "mind", "morality", "money", "bonds"]
const STAT_LABELS: Dictionary = {
	"health": "Здоровье",
	"mind": "Рассудок",
	"morality": "Мораль",
	"money": "Деньги",
	"bonds": "Связи",
}
const START_STATS: Dictionary = {
	"health": 78,
	"mind": 70,
	"morality": 62,
	"money": 28,
	"bonds": 72,
}

const STAGE_ORDER: Array[String] = ["infant", "child", "teen", "young", "adult", "elder"]
const STAGE_NAMES: Dictionary = {
	"infant": "Младенчество",
	"child": "Детство",
	"teen": "Школа и юность",
	"young": "Старт пути",
	"adult": "Взрослая жизнь",
	"elder": "Старость",
}

const ALL_FLAGS: Array[String] = [
	"backed_friend",
	"betrayed_friend",
	"burned_out",
	"clear_goal",
	"divorced",
	"drinking_habit",
	"fixed_old_wrong",
	"has_career_start",
	"has_child",
	"has_debt",
	"has_mortgage",
	"has_partner",
	"has_pet",
	"has_two_children",
	"helped_parents",
	"honest_bankruptcy",
	"left_home_early",
	"lied_in_childhood",
	"lied_to_boss",
	"lived_for_others",
	"married",
	"owns_business",
	"pension_fund",
	"refused_to_apologize",
	"saved_stranger",
	"shady_past",
	"skipped_vaccine",
	"stayed_for_family",
	"took_shady_loan",
	"tried_smoking",
	"untreated_tooth",
	"vaccinated",
	"was_bully",
	"will_written",
]

const FLAG_DESCRIPTIONS: Dictionary = {
	"backed_friend": "Прикрыл друга в сложный момент",
	"betrayed_friend": "Подставил или предал друга",
	"burned_out": "Накопил тяжёлое выгорание",
	"clear_goal": "Выбрал понятную цель на годы вперёд",
	"divorced": "Прошёл через развод",
	"drinking_habit": "Закрепилась привычка к алкоголю",
	"fixed_old_wrong": "Признал и исправил старую ошибку",
	"has_career_start": "Закрепил устойчивый старт в карьере",
	"has_child": "Есть ребёнок",
	"has_debt": "Есть непогашенные долги",
	"has_mortgage": "Взял ипотеку на жильё",
	"has_partner": "В постоянных отношениях",
	"has_pet": "Дома живёт питомец",
	"has_two_children": "Воспитывает двоих детей",
	"helped_parents": "Регулярно помогал родителям",
	"honest_bankruptcy": "Честно закрыл дело без серых схем",
	"left_home_early": "Рано уехал жить самостоятельно",
	"lied_in_childhood": "Скрыл проступок ложью в детстве",
	"lied_to_boss": "Скрыл ошибку перед руководством",
	"lived_for_others": "Часто выбирал чужие ожидания",
	"married": "Состоит или состоял в браке",
	"owns_business": "Запустил собственное дело",
	"pension_fund": "Сформировал запас на старость",
	"refused_to_apologize": "Отказался признавать прошлую вину",
	"saved_stranger": "Помог незнакомцу без выгоды",
	"shady_past": "Есть эпизоды с законом или серыми схемами",
	"skipped_vaccine": "Пропустил плановую прививку",
	"stayed_for_family": "Остался рядом ради семьи",
	"took_shady_loan": "Взял деньги на серых условиях",
	"tried_smoking": "Курит или курил регулярно",
	"untreated_tooth": "Отложил лечение зуба",
	"vaccinated": "Прошёл плановую вакцинацию",
	"was_bully": "Обижал слабых в школе",
	"will_written": "Оформил завещание заранее",
}

const STAT_STAGE_DESC: Dictionary = {
	"health": {
		"infant": "Иммунитет, сон и переносимость инфекций в первые годы. При 0 жизнь обрывается.",
		"child": "Запас сил для роста, игр и первых сезонов в детском саду.",
		"teen": "Выносливость в школе, спорте и устойчивость к переутомлению.",
		"young": "Восстановление после переработок, режима и питания.",
		"adult": "Ресурс сердца, сна и спины под нагрузками работы и быта.",
		"elder": "Способность двигаться без боли и выдерживать хронические болезни.",
	},
	"mind": {
		"infant": "Чувство безопасности, спокойный сон и отсутствие постоянного стресса.",
		"child": "Настроение, любознательность и устойчивость к детским страхам.",
		"teen": "Концентрация, самооценка и защита от давления сверстников.",
		"young": "Ясность головы на экзаменах, старте работы и в первых кризисах.",
		"adult": "Стрессоустойчивость, интерес к делу и защита от выгорания.",
		"elder": "Память, интерес к жизни и внутреннее спокойствие.",
	},
	"morality": {
		"infant": "Базовое привыкание к границам и реакции на правила дома.",
		"child": "Честность перед родителями и умение не обижать других.",
		"teen": "Репутация в классе, выбор между подлостью и прямотой.",
		"young": "Чистота договоров, отношение к чужой работе и закону.",
		"adult": "Вес твоего слова в делах, семье и перед самим собой.",
		"elder": "Ощущение, что прожитое не требует оправданий.",
	},
	"money": {
		"infant": "Достаток семьи: смесь, врачи, одежда и спокойствие дома.",
		"child": "Возможности семьи на кружки, питание и быт.",
		"teen": "Карманные деньги, первые подработки и подготовка к старту.",
		"young": "Оплата жилья, учёбы и защита от долгов и дешёвых перекусов.",
		"adult": "Доход, ипотека, подушка безопасности и платная медицина.",
		"elder": "Пенсия, накопления на лекарства и независимость.",
	},
	"bonds": {
		"infant": "Привязанность к родителям и отклик на плач и страх.",
		"child": "Друзья во дворе, доверие дома и первые примирения.",
		"teen": "Поддержка друзей, первые отношения и доверие с родителями.",
		"young": "Партнёр, круг общения и те, кто выручит в трудную неделю.",
		"adult": "Семья, дети, проверенные друзья и опора в кризисе.",
		"elder": "Живые звонки, внуки и люди рядом в старости.",
	},
}

var event_db: EventDatabase = null
var week_generator: WeekGenerator = null
var nutrition_system: NutritionSystem = null
var ending_resolver: EndingResolver = null
var meta_progress: MetaProgress = null
var shadow_dream_system: ShadowDreamSystem = null
var relic_inventory: RelicInventory = null
var crisis_system: CrisisEventSystem = null

var stats: Dictionary = {}
var flags: Dictionary = {}
var history: Array[Dictionary] = []
var yearly_history: Array[Dictionary] = []
var missed_turns: Array[Dictionary] = []
var unlocked_endings: Array[String] = []
var current_choices: Array[WeekChoiceData] = []
var active_dream: Dictionary = {}
var pending_dream: Dictionary = {}
var active_crisis: Dictionary = {}

var age: int = 0
var week: int = 1
var total_weeks: int = 0
var generation: int = 1
var is_fast_mode: bool = false
var current_stage: String = "infant"
var is_game_over: bool = false
var current_ending_id: String = ""
var death_cause: String = ""
var death_cause_text: String = ""
var echoes_survived_run: int = 0
var high_nutrition_years_streak: int = 0
var shadow_score: float = 0.0
var gallery_return_scene: String = "res://scenes/MainMenu.tscn"

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	event_db = EventDatabase.new()
	week_generator = WeekGenerator.new()
	nutrition_system = NutritionSystem.new()
	ending_resolver = EndingResolver.new()
	meta_progress = MetaProgress.new()
	shadow_dream_system = ShadowDreamSystem.new()
	relic_inventory = RelicInventory.new()
	crisis_system = CrisisEventSystem.new()
	_sync_meta_state()
	_reset_state_fields()


static func normalize_stat_key(raw_key: String) -> String:
	if raw_key == "reputation" or raw_key == "integrity":
		return "morality"
	if raw_key == "wealth":
		return "money"
	return raw_key


func _normalize_effects_dict(raw_effects: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw_effects is Dictionary):
		return out
	var eff: Dictionary = raw_effects as Dictionary
	for raw_k in eff.keys():
		var norm_k: String = normalize_stat_key(str(raw_k))
		if norm_k in STAT_KEYS:
			out[norm_k] = int(out.get(norm_k, 0)) + int(eff[raw_k])
	return out


func _scale_stat_delta(key: String, dv: int, category: String, apply_nutrition_scale: bool = true) -> int:
	if dv == 0:
		return 0
	if dv > 0:
		return nutrition_system.scale_positive_effect(dv, category) if apply_nutrition_scale else dv
	if key == "mind" and relic_inventory != null:
		var mult: float = relic_inventory.get_mind_loss_mult()
		return mini(-1, int(round(float(dv) * mult)))
	return dv


func _apply_branch_flags(branch: Dictionary) -> Array[String]:
	var added_flags: Array[String] = []
	var single_flag: String = str(branch.get("add_flag", ""))
	if not single_flag.is_empty():
		if not bool(flags.get(single_flag, false)):
			added_flags.append(single_flag)
		flags[single_flag] = true
		flag_set.emit(single_flag)
	var raw_flags: Variant = branch.get("add_flags", [])
	if raw_flags is Array:
		for fl in raw_flags:
			var fs: String = str(fl)
			if not fs.is_empty():
				if not bool(flags.get(fs, false)) and not (fs in added_flags):
					added_flags.append(fs)
				flags[fs] = true
				flag_set.emit(fs)
	return added_flags


func apply_shadow_delta(delta: float) -> void:
	if is_zero_approx(delta):
		return
	var adj: float = delta
	if delta > 0.0 and relic_inventory != null:
		adj = delta * relic_inventory.get_shadow_gain_mult()
	shadow_score = clampf(shadow_score + adj, 0.0, 100.0)


func _sync_relic_bonuses() -> void:
	if nutrition_system != null and relic_inventory != null:
		nutrition_system.set_relic_success_bonus(relic_inventory.get_total_success_bonus())


func grant_relic(relic_id: String, silent: bool = false) -> String:
	if relic_inventory == null or relic_id.is_empty():
		return "invalid"
	var result: String = relic_inventory.try_add_relic(relic_id)
	if result == "added":
		_sync_relic_bonuses()
		if not silent:
			relic_acquired.emit(relic_id, relic_inventory.get_relic_def(relic_id))
			relics_changed.emit(relic_inventory.equipped.duplicate(true))
			nutrition_changed.emit(get_nutrition_snapshot())
	elif result == "overflow":
		if not silent:
			relic_overflow_requested.emit(relic_id, relic_inventory.equipped.duplicate(true))
	return result


func resolve_relic_overflow(slot_index: int) -> void:
	if relic_inventory == null:
		return
	var pending_id: String = relic_inventory.pending_relic_id
	if slot_index < 0:
		relic_inventory.decline_pending()
		save_game()
		return
	if relic_inventory.replace_slot_with_pending(slot_index):
		_sync_relic_bonuses()
		relic_acquired.emit(pending_id, relic_inventory.get_relic_def(pending_id))
		relics_changed.emit(relic_inventory.equipped.duplicate(true))
		nutrition_changed.emit(get_nutrition_snapshot())
	save_game()


func _sync_meta_state() -> void:
	unlocked_endings = meta_progress.get_unlocked_endings_list()
	is_fast_mode = meta_progress.is_fast_mode


func get_weeks_per_year() -> int:
	return NORMAL_WEEKS_PER_YEAR


func set_fast_mode(fast: bool) -> void:
	if is_fast_mode == fast:
		return
	is_fast_mode = fast
	meta_progress.set_fast_mode(is_fast_mode)
	mode_changed.emit(is_fast_mode)
	if not is_game_over and event_db != null and week_generator != null and not history.is_empty():
		_generate_and_emit_choices()
		save_game()


func get_stage_for_age(target_age: int) -> String:
	if target_age <= 2:
		return "infant"
	if target_age <= 6:
		return "child"
	if target_age <= 17:
		return "teen"
	if target_age <= 25:
		return "young"
	if target_age <= 59:
		return "adult"
	return "elder"


func get_stage_name(stage_key: String) -> String:
	return str(STAGE_NAMES.get(stage_key, stage_key))


func get_nutrition_snapshot() -> Dictionary:
	return {
		"height_cm": nutrition_system.height_cm,
		"weight_kg": nutrition_system.weight_kg,
		"bmi": nutrition_system.bmi,
		"nutrition_quality": nutrition_system.nutrition_quality,
		"success_modifier": nutrition_system.success_modifier,
		"summary": nutrition_system.get_body_summary(age),
		"bmi_label": nutrition_system.get_bmi_label(age),
	}


func get_stat_tooltip(stat_key: String) -> Dictionary:
	var val: int = int(stats.get(stat_key, 0))
	var stage_map: Dictionary = STAT_STAGE_DESC.get(stat_key, {})
	var stage_desc: String = str(stage_map.get(current_stage, ""))
	var band: String = ""
	if val < 30:
		if stat_key == "health":
			band = "Низкое (< 30): высокий риск болезни и досрочной смерти (0 = финал)."
		elif stat_key == "mind":
			band = "Низкое (< 30): стресс, усталость и риск тяжёлых исходов."
		elif stat_key == "morality":
			band = "Низкое (< 30): трещины в репутации, ведёт к «Изгнаннику» или «Цене амбиций»."
		elif stat_key == "money":
			band = "Низкое (< 30): дефицит, чаще выпадают выборы экономии и долгов."
		else:
			band = "Низкое (< 30): изоляция, риск остаться «Одиноким волком»."
	elif val <= 70:
		band = "Среднее (30–70): рабочий баланс без острых перекосов."
	else:
		band = "Высокое (> 70): сильная опора, открывает профильные концовки."
	return {
		"key": stat_key,
		"label": str(STAT_LABELS.get(stat_key, stat_key)),
		"value": val,
		"stage_name": "%s · Пок. %d" % [get_stage_name(current_stage), generation],
		"desc": stage_desc,
		"effect": band,
	}


func get_nutrition_tooltip() -> Dictionary:
	return nutrition_system.get_tooltip_data(age)


func _reset_state_fields() -> void:
	stats = {}
	for key in STAT_KEYS:
		stats[key] = int(START_STATS[key])
	flags = {}
	for fl in ALL_FLAGS:
		flags[fl] = false
	history.clear()
	yearly_history.clear()
	missed_turns.clear()
	current_choices.clear()
	active_dream = {}
	pending_dream = {}
	active_crisis = {}
	age = 0
	week = 1
	total_weeks = 0
	generation = 1
	current_stage = "infant"
	is_game_over = false
	current_ending_id = ""
	death_cause = ""
	death_cause_text = ""
	echoes_survived_run = 0
	high_nutrition_years_streak = 0
	shadow_score = 0.0
	if week_generator != null:
		week_generator.reset()
	if nutrition_system != null:
		nutrition_system.reset(_rng.randf_range(-4.0, 5.0))
	if shadow_dream_system != null:
		shadow_dream_system.reset()
	if relic_inventory != null:
		relic_inventory.reset()
	if crisis_system != null:
		crisis_system.reset()
	_sync_relic_bonuses()


func _record_yearly_point() -> void:
	var point: Dictionary = {
		"age": age,
		"health": int(stats.get("health", 0)),
		"mind": int(stats.get("mind", 0)),
		"money": int(stats.get("money", 0)),
		"height_cm": snappedf(nutrition_system.height_cm, 0.1),
		"weight_kg": snappedf(nutrition_system.weight_kg, 0.1),
	}
	if not yearly_history.is_empty() and int(yearly_history[yearly_history.size() - 1].get("age", -1)) == age:
		yearly_history[yearly_history.size() - 1] = point
	else:
		yearly_history.append(point)


func start_new_game() -> void:
	clear_save()
	_reset_state_fields()
	meta_progress.increment_runs()
	meta_progress.record_generation(generation)
	_record_yearly_point()
	_emit_full_ui_refresh()
	stage_changed.emit(current_stage, get_stage_name(current_stage), age)
	_generate_and_emit_choices()
	save_game()


func can_start_child_generation() -> bool:
	return bool(flags.get("has_child", false)) or bool(flags.get("married", false)) or age >= 22


func start_child_generation() -> void:
	var prev_money: int = int(stats.get("money", 0))
	var prev_morality: int = int(stats.get("morality", 50))
	var prev_height: float = nutrition_system.height_cm
	var prev_quality: float = nutrition_system.nutrition_quality
	var had_debt: bool = bool(flags.get("has_debt", false)) or bool(flags.get("took_shady_loan", false))
	var had_shady: bool = bool(flags.get("shady_past", false))
	var next_gen: int = generation + 1

	var share: float = _rng.randf_range(0.20, 0.40)
	var inherited_money: int = clampi(int(round(float(prev_money) * share)) + 14, 15, 65)
	var morality_shift: int = int(round(float(prev_morality - 50) * 0.30))
	var inherited_morality: int = clampi(60 + morality_shift, 35, 85)
	var child_potential: float = clampf((prev_height * 0.55) + (176.0 * 0.45) + _rng.randf_range(-2.0, 3.0), 165.0, 190.0)

	clear_save()
	_reset_state_fields()
	generation = next_gen
	stats["money"] = inherited_money
	stats["morality"] = inherited_morality
	nutrition_system.reset_with_potential(child_potential)
	if relic_inventory != null and meta_progress != null:
		relic_inventory.load_inherited(meta_progress.get_lineage_relics())
		_sync_relic_bonuses()
		relics_changed.emit(relic_inventory.equipped.duplicate(true))
	meta_progress.increment_runs()
	meta_progress.record_generation(generation)
	_check_live_achievements()

	# Queue 1-2 hereditary echoes from parent's life.
	var queued: int = 0
	if had_debt or had_shady:
		week_generator.schedule_raw_echo(
			"Старые долги семьи",
			"Всплыли старые обязательства прошлого поколения — пришлось закрыть часть счетов.",
			{"money": -12, "mind": -6},
			8, 28, total_weeks, "Наследие (Пок. %d)" % (generation - 1)
		)
		queued += 1
	if queued < 2 and prev_quality >= 68.0:
		week_generator.schedule_raw_echo(
			"Семейная привычка есть нормально",
			"С детства усвоенный режим питания помогает держать силы и голову.",
			{"health": 8, "mind": 5},
			6, 22, total_weeks, "Наследие (Пок. %d)" % (generation - 1),
			{"quality_delta": 10.0, "weight_delta_kg": 0.0, "height_bonus_cm": 0.3, "success_bonus": 0.02}
		)
		queued += 1
	if queued < 2 and (queued == 0 or prev_morality >= 72):
		week_generator.schedule_raw_echo(
			"Уважение к фамилии",
			"Старые знакомые родителя помогли словом и поддержали в нужный момент.",
			{"bonds": 10, "morality": 5, "money": 6},
			10, 30, total_weeks, "Наследие (Пок. %d)" % (generation - 1)
		)
		queued += 1
	if queued < 2:
		week_generator.schedule_raw_echo(
			"Семейные записки и опыт",
			"Перечитав старые записи прошлого поколения, ты вовремя избежал лишней ошибки.",
			{"mind": 7, "money": 4},
			16, 40, total_weeks, "Наследие (Пок. %d)" % (generation - 1)
		)

	history.append({
		"age": 0,
		"week": 1,
		"stage": "infant",
		"stage_name": get_stage_name("infant"),
		"choice_id": "new_generation",
		"title": "Поколение %d: начало новой ветви" % generation,
		"choice_label": "Наследие",
		"category": "family",
		"is_heavy": true,
		"is_echo": false,
		"delta": {"money": inherited_money - int(START_STATS["money"]), "morality": inherited_morality - int(START_STATS["morality"])},
		"nutrition_delta": {},
		"set_flags": [],
		"consequence_note": "Старт Пок. %d (потенциал роста %.0f см, Деньги %d, Мораль %d)." % [generation, child_potential, inherited_money, inherited_morality],
	})

	_record_yearly_point()
	_emit_full_ui_refresh()
	stage_changed.emit(current_stage, get_stage_name(current_stage), age)
	_generate_and_emit_choices()
	save_game()


func continue_saved_game() -> bool:
	if not load_game():
		return false
	_emit_full_ui_refresh()
	if is_game_over and not current_ending_id.is_empty():
		ending_triggered.emit(get_current_ending_payload())
		return true
	if not active_crisis.is_empty():
		crisis_triggered.emit(active_crisis.duplicate(true))
	elif not active_dream.is_empty():
		dream_triggered.emit(active_dream.duplicate(true))
	elif current_choices.size() == WeekGenerator.VISIBLE_PAIR_SIZE:
		week_choices_changed.emit(current_choices)
	else:
		_generate_and_emit_choices()
	if relic_inventory != null and not relic_inventory.pending_relic_id.is_empty():
		relic_overflow_requested.emit(relic_inventory.pending_relic_id, relic_inventory.equipped.duplicate(true))
	return true


func apply_choice(choice: WeekChoiceData, rejected_choice: WeekChoiceData = null) -> Dictionary:
	var inferred_rejected: WeekChoiceData = rejected_choice
	if inferred_rejected == null and choice != null:
		for candidate in current_choices:
			if candidate != null and candidate.id != choice.id:
				inferred_rejected = candidate
				break
	return _resolve_step(choice, is_fast_mode, false, inferred_rejected)


func _resolve_step(choice: WeekChoiceData, yearly_step: bool, silent: bool, rejected_choice: WeekChoiceData = null) -> Dictionary:
	if is_game_over or choice == null:
		return {
			"ended": is_game_over,
			"ending_id": current_ending_id,
			"stage_changed": false,
			"echo": {},
			"echoes": [],
			"crisis": {},
			"dream": {},
		}

	if not silent and rejected_choice != null:
		var missed_rec: Dictionary = MissedBranchTracker.build_record(
			age,
			choice.title,
			MissedBranchTracker.card_to_dict(rejected_choice)
		)
		if not missed_rec.is_empty():
			missed_turns.append(missed_rec)

	var applied_delta: Dictionary = {}
	var mult: float = 2.2 if yearly_step else 1.0
	var normalized_effects: Dictionary = _normalize_effects_dict(choice.effects)
	for key in STAT_KEYS:
		var raw_dv: int = int(normalized_effects.get(key, 0))
		if yearly_step and raw_dv != 0:
			raw_dv = clampi(int(round(float(raw_dv) * mult)), mini(-28, raw_dv), maxi(28, raw_dv))
		var final_dv: int = _scale_stat_delta(key, raw_dv, choice.category, true)
		if final_dv != 0:
			applied_delta[key] = final_dv
			stats[key] = clampi(int(stats.get(key, 0)) + final_dv, 0, 100)

	apply_shadow_delta(choice.shadow_delta)

	var newly_set_flags: Array[String] = []
	for fl in choice.add_flags:
		if not fl.is_empty():
			if not bool(flags.get(fl, false)):
				newly_set_flags.append(fl)
			flags[fl] = true
			if not silent:
				flag_set.emit(fl)

	for fl in choice.remove_flags:
		if not fl.is_empty():
			flags[fl] = false

	var nut_summary: Dictionary = nutrition_system.apply_year(age, total_weeks, choice.nutrition) if yearly_step else nutrition_system.apply_week(age, total_weeks, NORMAL_WEEKS_PER_YEAR, choice.nutrition)
	var passive: Dictionary = nutrition_system.get_passive_health_mind_delta(age)
	var passive_mult: int = 2 if yearly_step else 1
	for pk in ["health", "mind"]:
		var pd: int = int(passive.get(pk, 0)) * passive_mult
		if pd != 0:
			stats[pk] = clampi(int(stats.get(pk, 0)) + pd, 0, 100)
			applied_delta[pk] = int(applied_delta.get(pk, 0)) + pd

	if not choice.echo.is_empty():
		week_generator.schedule_echo(choice.echo, total_weeks, choice.title)
	if nut_summary.get("echo") is Dictionary:
		week_generator.schedule_echo(nut_summary["echo"], total_weeks, "Питание")

	if not silent:
		history.append({
			"age": age,
			"week": week,
			"stage": current_stage,
			"stage_name": get_stage_name(current_stage),
			"choice_id": choice.id,
			"title": ("Год %d: %s" % [age, choice.title]) if yearly_step else choice.title,
			"choice_label": choice.title,
			"category": choice.category,
			"is_heavy": choice.is_heavy(),
			"is_echo": false,
			"delta": applied_delta,
			"nutrition_delta": {
				"quality_delta": nut_summary["quality_delta"],
				"weight_delta_kg": nut_summary["weight_delta_kg"],
				"height_delta_cm": nut_summary["height_delta_cm"],
			},
			"set_flags": newly_set_flags,
			"consequence_note": choice.log_note,
		})

	if not silent:
		stats_changed.emit(stats.duplicate())
		nutrition_changed.emit(get_nutrition_snapshot())
		choice_resolved.emit(applied_delta.duplicate(), nut_summary.duplicate())

	# 1. Check health == 0
	if int(stats["health"]) <= 0:
		_finish_life("health_zero", "Истощение здоровья и накопленная нагрузка")
		return {"ended": true, "ending_id": current_ending_id, "stage_changed": false, "echo": {}, "echoes": [], "crisis": {}, "dream": {}}

	# 2. Check fatal risk roll
	var fatal_p: float = clampf(choice.fatal_chance * (1.8 if yearly_step else 1.0), 0.0, 0.45)
	if choice.fatal_chance > 0.0 and _rng.randf() < fatal_p:
		var reason: String = choice.fatal_reason if not choice.fatal_reason.is_empty() else "Роковой исход опасного решения"
		_finish_life("fatal", reason)
		return {"ended": true, "ending_id": current_ending_id, "stage_changed": false, "echo": {}, "echoes": [], "crisis": {}, "dream": {}}

	if not choice.grant_relic.is_empty():
		grant_relic(choice.grant_relic, silent)

	# 3. Advance clock
	var prev_stage: String = current_stage
	var prev_age: int = age
	if yearly_step:
		total_weeks += NORMAL_WEEKS_PER_YEAR
		age += 1
		week = 1
	else:
		total_weeks += 1
		week += 1
		if week > NORMAL_WEEKS_PER_YEAR:
			week = 1
			age += 1

	current_stage = get_stage_for_age(age)
	var year_rolled: bool = age != prev_age
	if year_rolled:
		if nutrition_system.nutrition_quality > 80.0:
			high_nutrition_years_streak += 1
		else:
			high_nutrition_years_streak = 0
		_record_yearly_point()

	_check_live_achievements()
	if not silent:
		time_changed.emit(age, week, current_stage)

	# 4. Old-age mortality check (65+, hard cap 95)
	if age >= 65:
		if age >= HARD_CAP_AGE:
			_finish_life("old_age", "Предел возраста (%d лет)" % age)
			return {"ended": true, "ending_id": current_ending_id, "stage_changed": false, "echo": {}, "echoes": [], "crisis": {}, "dream": {}}
		var health_factor: float = clampf((100.0 - float(stats["health"])) / 100.0, 0.15, 1.0)
		var base_annual: float = 0.015 + maxf(0.0, float(age - 65)) * 0.0085
		var prob: float = (base_annual * health_factor) if yearly_step else ((base_annual * health_factor) / float(NORMAL_WEEKS_PER_YEAR))
		if _rng.randf() < prob:
			_finish_life("old_age", "Естественная старость (%d лет)" % age)
			return {"ended": true, "ending_id": current_ending_id, "stage_changed": false, "echo": {}, "echoes": [], "crisis": {}, "dream": {}}

	# 5. Pop due echoes (single in normal mode, all matured in fast yearly mode)
	var fired_echoes: Array[Dictionary] = []
	if yearly_step:
		fired_echoes = week_generator.pop_all_due_echoes(total_weeks)
	else:
		var one_echo: Dictionary = week_generator.pop_due_echo(total_weeks)
		if not one_echo.is_empty():
			fired_echoes.append(one_echo)

	var last_echo: Dictionary = {}
	for fe in fired_echoes:
		var echo_result: Dictionary = _apply_echo(fe, false)
		last_echo = fe
		if bool(echo_result.get("ended", false)):
			return {"ended": true, "ending_id": current_ending_id, "stage_changed": false, "echo": last_echo, "echoes": fired_echoes, "crisis": {}, "dream": {}}

	var did_stage_change: bool = current_stage != prev_stage
	if did_stage_change and not silent:
		stage_changed.emit(current_stage, get_stage_name(current_stage), age)

	# 6. Yearly crisis and dream checks
	if year_rolled:
		var crisis_hit: Dictionary = {}
		var dream_hit: Dictionary = {}
		if crisis_system != null and active_crisis.is_empty():
			crisis_hit = crisis_system.check_yearly_crisis(age)
		if shadow_dream_system != null and active_dream.is_empty() and pending_dream.is_empty():
			dream_hit = shadow_dream_system.check_dream_trigger(prev_age, age, shadow_score)
		if not crisis_hit.is_empty():
			active_crisis = crisis_hit
			if not dream_hit.is_empty():
				pending_dream = dream_hit
		elif not dream_hit.is_empty():
			active_dream = dream_hit

	current_choices = week_generator.generate_week(
		event_db,
		current_stage,
		age,
		stats,
		flags,
		nutrition_system.nutrition_quality,
		is_fast_mode
	)
	if not silent:
		if not active_crisis.is_empty():
			crisis_triggered.emit(active_crisis.duplicate(true))
		elif not active_dream.is_empty():
			dream_triggered.emit(active_dream.duplicate(true))
		else:
			week_choices_changed.emit(current_choices)
		save_game()

	return {
		"ended": false,
		"ending_id": "",
		"stage_changed": did_stage_change,
		"echo": last_echo,
		"echoes": fired_echoes,
		"crisis": active_crisis.duplicate(true),
		"dream": active_dream.duplicate(true),
	}


func apply_dream_choice(side: String) -> Dictionary:
	if is_game_over or active_dream.is_empty():
		return {}
	var chosen_side: String = "left" if side == "left" else "right"
	var raw_branch: Variant = active_dream.get(chosen_side, {})
	var branch: Dictionary = raw_branch if raw_branch is Dictionary else {}
	var dream_id: String = str(active_dream.get("id", "dream"))
	var log_text: String = str(branch.get("log_text", branch.get("text", "Сон")))

	var applied_delta: Dictionary = {}
	var normalized_effects: Dictionary = _normalize_effects_dict(branch.get("effects", {}))
	for key in STAT_KEYS:
		var raw_dv: int = int(normalized_effects.get(key, 0))
		var final_dv: int = _scale_stat_delta(key, raw_dv, "dream", false)
		if final_dv != 0:
			applied_delta[key] = final_dv
			stats[key] = clampi(int(stats.get(key, 0)) + final_dv, 0, 100)

	apply_shadow_delta(float(branch.get("shadow_delta", 0.0)))

	var added_flags: Array[String] = _apply_branch_flags(branch)
	var relic_id: String = str(branch.get("grant_relic", ""))

	var log_entry: Dictionary = {
		"age": age,
		"week": week,
		"stage": current_stage,
		"stage_name": get_stage_name(current_stage),
		"choice_id": dream_id,
		"title": log_text,
		"choice_label": str(branch.get("text", "")),
		"category": "dream",
		"is_heavy": true,
		"is_echo": false,
		"is_dream": true,
		"delta": applied_delta,
		"nutrition_delta": {},
		"set_flags": added_flags,
		"consequence_note": log_text,
	}
	history.append(log_entry)
	active_dream = {}

	stats_changed.emit(stats.duplicate())
	choice_resolved.emit(applied_delta.duplicate(), {})
	dream_resolved.emit(dream_id, chosen_side, log_entry)

	if int(stats["health"]) <= 0:
		_finish_life("health_zero", "Истощение сил после ночного срыва")
		return log_entry

	if not relic_id.is_empty():
		grant_relic(relic_id, false)

	_check_live_achievements()
	if current_choices.size() != WeekGenerator.VISIBLE_PAIR_SIZE:
		_generate_and_emit_choices()
	else:
		week_choices_changed.emit(current_choices)
	save_game()
	return log_entry


func apply_crisis_choice(side: String) -> Dictionary:
	if is_game_over or active_crisis.is_empty():
		return {}
	var chosen_side: String = "left" if side == "left" else "right"
	var other_side: String = "right" if chosen_side == "left" else "left"
	var raw_branch: Variant = active_crisis.get(chosen_side, {})
	var branch: Dictionary = raw_branch if raw_branch is Dictionary else {}
	var raw_rejected: Variant = active_crisis.get(other_side, {})
	var rejected: Dictionary = raw_rejected if raw_rejected is Dictionary else {}

	var crisis_id: String = str(active_crisis.get("id", "crisis"))
	var chosen_title: String = str(branch.get("title", active_crisis.get("title", "Кризис")))
	var log_note: String = str(branch.get("log_note", chosen_title))

	if not rejected.is_empty():
		var rej_eff_raw: Variant = rejected.get("effects", {})
		var rej_card: Dictionary = {
			"id": str(rejected.get("id", "%s_%s" % [crisis_id, other_side])),
			"title": str(rejected.get("title", active_crisis.get("title", "Кризис"))),
			"category": "crisis",
			"important": true,
			"weight": 2.0,
			"effects": (rej_eff_raw as Dictionary).duplicate(true) if rej_eff_raw is Dictionary else {},
			"alt_outcome": str(rejected.get("alt_outcome", "")),
		}
		var missed_rec: Dictionary = MissedBranchTracker.build_record(age, chosen_title, rej_card)
		if not missed_rec.is_empty():
			missed_turns.append(missed_rec)

	var applied_delta: Dictionary = {}
	var normalized_effects: Dictionary = _normalize_effects_dict(branch.get("effects", {}))
	for key in STAT_KEYS:
		var raw_dv: int = int(normalized_effects.get(key, 0))
		var final_dv: int = _scale_stat_delta(key, raw_dv, "crisis", false)
		if final_dv != 0:
			applied_delta[key] = final_dv
			stats[key] = clampi(int(stats.get(key, 0)) + final_dv, 0, 100)

	apply_shadow_delta(float(branch.get("shadow_delta", 0.0)))

	var added_flags: Array[String] = _apply_branch_flags(branch)
	var relic_id: String = str(branch.get("grant_relic", ""))

	var log_entry: Dictionary = {
		"age": age,
		"week": week,
		"stage": current_stage,
		"stage_name": get_stage_name(current_stage),
		"choice_id": crisis_id,
		"title": log_note,
		"choice_label": chosen_title,
		"category": "crisis",
		"is_heavy": true,
		"is_echo": false,
		"is_dream": false,
		"delta": applied_delta,
		"nutrition_delta": {},
		"set_flags": added_flags,
		"consequence_note": log_note,
	}
	history.append(log_entry)
	active_crisis = {}

	stats_changed.emit(stats.duplicate())
	choice_resolved.emit(applied_delta.duplicate(), {})
	crisis_resolved.emit(crisis_id, chosen_side, log_entry)

	if int(stats["health"]) <= 0:
		_finish_life("health_zero", "Критический исход кризиса: %s" % log_note)
		return log_entry

	if not relic_id.is_empty():
		grant_relic(relic_id, false)

	_check_live_achievements()
	if not pending_dream.is_empty():
		active_dream = pending_dream
		pending_dream = {}
		dream_triggered.emit(active_dream.duplicate(true))
	elif current_choices.size() != WeekGenerator.VISIBLE_PAIR_SIZE:
		_generate_and_emit_choices()
	else:
		week_choices_changed.emit(current_choices)
	save_game()
	return log_entry


func skip_until_event(max_weeks: int = 52) -> Dictionary:
	if is_fast_mode or is_game_over:
		return {"weeks_skipped": 0, "reason": "недоступно в быстром режиме", "ended": is_game_over, "echo": {}, "crisis": {}, "dream": {}}
	if not active_crisis.is_empty():
		crisis_triggered.emit(active_crisis.duplicate(true))
		return {"weeks_skipped": 0, "reason": "кризис", "ended": false, "echo": {}, "crisis": active_crisis.duplicate(true), "dream": {}}
	if not active_dream.is_empty():
		dream_triggered.emit(active_dream.duplicate(true))
		return {"weeks_skipped": 0, "reason": "сон", "ended": false, "echo": {}, "crisis": {}, "dream": active_dream.duplicate(true)}
	if relic_inventory != null and not relic_inventory.pending_relic_id.is_empty():
		relic_overflow_requested.emit(relic_inventory.pending_relic_id, relic_inventory.equipped.duplicate(true))
		return {"weeks_skipped": 0, "reason": "найдена реликвия", "ended": false, "echo": {}, "crisis": {}, "dream": {}}

	var skipped: int = 0
	var reason: String = "пропущен год без событий"
	var last_echo: Dictionary = {}

	for _i in range(max_weeks):
		var calm: WeekChoiceData = week_generator.pick_calm_auto_choice()
		if calm == null:
			reason = "нет подходящих событий"
			break
		var step_res: Dictionary = _resolve_step(calm, false, true)
		skipped += 1
		if bool(step_res.get("ended", false)):
			reason = "финал жизни"
			skip_stopped.emit(skipped, reason)
			return {"weeks_skipped": skipped, "reason": reason, "ended": true, "echo": {}, "crisis": {}, "dream": {}}
		if not active_crisis.is_empty():
			reason = "кризис"
			break
		if not active_dream.is_empty():
			reason = "сон"
			break
		if relic_inventory != null and not relic_inventory.pending_relic_id.is_empty():
			reason = "найдена реликвия"
			break
		var fe: Dictionary = step_res.get("echo", {})
		if not fe.is_empty():
			last_echo = fe
			reason = "сработало Эхо"
			break
		if bool(step_res.get("stage_changed", false)):
			reason = "новый этап: %s" % get_stage_name(current_stage)
			break
		var crit_stat: String = _find_critical_stat()
		if not crit_stat.is_empty():
			reason = "критический параметр (%s)" % str(STAT_LABELS.get(crit_stat, crit_stat))
			break
		if _pair_has_food():
			reason = "выбор питания"
			break
		if _pair_has_important():
			reason = "важное событие"
			break

	history.append({
		"age": age,
		"week": week,
		"stage": current_stage,
		"stage_name": get_stage_name(current_stage),
		"choice_id": "skip",
		"title": "Перемотка: +%d нед. (%s)" % [skipped, reason],
		"choice_label": "Перемотка",
		"category": "daily",
		"is_heavy": false,
		"is_echo": false,
		"delta": {},
		"nutrition_delta": {},
		"set_flags": [],
		"consequence_note": "Пропущено %d нед. Остановка: %s." % [skipped, reason],
	})

	_emit_full_ui_refresh()
	if not active_crisis.is_empty():
		crisis_triggered.emit(active_crisis.duplicate(true))
	elif not active_dream.is_empty():
		dream_triggered.emit(active_dream.duplicate(true))
	else:
		week_choices_changed.emit(current_choices)
	if relic_inventory != null and not relic_inventory.pending_relic_id.is_empty():
		relic_overflow_requested.emit(relic_inventory.pending_relic_id, relic_inventory.equipped.duplicate(true))
	save_game()
	skip_stopped.emit(skipped, reason)
	return {
		"weeks_skipped": skipped,
		"reason": reason,
		"ended": false,
		"echo": last_echo,
		"crisis": active_crisis.duplicate(true),
		"dream": active_dream.duplicate(true),
	}


func _find_critical_stat() -> String:
	for sk in STAT_KEYS:
		if int(stats.get(sk, 0)) < 20:
			return sk
	return ""


func _pair_has_food() -> bool:
	for c in current_choices:
		if c.is_food():
			return true
	return false


func _pair_has_important() -> bool:
	for c in current_choices:
		if c.is_important():
			return true
	return false


func _apply_echo(echo_entry: Dictionary, silent: bool = false) -> Dictionary:
	var applied: Dictionary = {}
	var normalized_eff: Dictionary = _normalize_effects_dict(echo_entry.get("effects", {}))
	var has_negative: bool = false
	for key in STAT_KEYS:
		if int(normalized_eff.get(key, 0)) < 0:
			has_negative = true
			break

	var softened_by_relic: bool = false
	var good_bonus: float = relic_inventory.get_good_echo_chance_bonus() if relic_inventory != null else 0.0
	if has_negative and good_bonus > 0.0 and _rng.randf() < good_bonus:
		softened_by_relic = true

	for key in STAT_KEYS:
		var dv: int = int(normalized_eff.get(key, 0))
		if dv == 0:
			continue
		if dv < 0 and softened_by_relic:
			dv = mini(-1, int(round(float(dv) * 0.70)))
		dv = _scale_stat_delta(key, dv, "echo", false)
		applied[key] = dv
		stats[key] = clampi(int(stats.get(key, 0)) + dv, 0, 100)

	if echo_entry.has("shadow_delta"):
		apply_shadow_delta(float(echo_entry.get("shadow_delta", 0.0)))

	var nut_raw: Variant = echo_entry.get("nutrition", {})
	if nut_raw is Dictionary and not (nut_raw as Dictionary).is_empty():
		nutrition_system.apply_week(age, total_weeks, NORMAL_WEEKS_PER_YEAR, nut_raw)
		if not silent:
			nutrition_changed.emit(get_nutrition_snapshot())

	var added_flags: Array[String] = []
	var rf: Variant = echo_entry.get("add_flags", [])
	if rf is Array:
		for fl in rf:
			var fs: String = str(fl)
			if not fs.is_empty():
				if not bool(flags.get(fs, false)):
					added_flags.append(fs)
				flags[fs] = true
				if not silent:
					flag_set.emit(fs)

	var note_text: String = str(echo_entry.get("log_note", ""))
	if softened_by_relic:
		note_text = ("%s (смягчено реликвией)" % note_text).strip_edges()

	echoes_survived_run += 1
	var echo_log: Dictionary = {
		"age": age,
		"week": week,
		"stage": current_stage,
		"stage_name": get_stage_name(current_stage),
		"choice_id": "echo",
		"title": "Эхо: %s" % str(echo_entry.get("title", "Последствие")),
		"choice_label": str(echo_entry.get("log_note", echo_entry.get("source", ""))),
		"category": "echo",
		"is_heavy": true,
		"is_echo": true,
		"softened_by_relic": softened_by_relic,
		"delta": applied,
		"nutrition_delta": {},
		"set_flags": added_flags,
		"consequence_note": note_text,
	}
	history.append(echo_log)
	if not silent:
		stats_changed.emit(stats.duplicate())
		echo_triggered.emit(echo_log)

	if int(stats["health"]) <= 0:
		_finish_life("health_zero", "Осложнение после старого решения: %s" % str(echo_entry.get("title", "")))
		return {"ended": true}
	var fc: float = float(echo_entry.get("fatal_chance", 0.0))
	if fc > 0.0 and _rng.randf() < fc:
		_finish_life("fatal", str(echo_entry.get("fatal_reason", echo_entry.get("title", "Отложенный исход"))))
		return {"ended": true}
	_check_live_achievements()
	return {"ended": false}


func _check_live_achievements() -> void:
	if high_nutrition_years_streak >= 5:
		_unlock_ach("iron_regimen")
	if nutrition_system.height_cm >= 184.0:
		_unlock_ach("giant_height")
	if int(stats.get("money", 0)) >= 95:
		_unlock_ach("tycoon")
	if generation >= 3:
		_unlock_ach("dynasty")
	if age >= 90:
		_unlock_ach("marathon")
	if echoes_survived_run >= 3:
		_unlock_ach("echo_survivor")
	if bool(flags.get("married", false)) and bool(flags.get("has_child", false)) and int(stats.get("bonds", 0)) >= 75:
		_unlock_ach("family_circle")
	if nutrition_system.success_modifier >= 1.25:
		_unlock_ach("peak_success")
	if age >= 60:
		_unlock_ach("all_stages")


func _check_finale_achievements() -> void:
	_check_live_achievements()
	var mor: int = int(stats.get("morality", 50))
	var shady: bool = bool(flags.get("shady_past", false)) or bool(flags.get("took_shady_loan", false))
	if mor >= 85 and not shady:
		_unlock_ach("clean_conscience")
	if mor <= 25 or shady:
		_unlock_ach("dark_path")
	if is_fast_mode:
		_unlock_ach("speedrun_fate")


func _unlock_ach(achievement_id: String) -> void:
	if meta_progress.unlock_achievement(achievement_id, generation):
		achievement_unlocked.emit(meta_progress.get_achievement_def(achievement_id))


func _finish_life(cause_code: String, cause_label: String) -> void:
	death_cause = cause_code
	death_cause_text = cause_label
	_record_yearly_point()
	_check_finale_achievements()
	if relic_inventory != null and meta_progress != null:
		var inherited_pack: Array[Dictionary] = relic_inventory.build_lineage_inheritance(generation, age)
		meta_progress.save_lineage_relics(inherited_pack, generation, age)
	var eid: String = ending_resolver.resolve_ending_id(
		stats,
		flags,
		age,
		nutrition_system.nutrition_quality,
		nutrition_system.success_modifier,
		cause_code
	)
	_trigger_ending(eid)
	save_game()


func _emit_full_ui_refresh() -> void:
	stats_changed.emit(stats.duplicate())
	nutrition_changed.emit(get_nutrition_snapshot())
	time_changed.emit(age, week, current_stage)
	if relic_inventory != null:
		relics_changed.emit(relic_inventory.equipped.duplicate(true))


func _generate_and_emit_choices() -> void:
	current_choices = week_generator.generate_week(
		event_db,
		current_stage,
		age,
		stats,
		flags,
		nutrition_system.nutrition_quality,
		is_fast_mode
	)
	week_choices_changed.emit(current_choices)


func _trigger_ending(ending_id: String) -> void:
	is_game_over = true
	current_ending_id = ending_id
	meta_progress.unlock_ending(ending_id, generation, age)
	unlocked_endings = meta_progress.get_unlocked_endings_list()
	ending_triggered.emit(get_current_ending_payload())


func get_key_history_items(max_items: int = 8) -> Array[Dictionary]:
	var important: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for item in history:
		if bool(item.get("is_echo", false)) or bool(item.get("is_heavy", false)) or not (item.get("set_flags", []) as Array).is_empty():
			important.append(item)
		else:
			others.append(item)
	var picked: Array[Dictionary] = []
	var start_idx: int = maxi(0, important.size() - max_items)
	for i in range(start_idx, important.size()):
		picked.append(important[i])
	var rem: int = max_items - picked.size()
	if rem > 0 and not others.is_empty():
		var o_start: int = maxi(0, others.size() - rem)
		for i in range(o_start, others.size()):
			picked.append(others[i])
	return picked


func get_current_ending_payload() -> Dictionary:
	var payload: Dictionary = ending_resolver.get_ending_payload(current_ending_id, age, death_cause_text)
	var top_missed: Dictionary = MissedBranchTracker.pick_top_missed_turn(missed_turns)
	payload["death_cause"] = death_cause
	payload["death_cause_text"] = death_cause_text
	payload["total_weeks"] = total_weeks
	payload["age"] = age
	payload["generation"] = generation
	payload["nutrition"] = get_nutrition_snapshot()
	payload["yearly_history"] = yearly_history.duplicate(true)
	payload["top_missed_turn"] = top_missed
	payload["missed_turn_text"] = MissedBranchTracker.format_ending_text(top_missed)
	return payload


func get_unlocked_count() -> int:
	return meta_progress.get_unlocked_endings_count()


func get_total_endings_count() -> int:
	return ending_resolver.endings_ordered.size()


func get_last_history_entry() -> Dictionary:
	if history.is_empty():
		return {}
	return history[history.size() - 1]


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	var choice_ids: Array[String] = []
	for c in current_choices:
		choice_ids.append(c.id)
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"app_version": APP_VERSION,
		"is_fast_mode": is_fast_mode,
		"generation": generation,
		"age": age,
		"week": week,
		"total_weeks": total_weeks,
		"current_stage": current_stage,
		"current_choice_ids": choice_ids,
		"stats": stats.duplicate(),
		"flags": flags.duplicate(),
		"history": history.duplicate(true),
		"yearly_history": yearly_history.duplicate(true),
		"missed_turns": missed_turns.duplicate(true),
		"shadow_score": shadow_score,
		"active_dream": active_dream.duplicate(true),
		"pending_dream": pending_dream.duplicate(true),
		"active_crisis": active_crisis.duplicate(true),
		"echoes_survived_run": echoes_survived_run,
		"high_nutrition_years_streak": high_nutrition_years_streak,
		"week_generator": week_generator.export_state(),
		"nutrition": nutrition_system.export_state(),
		"shadow_dream_system": shadow_dream_system.export_state() if shadow_dream_system != null else {},
		"relic_inventory": relic_inventory.export_state() if relic_inventory != null else {},
		"crisis_system": crisis_system.export_state() if crisis_system != null else {},
		"is_game_over": is_game_over,
		"current_ending_id": current_ending_id,
		"death_cause": death_cause,
		"death_cause_text": death_cause_text,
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
	if int(data.get("version", 0)) < 3:
		return false
	_reset_state_fields()

	is_fast_mode = bool(data.get("is_fast_mode", meta_progress.is_fast_mode))
	generation = maxi(1, int(data.get("generation", 1)))
	age = maxi(0, int(data.get("age", 0)))
	week = clampi(int(data.get("week", 1)), 1, NORMAL_WEEKS_PER_YEAR)
	total_weeks = maxi(0, int(data.get("total_weeks", 0)))
	current_stage = get_stage_for_age(age)
	is_game_over = bool(data.get("is_game_over", false))
	current_ending_id = str(data.get("current_ending_id", ""))
	death_cause = str(data.get("death_cause", ""))
	death_cause_text = str(data.get("death_cause_text", ""))
	echoes_survived_run = maxi(0, int(data.get("echoes_survived_run", 0)))
	high_nutrition_years_streak = maxi(0, int(data.get("high_nutrition_years_streak", 0)))
	shadow_score = clampf(float(data.get("shadow_score", 0.0)), 0.0, 100.0)

	var saved_stats: Variant = data.get("stats", {})
	if saved_stats is Dictionary:
		for key in STAT_KEYS:
			if (saved_stats as Dictionary).has(key):
				stats[key] = clampi(int(saved_stats[key]), 0, 100)

	var saved_flags: Variant = data.get("flags", {})
	if saved_flags is Dictionary:
		for fl in ALL_FLAGS:
			flags[fl] = bool((saved_flags as Dictionary).get(fl, false))

	var saved_hist: Variant = data.get("history", [])
	if saved_hist is Array:
		for entry in saved_hist:
			if entry is Dictionary:
				history.append((entry as Dictionary).duplicate(true))

	var saved_yh: Variant = data.get("yearly_history", [])
	if saved_yh is Array:
		for pt in saved_yh:
			if pt is Dictionary:
				yearly_history.append((pt as Dictionary).duplicate(true))
	if yearly_history.is_empty():
		_record_yearly_point()

	missed_turns.clear()
	var saved_missed: Variant = data.get("missed_turns", [])
	if saved_missed is Array:
		for mt in saved_missed:
			if mt is Dictionary:
				missed_turns.append((mt as Dictionary).duplicate(true))

	var saved_active_dream: Variant = data.get("active_dream", {})
	active_dream = (saved_active_dream as Dictionary).duplicate(true) if saved_active_dream is Dictionary else {}
	var saved_pending_dream: Variant = data.get("pending_dream", {})
	pending_dream = (saved_pending_dream as Dictionary).duplicate(true) if saved_pending_dream is Dictionary else {}
	var saved_active_crisis: Variant = data.get("active_crisis", {})
	active_crisis = (saved_active_crisis as Dictionary).duplicate(true) if saved_active_crisis is Dictionary else {}

	var wg_state: Variant = data.get("week_generator", {})
	if wg_state is Dictionary:
		week_generator.import_state(wg_state, event_db)

	var nut_state: Variant = data.get("nutrition", {})
	if nut_state is Dictionary:
		nutrition_system.import_state(nut_state)

	var dream_state: Variant = data.get("shadow_dream_system", {})
	if shadow_dream_system != null and dream_state is Dictionary:
		shadow_dream_system.import_state(dream_state)

	var relic_state: Variant = data.get("relic_inventory", {})
	if relic_inventory != null and relic_state is Dictionary:
		relic_inventory.import_state(relic_state)

	var crisis_state: Variant = data.get("crisis_system", {})
	if crisis_system != null and crisis_state is Dictionary:
		crisis_system.import_state(crisis_state)

	_sync_relic_bonuses()

	current_choices.clear()
	var saved_cids: Variant = data.get("current_choice_ids", [])
	if saved_cids is Array:
		var seen: Dictionary = {}
		for cid in saved_cids:
			var cid_str: String = str(cid)
			if seen.has(cid_str):
				continue
			var item: WeekChoiceData = event_db.get_choice_by_id(cid_str)
			if item != null:
				current_choices.append(item)
				seen[cid_str] = true

	if current_choices.size() != WeekGenerator.VISIBLE_PAIR_SIZE:
		current_choices = week_generator.generate_week(
			event_db,
			current_stage,
			age,
			stats,
			flags,
			nutrition_system.nutrition_quality,
			is_fast_mode
		)
	if week_generator.current_week_pool.size() < WeekGenerator.BUFFER_POOL_SIZE:
		week_generator.current_week_pool = week_generator.build_week_pool_10(
			event_db,
			current_stage,
			age,
			stats,
			flags,
			nutrition_system.nutrition_quality
		)
	week_generator.visible_pair = current_choices.duplicate()
	return true


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
