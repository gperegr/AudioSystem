class_name HomeMenu
extends Control
## The start menu, over the live room: enter the studio, open or start projects, choose the room.

signal entered
signal new_requested
signal open_requested
signal showcase_requested
signal guide_requested
signal scene_changed(key: String, value: Variant)
signal language_chosen(language: String)
signal music_toggled(on: bool)
signal music_volume_changed(value: float)

const WIDEST := 1720.0

static var in_settings := false ## Which page is open; survives a change of colours.

var _project: ProjectFile
var _preferences: Preferences
var _main: Control
var _settings_page: Control
var _settings: SettingsPanel
var _continue: Button
var _music: Button
var _margins := MarginContainer.new()
var _title: Label


func _init(project: ProjectFile, preferences: Preferences, settings: SettingsPanel, has_project: bool) -> void:
	_project = project
	_preferences = preferences
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_make_scrim())
	_margins.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margins)
	var page := Kit.column(24)
	_margins.add_child(page)
	page.add_child(_make_brand())
	_main = _make_main(has_project)
	page.add_child(_main)
	_settings_page = _make_settings(settings)
	page.add_child(_settings_page)
	page.add_child(_make_footer())
	resized.connect(_arrange)
	show_settings(in_settings)


func _ready() -> void:
	_arrange()
	_continue.grab_focus()


func _arrange() -> void:
	var side := maxf(clampf(size.x * 0.05, 24.0, 88.0), (size.x - WIDEST) / 2.0)
	var edge := 24.0 if size.y < 750.0 else clampf(size.x * 0.04, 24.0, 56.0)
	var low := size.y < 780.0
	_title.add_theme_font_size_override("font_size", 64 if low else 92)
	_main.add_theme_constant_override("separation", 6 if low else 14)
	_settings.fit(size.y - edge * 2.0 - 270.0, 760.0)
	for each: Array in [["left", side], ["right", side], ["top", edge], ["bottom", edge]]:
		_margins.add_theme_constant_override("margin_" + each[0], int(each[1]))


func show_settings(on: bool) -> void:
	in_settings = on
	_main.visible = not on
	_settings_page.visible = on


func go_back() -> void:
	if in_settings:
		show_settings(false)
	else:
		entered.emit()


func _make_scrim() -> Control:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.58, 0.82])
	fade.colors = PackedColorArray([Look.color("side"), Look.color("side", 0.86), Look.color("side", 0.42), Look.color("side", 0.12)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 512
	texture.height = 1
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func make_mark(side: int) -> TextureRect:
	var mark := TextureRect.new()
	mark.texture = Icons.get_icon("mark", side)
	mark.modulate = Look.color("accent")
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


func _make_brand() -> Control:
	var line := Kit.row(12)
	line.add_child(make_mark(36))
	line.add_child(Look.text("Audio Lab", 18, "text", Look.BOLD))
	return line


func _make_main(has_project: bool) -> Control:
	var intro := Kit.column(14)
	intro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	var tight := FontVariation.new()
	tight.base_font = Look.BOLD
	tight.spacing_glyph = -5
	tight.variation_embolden = 0.35
	_title = Look.text("Audio Lab", 92, "text", tight)
	intro.add_child(_title)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	intro.add_child(gap)
	var actions := Kit.column(14)
	actions.custom_minimum_size.x = 368
	actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro.add_child(actions)
	_continue = _make_action("Continuar montagem" if has_project else "Entrar no estúdio", "arrow", entered.emit, true)
	actions.add_child(_continue)
	var pair := Kit.row(10)
	pair.add_child(_make_action("Nova montagem", "plus", new_requested.emit))
	pair.add_child(_make_action("Abrir projeto", "folder", open_requested.emit))
	actions.add_child(pair)
	var more := Kit.row(24)
	for each: Array in [["●  Ver vitrine", showcase_requested.emit, "accent"], ["Configurações", show_settings.bind(true), "secondary"], ["Como funciona", guide_requested.emit, "secondary"]]:
		more.add_child(_make_link(each[0], each[1], each[2]))
	actions.add_child(more)
	var rooms := _make_rooms()
	rooms.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rooms.custom_minimum_size.x = 440
	intro.add_child(rooms)
	return intro


func _make_action(text: String, icon: String, action: Callable, main := false) -> Button:
	var button := Kit.button(text, action)
	button.custom_minimum_size.y = 62 if main else 52
	button.focus_mode = Control.FOCUS_ALL
	if not main:
		button.text = "" # Picture and words are centred together.
		button.accessibility_name = text
		var line := Kit.row(9)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.set_anchors_preset(Control.PRESET_FULL_RECT)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture := make_mark(20)
		picture.texture = Icons.get_icon(icon, 20)
		picture.modulate = Look.color("text")
		line.add_child(picture)
		line.add_child(Look.text(text, 12, "text", Look.SEMIBOLD))
		button.add_child(line)
		button.add_theme_stylebox_override("normal", Look.box(Look.color("control", 0.94), 10, Color.TRANSPARENT, Vector2(12, 8)))
		button.add_theme_stylebox_override("hover", Look.box(Look.color("hover"), 10, Color.TRANSPARENT, Vector2(12, 8)))
		return button
	button.icon = Icons.get_icon(icon, 20)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", Look.BOLD)
	button.add_theme_font_size_override("font_size", 15)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, Look.box(Look.color("accent").lightened(0.12 if state == "hover" else 0.0), 12, Color.TRANSPARENT, Vector2(22, 16)))
		button.add_theme_color_override("icon_%s_color" % state, Look.color("side"))
	button.add_theme_color_override("icon_focus_color", Look.color("side"))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Look.color("side"))
	var ring := Look.box(Color.TRANSPARENT, 17, Look.color("accent"))
	ring.set_border_width_all(2)
	ring.set_expand_margin_all(6)
	button.add_theme_stylebox_override("focus", ring)
	return button


