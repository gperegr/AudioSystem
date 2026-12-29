class_name GroundView
extends Node2D
## Shadow and reflection of one device on the floor, under everything else.

const SHADER := preload("res://src/view/ground.gdshader")
const REFLECTION := {"loft": 0.17, "studio": 0.03, "listening": 0.14} ## Polished concrete, carpet and varnished wood.
const BEHIND := 230.0 ## Room above the floor line for the floor behind the front.
const HIGHEST := 800.0 ## Equipment higher than this leaves no visible shadow on the floor.

var device: Device
var _atlas: Texture2D
var _line := 0.0


func _init(new_device: Device) -> void:
	device = new_device
	_atlas = load("res://assets/equipment/%s.webp" % device.type)
	material = ShaderMaterial.new()
	material.shader = SHADER
	var body: Array = device.definition.atlas[int(device.definition.body.on)]
	var scale_of: float = device.definition.scale
	var corner := Vector2(body[0] - device.definition.origin[0] * scale_of, body[1] - device.definition.origin[1] * scale_of)
	var sheet := _atlas.get_size()
	material.set_shader_parameter("region", Vector4(corner.x / sheet.x, corner.y / sheet.y, device.size.x * scale_of / sheet.x, device.size.y * scale_of / sheet.y))
	material.set_shader_parameter("device_size", device.size)
	Solids.send(material, Solids.of(device))


func light(air: Atmosphere, origin: Vector2, zoom: float) -> void:
	air.light_material(material, origin, zoom)
	var gap := Placement.bounds().end.y - position.y - device.size.y
	visible = air.lighting and not air.plain and not Library.is_lamp(device.type) and gap < HIGHEST
	material.set_shader_parameter("window_count", air.window_count())
	material.set_shader_parameter("reflection", REFLECTION[air.room] if gap < 60.0 else 0.0)
	if _line != device.size.y + gap:
		_line = device.size.y + gap
		material.set_shader_parameter("floor_line", _line)
		queue_redraw()


func _draw() -> void:
	var reach := minf(900.0, 260.0 + device.size.y)
	var below := Placement.world_size().y - Placement.bounds().end.y
	draw_texture_rect(_atlas, Rect2(-reach, _line - BEHIND, device.size.x + reach * 2.0, BEHIND + below), false)
