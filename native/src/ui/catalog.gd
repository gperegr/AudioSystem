class_name Catalog
extends Control
## Equipment shelf at the bottom: a raised bay with the search and an illustration that selects the
## kind of equipment, beside the tray of cards to click or drag onto the bench.

signal chosen(type: String, dragging: bool)

const HEIGHT := 248.0 ## Of the bay.
const INSET := 25.0 ## How much lower the tray sits.
const BAY := 200.0
const ROUND := 26.0

var _preferences: Preferences
var _strip := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _query := ""
var _group := "" ## Drawing selected in the illustration, or "favorites".
var _scene: SetupScene
var _glide: Momentum
var _return := Control.new() ## Covers the cards while a record can be put away.
var _offered: Records.Item
var _discarding := 0 ## Pieces of equipment in hand, which can be left here.
var _dragging := false


func _init(preferences: Preferences) -> void:
	_preferences = preferences
	custom_minimum_size.y = HEIGHT
	mouse_filter = Control.MOUSE_FILTER_PASS
	var tray := MarginContainer.new()
	tray.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tray.offset_left = BAY
	tray.offset_top = INSET + 14.0
	tray.offset_bottom = -8.0
	tray.offset_right = -12.0
	add_child(tray)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.add_theme_constant_override("separation", 26)
	var padding := MarginContainer.new()
	padding.add_theme_constant_override("margin_left", 24)
	padding.add_child(_strip)
	_scroll.add_child(padding)
	tray.add_child(_scroll)
	_glide = Momentum.new(_scroll, _strip, true)
	_scroll.set_meta("geared", true) # Its movement is heard.
	var bay := Bay.new()
	bay.size = Vector2(BAY + ROUND, HEIGHT)
	bay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bay)
	var search := LineEdit.new()
	search.placeholder_text = "Buscar equipamentos"
	search.right_icon = Icons.get_icon("search", 16)
	search.clear_button_enabled = true
	search.position = Vector2(16, 16)
	search.size = Vector2(BAY - 32.0, 32)
	search.add_theme_font_size_override("font_size", 12)
	search.text_changed.connect(func(text: String) -> void:
		_query = text
		_fill())
	search.text_submitted.connect(func(_text: String) -> void: search.release_focus())
	add_child(search)
	_scene = SetupScene.new(184.0, "")
	_scene.position = Vector2(8, HEIGHT - 190.0)
	_scene.picked.connect(func(id: String) -> void:
		_group = id
		_query = ""
		search.text = ""
		_fill())
	add_child(_scene)
	_fill()
	_return.visible = false
	_return.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_return.position = Vector2(BAY, INSET)
	_return.draw.connect(_draw_return)
	add_child(_return)


## Receives a sleeve or record that is in hand, or nothing.
func offer(item: Records.Item) -> void:
	_offered = item
	_return.visible = item != null
	_return.queue_redraw()


## Receives equipment that is in hand. "dragging" is false when it follows the pointer without a pressed button.
func offer_discard(count: int, dragging: bool) -> void:
	_discarding = count
	_dragging = dragging
	_return.visible = count > 0
	_return.queue_redraw()


func _draw_return() -> void:
	var over := covers(get_global_mouse_position())
	if _discarding > 0:
		_draw_discard(over)
		return
	_return.draw_rect(Rect2(Vector2.ZERO, _return.size), Look.color("side", 0.94))
	_return.draw_style_box(Look.box(Look.color("hover") if over else Look.color("panel"), 14, Look.color("accent", 1.0 if over else 0.5)), Rect2(Vector2.ZERO, _return.size).grow(-16.0))
	var disc := _offered != null and _offered.is_disc
	var lines := [["Solte para guardar %s" if over else "Arraste aqui para guardar %s", Look.BOLD, 16, "text"], ["O vinil volta para a capa do álbum na coleção." if disc else "A capa volta para a Coleção de Discos Spotify.", Look.MEDIUM, 13, "secondary"]]
	lines[0][0] = lines[0][0] % ("o disco" if disc else "a capa")
	for i in 2:
		_return.draw_string(lines[i][1], Vector2(0, _return.size.y / 2.0 - 4.0 + i * 24.0), English.of(lines[i][0]), HORIZONTAL_ALIGNMENT_CENTER, _return.size.x, lines[i][2], Look.color(lines[i][3]))


