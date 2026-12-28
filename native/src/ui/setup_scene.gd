class_name SetupScene
extends Control
## The listening corner drawn beside the catalogue. Each piece of it selects a group of equipment.

signal picked(id: String) ## Empty for every group, "favorites" or the id of a drawing.

const CANVAS := 320.0
const STAR := '<path fill="%s" d="m12 3 2.8 5.9 6.5.9-4.7 4.6 1.1 6.5-5.7-3.1-5.7 3.1 1.1-6.5L2.7 9.8l6.5-.9Z"/>'
const SQUARES := '<g fill="none"><rect x="4" y="4" width="5" height="5" rx="1"/><rect x="15" y="4" width="5" height="5" rx="1"/><rect x="4" y="15" width="5" height="5" rx="1"/><rect x="15" y="15" width="5" height="5" rx="1"/></g>'

var selected := ""

var _side: float
var _buttons := {}


func _init(side: float, chosen: String) -> void:
	_side = side
	selected = chosen
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for group: Dictionary in Library.catalog.setup:
		var box: Array = group.box
		_add(group.id, group.label, Rect2(box[0], box[1], box[2], box[3]), 4)
	_add("", "Todos os equipamentos", Rect2(144, 27, 48, 48), 6)
	_add("favorites", "Favoritos", Rect2(208, 27, 48, 48), 6)
	select(chosen)


static func categories(id: String) -> Array:
	for group: Dictionary in Library.catalog.setup:
		if group.id == id:
			return group.categories
	return []


func select(id: String) -> void:
	selected = id
	for each: String in _buttons:
		_paint(each)


func _add(id: String, label: String, area: Rect2, radius: int) -> void:
	var scale_to := _side / CANVAS
	var button := Button.new()
	button.position = area.position * scale_to
	button.size = area.size * scale_to
	button.tooltip_text = label
	button.accessibility_name = label
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := Look.box(Color.TRANSPARENT, radius, Look.color("accent"))
	button.add_theme_stylebox_override("focus", focus)
	var back := Panel.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", Look.box(Look.color("control"), radius))
	button.add_child(back)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := 8.0 * scale_to if id in ["", "favorites"] else 0.0
	picture.position = Vector2(inset, inset)
	picture.size = button.size - Vector2(inset, inset) * 2.0
	button.add_child(picture)
	add_child(button)
	_buttons[id] = {"button": button, "back": back, "picture": picture, "area": area}
	button.mouse_entered.connect(_paint.bind(id))
	button.mouse_exited.connect(_paint.bind(id))
	button.pressed.connect(func() -> void:
		select("" if selected == id else id)
		picked.emit(selected))


func _paint(id: String) -> void:
	var parts: Dictionary = _buttons[id]
	var lit: bool = id == selected or parts.button.is_hovered()
	var tool := id in ["", "favorites"]
	var ink := "#" + Look.color("accent" if lit else "muted" if tool else "secondary").to_html(false)
	parts.back.visible = tool and lit
	var width := roundi(parts.picture.size.x)
	if tool:
		var shape: String = SQUARES if id == "" else STAR % (ink if id == selected else "none")
		parts.picture.texture = Icons.svg('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" stroke="%s" stroke-width="1.3" stroke-linejoin="round">%s</svg>' % [ink, shape], width, 24.0)
		return
	var area: Rect2 = parts.area
	var art := ""
	for group: Dictionary in Library.catalog.setup:
		if group.id == id:
			art = group.art
	var face := "#" + Look.color("active" if id == selected else "panel").to_html(false)
	for style: Array in [["setup-top", 'fill="#%s"' % Look.color("control").to_html(false)], ["setup-face", 'fill="%s"' % face], ["setup-feet", 'fill="%s" stroke="none"' % ink], ["setup-detail", 'fill="none" stroke-width="0.8" opacity="0.65"']]:
		art = art.replace('class="%s"' % style[0], style[1])
	parts.picture.texture = Icons.svg('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s" width="%s" height="%s" fill="none" stroke="%s" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round">%s</svg>' % [area.size.x, area.size.y, area.size.x, area.size.y, ink, art], width, area.size.x)


func _draw() -> void:
	# The shadow of the group on the floor.
	draw_set_transform(Vector2(160, 301) * _side / CANVAS, 0.0, Vector2(1.0, 5.0 / 144.0))
	draw_circle(Vector2.ZERO, 144.0 * _side / CANVAS, Color(0, 0, 0, 0.28), true, -1.0, true)
