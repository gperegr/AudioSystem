class_name ControlView
extends Node2D
## The knobs, keys, switches, faders and sockets of one device, modelled by controls.gdshader, with their
## lettering. A three-dimensional edition can build meshes from the same list.

const SOLIDS := preload("res://src/view/controls.gdshader")
const INK := preload("res://src/view/lettering.gdshader")
const KINDS := {"knob": 0, "key": 1, "rocker": 2, "lever": 3, "fader": 4, "slide": 5, "jack": 6}
const FINISHES := {"graphite": 0, "aluminium": 1, "bakelite": 2, "brass": 3, "ivory": 4, "green": 5}
const MAX_CONTROLS := 48
const REACH := Vector2(1.4, 6.0) ## Room around a control for its shadow and its perspective: share of its height, and margin.
const KEY_HEIGHT := 5.0
const SWEEP := deg_to_rad(270.0)
const FACES := {
	"Figtree-SemiBold": preload("res://assets/fonts/Figtree-SemiBold.ttf"),
	"SairaSemiCondensed-SemiBold": preload("res://assets/fonts/SairaSemiCondensed-SemiBold.ttf"),
	"Jost-SemiBold": preload("res://assets/fonts/Jost-SemiBold.ttf"),
	"Inter-SemiBold": preload("res://assets/fonts/Inter-SemiBold.otf"),
}
const SPACING := 0.055
const DARK_KEYS := ["graphite", "bakelite", "green"]

var device: Device
var text_scale := 2.0: set = set_text_scale

var _items: Array
var _states: Array[Vector4] = []
var _goals: Array[Vector4] = []
var _solids := Node2D.new()
var _print := Node2D.new() ## On the panel.
var _legends := Node2D.new() ## On the keys.


func _init(new_device: Device) -> void:
	device = new_device
	_items = device.definition.get("hardware", []).slice(0, MAX_CONTROLS)
	for pair: Array in [[_print, INK, _draw_print], [_solids, SOLIDS, _draw_solids], [_legends, INK, _draw_legends]]:
		pair[0].material = ShaderMaterial.new()
		pair[0].material.shader = pair[1]
		pair[0].draw.connect(pair[2])
		add_child(pair[0])
	_legends.material.set_shader_parameter("height", KEY_HEIGHT * 0.8)
	_describe()
	refresh()
	_states = _goals.duplicate()
	_send()


func materials() -> Array:
	return [_print.material, _solids.material, _legends.material]


func set_text_scale(value: float) -> void:
	text_scale = value
	_print.queue_redraw()
	_legends.queue_redraw()


func cast_shadow(direction: Vector2) -> void:
	_solids.material.set_shader_parameter("cast", direction)


func _describe() -> void:
	var shapes: Array[Vector4] = []
	var places: Array[Vector4] = []
	var tints: Array[Color] = []
	for item: Dictionary in _items:
		var area := _area(item)
		var half := area.size / 2.0
		shapes.append(Vector4(KINDS[item.shape], FINISHES[item.finish], half.x, half.y))
		places.append(Vector4(area.get_center().x, area.get_center().y, _height(item, half), 0.0))
		tints.append(Color(item.tint))
	shapes.resize(MAX_CONTROLS)
	places.resize(MAX_CONTROLS)
	tints.resize(MAX_CONTROLS)
	_solids.material.set_shader_parameter("shapes", shapes)
	_solids.material.set_shader_parameter("places", places)
	_solids.material.set_shader_parameter("tints", tints)


static func _area(item: Dictionary) -> Rect2:
	return Rect2(item.rect[0], item.rect[1], item.rect[2], item.rect[3])


static func _height(item: Dictionary, half: Vector2) -> float:
	match item.shape:
		"knob": return clampf(half.x * 0.62, 7.0, 16.0)
		"rocker": return 6.0
		"lever": return 12.0
		"fader": return 8.5
		"slide": return 5.5
		"jack": return 3.2
	return KEY_HEIGHT


func _control(item: Dictionary) -> Dictionary:
	return device.definition.controls[int(item.control)] if int(item.control) >= 0 else {}


