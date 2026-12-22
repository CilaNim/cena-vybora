class_name HeroSprite
extends Sprite2D

## Aged protagonist sprite (18 / 30 / 45 / 60) with 2-frame idle and 2-frame walk animation.

const IDLE_INTERVAL: float = 0.55
const WALK_INTERVAL: float = 0.18

const AGE_TEXTURES: Dictionary = {
	18: preload("res://assets/sprites/hero_18.png"),
	30: preload("res://assets/sprites/hero_30.png"),
	45: preload("res://assets/sprites/hero_45.png"),
	60: preload("res://assets/sprites/hero_60.png"),
}

var _current_age_key: int = -1
var _is_walking: bool = false
var _anim_timer: float = 0.0
var _toggle_frame: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hframes = 4
	vframes = 1
	centered = true
	set_age(18)
	frame = 0


func _process(delta: float) -> void:
	_anim_timer += delta
	var interval: float = WALK_INTERVAL if _is_walking else IDLE_INTERVAL
	if _anim_timer < interval:
		return
	_anim_timer = fmod(_anim_timer, interval)
	_toggle_frame = 1 - _toggle_frame
	if _is_walking:
		frame = 2 + _toggle_frame
		AudioManager.play_sfx("sfx_step", -10.0)
	else:
		frame = _toggle_frame


func set_age(age: int) -> void:
	var age_key: int = 18
	if age >= 55:
		age_key = 60
	elif age >= 43:
		age_key = 45
	elif age >= 25:
		age_key = 30
	if age_key == _current_age_key:
		return
	_current_age_key = age_key
	texture = AGE_TEXTURES[age_key]


func set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	_anim_timer = 0.0
	_toggle_frame = 0
	frame = 2 if _is_walking else 0
