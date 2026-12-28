class_name CoverflowView
extends Control
## The records of the collection, as boxes standing in their piece of furniture. The one that was chosen turns its
## cover to the front and shows its record.

const LIT := preload("res://src/view/scenery.gdshader")
const STAGE := Rect2(26, 28, 2388, 416)
const SIDE := 400.0
const PITCH := 38.0 ## Distance between sleeves.
const SPINE := 24.0
const THIN := 6.0 ## A sleeve seen from the front.
const DEEP := 128.0 ## The furniture is not as deep as the sleeves are wide.
const FRONT := 8.0
const OPEN_GAP := 500.0 ## From the chosen album to its neighbours.
const OPEN_SHIFT := -100.0
const SPEED := 7.5 ## How fast everything takes its place, per second.
const LABEL := 16.0

var shelf: Shelf
var lean := Vector2(0.0, 0.17)
var dragging := false: set = set_dragging

var _cards := {} ## uri -> {x, turn, slide}
var _drawn: Array = [] ## Cards on screen, from left to right: [index, uri].
var _closed := Node2D.new()
var _face := RecordFace.new(SIDE - 16.0)
var _open := Node2D.new()
var _message := Label.new()
var _face_uri := ""
var _moving := true
var _titles := {} ## uri -> TextLine


func _init(device: Device, records: Records) -> void:
	shelf = Shelf.new(device, records)
	position = STAGE.position
	size = STAGE.size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Node2D in [_closed, _open]:
		layer.material = ShaderMaterial.new()
		layer.material.shader = LIT
	_closed.draw.connect(_draw_cards.bind(false))
	_open.draw.connect(_draw_cards.bind(true))
	for child: Node in [_closed, _face, _open, _message]:
		add_child(child)
	_message.size = STAGE.size - Vector2(140, 0)
	_message.position.x = 70
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.add_theme_font_override("font", Look.MEDIUM)
	_message.add_theme_font_size_override("font_size", 28)
	_message.add_theme_color_override("font_color", Color("e0d4bc"))
	records.changed.connect(refresh)
	if records.spotify:
		records.spotify.changed.connect(refresh)
		records.spotify.load_collection(shelf.mode())
	refresh()


func materials() -> Array:
	return [_closed.material, _face.material, _open.material]


func look_from(new_lean: Vector2) -> void:
	if not new_lean.is_equal_approx(lean):
		lean = new_lean
		_repaint()


func set_dragging(value: bool) -> void:
	dragging = value
	refresh()


func refresh() -> void:
	_moving = true
	var empty := shelf.albums().is_empty()
	_message.visible = empty
	_message.text = shelf.message() if shelf.message() else "Nenhum álbum salvo." if shelf.mode() == "albums" else "Nenhuma playlist encontrada."
	if shelf.records.spotify == null:
		_message.text = "Conecte sua conta Spotify para ver sua coleção."
	_repaint()


func _repaint() -> void:
	_closed.queue_redraw()
	_open.queue_redraw()
	_place_face()


## Where the middle of an album rests, measured from the middle of the furniture.
func _home(index: int) -> float:
	var all := shelf.albums().size()
	var middle := shelf.center()
	var distance := index - middle
	if shelf.chosen() >= 0:
		return OPEN_SHIFT if index == shelf.chosen() else signf(distance) * (OPEN_GAP + PITCH * (absf(distance) - 1.0))
	# The first and last albums stand against the ends of the furniture.
	var span := maxf(0.0, STAGE.size.x / 2.0 - 24.0)
	var reach := minf(36.0, maxf(1.0, (all - 1) / 2.0))
	return distance * PITCH - span * maxf(0.0, 1.0 - middle / reach) + span * maxf(0.0, 1.0 - (all - 1 - middle) / reach)


