class_name BenchScene
extends Node2D
## Optional scenery of the bench: an acoustic panel and objects that stand behind the equipment.

const SURFACES := {"wood": "Madeira", "felt": "Feltro", "studio": "Estúdio"}
const OBJECTS := {"records": "Discos", "covers": "Capas", "cds": "CDs", "lamp": "Luminária"}
const LAMP := "benchLamp"
const DEPTH := 165.0 ## Distance from the front edge of the top.
const PANEL := Vector2(80, 760) ## Distance from the ends of the bench, and height.
const LIT := preload("res://src/view/scenery.gdshader")
## Picture and size; the place is measured from the left end, or from the right one when it is negative.
const PIECES := {
	"records": [preload("res://assets/decorations/vinyl-record.webp"), Vector2(512, 520), 36.0],
	"cds": [preload("res://assets/decorations/compact-discs.webp"), Vector2(250, 224), 582.0],
	"covers": [preload("res://assets/decorations/record-sleeves.webp"), Vector2(548, 552), -288.0],
	"lamp": [preload("res://assets/decorations/desk-lamp.webp"), Vector2(284, 656), -12.0],
}
const BULB := Vector2(135, 187)

var device: Device

var _objects := Node2D.new()
var _glow := Node2D.new()


static func made_for(type: String) -> bool:
	return type == "furnitureTable"


## Place of the light in the bench, or an infinite one without the lamp.
static func lamp_of(of: Device) -> Vector2:
	if not made_for(of.type) or "lamp" not in of.state.get("benchDecorations", []):
		return Vector2.INF
	return _place(of, "lamp").position + BULB


static func _place(of: Device, name: String) -> Rect2:
	var piece: Array = PIECES[name]
	return Rect2(Vector2(piece[2] if piece[2] > 0.0 else of.size.x + piece[2] - piece[1].x, -piece[1].y + 6.0), piece[1])


func _init(new_device: Device) -> void:
	device = new_device
	material = _lit()
	material.set_shader_parameter("foam", true)
	_objects.material = _lit()
	_objects.draw.connect(_draw_objects)
	add_child(_objects)
	_glow.material = CanvasItemMaterial.new()
	_glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.draw.connect(_draw_glow)
	_objects.add_child(_glow)


static func _lit() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = LIT
	return result


func materials() -> Array:
	return [material, _objects.material]


## Everything stands deep in the room, so it moves a little with the point of view.
func look_from(lean: Vector2) -> void:
	position = -lean * (DEPTH + 20.0)
	_objects.position = lean * 20.0


func refresh() -> void:
	queue_redraw()
	_objects.queue_redraw()
	_glow.queue_redraw()


func _draw() -> void:
	if device.state.get("benchBackdrop", false):
		draw_texture_rect(PIECES.covers[0], Rect2(PANEL.x, -PANEL.y, device.size.x - PANEL.x * 2.0, PANEL.y), false)


func _draw_objects() -> void:
	for name: String in OBJECTS:
		if name in device.state.get("benchDecorations", []):
			_objects.draw_texture_rect(PIECES[name][0], _place(device, name), false)


func _draw_glow() -> void:
	var bulb := lamp_of(device)
	if bulb == Vector2.INF:
		return
	_glow.draw_set_transform(bulb, deg_to_rad(-13.0), Vector2(1.0, 0.24))
	for ring in 12:
		_glow.draw_circle(Vector2.ZERO, 112.0 * (1.0 - ring / 14.0), Color(1.0, 0.8, 0.46, 0.09), true, -1.0, true)
