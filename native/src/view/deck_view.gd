class_name DeckView
extends Node2D
## Moving parts of turntables and of the tape deck, drawn from their own pictures, and the dust cover, which is
## a transparent box. A three-dimensional edition can animate meshes from the same Mechanism.

const STROBE_TRAVEL := 112.0 / 360.0 ## Width of the marks that pass in one degree.
const RECORD_STEPS := 60
const OPEN_ANGLE := deg_to_rad(110.0)
const OPEN_SECONDS := 0.52
const TUBE := [[8.0, "030708"], [6.5, "182226"], [4.6, "9fabb1"], [0.8, "e7efed"]]
const COVER_DEPTH := 88.0 ## Closed, it is as deep as the cabinet drawn under it.
const OPEN_DEPTH := 300.0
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
		queue_redraw()


## Middle of what lies on the platter, in the coordinates of the device.
static func platter_of(of: Device) -> Vector2:
	var pieces: Dictionary = of.definition.get("pieces", {})
	var place: Array = pieces.get("disc", pieces.get("record", {"rect": [0, 0, of.size.x, 0]})).rect
	return Vector2(place[0] + place[2] / 2.0, place[1] + place[3] / 2.0)


## A Spotify record seen from the front: its label shows a strip of the cover and the light slides over it.
func _draw_record(turn: float) -> void:
	var item := records.on_platter(device) if records else null
	if item == null:
		return
	var middle := platter_of(device)
	for part: Array in [[Vector2(Records.DISC / 2.0, 6.0), 0.0], [Vector2(Records.DISC * 0.17, 2.6), -2.2]]:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var places := PackedVector2Array()
		for i in 48:
			var spot := Vector2.from_angle(TAU * i / 48.0)
			points.append(middle + Vector2(0, part[1]) + spot * part[0])
			var down := spot.y * 0.5 + 0.5
			colors.append(Color("76817f").lerp(Color("080c0d"), minf(1.0, down / 0.4)).lerp(Color("333b3a"), clampf((down - 0.4) / 0.34, 0.0, 1.0)) if part[1] == 0.0 else Color.WHITE)
			places.append(Vector2(0.5, 0.5) + spot.rotated(-turn * TAU) * 0.5)
		var art := records.spotify.cover(item.image) if records.spotify and part[1] else null
		if art:
			draw_polygon(points, colors, places, art)
		else:
			draw_polygon(points, colors if part[1] == 0.0 else PackedColorArray([Color("8a7151")]))
	if device.is_running():
		var glint := middle.x + (fmod(turn * 3.0, 1.0) * 2.0 - 1.0) * Records.DISC * 0.5
		var half := Records.DISC / 2.0
		for i in 12:
			var x := glint + (i - 6.0) * 5.0
			var tall := 5.0 * sqrt(maxf(0.0, 1.0 - pow((x - middle.x) / half, 2.0)))
			draw_line(Vector2(x, middle.y - tall), Vector2(x, middle.y + tall), Color(1, 1, 1, 0.26 * (1.0 - absf(i - 6.0) / 6.0)), 5.0)


func _piece(name: String, frame := 0) -> void:
	var piece: Dictionary = _pieces[name]
	var box: Array = device.definition.atlas[int(piece.frames[frame])]
	var region := Rect2(box[0], box[1], box[2], box[3])
	draw_texture_rect_region(_atlas, Rect2(Vector2(piece.rect[0], piece.rect[1]), region.size / device.definition.scale), region)


func _strip(name: String, share: float) -> void:
	var count: int = _pieces[name].frames.size()
	_piece(name, posmod(roundi(share * count), count))


func _draw() -> void:
	var mechanism := device.mechanism
	if device.type == "tapeDeck":
		_draw_reels(mechanism)
		return
	var turn := mechanism.platter / 360.0 if mechanism else 0.0
	match device.type:
		"turntableLinear": _draw_linear(mechanism, turn)
		"turntableAutomatic":
			_strip("single" if int(device.state.tt.size) == 7 else "record", turn)
			_draw_record(turn)
			_draw_automatic_arm(mechanism)
		_:
			if device.type == "turntableBelt":
				_strip("platter", turn)
			else:
				_strip("platter", fposmod((mechanism.strobe if mechanism else 0.0) * STROBE_TRAVEL / 7.0, 1.0))
			_strip("record", turn)
			_draw_record(turn)
			_draw_pivot_arm(mechanism)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## From the drawing of the arm to the device.
