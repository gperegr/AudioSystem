class_name DeckView
extends ModelView
## Moving parts: solids of turntables, the reels of the tape deck and the dust cover,
## which is a transparent box. A three-dimensional edition can animate meshes from the same Mechanism.

const DEPTH := Bodies.DEPTH
const REAL_DEPTH := 612.0
const MIDDLE := 306.0 ## Of the platter, into the room.
const PIVOT_DEPTH := 543.0
const ARM := 360.0 ## From the bearing to the needle.
const STYLES := {
	"turntable": {"middle": 310.0, "thick": 19.0, "rim": DOTTED, "platter": "aab3b8", "metal": "c3cbd0", "dark": "22282c", "collar": KNURLED, "pivot": 658.0, "bend": 15.0, "tube": METAL, "arm": "c9d1d5", "head": "23282c", "cartridge": "c23b34", "weight": "b7bfc4"},
	"turntableVintage": {"middle": 310.0, "thick": 19.0, "rim": DOTTED, "platter": "b9b49f", "metal": "cfc8b0", "dark": "4a483f", "collar": PAINT, "pivot": 658.0, "bend": 15.0, "tube": METAL, "arm": "d8d2bd", "head": "cfc8b0", "cartridge": "3a3f39", "weight": "b5ae97"},
	"turntableBelt": {"middle": 297.0, "thick": 22.0, "rim": BRUSHED, "platter": "c3cbc6", "metal": "4a5054", "dark": "15181a", "collar": PAINT, "pivot": 667.0, "bend": 0.0, "tube": CARBON, "arm": "33383c", "head": "15181a", "cartridge": "e0a81e", "weight": "24282b"},
	"turntableAutomatic": {"middle": 308.0, "thick": 18.0, "rim": BRUSHED, "platter": "a9a59b", "metal": "a3abb0", "dark": "17191b", "collar": PAINT, "pivot": 656.0, "bend": 0.0, "tube": METAL, "arm": "a9b3b8", "head": "1b1e20", "cartridge": "d8d3c2", "weight": "3a4044"},
	"turntableDirect": {"middle": 310.0, "thick": 24.0, "rim": DOTTED, "platter": "9da5a6", "metal": "c6cdcf", "dark": "3b4243", "collar": KNURLED, "pivot": 660.0, "bend": 16.0, "tube": METAL, "arm": "d2d9db", "head": "1d2123", "cartridge": "2f5f8f", "weight": "c0c7c9"},
	"turntableLinear": {"middle": 305.0, "thick": 18.0, "rim": NOTCHED, "platter": "a9aca4", "metal": "b9bcb4", "dark": "30363a"},
}

const STROBE_TRAVEL := 112.0 / 360.0 ## Width of the marks that pass in one degree.
const OPEN_ANGLE := deg_to_rad(110.0)
const OPEN_SECONDS := 0.52
const OPEN_DEPTH := 300.0
const REEL := 26.0 ## Between the flanges of a reel.
const TAPE := Color("4a3024")

var device: Device
var records: Records
var headroom := INF ## Free height over the device, which stops the cover.
var lean := Vector2(0.0, 0.17)

var _atlas: Texture2D
var _pieces: Dictionary
var _shape: Dictionary
var _cover: Dictionary
var _open := 0.0
var _covers: Array[Node2D] = []
var _seen := []


func _init(new_device: Device, atlas: Texture2D) -> void:
	device = new_device
	_atlas = atlas
	if STYLES.has(device.type):
		make_material()
	else:
		use_parent_material = true
	_pieces = device.definition.pieces
	_shape = device.definition.get("mechanism", {})
	_cover = device.definition.get("cover", {})
	_open = 1.0 if device.state.get("lidOpen", false) else 0.0
	if _cover:
		for behind in [true, false]: # It passes behind the arm on its way up.
			var layer := Node2D.new()
			layer.z_index = -1 if behind else 0
			layer.draw.connect(_draw_cover.bind(layer, behind))
			add_child(layer)
			_covers.append(layer)


