class_name RecordView
extends Node2D
## A sleeve or a record lying loose on the bench.

const LIT := preload("res://src/view/scenery.gdshader")
const LAND_SECONDS := 0.9

var item: Records.Item
var records: Records
var held := false

var _face := RecordFace.new(Records.DISC)
var _cover: Node2D
var _slide := 0.0 ## 1 = the sleeve shows its record.
var _landing := -1.0 ## Progress of the fall onto the platter.
var _from := Vector2.ZERO
var _was_on: Device


func _init(new_item: Records.Item, new_records: Records) -> void:
	item = new_item
	records = new_records
	position = item.position
	_was_on = item.platter
	if item.is_disc:
		_face.position = item.size() / 2.0
		visible = item.platter == null
	else:
		_slide = 1.0 if item.open else 0.0
		_cover = Node2D.new()
		_cover.material = ShaderMaterial.new()
		_cover.material.shader = LIT
		_cover.draw.connect(_draw_cover)
	add_child(_face)
	if _cover:
		add_child(_cover)
	if records.spotify:
		records.spotify.changed.connect(refresh)
	refresh()


func materials() -> Array:
	return [_face.material, _cover.material] if _cover else [_face.material]


func art() -> Texture2D:
	return records.spotify.cover(item.image) if records.spotify else null


func refresh() -> void:
	_face.set_art(art())
	if _cover:
		_cover.queue_redraw()
	if item.platter != _was_on:
		_was_on = item.platter
		if item.platter:
			_from = position
			_landing = 0.0
		else:
			_landing = -1.0
			_face.scale = Vector2.ONE
			_face.modulate.a = 1.0
	visible = item.platter == null or _landing >= 0.0
	queue_redraw()


func _has_disc() -> bool:
	return records.find(item.uri, true) == null


func animate(delta: float) -> void:
	if item.is_disc:
		if _landing >= 0.0 and item.platter:
			_fall(delta)
		return
	var goal := 1.0 if item.open else 0.0
	if _slide != goal:
		_slide = move_toward(_slide, goal, delta / 0.28)
		queue_redraw()
	var shift := smoothstep(0.0, 1.0, _slide) * 0.22 * Records.SLEEVE
	_cover.position.x = -shift
	_face.position = item.size() / 2.0 + Vector2(shift, 0)
	_face.visible = _slide > 0.0 and _has_disc() and not held


## Rises over the turntable, lies down and lands on the platter.
func _fall(delta: float) -> void:
	_landing = minf(1.0, _landing + delta / LAND_SECONDS)
	var goal := item.platter.position + DeckView.platter_of(item.platter) - item.size() / 2.0
	var over := goal - Vector2(0, 54)
	if _landing < 0.42:
		var share := smoothstep(0.0, 1.0, _landing / 0.42)
		position = _from.lerp(over, share)
		_face.scale.y = lerpf(1.0, 0.16, share)
	else:
		var share := smoothstep(0.0, 1.0, (_landing - 0.42) / 0.58)
		position = over.lerp(goal, share)
		_face.scale.y = lerpf(0.16, 0.022, share)
	if _landing >= 1.0:
		_landing = -1.0
		visible = false


func _draw() -> void:
	if item.platter: # Its shadow falls on nothing while it lands.
		return
	var lift := 20.0 if held else 9.0
	var middle := item.size() / 2.0 + Vector2(lift * 0.3, lift)
	for i in 5:
		if item.is_disc:
			draw_circle(middle, Records.DISC / 2.0 - 4.0 + i * 3.0, Color(0, 0, 0, 0.09), true, -1.0, true)
		else:
			draw_rect(Rect2(middle - item.size() / 2.0 + Vector2(-_cover_shift(), 0), item.size()).grow(i * 3.0 - 4.0), Color(0, 0, 0, 0.09))


func _cover_shift() -> float:
	return -_cover.position.x


func _draw_cover() -> void:
	var area := Rect2(Vector2.ZERO, item.size())
	var texture := art()
	if texture:
		_cover.draw_texture_rect(texture, area, false)
	else:
		_cover.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(area.size.x, 0), area.size, Vector2(0, area.size.y)]), PackedColorArray([Color("625343"), Color("4c4034"), Color("201d1a"), Color("2c2621")]))
		var line := TextParagraph.new()
		line.width = area.size.x - 80.0
		line.alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_string(item.name, Look.BOLD, 40)
		line.draw(_cover.get_canvas_item(), Vector2(40, area.size.y / 2.0 - line.get_size().y / 2.0), Color("e0d4bc"))
	# Thickness of the cardboard: light on the upper edges, dark on the lower ones.
	_cover.draw_rect(Rect2(0, 0, area.size.x, 1.6), Color(1, 1, 1, 0.3))
	_cover.draw_rect(Rect2(0, 0, 1.6, area.size.y), Color(1, 1, 1, 0.2))
	_cover.draw_rect(Rect2(0, area.size.y - 2.2, area.size.x, 2.2), Color(0, 0, 0, 0.4))
	_cover.draw_rect(Rect2(area.size.x - 2.2, 0, 2.2, area.size.y), Color(0, 0, 0, 0.3))


## "disc" or "sleeve" under a point of the bench, or nothing.
func part_at(at: Vector2) -> String:
	if not visible or item.platter:
		return ""
	at -= position
	if item.is_disc:
		return "disc" if at.distance_to(item.size() / 2.0) < Records.DISC / 2.0 else ""
	if Rect2(_cover.position, item.size()).has_point(at):
		return "sleeve"
	return "disc" if _face.visible and at.distance_to(_face.position) < Records.DISC / 2.0 else ""
