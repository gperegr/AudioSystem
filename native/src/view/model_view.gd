class_name ModelView
extends Node2D
## Solids that stand on a cabinet, drawn by model.gdshader: across, down and into the room, in the units of the
## device. The same solids can become meshes later.

const SOLIDS := preload("res://src/view/model.gdshader")
const MAX_SOLIDS := 64
enum {ROD, CYLINDER, BLOCK}
enum {METAL, PAINT, RUBBER, VINYL, DOTTED, KNURLED, CARBON, LAMP, DIAL, SLATS, NOTCHED, BRUSHED, GLASS}

var _solids: Array[Array] = []


func make_material() -> void:
	material = ShaderMaterial.new()
	material.shader = SOLIDS


func _rod(from: Vector3, to: Vector3, radius: float, material: int, tint: Color) -> void:
	_solids.append([ROD, material, from, radius, to, 0.0, 0.0, 0.0, tint])


func _cylinder(from: Vector3, to: Vector3, radius: float, material: int, tint: Color) -> void:
	_solids.append([CYLINDER, material, from, radius, to, 0.0, 0.0, 0.0, tint])


## A cylinder standing on something at "low".
func _stand(x: float, low: float, z: float, tall: float, radius: float, material: int, tint: Color) -> void:
	_cylinder(Vector3(x, low, z), Vector3(x, low - tall, z), radius, material, tint)


func _block(middle: Vector3, size: Vector3, material: int, tint: Color, along := Vector3.RIGHT, roll := 1.2) -> void:
	_solids.append([BLOCK, material, middle, size.x / 2.0, along, size.z / 2.0, size.y / 2.0, roll, tint])


## "shorten" is the depth on the screen of one unit into the room; "plinth" is the left, the right, the height and the
## depth of what they stand on, which receives their shadows.
func send_solids(shorten: float, plinth: Vector4) -> void:
	var heads: Array[Vector4] = []
	var tails: Array[Vector4] = []
	var kinds: Array[Vector4] = []
	var tints: Array[Color] = []
	for each: Array in _solids:
		heads.append(Vector4(each[2].x, each[2].y, each[2].z, each[3]))
		tails.append(Vector4(each[4].x, each[4].y, each[4].z, each[5]))
		kinds.append(Vector4(each[0], each[1], each[6], each[7]))
		tints.append(each[8])
	assert(heads.size() <= MAX_SOLIDS)
	material.set_shader_parameter("solid_count", heads.size())
	for each: Array in [heads, tails, kinds, tints]:
		each.resize(MAX_SOLIDS)
	material.set_shader_parameter("heads", heads)
	material.set_shader_parameter("tails", tails)
	material.set_shader_parameter("kinds", kinds)
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("shorten", shorten)
	material.set_shader_parameter("plinth", plinth)


func cast_shadow(direction: Vector2) -> void:
	if material:
		material.set_shader_parameter("cast", direction)
