class_name SettingsPanel
extends PanelContainer
## Room, interaction and listening settings, beside the bench or as a page of the start menu.

signal scene_changed(key: String, value: Variant) ## Saved with the project.
signal preference_changed(key: String, value: Variant) ## Saved on this computer.
signal calibration_requested
signal guide_requested
signal examples_requested
signal clear_requested
signal section_toggled

const WIDTH := 336.0
const THEMES := [["light", "Claro", Color("e9eeee")], ["graphite", "Grafite", Color("3a4147")], ["midnight", "Azul noturno", Color("1b2c4b")], ["sepia", "Sépia", Color("cdb58c")], ["scene", "Cenário", "scene"]]
const SCENES := [["studioIllustrated", "Estúdio", "studioIllustrated"], ["listeningIllustrated", "Sala de audição", "listeningIllustrated"], ["loftIllustrated", "Loft industrial", "loftIllustrated"]]

static var _open := {"Visual": true} ## Sections left open.

var _project: ProjectFile
var _values: Dictionary
var _list := Kit.column(12)
var _scroll := ScrollContainer.new()
var _room_only: Array[Control] = []


## "in_studio" adds what only makes sense with the bench in sight.
func _init(project: ProjectFile, preferences: Preferences, in_studio := true) -> void:
	_project = project
	_values = preferences.values
	add_theme_stylebox_override("panel", Look.raised(Look.color("side" if in_studio else "panel", 0.98), 14, Look.color("border", 0.45), Vector2(12, 12)))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var padding := MarginContainer.new()
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	padding.add_theme_constant_override("margin_right", 8 if in_studio else 0)
	padding.add_child(_list)
	_scroll.add_child(padding)
	Momentum.new(_scroll, _list, false)
	_list.add_child(_make_language())
	if in_studio:
		_add_offer("Acesso guiado", "Pratique no seu projeto: conexões, Spotify, entrada externa e MP3.", "Abrir tutorial", guide_requested)
		_add_offer("Montagens de exemplo", "Sistemas em móveis. Substitui a montagem atual.", "Escolher montagem", examples_requested)
		_add_section("Visual", "visual", _make_visual())
	_add_section("Interação", "touch", _make_interaction())
	_add_section("Som", "sound", _make_sound())
	if in_studio:
		var clear := Kit.button("Apagar tudo", clear_requested.emit)
		clear.custom_minimum_size.y = 40
		clear.add_theme_stylebox_override("normal", Look.box(Color(0.5, 0.08, 0.1, 0.22), 8, Color(0.7, 0.2, 0.2, 0.5)))
		clear.add_theme_stylebox_override("hover", Look.box(Color(0.6, 0.1, 0.12, 0.4), 8, Color(0.8, 0.25, 0.25, 0.8)))
		for state in ["font_color", "font_hover_color"]:
			clear.add_theme_color_override(state, Color("f0898b") if Look.color("side").get_luminance() < 0.3 else Color("a32428"))
		_list.add_child(clear)
	_sync_theme()


## Height of the whole list, limited to the room there is.
func fit(room: float, width := WIDTH) -> void:
	custom_minimum_size = Vector2(width, minf(room, _list.get_combined_minimum_size().y + 26.0))
	reset_size()


func _sync_theme() -> void:
	for each in _room_only:
		each.visible = _project.ui.canvasTheme == "scene"


func _add_offer(title: String, text: String, action: String, wanted: Signal, to: Control = _list) -> void:
	var box := Kit.column(7)
	box.add_child(Look.text(title, 13, "text", Look.SEMIBOLD))
	box.add_child(Look.text(text, 12, "secondary", Look.MEDIUM, true))
	var button := Kit.button(action, wanted.emit)
	button.custom_minimum_size.y = 36
	box.add_child(button)
	to.add_child(box)


func _add_section(title: String, icon: String, content: Control) -> void:
	_list.add_child(Kit.section(title, icon, content, _open.get(title, false), func(on: bool) -> void:
		_open[title] = on
		section_toggled.emit.call_deferred()))


static func _titled(title: String, content: Control) -> Control:
	var box := Kit.column(7)
	box.add_child(Look.text(title, 12, "text", Look.SEMIBOLD))
	box.add_child(content)
	return box


func _from_scene(key: String) -> Array:
	return [func() -> Variant: return _project.ui[key], func(value: Variant) -> void:
		scene_changed.emit(key, value)
		_sync_theme()]


func _from_preferences(key: String) -> Array:
	return [func() -> Variant: return _values[key], func(value: Variant) -> void: preference_changed.emit(key, value)]


func _make_language() -> Control:
	var line := Kit.row(9)
	var globe := TextureRect.new()
	globe.texture = Icons.get_icon("globe", 18)
	globe.modulate = Look.color("secondary")
	globe.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(globe)
	line.add_child(Look.text("Idioma", 13, "text", Look.SEMIBOLD))
	line.add_child(Kit.spacer())
	var link := _from_preferences("language")
	line.add_child(Kit.languages(link[0], link[1]))
	return line