func _drawing() -> Transform2D:
	var m: Array = _shape.matrix
	return Transform2D(Vector2(m[0], 0), Vector2(0, m[1]), Vector2(m[2], m[3]))


## Seen from the front, an arm that turns only looks shorter; its head keeps its shape.
func _draw_pivot_arm(mechanism: Mechanism) -> void:
	var s := _shape
	var at: float = mechanism.arm if mechanism else s.restX
	var up: float = mechanism.lift if mechanism else 1.0
	var move := Vector2(at - s.tipX, lerpf(s.contactY, s.restY, up) - s.tipY)
	var length: float = s.endX - s.pivotX
	var wide := (length + move.x) / length
	var tall := 0.35 + 0.65 * minf(1.0, (s.restX - at) / (s.restX - s.leadIn))
	var shear: float = (move.y + (1.0 - tall) * (s.endY - s.pivotY)) / length
	var tube := Transform2D(Vector2(wide, shear), Vector2(0, tall), Vector2(s.pivotX * (1.0 - wide), s.pivotY * (1.0 - tall) - shear * s.pivotX))
	var drawing := _drawing()
	draw_set_transform_matrix(drawing * tube * drawing.affine_inverse())
	_piece("tube")
	draw_set_transform_matrix(drawing * Transform2D(0.0, move) * drawing.affine_inverse())
	_piece("head")
	if device.type == "turntableDirect" and device.state.tt.stylusLight and device.powered:
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var tip := drawing * Vector2(at, lerpf(s.contactY, s.restY, up))
		for size: float in [22.0, 13.0, 6.0]:
			draw_circle(tip, size, Color(1.0, 0.93, 0.76, 0.13))


func _draw_automatic_arm(mechanism: Mechanism) -> void:
	var angle := 0.028 + (mechanism.arm if mechanism else 0.0) * 0.48
	var from := _drawing() * Vector2(454, 39)
	var down := minf(1.0, (mechanism.arm if mechanism else 0.0) / 0.5)
	var end := Vector2(454.0 - 300.0 * sin(angle), 64.0 + (_shape.contactY - 64.0) * down - (mechanism.lift if mechanism else 0.0) * 12.0)
	for stroke: Array in TUBE:
		draw_line(from, _drawing() * end, Color(stroke[1]), stroke[0], true)
	draw_set_transform(end - Vector2(16, 1))
	_piece("head")
	draw_set_transform(Vector2.ZERO)
	_piece("bearing")


func _draw_linear(mechanism: Mechanism, turn: float) -> void:
	_strip("rim", fposmod((mechanism.platter if mechanism else 0.0) / 72.0 / 5.0, 1.0))
	var disc: String = device.state.tt.disc
	if disc != "none":
		var middle: float = _pieces.disc.rect[0] + _pieces.disc.rect[2] / 2.0
		var wide := 0.5795 if disc == "single" else 1.0
		draw_set_transform(Vector2(middle * (1.0 - wide), 0), 0.0, Vector2(wide, 1))
		_piece("disc")
		draw_set_transform(Vector2.ZERO)
	_draw_record(turn)
	var shift := (mechanism.arm if mechanism else Mechanism.LINEAR_REST) - Mechanism.LINEAR_REST
	draw_set_transform(Vector2(shift, 0))
	_piece("carriage")
	if mechanism and mechanism.phase == "scanning":
		draw_rect(Rect2(621, 91, 8, 3), Color("d49667"))
	draw_set_transform(Vector2(shift, -4.0 * (mechanism.lift if mechanism else 1.0)))
	_piece("pickup")
	draw_set_transform(Vector2.ZERO)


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
	var back := COVER_DEPTH - forward * cos(angle) + up * sin(angle)
	return Vector2(hinge[0] + (hinge[2] if right else 0.0), hinge[1] - raised) - lean * back


func _draw_cover(on: Node2D, behind: bool) -> void:
	var angle := _angle()
	if behind != (angle > deg_to_rad(50.0)):
		return
	var height: float = _cover.height
	var deep := lerpf(COVER_DEPTH, OPEN_DEPTH, smoothstep(0.0, 1.0, angle / deg_to_rad(60.0)))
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
