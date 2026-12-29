class_name Chart
extends Control
## Curves over frequency, from 20 Hz to 20 kHz.

const MARGIN := Vector4(30, 12, 12, 22)

var low := -90.0
var high := 0.0
var step := 30.0
var curves: Array = [] ## [decibels at equal steps of pitch, colour, width]


func _init(new_low: float, new_high: float, new_step: float, height := 170.0) -> void:
	low = new_low
	high = new_high
	step = new_step
	custom_minimum_size.y = height
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func draw_curves(new_curves: Array) -> void:
	curves = new_curves
	queue_redraw()


func _place(share: float, level: float) -> Vector2:
	var area := size - Vector2(MARGIN.x + MARGIN.z, MARGIN.y + MARGIN.w)
	return Vector2(MARGIN.x + share * area.x, MARGIN.y + (1.0 - clampf(inverse_lerp(low, high, level), 0.0, 1.0)) * area.y)


func _draw() -> void:
	draw_style_box(Look.box(Look.color("control"), 8), Rect2(Vector2.ZERO, size))
	var font := Look.MEDIUM
	var ink := Look.color("secondary")
	var level := low
	while level <= high + 0.01:
		draw_line(_place(0.0, level), _place(1.0, level), Look.color("border", 0.9 if is_zero_approx(level) else 0.4))
		draw_string(font, _place(0.0, level) + Vector2(-MARGIN.x, 4), ("+" if level > 0.0 and low < 0.0 else "") + str(int(level)), HORIZONTAL_ALIGNMENT_RIGHT, MARGIN.x - 5.0, 10, ink)
		level += step
	for mark: Array in [[20.0, "20"], [100.0, "100"], [1000.0, "1k"], [10000.0, "10k"], [20000.0, "20k"]]:
		var share: float = log(mark[0] / 20.0) / log(1000.0)
		draw_line(_place(share, low), _place(share, high), Look.color("border", 0.4))
		draw_string(font, _place(share, low) + Vector2(-20, 15), mark[1], HORIZONTAL_ALIGNMENT_CENTER, 40, 10, ink)
	for curve: Array in curves:
		var points := PackedVector2Array()
		for i in curve[0].size():
			points.append(_place(i / float(curve[0].size() - 1), curve[0][i]))
		if points.size() > 1:
			draw_polyline(points, curve[1], curve[2], true)