## Follows the settings of the device; the controls travel to their new places in animate().
func refresh() -> void:
	_goals.clear()
	_print.queue_redraw()
	_legends.queue_redraw()
	for item: Dictionary in _items:
		var state := Vector4(0.0, 0.0, 1.0 if item.get("across", false) else 0.0, 1.0 if item.get("round", false) else 0.0)
		var control := _control(item)
		var value: Variant = device.setting(control.path) if control else null
		match item.shape:
			"knob": state.x = _angle(control, value) if control else 0.0
			"fader": state.x = lerpf(item.rect[3] / 2.0 - 6.0, 6.0 - item.rect[3] / 2.0, _share(control, value)) if control else 0.0
			"rocker": state.x = 1.0 if device.powered else -1.0
			"slide":
				var values: Array = control.get("values", []) if control.get("path", "powered") != "powered" else [false, true]
				state.x = lerpf(-1.0, 1.0, float(_place(values, device.powered if values == [false, true] else value)) / maxf(1.0, values.size() - 1))
			"lever":
				var values: Array = control.values if control and control.path != "powered" else [false, true]
				var index := _place(values, value)
				state.x = lerpf(1.0, -1.0, float(index) / maxf(1.0, values.size() - 1))
			"key":
				var active := _is_active(item, control, value)
				var momentary: bool = item.pair or item.icon != ""
				state.x = 1.0 if active and not momentary else 0.0
				state.y = 1.0 if active and device.powered else 0.0
		_goals.append(state)
	_goals.resize(MAX_CONTROLS)


func _is_active(item: Dictionary, control: Dictionary, value: Variant) -> bool:
	if item.pair:
		return device.paired != null
	if control.is_empty():
		return false
	if control.kind == "action":
		var phase: String = device.mechanism.phase if device.mechanism else "idle"
		return phase not in ["idle", "raised", "returning"] if control.path == "start" else phase == "raised" if control.path == "lift" else false
	if control.kind == "cycle" and not value is bool:
		return _place(control.values, value) > 0
	if control.kind == "select":
		return _place(control.values, value) >= 0
	return value is bool and value


static func _place(values: Array, value: Variant) -> int:
	for i in values.size():
		if typeof(values[i]) == typeof(value) and values[i] == value:
			return i
		if (values[i] is float or values[i] is int) and (value is float or value is int) and is_equal_approx(values[i], value):
			return i
	return -1


static func _share(control: Dictionary, value: Variant) -> float:
	return clampf(inverse_lerp(control.min, control.max, float(value)), 0.0, 1.0) if value != null else 0.0


static func _steps(control: Dictionary) -> int:
	return roundi((control.max - control.min) / control.step) if control and control.step >= 1.0 and control.max - control.min <= 6.0 * control.step else 0


## Selectors with few positions keep them close together at the top.
static func _sweep(control: Dictionary) -> float:
	var steps := _steps(control)
	return minf(SWEEP, deg_to_rad(50.0) * steps) if steps > 0 else SWEEP


static func _angle(control: Dictionary, value: Variant) -> float:
	return (_share(control, value) - 0.5) * _sweep(control)


func animate(delta: float) -> void:
	if _states == _goals:
		return
	var step := 1.0 - exp(-delta * 26.0)
	for i in _items.size():
		_states[i] = _goals[i] if _states[i].distance_to(_goals[i]) < 0.004 else _states[i].lerp(_goals[i], step)
	_send()


func _send() -> void:
	_solids.material.set_shader_parameter("states", _states)


func _draw_solids() -> void:
	for i in _items.size():
		var area := _area(_items[i])
		area = area.grow(_height(_items[i], area.size / 2.0) * REACH.x + REACH.y)
		var corners := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
		_solids.draw_polygon(corners, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2(i + 0.1, 0), Vector2(i + 0.9, 0), Vector2(i + 0.9, 1), Vector2(i + 0.1, 1)]))


# Lettering

func _write(on: Node2D, text: String, face: Font, size: float, ink: Color, left: float, middle: float, centred := false) -> void:
	var line := TextLine.new()
	var pixels := maxi(1, roundi(size * text_scale))
	var spaced := FontVariation.new()
	spaced.base_font = face
	spaced.spacing_glyph = roundi(pixels * SPACING)
	line.add_string(English.of(text), spaced, pixels)
	var ratio := size / pixels
	var width := line.get_line_width() * ratio - pixels * SPACING * ratio
	# Capitals sit in the middle of the place, whatever the ascent of the family.
	var top := middle - (line.get_line_ascent() - pixels * 0.35) * ratio
	on.draw_set_transform(Vector2(left - (width / 2.0 if centred else 0.0), top), 0.0, Vector2.ONE * ratio)
	line.draw(on.get_canvas_item(), Vector2.ZERO, ink)
	on.draw_set_transform(Vector2.ZERO)