func look_from(new_lean: Vector2) -> void:
	if not new_lean.is_equal_approx(lean):
		lean = new_lean
		_redraw_cover()
		if not material: # The reels stand out of the panel.
			queue_redraw()


func _redraw_cover() -> void:
	for layer in _covers:
		layer.queue_redraw()


func animate(delta: float) -> void:
	var goal := 1.0 if device.state.get("lidOpen", false) else 0.0
	if _open != goal:
		_open = move_toward(_open, goal, delta / OPEN_SECONDS)
		_redraw_cover()
	var mechanism := device.mechanism
	if mechanism == null:
		return
	var now := [mechanism.arm, mechanism.lift, mechanism.platter, mechanism.strobe, mechanism.reels[0], mechanism.reels[1], mechanism.tape_position, device.state.get("tt"), device.is_running(), records.on_platter(device) if records else null]
	if now.hash() != _seen.hash():
		_seen = now.duplicate(true)
		if material:
			_send(mechanism)
		else:
			queue_redraw()


## Middle of what lies on the platter, in the coordinates of the device.
static func platter_of(of: Device) -> Vector2:
	if not STYLES.has(of.type):
		return Vector2(of.size.x / 2.0, 0.0)
	var style: Dictionary = STYLES[of.type]
	return Vector2(style.middle, _record_top(of) - 14.0)


static func _record_top(of: Device) -> float:
	return of.definition.cover.hinge[1] - STYLES[of.type].thick - 7.0


# Solids over the plinth

func _build(mechanism: Mechanism) -> void:
	_solids.clear()
	var style: Dictionary = STYLES[device.type]
	var ground: float = _cover.hinge[1]
	var record := _record_top(device)
	var metal := Color(style.metal)
	var dark := Color(style.dark)
	# Platter, mat, record and spindle.
	var x: float = style.middle
	_stand(x, ground, MIDDLE, 3.0, 120.0, PAINT, dark)
	_stand(x, ground - 2.5, MIDDLE, style.thick - 2.5, 276.0, style.rim, Color(style.platter))
	_stand(x, ground - style.thick, MIDDLE, 3.0, 268.0, RUBBER, Color("1b1e20"))
	var item := records.on_platter(device) if records else null
	var small: bool = not item and (device.state.tt.get("disc") == "single" or device.type == "turntableAutomatic" and int(device.state.tt.size) == 7)
	if item or device.state.tt.get("disc") != "none":
		_stand(x, record + 4.0, MIDDLE, 4.0, 158.0 if small else 272.0, VINYL, Color("0d0f11"))
	if small:
		_stand(x, record, MIDDLE, 3.0, 18.0, METAL, Color("b7bdc0"))
	_rod(Vector3(x, record + 4.0, MIDDLE), Vector3(x, record - 7.0, MIDDLE), 2.6, METAL, Color("dfe4e6"))
	match device.type:
		"turntableLinear": _build_carriage(mechanism, ground, record, metal, dark)
		_: _build_arm(mechanism, ground, record, style, metal, dark)
	match device.type:
		"turntableBelt": # Motor beside the platter, with its belt.
			var pulley := Vector2(38, 70)
			_stand(pulley.x, ground, pulley.y, 5.0, 24.0, PAINT, Color("202427"))
			_stand(pulley.x, ground - 5.0, pulley.y, 14.0, 10.0, BRUSHED, Color("c9b27a"))
			var way := Vector2(x, MIDDLE) - pulley
			for side: float in [-1.0, 1.0]: # Along both tangents.
				var out_ward := (-way.normalized()).rotated(side * acos(267.0 / way.length()))
				var ends := [pulley + out_ward * 10.0, Vector2(x, MIDDLE) + out_ward * 277.0]
				_rod(Vector3(ends[0].x, ground - 13.0, ends[0].y), Vector3(ends[1].x, ground - 13.0, ends[1].y), 1.3, RUBBER, Color("15171a"))
		"turntableDirect": # Lamp that shows the marks, and the one of the needle.
			_stand(31.0, ground, 40.0, 15.0, 10.0, PAINT, Color("8f9796"))
			_stand(31.0, ground - 15.0, 40.0, 2.0, 8.5, METAL, Color("c8cecd"))
			_block(Vector3(38.0, ground - 8.0, 46.0), Vector3(8, 6, 6), LAMP if device.powered else PAINT, Color("ff5a3c") if device.powered else Color("4a1c16"), Vector3(0.8, 0.0, 0.6))
			_stand(597.5, ground, 24.0, 24.0, 9.0, BRUSHED, Color("a9b1b1"))
		"turntable", "turntableVintage": # Holder of the adapter for small records.
			_stand(40.0, ground, 60.0, 3.0, 20.0, BRUSHED, metal.darkened(0.25))
			_stand(40.0, ground - 3.0, 60.0, 3.0, 13.0, RUBBER, Color("202427"))
		"turntableAutomatic":
			_stand(700.0, ground, 90.0, 5.0, 15.0, KNURLED, metal.darkened(0.2))