func _draw_discard(over: bool) -> void:
	var red := Color("f87171")
	var area := Rect2(Vector2.ZERO, _return.size).grow(-16.0)
	_return.draw_rect(Rect2(Vector2.ZERO, _return.size), Look.color("side", 0.96))
	if over:
		_return.draw_style_box(Look.box(Color(red, 0.16), 14), area)
	var ink := red if over else Look.color("secondary")
	for edge: Array in [[area.position, Vector2(area.end.x, area.position.y)], [Vector2(area.end.x, area.position.y), area.end], [area.end, Vector2(area.position.x, area.end.y)], [Vector2(area.position.x, area.end.y), area.position]]:
		_return.draw_dashed_line(edge[0], edge[1], Color(ink, 1.0 if over else 0.6), 2.0, 8.0)
	var middle := _return.size.y / 2.0
	_return.draw_texture(Icons.get_icon("trash", 30), Vector2(_return.size.x / 2.0 - 15.0, middle - 62.0), ink)
	var lines := ["Clique aqui para descartar" if not _dragging else "Solte para descartar" if over else "Arraste aqui para descartar",
		"Remover %d equipamentos e seus cabos." % _discarding if _discarding > 1 else "Solte nesta área para remover o equipamento e seus cabos.",
		"Para manter, solte no canvas. Esc cancela o arraste."]
	for i in 3:
		_return.draw_string(Look.BOLD if i == 0 else Look.MEDIUM, Vector2(0, middle - 4.0 + i * 22.0), English.of(lines[i]), HORIZONTAL_ALIGNMENT_CENTER, _return.size.x, 16 if i == 0 else 13, red if over and i == 0 else Look.color("text" if i == 0 else "secondary"))


func _process(_delta: float) -> void:
	if _return.visible:
		_return.size = size - _return.position
		_return.queue_redraw()


## The curved shoulder joins the bay to the tray.
static func _outline(width: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(0, HEIGHT), Vector2(0, ROUND)])
	for i in range(1, 13):
		points.append(Vector2(0, ROUND).bezier_interpolate(Vector2(0, ROUND * 0.45), Vector2(ROUND * 0.45, 0), Vector2(ROUND, 0), i / 12.0))
	var shoulder := BAY - ROUND
	for i in range(0, 17):
		points.append(Vector2(shoulder, 0).bezier_interpolate(Vector2(BAY, 0), Vector2(BAY, INSET), Vector2(BAY + ROUND, INSET), i / 16.0))
	points.append_array([Vector2(width, INSET), Vector2(width, HEIGHT)])
	return points


func _draw() -> void:
	var points := _outline(size.x)
	for i in 5:
		draw_polyline(points.slice(1, points.size() - 1), Color(0, 0, 0, 0.05 * Look.depth()), 3.0 + i * 3.0, true)
	draw_colored_polygon(points, Look.color("side"))
	draw_polyline(points.slice(1, points.size() - 1), Look.color("border", 0.5), 1.0, true)


func covers(at: Vector2) -> bool:
	return _has_point(at - global_position)