func _make_visual() -> Control:
	var box := Kit.column(13)
	for each: Array in [["Fundo", THEMES, "canvasTheme"], ["Grade", [["dots", "Pontos", "dots"], ["lines", "Linhas", "lines"], ["hidden", "Invisível", "hidden"]], "canvasGrid"], ["Cenário", SCENES, "canvasBackdrop"], ["Hora do dia", [["dawn", "Nascer do dia", "dawn"], ["dusk", "Fim de tarde", "dusk"], ["night", "Noite", "night"]], "canvasTime"]]:
		var link := _from_scene(each[2])
		var part := _titled(each[0], Kit.pictures(each[1], link[0], link[1]))
		box.add_child(part)
		if each[2] in ["canvasBackdrop", "canvasTime"]:
			_room_only.append(part)
	var air := Kit.column(8)
	var level := _from_preferences("dust_level")
	air.add_child(Kit.dial("dust", "Partículas", ["few", "dust"], [[0.25, "Poucas partículas"], [0.5, "Partículas médias"], [1.0, "Muitas partículas"]],
		func() -> bool: return _values.dust > 0.0, func(on: bool) -> void: preference_changed.emit("dust", _values.dust_level if on else 0.0),
		level[0], func(value: float) -> void:
			preference_changed.emit("dust_level", value)
			if _values.dust > 0.0:
				preference_changed.emit("dust", value)))
	var rain := _from_preferences("rain")
	var amount := _from_preferences("rain_level")
	air.add_child(Kit.dial("rain", "Chuva nas janelas", ["drizzle", "storm"], [[0.2, "Chuva leve"], [0.5, "Chuva média"], [1.0, "Chuva forte"]], rain[0], rain[1], amount[0], amount[1]))
	var weather := _titled("Atmosfera", air)
	box.add_child(weather)
	_room_only.append(weather)
	var quality := _from_preferences("quality")
	box.add_child(_titled("Qualidade visual", Kit.choices([["high", "Alta"], ["low", "Baixa"]], 2, quality[0], quality[1])))
	box.add_child(Look.text("Baixa: sem texturas nem efeitos de luz e sombra, para computadores mais lentos.", 11, "muted", Look.MEDIUM, true))
	var effects := Kit.row(6)
	for each: Array in [["lamp", "Luz e sombras", "lighting"], ["layers", "Paralaxe", "parallax"], ["speaker", "Som da chuva", "rain_sound"]]:
		var link := _from_preferences(each[2])
		var button := Kit.icon_toggle(each[0], each[1], link[1])
		var sync := func() -> void: button.set_pressed_no_signal(link[0].call())
		button.set_meta("sync", sync)
		sync.call()
		effects.add_child(button)
	box.add_child(_titled("Efeitos", effects))
	return box


func _make_interaction() -> Control:
	var box := Kit.column(18)
	for each: Array in [
		["Orientação de conexões", "Mostra dicas e impede ligações incompatíveis. Desative para permitir erros quando os plugues encaixarem.", "guided"],
		["Dicas ao passar o mouse", "Mostra dicas nos controles e conexões dos equipamentos.", "hints"],
		["Cabos em ângulos retos", "Traça cabos com segmentos horizontais e verticais.", "right_angles"]]:
		var link := _from_preferences(each[2])
		box.add_child(Kit.check(each[0], each[1], link[0], link[1]))
	return box


func _make_sound() -> Control:
	var box := Kit.column(12)
	var room := _from_preferences("room")
	var rooms := Kit.pictures([["near", "Audição próxima", "near"], ["small", "Sala pequena", "small"], ["large", "Sala ampla", "large"]], room[0], room[1])
	for button: Control in rooms.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_titled("Ambiente sonoro", rooms))
	var intensity := _from_preferences("room_intensity")
	box.add_child(Kit.slider("Intensidade", 0.0, 10.0, 1.0, intensity[0], intensity[1], func(value: float) -> String: return "%d/10" % roundi(value)))
	box.add_child(Look.text("Reverberação estéreo na escuta final. Em zero, o áudio permanece seco.", 12, "secondary", Look.MEDIUM, true))
	_add_offer("Ajuste de escuta com fones", "Volume, detalhes, estéreo, graves, agudos e sons da interface.", "Calibrar volume dos fones", calibration_requested, box)
	box.add_child(Look.text("Níveis de escuta", 12, "text", Look.SEMIBOLD))
	var volume := _from_preferences("output_level")
	box.add_child(Kit.slider("Volume do programa", 0.5, 1.2, 0.05, volume[0], volume[1], func(value: float) -> String: return "%d%%" % roundi(value * 100.0)))
	for each: Array in [["Graves", "bass"], ["Agudos", "treble"]]:
		var link := _from_preferences(each[1])
		box.add_child(Kit.slider(each[0], -6.0, 6.0, 1.0, link[0], link[1], func(value: float) -> String: return Readout.value("bass", value)))
	for each: Array in [["Sons de interação", "soundVolume"], ["Sons de funcionamento", "equipmentSoundVolume"]]:
		var link := _from_scene(each[1])
		box.add_child(Kit.slider(each[0], 0.0, 1.0, 0.05, link[0], link[1], Kit.sound_level))
	box.add_child(Look.text("Ajustes na saída de escuta; não alteram conexões nem potência simulada.", 12, "secondary", Look.MEDIUM, true))
	return box
