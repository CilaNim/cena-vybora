class_name LifeGraph
extends Control

## Pixel-crisp line graph plotting yearly_history in EndingScreen ("stats" or "body" mode).

var _points: Array[Dictionary] = []
var _mode: String = "stats" # "stats" | "body"

const COL_BG: Color = Color("#181425")
const COL_GRID: Color = Color("#3a4466")
const COL_TEXT: Color = Color("#8b9bb4")
const COL_HEALTH: Color = Color("#63c74d")
const COL_MIND: Color = Color("#2ce8f5")
const COL_MONEY: Color = Color("#feae34")
const COL_WEIGHT: Color = Color("#e4a672")


func _ready() -> void:
	custom_minimum_size = Vector2(200, 96)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_data(points: Array[Dictionary]) -> void:
	_points = points.duplicate(true)
	queue_redraw()


func set_graph_mode(mode: String) -> void:
	_mode = "body" if mode == "body" else "stats"
	queue_redraw()


func get_graph_mode() -> String:
	return _mode


func _draw() -> void:
	var w: float = maxf(size.x, 120.0)
	var h: float = maxf(size.y, 70.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), COL_BG, true)
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), COL_GRID, false, 1.0)

	var pad_l: float = 10.0
	var pad_r: float = 8.0
	var pad_t: float = 18.0
	var pad_b: float = 18.0
	var plot_w: float = maxf(10.0, w - pad_l - pad_r)
	var plot_h: float = maxf(10.0, h - pad_t - pad_b)

	# Gridlines
	for gi in range(5):
		var gy: float = pad_t + plot_h * float(gi) / 4.0
		draw_line(Vector2(pad_l, gy), Vector2(w - pad_r, gy), Color(0.227, 0.267, 0.4, 0.55), 1.0)
	for gx_i in range(5):
		var gx: float = pad_l + plot_w * float(gx_i) / 4.0
		draw_line(Vector2(gx, pad_t), Vector2(gx, h - pad_b), Color(0.227, 0.267, 0.4, 0.35), 1.0)

	var font: Font = ThemeDB.fallback_font
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null and theme.default_font != null:
		font = theme.default_font

	# Legend top row
	if _mode == "stats":
		_draw_legend_item(font, Vector2(pad_l, 12.0), COL_HEALTH, "Здор.")
		_draw_legend_item(font, Vector2(pad_l + 68.0, 12.0), COL_MIND, "Расс.")
		_draw_legend_item(font, Vector2(pad_l + 136.0, 12.0), COL_MONEY, "Деньги")
	else:
		_draw_legend_item(font, Vector2(pad_l, 12.0), COL_HEALTH, "Рост (см)")
		_draw_legend_item(font, Vector2(pad_l + 96.0, 12.0), COL_WEIGHT, "Вес (кг)")

	if _points.is_empty():
		draw_string(font, Vector2(pad_l + 8.0, h * 0.55), "Нет данных графика", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
		return

	var min_age: float = float(_points[0].get("age", 0))
	var max_age: float = float(_points[_points.size() - 1].get("age", 1))
	if max_age <= min_age:
		max_age = min_age + 1.0

	if _mode == "stats":
		_draw_series("health", 0.0, 100.0, COL_HEALTH, min_age, max_age, pad_l, pad_t, plot_w, plot_h)
		_draw_series("mind", 0.0, 100.0, COL_MIND, min_age, max_age, pad_l, pad_t, plot_w, plot_h)
		_draw_series("money", 0.0, 100.0, COL_MONEY, min_age, max_age, pad_l, pad_t, plot_w, plot_h)
	else:
		_draw_series("height_cm", 45.0, 195.0, COL_HEALTH, min_age, max_age, pad_l, pad_t, plot_w, plot_h)
		_draw_series("weight_kg", 3.0, 130.0, COL_WEIGHT, min_age, max_age, pad_l, pad_t, plot_w, plot_h)

	# Age axis ticks
	draw_string(font, Vector2(pad_l, h - 4.0), "%dл" % int(min_age), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	var mid_age: int = int(round((min_age + max_age) * 0.5))
	draw_string(font, Vector2(pad_l + plot_w * 0.5 - 12.0, h - 4.0), "%dл" % mid_age, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	draw_string(font, Vector2(w - pad_r - 30.0, h - 4.0), "%dл" % int(max_age), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)


func _draw_legend_item(font: Font, pos: Vector2, col: Color, label_text: String) -> void:
	draw_rect(Rect2(pos.x, pos.y - 7.0, 8.0, 4.0), col, true)
	draw_string(font, Vector2(pos.x + 11.0, pos.y), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


func _draw_series(
	key: String,
	min_v: float,
	max_v: float,
	col: Color,
	min_age: float,
	max_age: float,
	pad_l: float,
	pad_t: float,
	plot_w: float,
	plot_h: float
) -> void:
	var pts := PackedVector2Array()
	var span_v: float = maxf(1.0, max_v - min_v)
	var span_a: float = maxf(1.0, max_age - min_age)
	for entry in _points:
		var a: float = float(entry.get("age", 0))
		var v: float = clampf(float(entry.get(key, min_v)), min_v, max_v)
		var px: float = pad_l + ((a - min_age) / span_a) * plot_w
		var py: float = pad_t + plot_h - ((v - min_v) / span_v) * plot_h
		pts.append(Vector2(px, py))

	if pts.size() == 1:
		draw_rect(Rect2(pts[0] - Vector2(2, 2), Vector2(4, 4)), col, true)
	elif pts.size() >= 2:
		draw_polyline(pts, col, 2.0, false)
		draw_rect(Rect2(pts[pts.size() - 1] - Vector2(2, 2), Vector2(4, 4)), col, true)
