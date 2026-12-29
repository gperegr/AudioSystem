class_name CabinetView
extends Node2D
## Drivers and grilles of a loudspeaker and the cabinet of any equipment, modelled by cabinets.gdshader over its picture.
## A three-dimensional edition can turn the same measures into meshes.

const SOLIDS := preload("res://src/view/cabinets.gdshader")
const MAX_PARTS := 16
enum {CONE, DOME, BALL, PORT, GUIDE, CLOTH, WAFFLE, BOX, EDGE, COAX}
enum {PAPER, METAL, CARBON, FLAX, PLAIN, WOOD, LACQUER, ROW}

const BLACK := Color("14171a")
const DARK := Color("22272b")
const STEEL := Color("aeb4b8")

## [kind, material, centre x, centre y, half width, half height, corner or cap share, depth, frame, cone, cap]
const PARTS := {
	"speaker": [[DOME, PLAIN, 58, 40, 17, 17, 0.42, 3, BLACK, DARK, Color("3a4450")], [CONE, PAPER, 58, 100, 33, 33, 0.28, 11, BLACK, Color("2b3036"), Color("171a1e")]],
	"spkPassiveWood": [[DOME, PLAIN, 139.2, 72, 45.6, 45.6, 0.40, 8, BLACK, DARK, Color("262c2f")], [CONE, PAPER, 139.2, 242.4, 108, 108, 0.25, 34, BLACK, Color("d9cfbd"), Color("1d2023")]],
	"spkPassiveCarbon": [[DOME, METAL, 139.2, 73, 45.6, 45.6, 0.40, 8, BLACK, DARK, Color("7f8b92")], [CONE, PLAIN, 139.2, 245.8, 108, 108, 0.25, 34, BLACK, Color("a9beba"), Color("1a1e21")]],
	"spkPassiveGridBlack": [[DOME, PLAIN, 259.5, 75.5, 36.5, 36.5, 0.42, 6, BLACK, DARK, Color("2c3231")], [PORT, PLAIN, 85, 180, 38, 38, 38, 46, BLACK, BLACK, BLACK], [CONE, PAPER, 251, 183, 48, 48, 0.28, 14, Color("2a2f2b"), Color("e6e4cf"), Color("b9bda8")], [CONE, PAPER, 168, 348, 120, 120, 0.24, 38, Color("20251f"), Color("e4e2cb"), Color("cfd0b8")]],
	"floorDiamond": [[CONE, FLAX, 150, 195, 70, 70, 0.25, 21, Color("23302b"), Color("cfd8d2"), Color("aeb9b2")], [CONE, CARBON, 150, 443, 86, 86, 0.26, 27, Color("1c2824"), Color("2c3f38"), Color("16211d")], [CONE, CARBON, 150, 675, 86, 86, 0.26, 27, Color("1c2824"), Color("2c3f38"), Color("16211d")]],
	"floorCoax": [[CONE, METAL, 150, 137, 80, 80, 0.33, 24, Color("a9b3ae"), Color("dfe5e2"), Color("c9d1cd")], [CONE, METAL, 150, 342, 80, 80, 0.33, 24, Color("a9b3ae"), Color("dfe5e2"), Color("c9d1cd")], [COAX, METAL, 150, 582, 64, 64, 0.40, 17, Color("9fb0a2"), Color("b9d2b4"), Color("8ecb86")], [CONE, METAL, 150, 822, 80, 80, 0.33, 24, Color("a9b3ae"), Color("dfe5e2"), Color("c9d1cd")], [CONE, METAL, 150, 1027, 80, 80, 0.33, 24, Color("a9b3ae"), Color("dfe5e2"), Color("c9d1cd")]],
	"floorFlax": [[CONE, FLAX, 150, 109, 83, 83, 0.30, 25, BLACK, Color("dcc587"), Color("1a2a20")], [DOME, METAL, 150, 246, 26, 26, 0.44, 5, Color("2b4434"), DARK, Color("d8c795")], [CONE, FLAX, 150, 389, 83, 83, 0.30, 25, BLACK, Color("dcc587"), Color("1a2a20")], [CONE, FLAX, 150, 587, 83, 83, 0.30, 25, BLACK, Color("dcc587"), Color("1a2a20")], [CONE, FLAX, 150, 785, 83, 83, 0.30, 25, BLACK, Color("dcc587"), Color("1a2a20")], [PORT, PLAIN, 150, 930.5, 58, 10.5, 9, 30, Color("16281c"), BLACK, BLACK]],
	"shelfRadiator": [[DOME, METAL, 148, 103, 41, 41, 0.34, 7, Color("c9cdcb"), DARK, Color("6f7a78")], [CONE, METAL, 148, 284, 105, 105, 0.20, 32, BLACK, Color("cdd6d0"), Color("dfe5e0")]],
	"shelfCoax": [[COAX, PLAIN, 140, 206, 107, 107, 0.27, 30, Color("2b333b"), Color("cd8a60"), Color("e7b68f")]],
	"shelfWood": [[DOME, PLAIN, 139, 91, 47, 47, 0.36, 8, Color("24282b"), DARK, Color("30363b")], [CONE, CARBON, 139, 316, 112, 112, 0.25, 35, Color("1e2225"), Color("34393d"), Color("282c30")]],
	"shelfTop": [[CONE, FLAX, 134.5, 278, 111, 111, 0.26, 35, Color("22272b"), Color("d5dad8"), Color("b9bfbd")]],
	"spkActiveRounded": [[GUIDE, PLAIN, 102.5, 66, 74, 48, 0.36, 15, Color("56656f"), DARK, Color("8e9ba4")], [CONE, PLAIN, 102.5, 191, 72, 72, 0.23, 23, Color("20272d"), Color("4d5d68"), Color("29323a")]],
	"spkActiveBookshelf": [[DOME, METAL, 139.2, 73, 45.6, 45.6, 0.40, 8, BLACK, DARK, Color("7f8b92")], [CONE, PLAIN, 139.2, 245.8, 108, 108, 0.25, 34, BLACK, Color("a9b8be"), Color("1a1e21")]],
	"spkActiveCompact": [[DOME, PLAIN, 125, 67, 35, 35, 0.44, 6, Color("24292c"), DARK, Color("363e43")], [CONE, FLAX, 125, 216, 94, 94, 0.25, 30, BLACK, Color("e3bf55"), Color("202427")]],
	"subwoofer": [[CONE, PLAIN, 195.7, 149.2, 122.8, 122.8, 0.23, 42, Color("23282b"), Color("24292c"), Color("191d20")]],
	"subwooferCube": [[CONE, CARBON, 216, 158.6, 132.3, 132.3, 0.23, 44, Color("1d2320"), Color("2d3832"), Color("1b221e")]],
	"subwooferPro": [[CONE, PAPER, 263.2, 192.3, 166, 166, 0.23, 54, Color("4a1f27"), Color("4a3b3d"), Color("241a1c")], [PORT, PLAIN, 263.2, 404.3, 128, 21.6, 21, 44, Color("4a1f27"), BLACK, BLACK]],
	"subwooferPassive": [[CONE, CARBON, 229.5, 173.5, 147, 147, 0.23, 48, Color("1d2320"), Color("2d3832"), Color("1b221e")]],
	"subwooferPassiveVintage": [[CONE, PAPER, 229.5, 187, 147, 147, 0.23, 48, Color("5b3a20"), Color("56422d"), Color("1f1a15")], [PORT, PLAIN, 45.2, 292.2, 20.2, 20.2, 20, 34, Color("7a4e2a"), BLACK, BLACK], [PORT, PLAIN, 413.8, 292.2, 20.2, 20.2, 20, 34, Color("7a4e2a"), BLACK, BLACK]],
}
const PLAIN_FRONTS := ["speaker", "floorDiamond", "shelfRadiator", "spkElectrostatic", "spkPassiveGridBlack", "spkPassiveGridOrange", "subwooferPassiveVintage"] ## Only the sides are wood.
const FINISHES := {"METAL": METAL, "PLAIN": PLAIN, "WOOD": WOOD}
const CHEEK := Color("6b4226") ## Wood at the ends of some equipment.
const SAME := {"spkPassiveGridOrange": "spkPassiveGridBlack", "spkActiveMonitor": "spkPassiveWood"}
## Removable or fixed grilles; they cover the drivers.
const GRILLES := {
	"spkPassiveWood": [CLOTH, PLAIN, 139.2, 188.1, 121.6, 170.5, 5, 0, BLACK, Color("8b8064"), BLACK],
	"spkActiveMonitor": [CLOTH, PLAIN, 139.2, 188.1, 121.6, 170.5, 5, 0, BLACK, Color("877654"), BLACK],
	"spkPassiveGridBlack": [WAFFLE, PLAIN, 168, 245, 151, 228, 2, 0, BLACK, Color("30352f"), BLACK],
	"spkPassiveGridOrange": [WAFFLE, PLAIN, 168, 245, 151, 228, 2, 0, BLACK, Color("e2672a"), BLACK],
	"shelfRadiator": [CLOTH, PLAIN, 148, 213, 134, 175, 3, 0, BLACK, Color("23272a"), BLACK],
}
## [material, x, y, width, height, corner or the four of them clockwise from the top left, depth, colour of the sides]
const CABINETS := {
	"speaker": [[WOOD, 0, 0, 116, 212, 7, 44, Color("4b2d17")]],
	"spkPassiveWood": [[WOOD, 0, 0, 278.4, 456, 5, 84, Color("7d5231")]],
	"spkActiveMonitor": [[WOOD, 0, 0, 278.4, 456, 5, 84, Color("77502d")]],
	"spkPassiveCarbon": [[PLAIN, 0, 0, 278.4, 456, 11, 84, Color("272d32")]],
	"spkActiveBookshelf": [[PLAIN, 0, 0, 278.4, 456, 11, 84, Color("272d32")]],
	"spkPassiveGridBlack": [[WOOD, 0, 0, 336, 534, 4, 96, Color("76502f")]],
	"spkPassiveGridOrange": [[WOOD, 0, 0, 336, 534, 4, 96, Color("76502f")]],
	"cdCollection": [[ROW, 27, 14, 704, 226, 1, 74, Color("4a4f52")]],
	"spkElectrostatic": [[WOOD, 0, 0, 876, 716, 33, 26, Color("6b4a2c")]],
	"floorDiamond": [[WOOD, 28, 80, 244, 924, 42, 96, Color("6d4a30")], [LACQUER, 2, 1003, 296, 25, 4, 110, Color("2c4a3f")]],
	"floorCoax": [[LACQUER, 50, 0, 200, 1208, 6, 110, Color("dfe3e0")], [LACQUER, 2, 1207, 296, 16, 3, 120, Color("58735f")]],
	"floorFlax": [[LACQUER, 26, 0, 248, 1081, 9, 110, Color("1d3d28")], [LACQUER, 0, 1080, 300, 28, 4, 120, Color("3d5347")]],
	"shelfRadiator": [[WOOD, 0, 24, 296, 410, 3, 84, Color("b79a62")]],
	"shelfCoax": [[LACQUER, 0, 0, 280, 424, 45, 84, Color("303a45")]],
	"shelfWood": [[WOOD, 0, 0, 278, 504, 5, 84, Color("6f3a2a")]],
	"shelfTop": [[LACQUER, 0, 70, 269, 508, 19, 84, Color("d4d4cd")]],
	"spkActiveRounded": [[PLAIN, 0, 0, 205, 325, 49, 72, Color("4b5963")]],
	"spkActiveCompact": [[LACQUER, 0, 0, 250, 424, 6, 80, Color("e6e6e0")]],
	"subwoofer": [[LACQUER, 0, 0, 391.5, 472.5, 10, 100, Color("171b1e")]],
	"subwooferCube": [[LACQUER, 0, 0, 432, 432, 11, 100, Color("1b2320")]],
	"subwooferPro": [[LACQUER, 0, 0, 526.5, 607.5, 10, 110, Color("28131a")]],
	"subwooferPassive": [[LACQUER, 0, 0, 459, 459, 11, 100, Color("161e1b")]],
	"subwooferPassiveVintage": [[WOOD, 0, 0, 459, 459, 6, 100, Color("6b4526")]],
}

