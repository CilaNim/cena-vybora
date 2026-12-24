class_name AtmosphereController
extends CanvasLayer

## Full-screen atmospheric post-processing controller driven by age, mind, grain setting, and dream mode.

const ATMOSPHERE_SHADER: Shader = preload("res://assets/shaders/atmosphere.gdshader")
const LERP_SPEED: float = 2.5
const DREAM_TWEEN_DURATION: float = 0.35

@export var enable_film_grain: bool = true

var _overlay: ColorRect = null
var _material: ShaderMaterial = null
var _age: int = 0
var _mind: int = 70
var _dream_mode: bool = false

var _cur_warmth: float = 0.14
var _cur_saturation: float = 1.05
var _cur_sepia: float = 0.0
var _cur_vignette: float = 0.10
var _cur_grain: float = 0.0
var _cur_dream_mix: float = 0.0

var _dream_tween: Tween = null
var _is_dream_tweening: bool = false


func _init() -> void:
	layer = 5


func _ready() -> void:
	_ensure_overlay()
	apply_immediate()
	set_process(true)


func _ensure_overlay() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = ATMOSPHERE_SHADER
	if _overlay == null:
		_overlay = ColorRect.new()
		_overlay.name = "AtmosphereOverlay"
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.color = Color.WHITE
		_overlay.material = _material
		add_child(_overlay)
	else:
		_overlay.material = _material


static func compute_targets(age: int, mind: int, enable_grain: bool, dream_mode: bool) -> Dictionary:
	if dream_mode:
		return {
			"warmth": 0.0,
			"saturation": 0.05,
			"sepia": 0.0,
			"vignette": 0.50,
			"grain": 0.0,
			"dream_mix": 1.0,
		}

	var sepia_val: float = 0.26 if age >= 60 else 0.0
	var grain_val: float = (0.08 if enable_grain else 0.0) if age >= 60 else 0.0
	var warmth_val: float = 0.0
	var sat_val: float = 1.0
	var vig_val: float = 0.15

	if mind < 35:
		warmth_val = -0.08
		sat_val = lerpf(0.38, 0.55, clampf(float(mind) / 35.0, 0.0, 1.0))
		vig_val = 0.42
	elif age <= 11:
		warmth_val = 0.14
		sat_val = 1.05
		vig_val = 0.10

	return {
		"warmth": warmth_val,
		"saturation": sat_val,
		"sepia": sepia_val,
		"vignette": vig_val,
		"grain": grain_val,
		"dream_mix": 0.0,
	}


func update_for_state(age: int, mind: int) -> void:
	_age = maxi(0, age)
	_mind = clampi(mind, 0, 100)


func set_dream_mode(active: bool) -> void:
	if _dream_mode == active and not _is_dream_tweening:
		return
	_dream_mode = active
	if _dream_tween != null and _dream_tween.is_valid():
		_dream_tween.kill()
		_dream_tween = null

	var target_mix: float = 1.0 if active else 0.0
	if is_inside_tree():
		_is_dream_tweening = true
		_dream_tween = create_tween()
		_dream_tween.tween_method(_set_dream_mix_value, _cur_dream_mix, target_mix, DREAM_TWEEN_DURATION)
		_dream_tween.finished.connect(_on_dream_tween_finished)
	else:
		_cur_dream_mix = target_mix
		_is_dream_tweening = false
		_apply_uniforms()


func _set_dream_mix_value(value: float) -> void:
	_cur_dream_mix = clampf(value, 0.0, 1.0)
	_apply_uniforms()


func _on_dream_tween_finished() -> void:
	_is_dream_tweening = false
	_dream_tween = null


func set_film_grain_enabled(enabled: bool) -> void:
	enable_film_grain = enabled
	if not is_inside_tree():
		var t: Dictionary = compute_targets(_age, _mind, enable_film_grain, _dream_mode)
		_cur_grain = float(t["grain"])
		_apply_uniforms()


func get_card_appear_delay(age: int) -> float:
	return 0.15 if age >= 60 else 0.0


func apply_immediate() -> void:
	if _dream_tween != null and _dream_tween.is_valid():
		_dream_tween.kill()
		_dream_tween = null
	_is_dream_tweening = false
	var t: Dictionary = compute_targets(_age, _mind, enable_film_grain, _dream_mode)
	_cur_warmth = float(t["warmth"])
	_cur_saturation = float(t["saturation"])
	_cur_sepia = float(t["sepia"])
	_cur_vignette = float(t["vignette"])
	_cur_grain = float(t["grain"])
	_cur_dream_mix = float(t["dream_mix"])
	_apply_uniforms()


func get_current_values() -> Dictionary:
	return {
		"warmth": _cur_warmth,
		"saturation": _cur_saturation,
		"sepia": _cur_sepia,
		"vignette": _cur_vignette,
		"grain": _cur_grain,
		"dream_mix": _cur_dream_mix,
	}


func _process(delta: float) -> void:
	var t: Dictionary = compute_targets(_age, _mind, enable_film_grain, _dream_mode)
	var weight: float = clampf(delta * LERP_SPEED, 0.0, 1.0)
	_cur_warmth = lerpf(_cur_warmth, float(t["warmth"]), weight)
	_cur_saturation = lerpf(_cur_saturation, float(t["saturation"]), weight)
	_cur_sepia = lerpf(_cur_sepia, float(t["sepia"]), weight)
	_cur_vignette = lerpf(_cur_vignette, float(t["vignette"]), weight)
	_cur_grain = lerpf(_cur_grain, float(t["grain"]), weight)
	if not _is_dream_tweening:
		_cur_dream_mix = lerpf(_cur_dream_mix, float(t["dream_mix"]), weight)
	_apply_uniforms()

	if is_inside_tree():
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("update_music_atmosphere"):
			am.call("update_music_atmosphere", _age, _mind, delta)


func _apply_uniforms() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("warmth", _cur_warmth)
	_material.set_shader_parameter("saturation", _cur_saturation)
	_material.set_shader_parameter("sepia", _cur_sepia)
	_material.set_shader_parameter("vignette", _cur_vignette)
	_material.set_shader_parameter("grain", _cur_grain)
	_material.set_shader_parameter("dream_mix", _cur_dream_mix)
