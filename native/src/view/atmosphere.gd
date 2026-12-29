class_name Atmosphere
extends RefCounted
## Time of day, rain, dust and lights of the room, shared by the scenery and by every device.

const PICTURE := Vector2(2304, 720)
const HORIZON := 530.0
const MAX_LIGHTS := 12
const MAX_LAMPS := 8
const TIMES := {
	"dawn": {"light": Color(1.12, 1.08, 1.10), "saturation": 0.84, "night": 0.0, "sky": Color(1.06, 1.04, 1.12), "ambient": Color(0.93, 0.93, 0.96), "window": Color(1.0, 0.87, 0.69), "power": 0.2, "shaft": 0.36},
	"dusk": {"light": Color(0.98, 0.93, 0.88), "saturation": 0.96, "night": 0.0, "sky": Color(1.05, 0.96, 0.87), "ambient": Color(0.84, 0.80, 0.77), "window": Color(1.0, 0.73, 0.49), "power": 0.32, "shaft": 0.5},
	"night": {"light": Color(0.5, 0.55, 0.7), "saturation": 0.8, "night": 1.0, "sky": Color(0.2, 0.25, 0.4), "ambient": Color(0.37, 0.42, 0.55), "window": Color(0.49, 0.64, 0.87), "power": 0.16, "shaft": 0.1},
}
## Window centres and sizes in the picture, and where their light lands on the floor.
const ROOMS := {
	"loft": {"windows": [Rect2(129, 58, 531, 320), Rect2(893, 58, 528, 320), Rect2(1667, 58, 521, 320)], "projection": Vector2(32, 195), "night_top": 30.0},
	"studio": {"windows": [Rect2(436, 95, 1434, 286)], "projection": Vector2(24, 190), "night_top": 30.0},
	"listening": {"windows": [Rect2(9, 40, 625, 466), Rect2(1671, 40, 626, 466)], "projection": Vector2(0, 115), "night_top": 0.0},
}
## Filament position in the device, colour, reach, strength and whether a shade covers it.
const LAMPS := {
	"pendantLamp": [Vector2(252, 237), Color(1.0, 0.75, 0.36), 1550.0, 1.5, 1.0],
	"benchLamp": [Vector2.ZERO, Color(1.0, 0.78, 0.45), 1100.0, 1.1, 1.0],
	"wallLampCage": [Vector2(115, 172), Color(1.0, 0.76, 0.43), 1300.0, 1.1, 0.0],
	"wallLampDome": [Vector2(170, 203), Color(1.0, 0.78, 0.48), 1300.0, 1.4, 1.0],
}

var room := "loft"
var rain := 0.0 ## Current intensity; follows rain_goal.
var rain_goal := 0.0
var dust := 0.0
var depth := 1.0
var lighting := true
var plain := false: set = set_plain ## A flat background instead of a room.
var clock := 0.0
var eye := Vector2.ZERO
var now := {} ## Interpolated entry of TIMES.
var changed := true ## Lights moved or changed since the devices were last lit.

var scenery := ColorRect.new()
var beams := ColorRect.new() ## Behind the equipment.
var near_beams := ColorRect.new() ## In front of it.

var _goal := {}
var _lights: Array[Vector4] = [] ## In world coordinates.
var _colors: Array[Color] = []