## Base, bearing, bent tube, head and counterweight. Its turn comes from where the needle is seen.
func _build_arm(mechanism: Mechanism, ground: float, record: float, style: Dictionary, metal: Color, dark: Color) -> void:
	var automatic := device.type == "turntableAutomatic"
	var pivot := Vector2(style.pivot, PIVOT_DEPTH)
	var needle := func(arm: float) -> float: return pivot.x - 300.0 * sin(0.028 + arm * 0.48) if automatic else (_drawing() * Vector2(arm, 0)).x
	var rest: float = 0.0 if automatic else _shape.restX
	var x: float = needle.call(mechanism.arm if mechanism else rest)
	var up: float = mechanism.lift if mechanism else 1.0
	if automatic: # It comes down only over the record.
		up = maxf(up, 1.0 - minf(1.0, (mechanism.arm if mechanism else 0.0) / 0.5))
	var height := record - 23.0
	var tip := _reach(pivot, x)
	var bend: float = style.bend
	var high := height + 3.0 - up * 12.0
	# Base.
	_stand(pivot.x, ground, pivot.y, 5.0, 50.0, PAINT, dark)
	_stand(pivot.x, ground - 5.0, pivot.y, 9.0, 36.0, style.collar, metal if style.collar == KNURLED else dark.lightened(0.1))
	_stand(pivot.x, ground - 14.0, pivot.y, ground - 14.0 - height - 8.0, 15.0, BRUSHED, metal)
	var along := (tip - pivot).normalized()
	var ahead := Vector3(along.x, 0, along.y)
	var across := Vector3(-along.y, 0, along.x)
	var centre := Vector3(pivot.x, height, pivot.y)
	# Bearing between its two posts.
	_block(centre + Vector3(0, 9.5, 0), Vector3(20, 5, 46), PAINT, dark.lightened(0.12), ahead)
	for side: float in [-1.0, 1.0]:
		_block(centre + across * side * 20.0, Vector3(15, 23, 5), METAL, metal, ahead, 2.0)
		_cylinder(centre + across * side * 21.0, centre + across * side * 25.5, 5.0, KNURLED, metal.lightened(0.2))
	_cylinder(centre - ahead * 13.0, centre + ahead * 15.0, 9.0, METAL, metal)
	# Tube.
	var length := pivot.distance_to(tip)
	var points: Array[Vector3] = []
	var steps := 7 if bend else 1
	for i in steps + 1:
		var share := i / float(steps) * (1.0 - 46.0 / length)
		points.append(centre + ahead * (share * length) + across * bend * sin(TAU * share) * smoothstep(0.0, 0.4, share) + Vector3(0, (high - height) * share, 0))
	for i in steps:
		_rod(points[i], points[i + 1], 4.4, style.tube, Color(style.arm))
	# Head with its needle, turned towards the groove.
	var last := points[-1]
	var goal := Vector3(tip.x, last.y, tip.y)
	var facing := (goal - last).normalized()
	_cylinder(last - facing * 3.0, last + facing * 8.0, 6.4, KNURLED, metal.lightened(0.15))
	_block(last + facing * 31.0, Vector3(46, 3.4, 21), PAINT if style.head != style.metal else METAL, Color(style.head), facing, 1.6)
	_block(last + facing * 34.0 + Vector3(0, 7.5, 0), Vector3(28, 12, 17), PAINT, Color(style.cartridge), facing, 2.0)
	_rod(last + facing * 44.0 + Vector3(0, 13.0, 0), last + facing * 46.0 + Vector3(0, 20.0, 0), 1.1, METAL, Color("e8ecee"))
	var beside := Vector3(-facing.z, 0, facing.x)
	_rod(last + facing * 40.0 + beside * 10.0, last + facing * 46.0 + beside * 23.0 + Vector3(0, -3, 0), 1.2, METAL, metal.lightened(0.2))
	# Counterweight with its scale.
	var slope := (centre - points[0].lerp(points[-1], 1.0)).normalized()
	_rod(centre, centre + slope * 56.0, 4.0, METAL, metal)
	_cylinder(centre + slope * 21.0, centre + slope * 28.0, 15.0, DIAL, Color("1a1d20"))
	_cylinder(centre + slope * 28.0, centre + slope * 52.0, 17.0, KNURLED, Color(style.weight))
	# Rest and lift.
	var home := (_reach(pivot, needle.call(rest)) - pivot).normalized()
	var hold := pivot + home * 128.0 + Vector2(-home.y, home.x) * bend * 0.75
	var level := height + 8.0
	_stand(hold.x, ground, hold.y, ground - level, 4.5, PAINT, dark)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(hold.x + side * 7.0, level, hold.y), Vector3(hold.x + side * 8.5, level - 13.0, hold.y), 1.8, PAINT, dark.lightened(0.1))
	_rod(Vector3(hold.x - 7.0, level, hold.y), Vector3(hold.x + 7.0, level, hold.y), 1.8, PAINT, dark.lightened(0.1))
	if not automatic:
		var lever := Vector3(pivot.x + 40.0, ground - 9.0, pivot.y - 34.0)
		_stand(lever.x, ground - 4.0, lever.z, 12.0, 6.0, PAINT, dark)
		_rod(lever, lever + Vector3(9.0, -6.0 - 14.0 * up, -34.0), 1.9, METAL, metal)