var device: Device

var _parts: Array = []
var _corners: Array[Vector4] = [] ## Of the cabinets, which are the first parts.
var _shapes: Array[Vector4] = [] ## Panel, step behind it, top and sides.


## "behind" makes the sides of the cabinet, which go under the picture.
func _init(new_device: Device, atlas: Texture2D, front: Vector4, behind: bool) -> void:
	device = new_device
	material = ShaderMaterial.new()
	material.shader = SOLIDS
	material.set_shader_parameter("picture", atlas)
	material.set_shader_parameter("picture_area", front)
	material.set_shader_parameter("device_size", device.size)
	show_behind_parent = behind
	z_index = -1 if behind and not Library.is_furniture(device.type) else 0 # Neighbours stand on the same plane and cover the sides.
	var look := Bodies.look(device.type)
	for box: Array in boxes(device):
		var finish: int = PLAIN if not behind and (device.type in PLAIN_FRONTS or not CABINETS.has(device.type)) else box[0]
		if not behind and device.type == "cdCollection": # Spines of different heights have no common edge.
			continue
		_parts.append([BOX if behind else EDGE, finish, box[1] + box[3] / 2.0, box[2] + box[4] / 2.0, box[3] / 2.0, box[4] / 2.0, look[6], box[6], box[7], box[8], CHEEK])
		var base := CABINETS.has(device.type) and _corners.size() > 1 # A foot under a loudspeaker is one block.
		_shapes.append(Vector4(0, 0, Bodies.BARE, Bodies.BARE) if base else Vector4(look[0], look[1], look[4], look[5]))
		var radii: Array = box[5] if box[5] is Array else [box[5], box[5], box[5], box[5]]
		_corners.append(Vector4(radii[0], radii[1], radii[2], radii[3]))
	if not behind:
		_parts.append_array(PARTS.get(SAME.get(device.type, device.type), []))
		if device.type in GRILLES:
			_parts.append(GRILLES[device.type])
	_describe()


