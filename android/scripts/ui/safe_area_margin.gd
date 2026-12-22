class_name SafeAreaMarginContainer
extends MarginContainer

## Applies DisplayServer.get_display_safe_area() insets converted into canvas_items coordinates.

@export var base_left: int = 8
@export var base_top: int = 6
@export var base_right: int = 8
@export var base_bottom: int = 6


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_safe_area()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(apply_safe_area):
		vp.size_changed.connect(apply_safe_area)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED or what == NOTIFICATION_RESIZED:
		apply_safe_area()


func apply_safe_area() -> void:
	var inset_l: int = 0
	var inset_t: int = 0
	var inset_r: int = 0
	var inset_b: int = 0

	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win_size: Vector2i = DisplayServer.window_get_size()
		var win_pos: Vector2i = DisplayServer.window_get_position()
		var vp_size: Vector2 = get_viewport_rect().size
		if win_size.x > 0 and win_size.y > 0 and vp_size.x > 0.0 and vp_size.y > 0.0:
			var scale_x: float = vp_size.x / float(win_size.x)
			var scale_y: float = vp_size.y / float(win_size.y)
			inset_l = int(ceilf(maxf(0.0, float(safe.position.x - win_pos.x) * scale_x)))
			inset_t = int(ceilf(maxf(0.0, float(safe.position.y - win_pos.y) * scale_y)))
			inset_r = int(ceilf(maxf(0.0, float((win_pos.x + win_size.x) - safe.end.x) * scale_x)))
			inset_b = int(ceilf(maxf(0.0, float((win_pos.y + win_size.y) - safe.end.y) * scale_y)))

	add_theme_constant_override("margin_left", base_left + inset_l)
	add_theme_constant_override("margin_top", base_top + inset_t)
	add_theme_constant_override("margin_right", base_right + inset_r)
	add_theme_constant_override("margin_bottom", base_bottom + inset_b)