func _make_link(text: String, action: Callable, tint: String) -> Button:
	var button := Kit.button(text, action)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size.y = 40
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Look.color(tint))
	button.add_theme_color_override("font_focus_color", Look.color(tint))
	button.add_theme_color_override("font_hover_color", Look.color("accent"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func _make_rooms() -> Control:
	var box := Kit.column(12)
	box.add_child(Look.text("Escolha seu ambiente", 12, "text", Look.SEMIBOLD))
	var scenes := Kit.row(12)
	for each: Array in SettingsPanel.SCENES:
		var picture := TextureRect.new()
		picture.texture = load("res://assets/rooms/%s-wide.webp" % Look.ROOMS[each[0]])
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		scenes.add_child(_make_room(each[1], picture, 60.0, _project.ui.canvasTheme == "scene" and _project.ui.canvasBackdrop == each[0], func() -> void:
			scene_changed.emit("canvasBackdrop", each[0])
			scene_changed.emit("canvasTheme", "scene")))
	box.add_child(scenes)
	var plain := Kit.row(12)
	for each: Array in SettingsPanel.THEMES:
		if each[0] != "scene":
			var swatch := ColorRect.new()
			swatch.color = Look.PLAIN[each[0]][0]
			plain.add_child(_make_room(each[1], swatch, 20.0, _project.ui.canvasTheme == each[0], func() -> void: scene_changed.emit("canvasTheme", each[0])))
	box.add_child(plain)
	return box


func _make_room(label: String, picture: Control, height: float, chosen: bool, action: Callable) -> Button:
	var button := Kit.button("", action)
	button.accessibility_name = label
	button.custom_minimum_size = Vector2(0, height + 46.0)
	var frame := Look.box(Look.color("side"), 10, Look.color("accent" if chosen else "border", 1.0 if chosen else 0.7))
	if chosen:
		frame.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", frame)
	var lit := frame.duplicate()
	lit.border_color = Look.color("accent")
	for state in ["hover", "pressed"]:
		button.add_theme_stylebox_override(state, lit)
	var mask := Panel.new() # Rounds the corners of the picture.
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.add_theme_stylebox_override("panel", Look.box(Color.WHITE, 6))
	mask.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	mask.offset_bottom = 6.0 + height
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(picture)
	button.add_child(mask)
	var name_label := Look.text(label, 11, "accent" if chosen else "secondary", Look.SEMIBOLD)
	name_label.position = Vector2(13, height + 17.0)
	button.add_child(name_label)
	return button


func _make_settings(settings: SettingsPanel) -> Control:
	var page := Kit.column(24)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.custom_minimum_size.x = 760
	var head := Kit.row(24)
	var back := Kit.button("Voltar", show_settings.bind(false))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size = Vector2(90, 40)
	head.add_child(back)
	head.add_child(Look.text("Configurações", 34, "text", Look.BOLD))
	page.add_child(head)
	_settings = settings
	settings.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	settings.section_toggled.connect(_arrange)
	page.add_child(settings)
	return page


func _make_footer() -> Control:
	var box := Kit.column(16)
	var rule := ColorRect.new()
	rule.color = Look.color("border", 0.6)
	rule.custom_minimum_size.y = 1
	box.add_child(rule)
	var line := Kit.row(18)
	line.alignment = BoxContainer.ALIGNMENT_END
	_music = _make_link("Música", func() -> void:
		music_toggled.emit(not _preferences.values.music)
		sync_music(), "secondary")
	_music.add_theme_constant_override("h_separation", 8)
	line.add_child(_music)
	var volume := HSlider.new()
	volume.custom_minimum_size.x = 128
	volume.max_value = 1.0
	volume.step = 0.01
	volume.value = _preferences.values.music_volume
	volume.scrollable = false
	volume.accessibility_name = "Volume da música do menu"
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume.value_changed.connect(func(value: float) -> void: music_volume_changed.emit(value))
	line.add_child(volume)
	line.add_child(Kit.languages(func() -> String: return _preferences.values.language, func(language: String) -> void: language_chosen.emit(language)))
	box.add_child(line)
	sync_music()
	return box


func sync_music() -> void:
	var on: bool = _preferences.values.music
	_music.icon = Icons.get_icon("speaker" if on else "speaker_off", 18)
	_music.tooltip_text = "Pausar música do menu" if on else "Ativar música do menu"
	for state in ["font_color", "icon_normal_color"]:
		_music.add_theme_color_override(state, Look.color("accent" if on else "secondary"))
