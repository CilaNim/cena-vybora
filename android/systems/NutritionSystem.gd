class_name NutritionSystem
extends RefCounted

## Tracks lifetime height, weight, BMI, 8-week rolling nutrition quality, and success modifier.

const ROLLING_WINDOW: int = 8
const START_HEIGHT_CM: float = 50.0
const START_WEIGHT_KG: float = 3.4
const DEFAULT_GENETIC_POTENTIAL_CM: float = 176.0
const MAX_MALNUTRITION_PENALTY_CM: float = 12.0
const MAX_ELDER_SHRINK_CM: float = 3.0

var height_cm: float = START_HEIGHT_CM
var weight_kg: float = START_WEIGHT_KG
var bmi: float = 13.6
var genetic_potential_cm: float = DEFAULT_GENETIC_POTENTIAL_CM
var growth_end_age: int = 20
var malnutrition_penalty_cm: float = 0.0
var nutrition_height_bonus_cm: float = 0.0
var elder_shrink_cm: float = 0.0
var success_bonus_accum: float = 0.0
var relic_success_bonus: float = 0.0
var nutrition_history: Array[float] = []
var nutrition_quality: float = 65.0
var success_modifier: float = 1.0
var low_nutrition_streak: int = 0
var last_echo_week: int = -100


func _init() -> void:
	reset()


func reset(seed_genetic_offset: float = 0.0) -> void:
	reset_with_potential(DEFAULT_GENETIC_POTENTIAL_CM + seed_genetic_offset)


func reset_with_potential(potential_cm: float) -> void:
	height_cm = START_HEIGHT_CM
	weight_kg = START_WEIGHT_KG
	genetic_potential_cm = clampf(potential_cm, 162.0, 192.0)
	growth_end_age = 20
	malnutrition_penalty_cm = 0.0
	nutrition_height_bonus_cm = 0.0
	elder_shrink_cm = 0.0
	success_bonus_accum = 0.0
	relic_success_bonus = 0.0
	nutrition_history.clear()
	for _i in range(4):
		nutrition_history.append(65.0)
	nutrition_quality = 65.0
	low_nutrition_streak = 0
	last_echo_week = -100
	_recompute_metrics()


func set_relic_success_bonus(bonus: float) -> void:
	relic_success_bonus = clampf(bonus, -0.25, 0.35)
	_recompute_metrics()


