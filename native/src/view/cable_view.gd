class_name CableView
extends Node2D
## A hanging cable: jacket, core and, while carrying audio, moving dashes.

const DASH := preload("res://src/view/dash.gdshader")
const POINTS := 40
const SPECS := { # Jacket width, core width, core colour, dash when idle.
	"rca-r": [4.2, 2.6, "ef4444", Vector2.ZERO], "rca-l": [4.2, 2.6, "f3f4f6", Vector2(7, 4)], "rca": [4.2, 2.6, "ef4444", Vector2.ZERO],
	"p10": [5.5, 3.5, "f59e0b", Vector2(12, 3)], "p2": [2.8, 1.6, "10b981", Vector2(3, 4)], "wire": [7.0, 3.5, "dc2626", Vector2(12, 9)],
}
const JACKETS := {"line": "24415f", "phono": "24523a", "headphone": "4b3268", "amplified": "3a2618"}

var cable: Cable ## Empty while a new cable is being dragged.
var type: String
var bundle := 0.0
var swing := Vector2.ZERO
var slack := 5.0
var active := false
var selected := false
var hovered := false
var signal_kind := "line"
var path := PackedVector2Array()

var _jacket := Line2D.new()
var _core := Line2D.new()


func _init(new_type: String, new_cable: Cable = null) -> void:
	type = new_type
	cable = new_cable
	for line: Line2D in [_jacket, _core]:
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		add_child(line)
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_core.texture = ImageTexture.create_from_image(white)
	_core.texture_mode = Line2D.LINE_TEXTURE_TILE
	_core.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_core.begin_cap_mode = Line2D.LINE_CAP_NONE
	_core.end_cap_mode = Line2D.LINE_CAP_NONE
	_core.material = ShaderMaterial.new()
	_core.material.shader = DASH


## Curve pulled down by the weight of the cable, with the constants of the browser edition.
static func hang(from: Vector2, to: Vector2, pull := Vector2.ZERO, offset := 0.0, looseness := 5.0) -> PackedVector2Array:
	var delta := to - from
	var weight := maxf(48.0, delta.length() * 0.32) + maxf(0.0, -delta.y * 0.2)
	var sag := clampf(weight * (0.12 + clampf(looseness, 0.0, 10.0) * 0.176) + offset, 6.0, 340.0) + pull.y * 0.45
	var side := pull.x * 0.45
	var a := Vector2(from.x + delta.x * 0.18 + side * 0.4, from.y + sag)
	var b := Vector2(to.x - delta.x * 0.18 + side * 0.55, to.y + sag)
	var result := PackedVector2Array()
	for i in POINTS + 1:
		result.append(from.bezier_interpolate(a, b, to, float(i) / POINTS))
	return result


func shape(from: Vector2, to: Vector2) -> void:
	follow(hang(from, to, swing, bundle, slack))


func follow(points: PackedVector2Array) -> void:
	path = points
	_jacket.points = path
	_core.points = path
	queue_redraw()


func restyle() -> void:
	var spec: Array = SPECS.get(type, SPECS.rca)
	var emphasis := 1.18 if selected else 1.1 if hovered else 1.0
	var jacket := Color(JACKETS.get(signal_kind, "5a2a24"))
	if type == "wire":
		jacket = jacket.lerp(Color("18181b"), 0.45)
	_jacket.width = spec[0] * emphasis
	_jacket.default_color = Look.color("accent").lightened(0.45) if selected else jacket
	_core.width = spec[1] * emphasis
	var tint := Color(cable.color) if cable and cable.color != "" else Color(spec[2])
	if cable and not active:
		var grey := tint.get_luminance()
		tint = tint.lerp(Color(grey, grey, grey), 0.72)
		tint.a = 0.34
	_core.default_color = tint
	var dash: Vector2 = spec[3]
	if active:
		dash = Vector2(8, 6) if type == "wire" else Vector2(6, 4)
	_core.material.set_shader_parameter("dash", dash)
	_core.material.set_shader_parameter("width", _core.width)
	_core.material.set_shader_parameter("speed", 28.0 if active else 0.0)
	queue_redraw()


func distance_to(at: Vector2) -> float:
	var nearest := INF
	for i in path.size() - 1:
		nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, path[i], path[i + 1])))
	return nearest


func _draw() -> void:
	if cable == null:
		for i: int in [0, -1]: # Plugs of the cable in hand.
			draw_circle(path[i], 7.0, Color("20262b"))
			draw_circle(path[i], 4.0, Color("d8dee2"))
	elif cable.label != "" and not path.is_empty():
		var at := path[POINTS / 2] + Vector2(0, -9)
		var width := Look.SEMIBOLD.get_string_size(cable.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string_outline(Look.SEMIBOLD, at - Vector2(width / 2, 0), cable.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color("111820"))
		draw_string(Look.SEMIBOLD, at - Vector2(width / 2, 0), cable.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
