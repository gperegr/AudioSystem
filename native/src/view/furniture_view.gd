class_name FurnitureView
extends Node2D
## A piece of furniture as boxes, drawn by furniture.gdshader. The same boxes can become meshes later.

const SOLIDS := preload("res://src/view/furniture.gdshader")
const MAX_BOARDS := 20
enum {METAL, WOOD, PANEL, FELT, STUDIO}
const TOPS := {"felt": FELT, "studio": STUDIO} ## Coverings of the bench.
const DEPTH := 150.0
const TABLE_DEPTH := 210.0
const LEG := 40.0
const FOOT := 44.0 ## Height of the feet of a rack.
## Boards, legs and back of each finish; the back of wooden furniture is wood too.
const FINISHES := {
	"metal": [Color("8f989c"), Color("a97b4b"), Color("5d666b")],
	"black": [Color("333a3f"), Color("a0703f"), Color("22282c")],
	"lightWood": [Color("333a3f"), Color("d0a872"), Color("a9854f")],
	"darkWood": [Color("333a3f"), Color("7b5033"), Color("563722")],
}

var device: Device

var _size: Vector2


static func models(type: String) -> bool:
	return Library.is_furniture(type) and Library.definition(type).get("parts", []).size() > 1


## "front" draws only the faces level with the equipment, over the sides of what stands on the furniture.
func _init(new_device: Device, front: bool) -> void:
	device = new_device
	z_index = 2 if front else 0
	material = ShaderMaterial.new()
	material.shader = SOLIDS
	material.set_shader_parameter("front_only", front)
	var boxes := boxes_of(device)
	var boards: Array[Vector4] = []
	for box: Array in boxes:
		boards.append(Vector4(box[0], box[1], box[2], box[3]))
	boards.resize(MAX_BOARDS)
	material.set_shader_parameter("board_count", boxes.size())
	material.set_shader_parameter("boards", boards)
	draw.connect(_paint.bind(boxes))


static func depth_of(type: String) -> float:
	return DEPTH if Library.catalog.furniture[type].get("back", false) else TABLE_DEPTH


## [x, y, width, height, front, back, kind]
static func boxes_of(of: Device) -> Array:
	var deep := depth_of(of.type)
	var config: Dictionary = Library.catalog.furniture[of.type]
	var result := []
	var low := 0.0
	for part: Array in of.definition.parts:
		var box := part.duplicate()
		if part[3] == FOOT and part[2] < LEG:
			result.append(box + [4.0, 24.0, METAL])
			result.append(box + [deep - 24.0, deep - 4.0, METAL])
			continue
		low = maxf(low, part[1] + part[3])
		if config.get("back", false):
			result.append(box + [0.0, deep, WOOD])
		elif part[2] == LEG:
			result.append(box + [0.0, LEG, METAL])
			result.append(box + [deep - LEG, deep, METAL])
		elif part[1] > 0.0: # Rail between the legs.
			result.append(box + [10.0, 30.0, METAL])
			result.append(box + [deep - 30.0, deep - 10.0, METAL])
		else:
			result.append(box + [0.0, deep, TOPS.get(of.state.get("benchSurface", "wood"), WOOD) if BenchScene.made_for(of.type) else WOOD])
	if config.get("back", false):
		result.append([4.0, 4.0, of.size.x - 8.0, low - 8.0, deep - 6.0, deep, PANEL])
	return result


func cast_shadow(direction: Vector2) -> void:
	material.set_shader_parameter("cast", direction)


func _paint(boxes: Array) -> void:
	if BenchScene.made_for(device.type): # Its covering may have changed.
		boxes = boxes_of(device)
	var finish: String = device.state.get("material", "black")
	var wooden := finish in ["lightWood", "darkWood"]
	var whole_wood: bool = wooden or not Library.catalog.furniture[device.type].get("back", false)
	var ranges: Array[Vector4] = []
	for box: Array in boxes:
		var kind: int = box[6]
		if kind == WOOD and not whole_wood:
			kind = METAL
		ranges.append(Vector4(box[4], box[5], kind, 1.0 if wooden else 0.0))
	ranges.resize(MAX_BOARDS)
	material.set_shader_parameter("ranges", ranges)
	material.set_shader_parameter("tints", FINISHES.get(finish, FINISHES.black) + [Color("4a6054"), Color("3b444f")])
	var reach := depth_of(device.type) * 0.45 + 4.0
	draw_rect(Rect2(Vector2.ZERO, device.size).grow(0.0 if material.get_shader_parameter("front_only") else reach), Color.WHITE)