func apply_week(age: int, total_weeks: int, weeks_per_year: int, choice_nutrition: Dictionary) -> Dictionary:
	var summary: Dictionary = {
		"quality_delta": 0.0,
		"weight_delta_kg": 0.0,
		"height_delta_cm": 0.0,
		"success_bonus": 0.0,
		"echo": null,
	}

	var prev_height: float = height_cm
	var prev_weight: float = weight_kg
	var prev_quality: float = nutrition_quality

	var q_delta: float = float(choice_nutrition.get("quality_delta", 0.0))
	var w_delta: float = float(choice_nutrition.get("weight_delta_kg", 0.0))
	var h_bonus: float = float(choice_nutrition.get("height_bonus_cm", 0.0))
	var s_bonus: float = float(choice_nutrition.get("success_bonus", 0.0))

	if not choice_nutrition.is_empty():
		var week_score: float = clampf(nutrition_quality + q_delta, 0.0, 100.0)
		nutrition_history.append(week_score)
	else:
		# Gentle drift toward baseline if no food card was chosen this week.
		var gentle_score: float = clampf(lerpf(nutrition_quality, 58.0, 0.12), 0.0, 100.0)
		nutrition_history.append(gentle_score)

	while nutrition_history.size() > ROLLING_WINDOW:
		nutrition_history.pop_front()

	var sum_q: float = 0.0
	for v in nutrition_history:
		sum_q += v
	nutrition_quality = clampf(sum_q / float(maxi(1, nutrition_history.size())), 0.0, 100.0)

	# Accumulate permanent nutrition height adjustments strictly during growth years (0..growth_end_age).
	if age <= growth_end_age:
		if h_bonus > 0.0:
			nutrition_height_bonus_cm = clampf(nutrition_height_bonus_cm + h_bonus, 0.0, 6.0)
		elif h_bonus < 0.0:
			malnutrition_penalty_cm = clampf(malnutrition_penalty_cm + absf(h_bonus) * 1.4, 0.0, MAX_MALNUTRITION_PENALTY_CM)
		if age <= 18 and nutrition_quality < 42.0:
			var step_pen: float = 0.055 if weeks_per_year >= 52 else 0.22
			malnutrition_penalty_cm = clampf(malnutrition_penalty_cm + step_pen, 0.0, MAX_MALNUTRITION_PENALTY_CM)

	var target_height: float = _compute_target_height(age)
	if age >= 65:
		var shrink_step: float = 0.008 if weeks_per_year >= 52 else 0.032
		elder_shrink_cm = clampf(elder_shrink_cm + shrink_step, 0.0, MAX_ELDER_SHRINK_CM)
		height_cm = maxf(target_height - elder_shrink_cm, 140.0)
	else:
		# Smoothly catch up to age curve while keeping monotone growth before 65.
		var catchup: float = 0.35 if weeks_per_year < 52 else 0.14
		height_cm = maxf(height_cm, lerpf(height_cm, target_height, catchup))
		if age >= growth_end_age:
			height_cm = clampf(height_cm, target_height - 0.5, target_height + 0.5)

	# Passive weight curve tracks healthy age mass so players grow from infant to adult naturally.
	var target_weight: float = _compute_baseline_weight(age, height_cm)
	var drift: float = (target_weight - weight_kg) * (0.04 if weeks_per_year >= 52 else 0.12)
	var food_push: float = w_delta * (1.0 if weeks_per_year >= 52 else 1.25)
	weight_kg = clampf(weight_kg + drift + food_push, 3.0, 160.0)

	if absf(s_bonus) > 0.0:
		success_bonus_accum = clampf(success_bonus_accum + s_bonus * 0.4, -0.18, 0.18)
	else:
		success_bonus_accum = lerpf(success_bonus_accum, 0.0, 0.03)

	if nutrition_quality < 35.0:
		low_nutrition_streak += 1
		if low_nutrition_streak >= 6 and (total_weeks - last_echo_week) >= 18:
			last_echo_week = total_weeks
			summary["echo"] = _build_malnutrition_echo(age)
	else:
		low_nutrition_streak = maxi(0, low_nutrition_streak - 1)

	_recompute_metrics()

	summary["quality_delta"] = nutrition_quality - prev_quality
	summary["weight_delta_kg"] = weight_kg - prev_weight
	summary["height_delta_cm"] = height_cm - prev_height
	summary["success_bonus"] = s_bonus
	return summary