## Where the needle is on the plinth, for a place of its tip seen from the front.
static func _reach(pivot: Vector2, x: float) -> Vector2:
	return Vector2(x, pivot.y - sqrt(ARM * ARM - pow(pivot.x - x, 2.0)))


## The arm of the linear deck hangs from a carriage that slides on two rails.
func _build_carriage(mechanism: Mechanism, ground: float, record: float, metal: Color, dark: Color) -> void:
	var rail := record - 36.0
	var back := REAL_DEPTH - 24.0
	for post: float in [65.0, 644.0]:
		_block(Vector3(post, (ground + rail) / 2.0, back), Vector3(15, ground - rail, 34), BRUSHED, metal, Vector3.RIGHT, 2.0)
		_block(Vector3(post, ground - 2.0, back), Vector3(30, 4, 52), PAINT, dark)
	_cylinder(Vector3(50, rail, back - 9.0), Vector3(661, rail, back - 9.0), 4.2, METAL, Color("4a5054"))
	_cylinder(Vector3(50, rail + 1.0, back + 9.0), Vector3(661, rail + 1.0, back + 9.0), 3.0, METAL, Color("9aa2a4"))
	for end: float in [54.0, 655.0]:
		_block(Vector3(end, rail, back), Vector3(9, 14, 32), PAINT, dark, Vector3.RIGHT, 2.0)
	_block(Vector3(699, (ground + 60.0) / 2.0, 330), Vector3(76, ground - 60.0, 230), SLATS, Color("2a2f31"), Vector3.RIGHT, 3.0)
	var x := mechanism.arm if mechanism else Mechanism.LINEAR_REST
	var up := (mechanism.lift if mechanism else 1.0) * 5.0
	var body := Vector3(x + 17.0, rail, back - 12.0)
	_block(body, Vector3(66, 17, 44), BRUSHED, metal.lightened(0.1), Vector3.RIGHT, 2.5)
	_block(body + Vector3(0, -9.5, 0), Vector3(50, 2, 30), PAINT, dark)
	var scanning := mechanism != null and mechanism.phase == "scanning"
	_block(body + Vector3(24, 3, -22.5), Vector3(8, 3.5, 2), LAMP if scanning else PAINT, Color("ffb070") if scanning else Color("4a3a30"))
	for each: Array in [[0.0, up], [34.0, 5.0]]: # Needle and sensor.
		var place := Vector3(x + each[0], 0, MIDDLE)
		var low: float = record - each[1]
		_rod(Vector3(place.x, rail + 3.0, back - 30.0), Vector3(place.x, low - 15.0, MIDDLE + 16.0), 4.0, METAL, metal.lightened(0.1))
		_block(Vector3(place.x, low - 14.5, MIDDLE), Vector3(17, 5, 42), PAINT, dark, Vector3.RIGHT, 1.5)
		_block(Vector3(place.x, low - 8.0, MIDDLE), Vector3(14, 9, 26), PAINT, Color("3f6f5b") if each[0] == 0.0 else dark.lightened(0.15), Vector3.RIGHT, 1.5)
	_rod(Vector3(x, record - up - 4.0, MIDDLE - 6.0), Vector3(x, record - up, MIDDLE - 8.0), 1.1, METAL, Color("e8ecee"))


