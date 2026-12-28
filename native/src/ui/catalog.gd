class_name Catalog
extends PanelContainer
## Equipment shelf at the bottom: search, favourites and cards to click or drag onto the bench.

signal chosen(type: String, dragging: bool)

const HEIGHT := 212.0

var _preferences: Preferences
var _strip := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _query := ""
var _favorites_only := false
var _count: Label


func _init(preferences: Preferences) -> void:
	_preferences = preferences
	custom_minimum_size.y = HEIGHT
	var style := Look.box(Look.color("side"), 0, Color.TRANSPARENT, Vector2(14, 12))
	style.border_color = Look.color("border", 0.4)
	style.border_width_top = 1
	add_theme_stylebox_override("panel", style)
	var line := Kit.row(16)
	add_child(line)
	line.add_child(_make_side())
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip.add_theme_constant_override("separation", 26)
	_scroll.add_child(_strip)
	line.add_child(_scroll)
	_fill()


func _make_side() -> Control:
	var side := Kit.column(10)
	side.custom_minimum_size.x = 204
	side.add_child(Look.text("Equipamentos", 14, "text", Look.BOLD))
	var search := LineEdit.new()
	search.placeholder_text = "Buscar"
	search.right_icon = Icons.get_icon("search", 16)
	search.clear_button_enabled = true
	search.text_changed.connect(func(text: String) -> void:
		_query = text
		_fill())
	search.text_submitted.connect(func(_text: String) -> void: search.release_focus())
	side.add_child(search)
	side.add_child(Kit.choices([[false, "Todos"], [true, "Favoritos"]], 2, func() -> bool: return _favorites_only, func(value: bool) -> void:
		_favorites_only = value
		_fill()))
	_count = Look.text("", 12, "muted", Look.MEDIUM, true)
	side.add_child(_count)
	return side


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
	var shown := 0
	for item: Dictionary in Library.catalog.items:
		if item.category == "DEBUG":
			continue
		var favorite: bool = item.type in _preferences.values.favorites
		var found := Array(_plain(_query).split(" ", false)).all(func(word: String) -> bool: return word in _plain(item.text + " " + item.category))
		if found and (favorite or not _favorites_only):
			groups.get_or_add(item.category, []).append(item)
			shown += 1 if Library.is_ported(item.type) else 0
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
		_strip.add_child(Look.text("Nenhum equipamento encontrado.", 13, "muted"))
	_count.text = "Clique para pegar ou arraste para a sala. %d modelos." % shown
	_scroll.scroll_horizontal = 0


func _make_card(item: Dictionary) -> Control:
	var ready := Library.is_ported(item.type)
	var card := Button.new()
	card.custom_minimum_size = Vector2(136, 144)
	card.disabled = not ready
	card.tooltip_text = str(Library.catalog.descriptions.get(item.type, "")).left(260) if ready else "Ainda não disponível na versão para Mac"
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