func apply_year(age: int, total_weeks: int, choice_nutrition: Dictionary) -> Dictionary:
	var summary: Dictionary = {
		"quality_delta": 0.0,
		"weight_delta_kg": 0.0,
		"height_delta_cm": 0.0,
		"success_bonus": 0.0,
		"echo": null,
	}

	var prev_height: float = height_cm
	var prev_weight: float = weight_kg
	var prev_quality: float = nutrition_quality

	var q_delta: float = float(choice_nutrition.get("quality_delta", 0.0)) * 1.4
	var w_delta: float = float(choice_nutrition.get("weight_delta_kg", 0.0)) * 4.5
	var h_bonus: float = float(choice_nutrition.get("height_bonus_cm", 0.0)) * 3.0
	var s_bonus: float = float(choice_nutrition.get("success_bonus", 0.0)) * 2.0

	var next_score: float = clampf(
		nutrition_quality + q_delta if not choice_nutrition.is_empty() else lerpf(nutrition_quality, 58.0, 0.25),
		0.0,
		100.0
	)
	for _i in range(2):
		nutrition_history.append(next_score)
	while nutrition_history.size() > ROLLING_WINDOW:
		nutrition_history.pop_front()

	var sum_q: float = 0.0
	for v in nutrition_history:
		sum_q += v
	nutrition_quality = clampf(sum_q / float(maxi(1, nutrition_history.size())), 0.0, 100.0)

	if age <= growth_end_age:
		if h_bonus > 0.0:
			nutrition_height_bonus_cm = clampf(nutrition_height_bonus_cm + h_bonus, 0.0, 6.0)
		elif h_bonus < 0.0:
			malnutrition_penalty_cm = clampf(malnutrition_penalty_cm + absf(h_bonus) * 1.2, 0.0, MAX_MALNUTRITION_PENALTY_CM)
		if age <= 18 and nutrition_quality < 42.0:
			malnutrition_penalty_cm = clampf(malnutrition_penalty_cm + 0.9, 0.0, MAX_MALNUTRITION_PENALTY_CM)

	var target_height: float = _compute_target_height(age)
	if age >= 65:
		elder_shrink_cm = clampf(elder_shrink_cm + 0.16, 0.0, MAX_ELDER_SHRINK_CM)
		height_cm = maxf(target_height - elder_shrink_cm, 140.0)
	else:
		height_cm = maxf(height_cm, lerpf(height_cm, target_height, 0.85))
		if age >= growth_end_age:
			height_cm = clampf(height_cm, target_height - 0.5, target_height + 0.5)

	var target_weight: float = _compute_baseline_weight(age, height_cm)
	var drift: float = (target_weight - weight_kg) * 0.45
	weight_kg = clampf(weight_kg + drift + w_delta, 3.0, 160.0)

	if absf(s_bonus) > 0.0:
		success_bonus_accum = clampf(success_bonus_accum + s_bonus * 0.35, -0.18, 0.18)
	else:
		success_bonus_accum = lerpf(success_bonus_accum, 0.0, 0.12)

	if nutrition_quality < 35.0:
		low_nutrition_streak += 2
		if low_nutrition_streak >= 4 and (total_weeks - last_echo_week) >= 52:
			last_echo_week = total_weeks
			summary["echo"] = _build_malnutrition_echo(age)
	else:
		low_nutrition_streak = maxi(0, low_nutrition_streak - 2)

	_recompute_metrics()

	summary["quality_delta"] = nutrition_quality - prev_quality
	summary["weight_delta_kg"] = weight_kg - prev_weight
	summary["height_delta_cm"] = height_cm - prev_height
	summary["success_bonus"] = s_bonus
	return summary


func _compute_target_height(age: int) -> float:
	var age_f: float = float(clampi(age, 0, growth_end_age))
	var curve_cm: float = START_HEIGHT_CM
	var max_h: float = genetic_potential_cm + nutrition_height_bonus_cm - malnutrition_penalty_cm
	max_h = clampf(max_h, 148.0, 194.0)
	if age_f <= 2.0:
		curve_cm = lerpf(50.0, 88.0, age_f / 2.0)
	elif age_f <= 6.0:
		curve_cm = lerpf(88.0, 118.0, (age_f - 2.0) / 4.0)
	elif age_f <= 12.0:
		curve_cm = lerpf(118.0, 152.0, (age_f - 6.0) / 6.0)
	elif age_f <= 18.0:
		curve_cm = lerpf(152.0, max_h - 1.5, (age_f - 12.0) / 6.0)
	else:
		curve_cm = lerpf(max_h - 1.5, max_h, (age_f - 18.0) / maxf(1.0, float(growth_end_age - 18)))
	if age <= 18:
		var childhood_scale: float = clampf(age_f / 18.0, 0.08, 1.0)
		var early_pen: float = malnutrition_penalty_cm * childhood_scale * 0.65
		curve_cm = maxf(START_HEIGHT_CM, curve_cm - early_pen)
	return curve_cm