func _send(mechanism: Mechanism) -> void:
	_build(mechanism)
	send_solids(DEPTH / REAL_DEPTH, Vector4(_cover.hinge[0], _cover.hinge[0] + _cover.hinge[2], _cover.hinge[1], REAL_DEPTH))
	var style: Dictionary = STYLES[device.type]
	var ground: float = _cover.hinge[1]
	var item := records.on_platter(device) if records else null
	var picture := records.spotify.cover(item.image) if item and records.spotify else null
	var lit: bool = device.type == "turntableDirect" and device.state.tt.stylusLight and device.powered
	material.set_shader_parameter("disc", Vector3(style.middle, MIDDLE, 276.0))
	material.set_shader_parameter("art", picture)
	material.set_shader_parameter("has_art", picture != null)
	material.set_shader_parameter("spot", Vector4(597.0, ground - 40.0, 60.0, 1.1 if lit else 0.0))
	if mechanism:
		material.set_shader_parameter("turn", fposmod(mechanism.platter / 360.0, 1.0))
		var marks := mechanism.platter / 4.0 if device.type == "turntableLinear" else mechanism.strobe * STROBE_TRAVEL / 7.0
		material.set_shader_parameter("strobe", fposmod(marks, 1.0))


func _piece(name: String, frame := 0) -> void:
	var piece: Dictionary = _pieces[name]
	var box: Array = device.definition.atlas[int(piece.frames[frame])]
	var region := Rect2(box[0], box[1], box[2], box[3])
	draw_texture_rect_region(_atlas, Rect2(Vector2(piece.rect[0], piece.rect[1]), region.size / device.definition.scale), region)


func _draw() -> void:
	if device.type == "tapeDeck":
		_draw_reels(device.mechanism)
		return
	var ground: float = _cover.hinge[1]
	draw_rect(Rect2(-40.0, ground - 125.0, device.size.x + 80.0, 126.0), Color.WHITE)


