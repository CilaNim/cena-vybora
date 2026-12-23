class_name ParallaxStage
extends Control

## Seamless 3-layer horizontal parallax stage expanding cleanly across 16:9 and 20:9 displays.

const LAYER_WIDTH: float = 640.0
const LAYER_HEIGHT: float = 200.0
const SCROLL_SPEEDS: Dictionary = {
	"sky": 10.0,
	"mid": 28.0,
	"ground": 58.0,
}

@export var vertical_offset: float = 0.0

var _textures: Dictionary = {"sky": null, "mid": null, "ground": null}
var _offsets: Dictionary = {"sky": 0.0, "mid": 0.0, "ground": 0.0}
var _scrolling: bool = false
var _current_bg: String = ""
var _cache: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_background("bg_nursery")


func _process(delta: float) -> void:
	if not _scrolling:
		return
	for layer_name in ["sky", "mid", "ground"]:
		var next_offset: float = float(_offsets[layer_name]) + float(SCROLL_SPEEDS[layer_name]) * delta
		_offsets[layer_name] = fmod(next_offset, LAYER_WIDTH)
	queue_redraw()


func set_background(bg_name: String) -> void:
	if bg_name == _current_bg and _textures["sky"] != null:
		return
	_current_bg = bg_name
	for layer_name in ["sky", "mid", "ground"]:
		var tex_path: String = "res://assets/backgrounds/%s_%s.png" % [bg_name, layer_name]
		if not _cache.has(tex_path):
			if ResourceLoader.exists(tex_path):
				_cache[tex_path] = load(tex_path)
			else:
				push_error("Missing parallax texture: %s" % tex_path)
				_cache[tex_path] = null
		_textures[layer_name] = _cache[tex_path]
	queue_redraw()


func set_scrolling(active: bool) -> void:
	_scrolling = active


func _draw() -> void:
	var view_w: float = maxf(size.x, LAYER_WIDTH)
	for layer_name in ["sky", "mid", "ground"]:
		var tex: Texture2D = _textures[layer_name]
		if tex == null:
			continue
		var offset_px: float = floorf(float(_offsets[layer_name]))
		var x: float = -offset_px
		while x < view_w:
			draw_texture_rect(tex, Rect2(Vector2(x, vertical_offset), Vector2(LAYER_WIDTH, LAYER_HEIGHT)), false)
			x += LAYER_WIDTH