func animate(delta: float) -> void:
	_spin(delta)
	if not _moving:
		return
	var ease_in := 1.0 - exp(-delta * SPEED)
	var all := shelf.albums()
	var chosen := shelf.chosen()
	var kept := {}
	_drawn.clear()
	_moving = false
	for i in range(maxi(0, floori(shelf.center()) - 80), mini(all.size(), ceili(shelf.center()) + 81)):
		var uri: String = all[i].uri
		var goal := {"x": _home(i), "turn": 0.0 if i == chosen else 1.0, "slide": 1.0 if i == chosen else 0.0}
		if absf(goal.x) > STAGE.size.x / 2.0 + SIDE:
			continue
		var card: Dictionary = _cards.get(uri, goal)
		if dragging:
			card = goal
		for key: String in goal:
			card[key] = lerpf(card[key], goal[key], ease_in * (0.6 if key == "slide" else 1.0))
			if absf(card[key] - goal[key]) < (0.2 if key == "x" else 0.002):
				card[key] = goal[key]
			else:
				_moving = true
		kept[uri] = card
		_drawn.append([i, uri])
	_cards = kept
	_repaint()


func _spin(delta: float) -> void:
	var playing := shelf.records.playing
	var item := shelf.records.on_platter(playing) if playing else null
	if item and item.uri == _face_uri and _face.visible:
		_face.turn = fposmod(_face.turn + delta * TAU / 8.0, TAU)


func _album(entry: Array) -> Dictionary:
	var all := shelf.albums()
	return all[entry[0]] if entry[0] < all.size() and all[entry[0]].uri == entry[1] else {}


func _place_face() -> void:
	_face.visible = false
	var index := shelf.chosen()
	if index < 0:
		return
	var album: Dictionary = shelf.albums()[index]
	var card: Dictionary = _cards.get(album.uri, {})
	if card.is_empty() or card.turn > 0.5 or shelf.records.find(album.uri, true):
		return
	if _face_uri != album.uri:
		_face_uri = album.uri
		_face.turn = 0.0
	_face.visible = true
	_face.position = _screen(card.x + SIDE / 2.0 * card.slide, SIDE / 2.0, FRONT + 3.0)
	if shelf.records.spotify:
		_face.set_art(shelf.records.spotify.cover(Spotify.cover_url(album, 250.0)))


## From the middle of the shelf, the top of the sleeves and the distance behind the front to this control.
func _screen(x: float, y: float, deep: float) -> Vector2:
	return Vector2(STAGE.size.x / 2.0 + x, STAGE.size.y - SIDE - 4.0 + y) - lean * deep


func _draw_cards(open: bool) -> void:
	var order := _drawn.duplicate()
	if lean.x > 0.0: # Each one hides the sides of those behind it.
		order.reverse()
	for entry: Array in order:
		var album := _album(entry)
		if not album.is_empty() and _cards.has(entry[1]) and (_cards[entry[1]].turn < 0.98) == open:
			_draw_card(_open if open else _closed, album, _cards[entry[1]])