func _draw_print() -> void:
	for label: Dictionary in device.definition.get("lettering", []):
		if label.has("grille") and (label.grille == "behind") != bool(device.grille_off):
			continue
		if label.has("path"): # The word follows the position of a switch.
			_write(_print, label.words[int(device.setting(label.path))], FACES[label.face], label.size, Color(label.ink), label.at[0], label.at[1], true)
			continue
		if device.type == "audioInterface4" and label.text in ["1", "2"]: # The outputs for headphones.
			_print.draw_texture_rect(Icons.get_icon("sound", 40), Rect2(label.at[0] - 13.0, label.at[1] - 5.5, 11, 11), false, Color(label.ink))
		_write(_print, label.text, FACES[label.face], label.size, Color(label.ink), label.at[0], label.at[1])
	for item: Dictionary in _items:
		if item.shape == "knob":
			_draw_scale(item)
		elif item.shape == "fader":
			var area := _area(item)
			for i in 5:
				var y := lerpf(area.position.y + 6.0, area.end.y - 6.0, i / 4.0)
				var reach := 5.0 if i % 2 == 0 else 3.0
				for side: float in [-1.0, 1.0]:
					var from := area.get_center().x + side * (area.size.x / 2.0 + 1.0)
					_print.draw_line(Vector2(from, y), Vector2(from + side * reach, y), Color(_ink(), 0.7), 0.6, true)


func _ink() -> Color:
	var lettering: Array = device.definition.get("lettering", [])
	return Color(lettering[0].ink) if lettering else Color("e6ecee")


func _draw_scale(item: Dictionary) -> void:
	var control := _control(item)
	if control.is_empty():
		return
	var area := _area(item)
	var radius := area.size.x / 2.0
	var steps := _steps(control)
	var small := radius < 16.0
	var count := steps if steps > 0 else 2 if small else 10
	var sweep := _sweep(control)
	for i in count + 1:
		var direction := Vector2.UP.rotated((float(i) / count - 0.5) * sweep)
		var main := steps > 0 or small or i % 5 == 0
		_print.draw_line(area.get_center() + direction * (radius + 1.6), area.get_center() + direction * (radius + (4.6 if main and not small else 3.6)), Color(_ink(), 0.95 if main else 0.6), 0.9 if main else 0.6, true)