func _compute_baseline_weight(age: int, current_h_cm: float) -> float:
	var h_m: float = maxf(0.5, current_h_cm / 100.0)
	if age <= 2:
		return lerpf(3.4, 12.5, float(age) / 2.0)
	if age <= 6:
		return lerpf(12.5, 21.5, float(age - 2) / 4.0)
	if age <= 12:
		return lerpf(21.5, 42.0, float(age - 6) / 6.0)
	var ideal_bmi: float = 21.8 if age < 45 else 23.0
	return ideal_bmi * h_m * h_m


func _recompute_metrics() -> void:
	var h_m: float = maxf(0.5, height_cm / 100.0)
	bmi = weight_kg / (h_m * h_m)

	var mod: float = 1.0 + success_bonus_accum + relic_success_bonus
	if nutrition_quality > 70.0:
		mod += 0.15
	elif nutrition_quality < 35.0:
		mod -= 0.15

	if bmi >= 18.5 and bmi <= 24.9:
		mod += 0.04
	elif bmi >= 30.0 or bmi < 16.5:
		mod -= 0.08
	elif bmi >= 25.0 or bmi < 18.5:
		mod -= 0.03

	success_modifier = clampf(mod, 0.70, 1.60)


func _build_malnutrition_echo(age: int) -> Dictionary:
	if age < 12:
		return {
			"delay_min_weeks": 6,
			"delay_max_weeks": 18,
			"title": "Проблемы с зубами и желудком из-за питания",
			"log_note": "Детский рацион дал сбой: лечение зубов и строгая диета.",
			"effects": {"health": -8, "money": -6},
			"add_flags": [],
			"fatal_chance": 0.0,
			"fatal_reason": "",
		}
	if age < 30:
		return {
			"delay_min_weeks": 8,
			"delay_max_weeks": 24,
			"title": "Обострение гастрита после плохого рациона",
			"log_note": "Месяцы перекусов и экономии на еде вылились в боли и обследование.",
			"effects": {"health": -10, "mind": -5, "money": -8},
			"add_flags": [],
			"fatal_chance": 0.0,
			"fatal_reason": "",
		}
	return {
		"delay_min_weeks": 10,
		"delay_max_weeks": 28,
		"title": "Скачки сахара и давления на фоне питания",
		"log_note": "Анализы показали последствия долгого дефицита нормальной еды.",
		"effects": {"health": -12, "money": -10, "mind": -4},
		"add_flags": [],
		"fatal_chance": 0.0,
		"fatal_reason": "",
	}


func get_passive_health_mind_delta(age: int) -> Dictionary:
	var dh: int = 0
	var dm: int = 0
	if nutrition_quality >= 75.0:
		dh += 1
		dm += 1
	elif nutrition_quality < 32.0:
		dh -= 2
		dm -= 1
	if age >= 16:
		if bmi >= 32.0 or bmi < 16.0:
			dh -= 2
		elif bmi >= 28.0:
			dh -= 1
	return {"health": dh, "mind": dm}


func scale_positive_effect(base_delta: int, category: String) -> int:
	if base_delta <= 0:
		return base_delta
	if category in ["study", "work", "money", "health"]:
		return maxi(1, int(round(float(base_delta) * success_modifier)))
	return base_delta


func get_bmi_label(age: int) -> String:
	if age < 14:
		return "Рост по возрасту"
	if bmi < 18.5:
		return "Дефицит веса"
	if bmi <= 24.9:
		return "Норма"
	if bmi <= 29.9:
		return "Лишний вес"
	return "Ожирение"


func get_body_summary(age: int) -> String:
	return "Рост: %d см | Вес: %.1f кг | Питание: %d%% | Успех: x%.2f" % [
		int(round(height_cm)),
		weight_kg,
		int(round(nutrition_quality)),
		success_modifier,
	]