func _draw_card(on: Node2D, album: Dictionary, card: Dictionary) -> void:
	var angle: float = card.turn * PI / 2.0
	var wide := Vector2(cos(angle) * SIDE, -sin(angle) * DEEP) # From the left edge of the cover to its spine: across, deep.
	var thick := Vector2(sin(angle) * SPINE, cos(angle) * THIN)
	var middle := Vector2(card.x, FRONT + DEEP / 2.0 * sin(angle))
	var left := middle - wide / 2.0 - Vector2(thick.x / 2.0, 0.0)
	var right := middle + wide / 2.0 - Vector2(thick.x / 2.0, 0.0)
	var texture: Texture2D = shelf.records.spotify.cover(Spotify.cover_url(album, 400.0 if card.turn < 0.98 else 250.0)) if shelf.records.spotify else null
	var at := func(point: Vector2, y: float) -> Vector2: return _screen(point.x, y, point.y)
	var paint := func(a: Vector2, b: Vector2, from: float, to: float, low: Color, high: Color) -> void:
		var points := PackedVector2Array([at.call(a, 0.0), at.call(b, 0.0), at.call(b, SIDE), at.call(a, SIDE)])
		if (points[1] - points[0]).cross(points[3] - points[0]) <= 0.5: # Seen from behind or on its edge.
			return
		if texture:
			on.draw_polygon(points, PackedColorArray([low, high, high, low]), PackedVector2Array([Vector2(from, 0), Vector2(to, 0), Vector2(to, 1), Vector2(from, 1)]), texture)
		else:
			on.draw_polygon(points, PackedColorArray([low * Color("625343"), high * Color("625343"), high * Color("2c2621"), low * Color("2c2621")]))
	# The cover, darker where it goes into the furniture.
	var inside := Color.WHITE.darkened(0.75 * sin(angle))
	paint.call(left, right, 0.0, 1.0, inside, Color.WHITE.darkened(0.35 * sin(angle)))
	if sin(angle) > 0.05: # The other side of the sleeve.
		paint.call(right + thick, left + thick, 1.0, 0.0, Color.WHITE.darkened(0.45), Color.WHITE.darkened(0.8))
	var top := PackedVector2Array([at.call(left, 0.0), at.call(left + thick, 0.0), at.call(right + thick, 0.0), at.call(right, 0.0)])
	if absf((top[2] - top[0]).cross(top[1] - top[3])) > 4.0:
		on.draw_polygon(top, PackedColorArray([Color("3b352d"), Color("3b352d"), Color("b7ab95"), Color("b7ab95")]))
	if sin(angle) > 0.2:
		var half := right + thick / 2.0
		paint.call(right, half, 0.94, 0.97, Color(0.62, 0.62, 0.62), Color.WHITE)
		paint.call(half, right + thick, 0.97, 1.0, Color.WHITE, Color(0.5, 0.5, 0.5))
		if card.turn > 0.9:
			_draw_title(on, album, at.call(half, SIDE / 2.0))


func _draw_title(on: Node2D, album: Dictionary, middle: Vector2) -> void:
	if not _titles.has(album.uri):
		if _titles.size() > 400:
			_titles.clear()
		var line := TextLine.new()
		line.add_string(album.name, Look.BOLD, int(LABEL * 2.0))
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if line.get_line_width() > SIDE * 0.94 * 2.0:
			line.width = SIDE * 0.94 * 2.0
		_titles[album.uri] = line
	var title: TextLine = _titles[album.uri]
	on.draw_set_transform(middle, PI / 2.0, Vector2.ONE * 0.5)
	var from := -title.get_size() / 2.0
	title.draw_outline(on.get_canvas_item(), from, 8, Color(0, 0, 0, 0.45))
	title.draw(on.get_canvas_item(), from, Color.WHITE)
	on.draw_set_transform(Vector2.ZERO)


## What is under a point of the furniture: {part, index}. Parts are "disc", "cover", "sleeve" and "stage".
func part_at(at: Vector2) -> Dictionary:
	if not STAGE.has_point(at):
		return {}
	at -= STAGE.position
	var index := shelf.chosen()
	if index >= 0 and _cards.has(shelf.albums()[index].uri):
		var card: Dictionary = _cards[shelf.albums()[index].uri]
		if Rect2(_screen(card.x - SIDE / 2.0, 0.0, FRONT), Vector2.ONE * SIDE).has_point(at):
			return {"part": "cover", "index": index}
		if _face.visible and at.distance_to(_face.position) < SIDE / 2.0 - 8.0:
			return {"part": "disc", "index": index}
	var nearest := PITCH / 2.0 + 1.0
	var found := -1
	for entry: Array in _drawn:
		if _cards.has(entry[1]) and entry[0] != index:
			var distance := absf(_screen(_cards[entry[1]].x, 0.0, FRONT).x - at.x)
			if distance < nearest:
				nearest = distance
				found = entry[0]
	return {"part": "sleeve", "index": found} if found >= 0 else {"part": "stage", "index": -1}