func _draw_legends() -> void:
	for item: Dictionary in _items:
		var area := _area(item)
		var middle := area.get_center()
		var ink := Color("eef2f3") if item.finish in DARK_KEYS else Color("1d1a15")
		if item.shape == "key":
			if item.legend != "":
				var face: Font = FACES["Figtree-SemiBold"]
				var size := minf(8.2, area.size.y * 0.4)
				var room := area.size.x - 9.0
				var wide: float = face.get_string_size(item.legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0 + SPACING * str(item.legend).length()
				_write(_legends, item.legend, face, minf(size, room / wide), ink, middle.x, middle.y - area.size.y * 0.08, true)
			elif item.icon != "":
				_draw_icon(item.icon, middle - Vector2(0, area.size.y * 0.05), minf(area.size.x, area.size.y) * 0.4, ink)
		elif item.shape == "rocker":
			var axis := Vector2.RIGHT if item.across else Vector2.DOWN
			var reach: float = (area.size.x if item.across else area.size.y) * 0.21
			var mark := Color(item.tint) if device.powered else Color("b9c0c4")
			var along := Vector2.DOWN if item.across else Vector2.DOWN
			_legends.draw_line(middle - axis * reach - along * 2.0, middle - axis * reach + along * 2.0, mark, 1.0, true)
			_legends.draw_arc(middle + axis * reach, 1.9, 0.0, TAU, 20, Color("b9c0c4"), 0.8, true)


func _draw_arrow(at: Vector2, half: float, side: float, ink: Color, bar: bool) -> void:
	_legends.draw_colored_polygon(PackedVector2Array([at + Vector2(-side * half * 0.7, -half * 0.85), at + Vector2(side * half * 0.8, 0), at + Vector2(-side * half * 0.7, half * 0.85)]), ink)
	if bar:
		_legends.draw_rect(Rect2(at + Vector2(side * half * 1.05 - half * 0.15, -half * 0.85), Vector2(half * 0.3, half * 1.7)), ink)


func _draw_icon(icon: String, at: Vector2, size: float, ink: Color) -> void:
	var half := size / 2.0
	match icon:
		"transport":
			_legends.draw_colored_polygon(PackedVector2Array([at + Vector2(-half * 1.5, -half * 0.8), at + Vector2(-half * 0.2, 0), at + Vector2(-half * 1.5, half * 0.8)]), ink)
			for x in [0.35, 1.0]:
				_legends.draw_rect(Rect2(at.x + half * x, at.y - half * 0.8, half * 0.38, half * 1.6), ink)
		"minus", "plus":
			_legends.draw_line(at - Vector2(half * 0.8, 0), at + Vector2(half * 0.8, 0), ink, 1.2, true)
			if icon == "plus":
				_legends.draw_line(at - Vector2(0, half * 0.8), at + Vector2(0, half * 0.8), ink, 1.2, true)
		"usb":
			var end := at + Vector2(0, half * 1.1)
			_legends.draw_line(end, at - Vector2(0, half * 0.8), ink, 0.9, true)
			_legends.draw_colored_polygon(PackedVector2Array([at + Vector2(-half * 0.32, -half * 0.7), at + Vector2(0, -half * 1.3), at + Vector2(half * 0.32, -half * 0.7)]), ink)
			_legends.draw_polyline(PackedVector2Array([at + Vector2(0, half * 0.7), at + Vector2(-half * 0.7, half * 0.2), at + Vector2(-half * 0.7, -half * 0.15)]), ink, 0.8, true)
			_legends.draw_polyline(PackedVector2Array([at + Vector2(0, half * 0.35), at + Vector2(half * 0.7, -half * 0.1), at + Vector2(half * 0.7, -half * 0.45)]), ink, 0.8, true)
			_legends.draw_circle(end, half * 0.28, ink, true, -1.0, true)
			_legends.draw_circle(at + Vector2(-half * 0.7, -half * 0.2), half * 0.24, ink, true, -1.0, true)
			_legends.draw_rect(Rect2(at + Vector2(half * 0.48, -half * 0.75), Vector2.ONE * half * 0.45), ink)
		"home":
			_legends.draw_polyline(PackedVector2Array([at + Vector2(-half * 1.1, 0), at + Vector2(0, -half), at + Vector2(half * 1.1, 0)]), ink, 1.0, true)
			_legends.draw_polyline(PackedVector2Array([at + Vector2(-half * 0.75, -half * 0.3), at + Vector2(-half * 0.75, half * 0.9), at + Vector2(half * 0.75, half * 0.9), at + Vector2(half * 0.75, -half * 0.3)]), ink, 1.0, true)
		"mute":
			_legends.draw_colored_polygon(PackedVector2Array([at + Vector2(-half, -half * 0.35), at + Vector2(-half * 0.6, -half * 0.35), at + Vector2(-half * 0.05, -half * 0.85), at + Vector2(-half * 0.05, half * 0.85), at + Vector2(-half * 0.6, half * 0.35), at + Vector2(-half, half * 0.35)]), ink)
			for side: float in [-1.0, 1.0]:
				_legends.draw_line(at + Vector2(half * 0.35, -half * 0.4 * side), at + Vector2(half * 1.1, half * 0.4 * side), ink, 1.0, true)
		"play", "right", "forward":
			_draw_arrow(at, half, 1.0, ink, icon == "forward")
		"left", "back":
			_draw_arrow(at, half, -1.0, ink, icon == "back")
		"rewind", "wind":
			for shift: float in [-0.75, 0.75]:
				_draw_arrow(at + Vector2(shift * half, 0), half, -1.0 if icon == "rewind" else 1.0, ink, false)
		"stop":
			_legends.draw_rect(Rect2(at - Vector2.ONE * half * 0.75, Vector2.ONE * half * 1.5), ink)
		"lift":
			for side: float in [-1.0, 1.0]:
				var middle := at + Vector2(side * half * 1.0, 0)
				_legends.draw_colored_polygon(PackedVector2Array([middle + Vector2(0, side * half * 0.7), middle + Vector2(-half * 0.7, -side * half * 0.5), middle + Vector2(half * 0.7, -side * half * 0.5)]), ink)
		"lid":
			_legends.draw_polyline(PackedVector2Array([at + Vector2(-half, half * 0.8), at + Vector2(half * 0.9, half * 0.8), at + Vector2(half * 0.9, half * 0.1), at + Vector2(-half, half * 0.1), at + Vector2(-half, half * 0.8)]), ink, 0.9, true)
			_legends.draw_polyline(PackedVector2Array([at + Vector2(-half, half * 0.1), at + Vector2(-half * 0.5, -half), at + Vector2(half * 1.2, -half), at + Vector2(half * 0.9, half * 0.1)]), ink, 0.9, true)
		"led", "light":
			_legends.draw_circle(at, maxf(1.6, half * 0.42), Color(ink, 0.9), true, -1.0, true)
		"power":
			_legends.draw_arc(at, half * 0.85, deg_to_rad(-55), deg_to_rad(235), 28, ink, 1.1, true)
			_legends.draw_line(at - Vector2(0, half * 1.15), at - Vector2(0, half * 0.1), ink, 1.1, true)
		"bluetooth":
			var shape := [Vector2(-0.5, -0.45), Vector2(0.5, 0.5), Vector2(0, 1), Vector2(0, -1), Vector2(0.5, -0.5), Vector2(-0.5, 0.45)]
			_legends.draw_polyline(PackedVector2Array(shape.map(func(point: Vector2) -> Vector2: return at + point * half)), ink, 1.1, true)