func _has_point(at: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(at) and (at.y >= INSET or at.x <= BAY)


## Lower case without accents, so that "prateleira" and "áudio" are found however they are typed.
static func _plain(text: String) -> String:
	var result := text.to_lower()
	for pair: String in ["áa", "ãa", "âa", "àa", "ée", "êe", "íi", "óo", "ôo", "õo", "úu", "çc"]:
		result = result.replace(pair[0], pair[1])
	return result


func _fill() -> void:
	for child in _strip.get_children():
		child.queue_free()
	var groups := {}
	var wanted := SetupScene.categories(_group)
	for item: Dictionary in Library.catalog.items:
		if item.category == "DEBUG":
			continue
		var favorite: bool = item.type in _preferences.values.favorites
		var found := Array(_plain(_query).split(" ", false)).all(func(word: String) -> bool: return word in _plain(" ".join([item.text, item.category, English.of(item.text), English.of(item.category)])))
		if found and (_group == "" or (favorite if _group == "favorites" else item.category in wanted)):
			groups.get_or_add(item.category, []).append(item)
	for category: String in groups:
		var group := Kit.column(8)
		group.add_child(Look.text(category, 12, "muted", Look.SEMIBOLD))
		var cards := Kit.row(8)
		var ready: Array = groups[category].filter(func(item: Dictionary) -> bool: return Library.is_ported(item.type))
		var later: Array = groups[category].filter(func(item: Dictionary) -> bool: return not Library.is_ported(item.type))
		for item: Dictionary in ready + later:
			cards.add_child(_make_card(item))
		group.add_child(cards)
		_strip.add_child(group)
	if groups.is_empty():
		_strip.add_child(Look.text("Nenhum favorito ainda." if _group == "favorites" and _query == "" else "Nenhum equipamento encontrado.", 13, "muted"))
	_glide.stop()
	_scroll.scroll_horizontal = 0


func _make_card(item: Dictionary) -> Control:
	var ready := Library.is_ported(item.type)
	var card := Card.new()
	card.type = item.type
	card.custom_minimum_size = Vector2(136, 144)
	card.disabled = not ready
	card.tooltip_text = str(Library.catalog.descriptions.get(item.type, Library.display_name(item.type))).left(260) if ready else "Ainda não disponível na versão para Mac"
	card.add_theme_stylebox_override("normal", Look.box(Look.color("panel"), 10, Look.color("border", 0.3)))
	card.add_theme_stylebox_override("hover", Look.box(Look.color("control"), 10, Look.color("accent", 0.6)))
	card.add_theme_stylebox_override("disabled", Look.box(Look.color("panel", 0.45), 10))
	var box := Kit.column(3)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var picture := TextureRect.new()
	picture.texture = Icons.catalog(item.icon, 64)
	picture.modulate = Look.color("accent")
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	var lines: PackedStringArray = item.text.split("\n")
	var title := Look.text(lines[0], 12, "text", Look.SEMIBOLD, true)
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	if lines.size() > 1:
		var brand := Look.text(lines[1], 11, "secondary")
		brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		brand.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(brand)
	if not ready:
		box.modulate.a = 0.42
		return card
	var star := Kit.icon_button("star_on" if item.type in _preferences.values.favorites else "star", "Favorito", func() -> void: _toggle_favorite(item.type), 26)
	star.modulate = Look.color("accent")
	star.position = Vector2(106, 4)
	star.size = Vector2(26, 26)
	card.add_child(star)
	_make_draggable(card, item.type)
	return card


func _make_draggable(card: Button, type: String) -> void:
	var from := [Vector2.INF]
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				from[0] = event.position
			elif from[0] != Vector2.INF:
				from[0] = Vector2.INF
				if Rect2(Vector2.ZERO, card.size).has_point(event.position):
					chosen.emit(type, false)
		elif event is InputEventMouseMotion and from[0] != Vector2.INF and event.position.distance_to(from[0]) > 6.0:
			from[0] = Vector2.INF
			chosen.emit(type, true))


func _toggle_favorite(type: String) -> void:
	var favorites: Array = _preferences.values.favorites
	if type in favorites:
		favorites.erase(type)
	else:
		favorites.append(type)
	_preferences.store("favorites", favorites)
	var place := _scroll.scroll_horizontal
	_fill()
	_scroll.set_deferred("scroll_horizontal", place)


class Card extends Button:
	var type := ""

	func _make_custom_tooltip(_text: String) -> Object:
		return Portrait.preview(type) if Portrait.has_preview(type) else null


## Covers the cards that scroll under the raised bay.
class Bay extends Control:
	func _draw() -> void:
		var points := Catalog._outline(BAY)
		points = points.slice(0, points.size() - 2)
		var edge := PackedVector2Array()
		for point in points:
			edge.append(point.min(Vector2(BAY, HEIGHT)))
		edge.append(Vector2(BAY, HEIGHT))
		for i in 8:
			draw_rect(Rect2(BAY, INSET + 1.0, 8.0 - i, HEIGHT), Color(0, 0, 0, 0.035 * Look.depth()))
		draw_colored_polygon(edge, Look.color("side").lerp(Look.color("panel"), 0.18))