func get_tooltip_data(age: int) -> Dictionary:
	var status: String = "Качественный рацион даёт +15% к успеху и поддерживает рост/иммунитет." if nutrition_quality > 70.0 else (
		"Плохое питание (< 35%%) даёт −15%% к успеху, снижает рост в детстве и вызывает болезни." if nutrition_quality < 35.0 else
		"Среднее качество (35–70%%): тело держится ровно без сильных штрафов и бонусов."
	)
	var growth_note: String = "Потеря роста из-за недоедания: −%.1f см." % malnutrition_penalty_cm if malnutrition_penalty_cm >= 0.2 else "Рост идёт в пределах потенциала."
	if age >= 65 and elder_shrink_cm >= 0.1:
		growth_note = "Возрастное снижение роста: −%.1f см." % elder_shrink_cm
	return {
		"title": "Тело и питание",
		"value": "%d%%" % int(round(nutrition_quality)),
		"stage_name": "%s · ИМТ %.1f (%s)" % [
			"Рост: %d см" % int(round(height_cm)),
			bmi,
			get_bmi_label(age),
		],
		"desc": "Вес: %.1f кг | Множитель успеха: x%.2f. Качество питания — скользящее среднее за 8 недель." % [weight_kg, success_modifier],
		"effect": "%s %s" % [status, growth_note],
	}


func export_state() -> Dictionary:
	return {
		"height_cm": height_cm,
		"weight_kg": weight_kg,
		"bmi": bmi,
		"genetic_potential_cm": genetic_potential_cm,
		"growth_end_age": growth_end_age,
		"malnutrition_penalty_cm": malnutrition_penalty_cm,
		"nutrition_height_bonus_cm": nutrition_height_bonus_cm,
		"elder_shrink_cm": elder_shrink_cm,
		"success_bonus_accum": success_bonus_accum,
		"relic_success_bonus": relic_success_bonus,
		"nutrition_history": nutrition_history.duplicate(),
		"nutrition_quality": nutrition_quality,
		"success_modifier": success_modifier,
		"low_nutrition_streak": low_nutrition_streak,
		"last_echo_week": last_echo_week,
	}


func import_state(data: Dictionary) -> void:
	height_cm = clampf(float(data.get("height_cm", START_HEIGHT_CM)), 45.0, 200.0)
	weight_kg = clampf(float(data.get("weight_kg", START_WEIGHT_KG)), 3.0, 160.0)
	genetic_potential_cm = clampf(float(data.get("genetic_potential_cm", DEFAULT_GENETIC_POTENTIAL_CM)), 165.0, 190.0)
	growth_end_age = clampi(int(data.get("growth_end_age", 20)), 18, 22)
	malnutrition_penalty_cm = clampf(float(data.get("malnutrition_penalty_cm", 0.0)), 0.0, MAX_MALNUTRITION_PENALTY_CM)
	nutrition_height_bonus_cm = clampf(float(data.get("nutrition_height_bonus_cm", 0.0)), 0.0, 6.0)
	elder_shrink_cm = clampf(float(data.get("elder_shrink_cm", 0.0)), 0.0, MAX_ELDER_SHRINK_CM)
	success_bonus_accum = clampf(float(data.get("success_bonus_accum", 0.0)), -0.18, 0.18)
	relic_success_bonus = clampf(float(data.get("relic_success_bonus", 0.0)), -0.25, 0.35)
	low_nutrition_streak = maxi(0, int(data.get("low_nutrition_streak", 0)))
	last_echo_week = int(data.get("last_echo_week", -100))
	nutrition_history.clear()
	var raw_hist: Variant = data.get("nutrition_history", [])
	if raw_hist is Array:
		for v in raw_hist:
			nutrition_history.append(clampf(float(v), 0.0, 100.0))
	if nutrition_history.is_empty():
		nutrition_history.append(clampf(float(data.get("nutrition_quality", 65.0)), 0.0, 100.0))
	var sum_q: float = 0.0
	for v in nutrition_history:
		sum_q += v
	nutrition_quality = clampf(sum_q / float(nutrition_history.size()), 0.0, 100.0)
	_recompute_metrics()