static func models(type: String) -> bool:
	return CABINETS.has(type) or Library.definition(type).has("chassis")


## [material, x, y, width, height, corners, depth, colour of the edges of the front, colour of the body]
static func boxes(of: Device) -> Array:
	var chassis: Variant = of.definition.get("chassis")
	if chassis == null:
		return CABINETS.get(of.type, []).map(func(box: Array) -> Array: return box.slice(0, 6) + [box[6] * Bodies.DEEPER, box[7], box[7].lightened(0.14) if box[7].v < 0.3 else box[7]])
	var look := Bodies.look(of.type)
	var deep := Bodies.DEPTH if of.size.x > 540.0 else Bodies.SMALL_DEPTH
	var front := Color(chassis.color)
	return chassis.boxes.map(func(box: Array) -> Array:
		return [FINISHES[look[2]], box[0], box[1], box[2], box[3], box[4], deep, front, Color(look[3]) if look[3] else front])


func cast_shadow(direction: Vector2) -> void:
	material.set_shader_parameter("cast", direction)


func _describe() -> void:
	var areas: Array[Vector4] = []
	var kinds: Array[Vector4] = []
	var colors: Array = [[] as Array[Color], [] as Array[Color], [] as Array[Color]]
	for part: Array in _parts:
		areas.append(Vector4(part[2], part[3], part[4], part[5]))
		kinds.append(Vector4(part[0], part[1], part[6], part[7]))
		for i in 3:
			colors[i].append(part[8 + i])
	areas.resize(MAX_PARTS)
	kinds.resize(MAX_PARTS)
	material.set_shader_parameter("areas", areas)
	material.set_shader_parameter("kinds", kinds)
	_corners.resize(MAX_PARTS)
	material.set_shader_parameter("corners", _corners)
	_shapes.resize(MAX_PARTS)
	material.set_shader_parameter("shapes", _shapes)
	for i in 3:
		colors[i].resize(MAX_PARTS)
		material.set_shader_parameter(["shells", "fills", "caps"][i], colors[i])


func _draw() -> void:
	var covered: bool = device.type in GRILLES and not device.grille_off
	for i in _parts.size():
		var part: Array = _parts[i]
		var grille: bool = part[0] in [CLOTH, WAFFLE]
		if part[0] not in [BOX, EDGE] and grille != covered:
			continue
		var reach: float = 0.0 if part[0] == EDGE else part[7] * 0.45 + 4.0 if part[0] == BOX else 34.0 if part[0] == BALL else 14.0
		var area := Rect2(part[2] - part[4], part[3] - part[5], part[4] * 2.0, part[5] * 2.0).grow(reach)
		draw_polygon(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]),
				PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2(i + 0.1, 0), Vector2(i + 0.9, 0), Vector2(i + 0.9, 1), Vector2(i + 0.1, 1)]))