## From the drawing of the arm to the device.
func _drawing() -> Transform2D:
	var m: Array = _shape.matrix
	return Transform2D(Vector2(m[0], 0), Vector2(0, m[1]), Vector2(m[2], m[3]))


# Tape

func _draw_reels(mechanism: Mechanism) -> void:
	var radii: Array = mechanism.radii() if mechanism else [79.0, 28.0]
	var reel: Array = _pieces.reel.rect
	var first := Vector2(reel[0] + reel[2] / 2.0, reel[1] + reel[3] / 2.0)
	var middles := [first, Vector2(device.size.x - first.x, first.y)]
	# The free tape leaves each winding along a tangent towards its guide.
	var origin := first - Vector2(109, 133)
	var unit: float = (middles[1].x - middles[0].x) / 244.0
	var place := func(x: float, y: float) -> Vector2: return first + Vector2(x - 109.0, y - 133.0) * unit
	var left := _tangent(Vector2(109, 133), radii[0], Vector2(67, 239), 1.0)
	var right := _tangent(Vector2(353, 133), radii[1], Vector2(395, 239), -1.0)
	var path := PackedVector2Array([place.call(left.x, left.y), place.call(58.2, 240.8)])
	for i in range(1, 7):
		var a := lerpf(PI, PI / 2.0, i / 6.0)
		path.append(place.call(67.0 + 9.0 * cos(a), 239.0 + 9.0 * sin(a)))
	for i in 7:
		var a := lerpf(PI / 2.0, 0.0, i / 6.0)
		path.append(place.call(395.0 + 9.0 * cos(a), 239.0 + 9.0 * sin(a)))
	path.append(place.call(right.x, right.y))
	for stroke: Array in [[4.0, Color(0, 0, 0, 0.35), Vector2(0.6, 1.4)], [2.8, TAPE, Vector2.ZERO], [0.6, TAPE.lightened(0.35), Vector2(-0.5, -0.5)]]:
		draw_polyline(Transform2D(0.0, stroke[2]) * path, stroke[1], stroke[0], true)
	var size: Array = _pieces.winding.rect
	var home := Vector2(size[0] + size[2] / 2.0, size[1] + size[3] / 2.0)
	for i in 2:
		var scale_of: float = radii[i] / 79.0
		var wide: float = reel[2] / 2.0 - 1.0
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_circle(middles[i] + Vector2(5, 9), wide, Color(0, 0, 0, 0.16), true, -1.0, true)
		draw_circle(middles[i] + Vector2(2.5, 5), wide, Color(0, 0, 0, 0.22), true, -1.0, true)
		# Back flange, the tape wound between the flanges and, over them, the front flange.
		draw_circle(middles[i], wide, Color("6f726c"), true, -1.0, true)
		draw_arc(middles[i], wide - 0.8, 0.0, TAU, 96, Color("b9bbb2"), 1.4, true)
		for step in 8:
			draw_circle(middles[i] + lean * REEL * step / 8.0, size[2] / 2.0 * scale_of, TAPE.darkened(0.45 - step * 0.03), true, -1.0, true)
		middles[i] += lean * REEL
		draw_arc(middles[i] - lean * 1.5, wide, 0.0, TAU, 96, Color("54574f"), 2.0, true)
		draw_set_transform_matrix(Transform2D(0.0, middles[i]) * Transform2D().scaled(Vector2.ONE * scale_of) * Transform2D(0.0, -home))
		_piece("winding")
		draw_set_transform_matrix(Transform2D(deg_to_rad(mechanism.reels[i] if mechanism else 0.0), middles[i]) * Transform2D(0.0, -first))
		_piece("reel")
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_piece("guides")
	_piece("cover")
	if device.is_running():
		for size_of: float in [5.0, 3.6, 2.2]:
			draw_circle(Vector2(227.0, 320.6), size_of, Color(0.45, 0.95, 0.55, 0.3))


