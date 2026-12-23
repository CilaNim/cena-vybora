class_name HeroSprite
extends Sprite2D

## Aged protagonist sprite across 6 life stages (infant, child, teen, young, adult/middle, elder).

const IDLE_INTERVAL: float = 0.55
const WALK_INTERVAL: float = 0.18

const STAGE_TEXTURES: Dictionary = {
	"infant": preload("res://assets/sprites/hero_baby.png"),
	"child": preload("res://assets/sprites/hero_child.png"),
	"teen": preload("res://assets/sprites/hero_teen.png"),
	"young": preload("res://assets/sprites/hero_adult.png"),
	"adult": preload("res://assets/sprites/hero_adult.png"),
	"middle": preload("res://assets/sprites/hero_middle.png"),
	"elder": preload("res://assets/sprites/hero_elder.png"),
}

var _current_stage_key: String = ""
var _is_walking: bool = false
var _anim_timer: float = 0.0
var _toggle_frame: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hframes = 4
	vframes = 1
	centered = true
	set_stage("infant")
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
		AudioManager.play_sfx("sfx_step", -11.0)
	else:
		frame = _toggle_frame


func set_stage(stage_key: String, target_age: int = -1) -> void:
	var key: String = stage_key
	if key == "adult" and target_age >= 45:
		key = "middle"
	if not STAGE_TEXTURES.has(key):
		key = "adult"
	if key == _current_stage_key:
		return
	_current_stage_key = key
	texture = STAGE_TEXTURES[key]


func set_age(target_age: int) -> void:
	if target_age <= 2:
		set_stage("infant", target_age)
	elif target_age <= 6:
		set_stage("child", target_age)
	elif target_age <= 17:
		set_stage("teen", target_age)
	elif target_age <= 25:
		set_stage("young", target_age)
	elif target_age <= 44:
		set_stage("adult", target_age)
	elif target_age <= 59:
		set_stage("middle", target_age)
	else:
		set_stage("elder", target_age)


func set_walking(walking: bool) -> void:
	if _is_walking == walking:
		return
	_is_walking = walking
	_anim_timer = 0.0
	_toggle_frame = 0
	frame = 2 if _is_walking else 0