func _init() -> void:
	for pair: Array in [[scenery, "room"], [beams, "shafts"], [near_beams, "shafts"]]:
		pair[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair[0].material = ShaderMaterial.new()
		pair[0].material.shader = load("res://src/view/%s.gdshader" % pair[1])
	near_beams.material.set_shader_parameter("plane", 1.0)
	set_scene("loftIllustrated", "dusk", true)


func set_scene(backdrop: String, time: String, at_once := false) -> void:
	room = Look.ROOMS.get(backdrop, "loft")
	_goal = TIMES.get(time, TIMES.dusk)
	if at_once or now.is_empty():
		now = _goal.duplicate()
	for layer in ["image:wide", "outside:outside", "glass:glass"]:
		var file := "res://assets/rooms/%s-%s.%s" % [room, layer.get_slice(":", 1), "png" if layer.begins_with("glass") else "webp"]
		scenery.material.set_shader_parameter(layer.get_slice(":", 0), load(file))
	var dark_view: Texture2D = load("res://assets/rooms/%s-night.webp" % room)
	var density := dark_view.get_width() / PICTURE.x
	scenery.material.set_shader_parameter("dark_view", dark_view)
	scenery.material.set_shader_parameter("dark_area", Vector3(ROOMS[room].night_top, dark_view.get_height() / density, density))
	for layer: ColorRect in [beams, near_beams]:
		layer.material.set_shader_parameter("glass", load("res://assets/rooms/%s-glass.png" % room))
		layer.material.set_shader_parameter("projection", ROOMS[room].projection)
	changed = true


func set_plain(value: bool) -> void:
	plain = value
	scenery.visible = not value
	changed = true


func advance(delta: float, pointer: Vector2, camera: Vector2) -> void:
	var step := 1.0 - exp(-delta * 1.7)
	for key: String in _goal:
		if now[key] != _goal[key]:
			now[key] = lerp(now[key], _goal[key], step)
			if (now[key] is Color and now[key].is_equal_approx(_goal[key])) or (now[key] is float and absf(now[key] - _goal[key]) < 0.002):
				now[key] = _goal[key]
			changed = true
	if rain != rain_goal:
		rain = move_toward(rain, rain_goal, delta * 0.6)
		changed = true
	if rain > 0.0 or dust > 0.0:
		clock = fmod(clock + delta, 3600.0)
	var target := camera + pointer * 0.12
	eye = target if eye.distance_to(target) < 0.0005 else eye.lerp(target, 1.0 - exp(-delta * 7.0))
	_apply()


## How far a point one unit in front of a panel appears from its base. One direction for the whole scene keeps
## the lines that go back parallel; it turns a little with the viewer.
func lean() -> Vector2:
	return Vector2(0.25, 0.24) - eye * depth * Vector2(0.1, 0.06)


func _apply() -> void:
	var material: ShaderMaterial = scenery.material
	material.set_shader_parameter("light", now.light)
	material.set_shader_parameter("sky", now.sky)
	for key in ["saturation", "night"]:
		material.set_shader_parameter(key, now[key])
	for each: ShaderMaterial in [material, beams.material, near_beams.material]:
		each.set_shader_parameter("clock", clock)
		each.set_shader_parameter("eye", eye)
		each.set_shader_parameter("depth", depth)
	material.set_shader_parameter("rain", rain)
	for each: ShaderMaterial in [beams.material, near_beams.material]:
		each.set_shader_parameter("tint", now.window)
		each.set_shader_parameter("strength", now.shaft * (1.0 - rain * 0.55) if lighting else 0.0)
		each.set_shader_parameter("dust", dust)
	near_beams.visible = not plain and (lighting or dust > 0.0)
	beams.visible = near_beams.visible


## Places the room picture and gathers the lights. "area" is the picture in world coordinates.
func arrange(area: Rect2, lamps: Array) -> void:
	_lights.clear()
	_colors.clear()
	var ratio := area.size / PICTURE
	for window: Rect2 in ([] if plain else ROOMS[room].windows):
		var center := area.position + window.get_center() * ratio
		_lights.append(Vector4(center.x, center.y, 3900.0, now.power * (1.0 - rain * 0.4)))
		_colors.append(Color(now.window, 0.0))
	var spots: Array[Vector4] = []
	var tints: Array[Color] = []
	for lamp: Array in lamps.slice(0, MAX_LAMPS): # [type, world position]
		var spec: Array = LAMPS[lamp[0]]
		var at: Vector2 = lamp[1] + spec[0]
		_lights.append(Vector4(at.x, at.y, spec[2], spec[3] * lerpf(0.32, 0.95, 0.0 if plain else now.night)))
		_colors.append(Color(spec[1], spec[4]))
		var spot := (at - area.position) / ratio
		spots.append(Vector4(spot.x, spot.y, spec[2] / ratio.x, spec[3] * lerpf(0.55, 1.25, now.night)))
		tints.append(Color(spec[1], spec[4]))
	scenery.material.set_shader_parameter("lamp_count", spots.size())
	spots.resize(MAX_LAMPS)
	tints.resize(MAX_LAMPS)
	scenery.material.set_shader_parameter("lamps", spots)
	scenery.material.set_shader_parameter("lamp_colors", tints)
	changed = true


## Sends the lights to the material of a device, in the coordinates of the window.
func light_material(material: ShaderMaterial, origin: Vector2, zoom: float) -> void:
	if not lighting:
		material.set_shader_parameter("light_count", 0)
		material.set_shader_parameter("ambient", Color.WHITE)
		return
	var placed: Array[Vector4] = []
	for light in _lights:
		placed.append(Vector4(origin.x + light.x * zoom, origin.y + light.y * zoom, light.z * zoom, light.w))
	var tints := _colors.duplicate()
	material.set_shader_parameter("light_count", mini(placed.size(), MAX_LIGHTS))
	placed.resize(MAX_LIGHTS)
	tints.resize(MAX_LIGHTS)
	material.set_shader_parameter("lights", placed)
	material.set_shader_parameter("light_colors", tints)
	material.set_shader_parameter("ambient", ambient())


## How many of the lights are windows; they come first.
func window_count() -> int:
	return 0 if plain else ROOMS[room].windows.size()


func ambient() -> Color:
	return Color(0.96, 0.96, 0.96) if plain else now.ambient


## Direction in which a shadow falls, longer when one light dominates.
func shadow_at(point: Vector2) -> Vector2:
	var sum := Vector2(0.0, 0.35)
	for light in _lights:
		var away := point - Vector2(light.x, light.y)
		var distance := maxf(away.length(), 1.0)
		sum += away / distance * light.w * maxf(0.0, 1.0 - distance / light.z)
	return sum.limit_length(1.4)