static func _tangent(centre: Vector2, radius: float, point: Vector2, side: float) -> Vector2:
	var d := point - centre
	var far := d.length_squared()
	return centre + d * radius * radius / far + Vector2(-d.y, d.x) * side * radius * sqrt(maxf(0.0, far - radius * radius)) / far


# Dust cover

func _angle() -> float:
	var eased := _open * _open * (3.0 - 2.0 * _open)
	var room := headroom + float(_cover.height)
	if room < OPEN_DEPTH * 1.05: # Something above stops it.
		return eased * asin(clampf((room - _cover.height) / OPEN_DEPTH, 0.0, 1.0))
	return eased * OPEN_ANGLE


## Corner of the open or closed cover on the screen: side, height over the hinge and distance from it.
func _corner(right: bool, up: float, forward: float, angle: float) -> Vector2:
	var hinge: Array = _cover.hinge
	var raised := up * cos(angle) + forward * sin(angle)
	var back := DEPTH - forward * cos(angle) + up * sin(angle)
	return Vector2(hinge[0] + (hinge[2] if right else 0.0), hinge[1] - raised) - lean * back


func _draw_cover(on: Node2D, behind: bool) -> void:
	var angle := _angle()
	if behind != (angle > deg_to_rad(50.0)):
		return
	var height: float = _cover.height
	var deep := lerpf(DEPTH, OPEN_DEPTH, smoothstep(0.0, 1.0, angle / deg_to_rad(60.0)))
	var smoked := device.type == "turntableAutomatic"
	var tint := Color(0.06, 0.07, 0.08) if smoked else Color(0.72, 0.82, 0.86)
	var thin := 0.34 if smoked else 0.05
	var at := func(right: bool, up: float, forward: float) -> Vector2: return _corner(right, up * height, forward * deep, angle)
	var faces := [
		[[false, 0, 0], [true, 0, 0], [true, 1, 0], [false, 1, 0], thin * 0.6],
		[[false, 0, 0], [false, 0, 1], [false, 1, 1], [false, 1, 0], thin],
		[[true, 0, 0], [true, 0, 1], [true, 1, 1], [true, 1, 0], thin],
		[[false, 1, 0], [true, 1, 0], [true, 1, 1], [false, 1, 1], thin * 1.6],
		[[false, 0, 1], [true, 0, 1], [true, 1, 1], [false, 1, 1], thin],
	]
	var edge := Color(0.86, 0.94, 0.98)
	for face: Array in faces:
		var points := PackedVector2Array()
		for i in 4:
			points.append(at.call(face[i][0], face[i][1], face[i][2]))
		if absf((points[1] - points[0]).cross(points[2] - points[0])) + absf((points[2] - points[0]).cross(points[3] - points[0])) > 1.0:
			on.draw_polygon(points, PackedColorArray([Color(tint, face[4] * 0.7), Color(tint, face[4] * 0.7), Color(tint, face[4] * 1.5), Color(tint, face[4] * 1.5)]))
		on.draw_polyline(points + PackedVector2Array([points[0]]), Color(edge, 0.16), 0.9, true)
	# Light sliding over the front as the bench moves.
	var front := [at.call(false, 0, 1), at.call(true, 0, 1), at.call(true, 1, 1), at.call(false, 1, 1)]
	for band: Array in [[0.10, 0.07, 0.10], [0.21, 0.02, 0.08], [0.74, 0.05, 0.07]]:
		var x := fposmod(band[0] + lean.x * 0.9, 1.0) * 0.9
		var slant := 0.07
		on.draw_polygon(PackedVector2Array([front[0].lerp(front[1], x), front[0].lerp(front[1], x + band[1]), front[3].lerp(front[2], x + band[1] + slant), front[3].lerp(front[2], x + slant)]),
				PackedColorArray([Color(1, 1, 1, 0.01), Color(1, 1, 1, 0.01), Color(1, 1, 1, band[2]), Color(1, 1, 1, band[2])]))
	on.draw_line(front[3], front[2], Color(edge, 0.55), 1.2, true)
