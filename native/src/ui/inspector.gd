class_name Inspector
extends PanelContainer
## Floating properties of the selected device or cable.

signal audio_requested(device: Device)
signal cable_edited
signal resized_content

const WIDTH := 344.0
const LABELS := {"volume": "Volume", "bass": "Graves", "treble": "Agudos", "balance": "Balanço L/R", "eqLevel": "Nível de saída", "subLevel": "Subwoofer",
	"direct": "DIRECT", "preMuted": "Mudo", "preMono": "Mono", "preInvert": "Inverter polaridade", "utilityLoudness": "Loudness", "utilityMono": "Mono", "trayOpen": "Abrir bandeja",
	"tapeVolume": "Nível de saída", "lidOpen": "Abrir tampa"}
const MATERIALS := {"metal": "Metal", "black": "Preto", "lightWood": "Madeira clara", "darkWood": "Madeira escura"}
const COLORS := ["#ef4444", "#f97316", "#facc15", "#22c55e", "#60a5fa", "#a78bfa", "#e5e7eb", "#64748b"]
const TRAITS := [["Graves", "bass", -0.8, 0.8, "Enxutos", "Encorpados"], ["Agudos", "treble", -1.5, 1.5, "Suaves", "Brilhantes"],
	["Saturação", "drive", 0.0, 1.05, "Sutil", "Marcante"], ["Harmônicos pares", "asymmetry", 0.0, 0.11, "Discretos", "Presentes"]]

var _rig: Rig
var _device: Device
var _shape := "" ## Facts that change which controls exist.
var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _live: Array[Callable] = []


func _init(rig: Rig) -> void:
	_rig = rig
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", Look.raised(Look.color("panel", 0.97), 16, Look.color("border", 0.45), Vector2(16, 16)))
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 14)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 10)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_body)
	_scroll.add_child(margin)
	Momentum.new(_scroll, _body, false)
	visible = false
	_body.minimum_size_changed.connect(resized_content.emit)
	rig.device_changed.connect(func(device: Device) -> void:
		if device == _device:
			_refresh())
	rig.flow_changed.connect(_refresh)


## Height that fits the contents, up to the space available.
func fit(limit: float) -> void:
	size = Vector2(WIDTH, minf(limit, _body.get_combined_minimum_size().y + 34.0))


func show_nothing() -> void:
	_device = null
	visible = false


func _clear() -> void:
	_live.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


static func _facts(device: Device) -> String:
	return "%s %s %s %s" % [device.id, device.damaged(), device.audio_buffer, device.file_name]


func _refresh() -> void:
	if _device == null or _device not in _rig.devices:
		return
	if _facts(_device) != _shape:
		show_device(_device)
		return
	Kit.sync(_body)
	for update in _live:
		update.call()


func _process(_delta: float) -> void:
	if visible and _device and (_device.state.get("playing", false) or _device.mechanism and _device.mechanism.turning()):
		for update in _live:
			update.call()


func _title(title: String, subtitle: String) -> void:
	var head := Kit.column(2)
	head.add_child(Look.text(title, 18, "text", Look.BOLD, true))
	if subtitle != "":
		head.add_child(Look.text(subtitle, 12, "secondary", Look.MEDIUM, true))
	_body.add_child(head)


## Keeps something up to date while the device is shown.
func follow(update: Callable) -> void:
	_live.append(update)


func add_note(text: String) -> void:
	_body.add_child(Look.text(text, 11, "muted", Look.MEDIUM, true))


func section(title: String) -> VBoxContainer:
	var card := Kit.panel(Look.box(Look.color("side", 0.6), 10, Color.TRANSPARENT, Vector2(12, 11)))
	var box := Kit.column(10)
	card.add_child(box)
	if title != "":
		box.add_child(Look.text(title, 12, "muted", Look.SEMIBOLD))
	_body.add_child(card)
	return box


func _fact(box: Control, label: String, value: String) -> void:
	var line := Kit.row()
	line.add_child(Look.text(label, 12, "secondary"))
	line.add_child(Kit.spacer())
	line.add_child(Look.text(value, 12, "text", Look.SEMIBOLD))
	box.add_child(line)


# Devices

func show_device(device: Device) -> void:
	_device = device
	_shape = _facts(device)
	_clear()
	var item: Array = Library.catalog.items.filter(func(entry: Dictionary) -> bool: return entry.type == device.type)
	var lines: PackedStringArray = item[0].text.split("\n") if not item.is_empty() else PackedStringArray([device.name()])
	_title(lines[1] if lines.size() > 1 else lines[0], lines[0] if lines.size() > 1 else "")
	var controls: Array = device.definition.controls
	var has_power := controls.any(func(control: Dictionary) -> bool: return control.path == "powered")
	var state := Look.text("", 12, "accent", Look.SEMIBOLD, true)
	_body.add_child(state)
	_live.append(func() -> void:
		var source := Readout.source(device) if device.powered else ""
		var status := "Danificado" if device.damaged() else "" if not has_power else "Ligado" if device.powered else "Desligado"
		state.text = " · ".join([status, source].filter(func(part: String) -> bool: return part != ""))
		state.visible = state.text != "")
	if device.damaged():
		section("").add_child(Look.text("DANIFICADO · Sobrecarga elétrica simulada. Substitua o equipamento por outro do catálogo.", 12, "text", Look.SEMIBOLD, true))
	elif has_power:
		section("Energia").add_child(Kit.toggle("LIGAR / DESLIGAR", func() -> bool: return device.powered, func(on: bool) -> void: _rig.set_value(device, "powered", on)))
	_add_specs(device)
	_add_character(device)
	if device.mechanism and not device.damaged():
		_add_transport(device)
	if BenchScene.made_for(device.type):
		_add_scenery(device)
	if Device.turns(device.type):
		_add_rotation(device)
	var sources := SourceSections.new(self, _rig, device)
	sources.add()
	_add_controls(device)
	if not SourceSections.replaces_playback(device):
		_add_playback(device)
	sources.add_spectrum()
	_add_listening(device)
	_add_signals(device)
	var description := str(Library.catalog.descriptions.get(device.type, ""))
	if description != "":
		_body.add_child(Look.text(description, 12, "muted", Look.MEDIUM, true))
	if not device.damaged() and not device.definition.controls.is_empty():
		_body.add_child(Kit.button("RESTAURAR CONFIGURAÇÕES", func() -> void: _rig.restore_settings(device)))
	for update in _live:
		update.call()
	_scroll.scroll_vertical = 0
	visible = true


func _add_scenery(device: Device) -> void:
	var box := section("Ambiente da bancada")
	box.add_child(Look.text("Superfície", 12, "secondary"))
	box.add_child(Kit.choices(BenchScene.SURFACES.keys().map(func(key: String) -> Array: return [key, BenchScene.SURFACES[key]]), 3,
		func() -> String: return device.state.benchSurface, func(value: String) -> void: _rig.set_value(device, "benchSurface", value)))
	box.add_child(Kit.toggle("Painel acústico", func() -> bool: return device.state.benchBackdrop, func(on: bool) -> void: _rig.set_value(device, "benchBackdrop", on)))
	box.add_child(Look.text("Objetos decorativos", 12, "secondary"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for key: String in BenchScene.OBJECTS:
		var button := Kit.toggle(BenchScene.OBJECTS[key], func() -> bool: return key in device.state.benchDecorations, func(on: bool) -> void:
			var chosen: Array = device.state.benchDecorations.filter(func(other: String) -> bool: return other != key)
			_rig.set_value(device, "benchDecorations", chosen + [key] if on else chosen))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
	box.add_child(grid)


func _add_rotation(device: Device) -> void:
	var box := section("Orientação")
	var line := Kit.row(8)
	var status := Look.text("", 11, "accent", Look.SEMIBOLD, true)
	var turn := func(angle: float) -> void:
		status.text = "" if _rig.rotate_adapter(device, angle) else "Afaste o adaptador dos outros objetos para girar."
	line.add_child(Kit.icon_button("back", "Girar 90 graus para a esquerda", turn.bind(-90.0)))
	var angle_text := Look.text("", 13, "text", Look.SEMIBOLD)
	line.add_child(Kit.spacer())
	line.add_child(angle_text)
	line.add_child(Kit.spacer())
	line.add_child(Kit.icon_button("forward", "Girar 90 graus para a direita", turn.bind(90.0)))
	follow(func() -> void: angle_text.text = "%d°" % int(device.state.get("adapterRotation", 0)))
	box.add_child(line)
	box.add_child(Look.text("Gire em passos de 90°. Os conectores acompanham o adaptador.", 11, "muted", Look.MEDIUM, true))
	box.add_child(status)


func _add_specs(device: Device) -> void:
	var amp: Dictionary = Library.catalog.amps.get(device.type, {})
	var passive := Library.is_passive_load(device.type)
	if amp.is_empty() and not passive:
		return
	var box := section("Características do modelo")
	if not amp.is_empty():
		_fact(box, "Potência por canal", "%d W / 8 Ω" % amp.watts)
		_fact(box, "Carga mínima simulada", "%s Ω" % Readout.trimmed(amp.minOhms))
		_fact(box, "Potência por carga", " · ".join(amp.powerByOhms.keys().map(func(ohms: String) -> String: return "%d W / %s Ω" % [amp.powerByOhms[ohms], ohms])))
	else:
		var spec: Dictionary = Library.catalog.passive[device.type]
		_fact(box, "Impedância por bobina" if Library.in_group(device.type, "PASSIVE_SUB_TYPES") else "Impedância nominal", "%s Ω" % Readout.trimmed(spec.ohms))
		_fact(box, "Amplificação recomendada" if Library.recommended_power(device.type) else "Potência suportada", "%d W" % spec.watts)
	var loads := Look.text("", 12, "accent", Look.SEMIBOLD, true)
	var notes := Look.text("", 12, "secondary", Look.MEDIUM, true)
	box.add_child(loads)
	box.add_child(notes)
	_live.append(func() -> void:
		if amp.is_empty():
			loads.text = "Recebendo %s W" % Readout.trimmed(device.current_watts) if device.current_watts >= 0.05 else ""
			if device.overloaded:
				loads.text += " · acima da potência suportada"
		else:
			loads.text = "\n".join(["L", "R"].map(func(channel: String) -> String:
				var ohms: float = device.channel_loads[channel]
				if not is_finite(ohms):
					return channel + "  Sem carga"
				var limit := " · PROTEÇÃO" if ohms < amp.minOhms - 0.01 else ""
				return "%s  %.1f Ω  até %d W%s" % [channel, ohms, roundi(Library.amp_power(device.type, ohms)), limit]))
		loads.visible = loads.text != ""
		notes.text = "\n".join(device.notes.map(func(note: Dictionary) -> String: return note.detail))
		notes.visible = notes.text != "")


func _add_character(device: Device) -> void:
	var voice: Dictionary = Library.catalog.voicings.get(device.type, {})
	if not voice.is_empty():
		var box := section("Comportamento sonoro")
		for item: Array in TRAITS:
			var line := Kit.column(3)
			line.add_child(Look.text(item[0], 12, "text", Look.SEMIBOLD))
			var place := roundi(clampf((voice.get(item[1], 0.0) - item[2]) / (item[3] - item[2]), 0.0, 1.0) * 6.0)
			var dots := _dots(7, place)
			line.add_child(dots)
			var ends := Kit.row()
			ends.add_child(Look.text(item[4], 11, "muted"))
			ends.add_child(Kit.spacer())
			ends.add_child(Look.text(item[5], 11, "muted"))
			line.add_child(ends)
			box.add_child(line)
	var profile: Dictionary = Library.catalog.profiles.get(device.type, {})
	if profile.has("label"):
		_add_signature(profile)


func _add_signature(profile: Dictionary) -> void:
	var box := section("Assinatura sonora")
	box.add_child(Look.text(profile.label, 12, "text", Look.MEDIUM, true))
	var curve := Response.curve(profile)
	for band: Array in Response.BANDS:
		var line := Kit.row(8)
		var name_text := Look.text(band[0], 12, "secondary")
		name_text.custom_minimum_size.x = 56
		line.add_child(name_text)
		var dots := _dots(5, Response.tone(curve, band[1], band[2]))
		dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dots)
		var state := Look.text(Response.STATES[Response.tone(curve, band[1], band[2])], 12, "text", Look.SEMIBOLD)
		state.custom_minimum_size.x = 84
		line.add_child(state)
		box.add_child(line)
	var deep: bool = profile.has("highpass") or profile.has("bassAlignment")
	var low: float = profile.get("curveMinDb", -24.0 if deep else -6.0)
	var high: float = profile.get("curveMaxDb", 6.0)
	var chart := Chart.new(low, high, 6.0 if low <= -12.0 else 3.0, 160.0)
	chart.draw_curves([[curve, Look.color("accent"), 2.2]])
	box.add_child(chart)


## Row of dots with one of them marked.
static func _dots(count: int, place: int) -> Control:
	var dots := Control.new()
	dots.custom_minimum_size.y = 12
	dots.draw.connect(func() -> void:
		for i in count:
			var at := Vector2(6.0 + (dots.size.x - 12.0) * i / (count - 1), 6.0)
			dots.draw_circle(at, 5.0 if i == place else 2.5, Look.color("accent") if i == place else Look.color("border", 0.8), true, -1.0, true))
	return dots


static func label_of(control: Dictionary) -> String:
	var key: String = control.path.get_slice(".", 0)
	match key:
		"channelGain": return "Ganho A · esquerdo" if control.path.ends_with("L") else "Ganho B · direito"
		"channelVolumes": return "Canal %d" % (int(control.path.get_slice(".", 1)) + 1)
		"matrixOutputs": return "Saída %d" % (int(control.path.get_slice(".", 1)) + 1)
	return LABELS.get(key, control.label)


func _add_transport(device: Device) -> void:
	var tt: Dictionary = device.state.get("tt", {})
	var read := func(path: String) -> Callable: return func() -> Variant: return device.setting(path)
	var write := func(path: String) -> Callable: return func(value: Variant) -> void: _rig.set_value(device, path, value)
	var act := func(action: String) -> Callable: return func() -> void: _rig.act(device, action)
	var box := section("Fita" if tt.is_empty() else "Toca-discos")
	var choose := func(title: String, path: String, options: Array) -> void:
		box.add_child(Look.text(title, 12, "secondary"))
		box.add_child(Kit.choices(options, options.size() if options.size() < 4 else 2, read.call(path), write.call(path)))
	if device.mechanism.has_sequence():
		var status := Look.text("", 12, "accent", Look.SEMIBOLD)
		box.add_child(status)
		_live.append(func() -> void: status.text = device.mechanism.status())
		var linear := device.type == "turntableLinear"
		if linear:
			choose.call("Disco no prato", "tt.disc", [["lp", "LP 12″"], ["single", "Single 7″"], ["none", "Sem disco"]])
		var keys := Kit.row(6)
		for key: Array in [["INICIAR", "start"], ["PARAR", "stop"]]:
			var button := Kit.button(key[0], act.call(key[1]))
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			keys.add_child(button)
		box.add_child(keys)
		box.add_child(Kit.button("ELEVAR / BAIXAR AGULHA", act.call("lift")))
		choose.call("Velocidade", "tt.speed", [[33.0, "33⅓ RPM"], [45.0, "45 RPM"]])
		if linear:
			for speed: Array in [["tt.trim33", "Ajuste fino · 33⅓"], ["tt.trim45", "Ajuste fino · 45"]]:
				box.add_child(Kit.slider(speed[1], -1.0, 1.0, 0.02, read.call(speed[0]), write.call(speed[0]), func(value: float) -> String: return Readout.value(speed[0], value)))
		else:
			choose.call("Tamanho do disco", "tt.size", [[12.0, "12″"], [7.0, "7″"]])
			var needle := Kit.slider("Posição da agulha", 0.0, 99.5, 0.5, func() -> float: return clampf(_rig.position_of(device) / device.mechanism.duration() * 100.0, 0.0, 99.5),
				func(value: float) -> void: device.mechanism.cue_to(value / 100.0), func(value: float) -> String: return "%d%%" % roundi(value))
			box.add_child(needle)
			_live.append(func() -> void: Kit.sync(needle))
	elif not tt.is_empty():
		if tt.has("pitchRange"):
			choose.call("Velocidade", "tt.speed", [[33.0, "33⅓ RPM"], [45.0, "45 RPM"]])
			choose.call("Faixa de pitch", "tt.pitchRange", [[8.0, "±8%"], [16.0, "±16%"]])
		var pitch := Kit.slider("Pitch", -1.0, 1.0, 0.0125, read.call("tt.pitch"), write.call("tt.pitch"), func(value: float) -> String: return Readout.percent(value * float(device.state.tt.get("pitchRange", 8))))
		box.add_child(pitch)
		_live.append(func() -> void: Kit.sync(pitch))
		box.add_child(Kit.button("ZERAR PITCH", act.call("resetPitch")))
		if tt.has("stylusLight"):
			box.add_child(Kit.toggle("Luz da agulha", read.call("tt.stylusLight"), write.call("tt.stylusLight")))
	if tt.is_empty():
		choose.call("Ruído de fita", "tapeHiss", [[0.0, "Nenhum"], [15.0, "Baixo"], [35.0, "Médio"], [65.0, "Alto"]])
		choose.call("Oscilação da fita", "tapeWow", [[15.0, "Baixa"], [35.0, "Média"], [65.0, "Alta"]])
		return
	if device.type != "turntableLinear":
		choose.call("Saída", "tt.output", [["line", "LINE"], ["phono", "PHONO"]])
		box.add_child(Look.text("LINE: pré interno ligado, pronto para entrada de linha. PHONO: sinal da cápsula MM, que exige entrada PHONO com ganho e RIAA ou conversor externo.", 11, "muted", Look.MEDIUM, true))
	choose.call("Ruído do vinil", "vinylNoiseLevel", [["none", "Nenhum"], ["low", "Baixo"], ["medium", "Médio"], ["high", "Alto"]])


func _add_controls(device: Device) -> void:
	var box := Kit.column(12)
	var done := {"powered": true, "playing": true, "grilleOff": true, "receiverInput": true, "radioFrequency": true, "aurenne220.source": true, "aurenne220.tuning": true,
		"signalMode": true, "sweepSeconds": true, "signalChannel": true, "signalLevel": true}
	for control: Dictionary in device.definition.controls: # The transport has its own section.
		if control.kind == "action" or control.path.begins_with("tt."):
			done[control.path] = true
	var write := func(path: String) -> Callable: return func(value: Variant) -> void: _rig.set_value(device, path, value)
	var read := func(path: String) -> Callable: return func() -> Variant: return device.setting(path)
	var add_slider := func(path: String, text: String, low: float, high: float, step: float) -> void:
		done[path] = true
		box.add_child(Kit.slider(text, low, high, step, read.call(path), write.call(path), func(value: float) -> String: return Readout.value(path, value)))
	if not Library.control_amp(device.type).is_empty():
		done.integratedSource = true
		box.add_child(Look.text("Fonte selecionada", 12, "secondary"))
		var names := ["AUX", "Bluetooth"] if device.type == "integratedCompact" else Library.source_names(device.type)
		var options := []
		for i in names.size():
			options.append([float(i), str(names[i])])
		box.add_child(Kit.choices(options, 2, func() -> float: return float(device.state.integratedSource), write.call("integratedSource")))
	for control: Dictionary in device.definition.controls:
		if done.has(control.path):
			continue
		match control.kind:
			"knob", "fader":
				var fine: bool = control.path == "volume" and (Library.in_group(device.type, "ACTIVE_SPK") or Library.in_group(device.type, "SUB_TYPES"))
				add_slider.call(control.path, label_of(control), control.min, control.max, 0.01 if fine or control.path.begins_with("channelGain") else control.step)
			"select":
				done[control.path] = true
				var options: Array = device.definition.controls.filter(func(other: Dictionary) -> bool: return other.path == control.path)
				box.add_child(Look.text("Fonte selecionada", 12, "secondary"))
				box.add_child(Kit.choices(options.map(func(option: Dictionary) -> Array: return [option.values[0], str(option.label).trim_prefix("Selecionar ").capitalize()]), 2, read.call(control.path), write.call(control.path)))
			"option":
				done[control.path] = true
				box.add_child(Look.text("Material", 12, "secondary"))
				box.add_child(Kit.choices(control.values.map(func(value: String) -> Array: return [value, MATERIALS.get(value, value)]), 2, read.call(control.path), write.call(control.path)))
			"cycle":
				done[control.path] = true
				if control.values[0] is bool:
					box.add_child(Kit.toggle(label_of(control), read.call(control.path), write.call(control.path)))
				else:
					box.add_child(Look.text("Ganho de saída", 12, "secondary"))
					box.add_child(Kit.choices(control.values.map(func(value: float) -> Array: return [value, Readout.value(control.path, value)]), 3, read.call(control.path), write.call(control.path)))
	if device.state.has("channelGain") and not done.has("channelGain.L"):
		add_slider.call("channelGain.L", "Ganho A · esquerdo", 0.0, 1.0, 0.01)
		add_slider.call("channelGain.R", "Ganho B · direito", 0.0, 1.0, 0.01)
	var pre: Dictionary = Library.catalog.preamps.get(device.type, {})
	if pre.get("crossover", false):
		if not done.has("subLevel"):
			add_slider.call("subLevel", "Subwoofer", 0.0, 1.0, 0.1)
		add_slider.call("subFrequency", "Corte do subwoofer", 40.0, 200.0, 16.0)
	for key in {"preReference": ["preMuted", "preMono", "preInvert"], "prePrecision": ["preMuted", "preMono", "preInvert"], "preClassic": ["preMuted", "preInvert"], "preControl": ["preMuted"], "preDisplay": ["preMuted"]}.get(device.type, []):
		if not done.has(key):
			box.add_child(Kit.toggle(LABELS[key], read.call(key), write.call(key)))
	if device.definition.pair != null:
		var pair := Kit.button("", func() -> void: _rig.press_pair(device))
		box.add_child(pair)
		_live.append(func() -> void:
			pair.text = "DESCONECTAR %s" % device.paired.name().to_upper() if device.paired else "PROCURANDO… CLIQUE EM PAREAR NO OUTRO" if _rig.pairing == device else "PAREAR BLUETOOTH")
		pair.clip_text = true
	if device.definition.controls.any(func(control: Dictionary) -> bool: return control.path == "grilleOff"):
		box.add_child(Kit.toggle("RETIRAR A GRADE", read.call("grilleOff"), write.call("grilleOff")))
	if box.get_child_count() > 0 and not device.damaged():
		section("Ajustes").add_child(box)
	else:
		box.free()


func _add_playback(device: Device) -> void:
	if not device.is_source() or device.damaged():
		return
	var box := section("Reprodução")
	var play := Kit.button("", func() -> void: _rig.set_value(device, "playing", not device.state.playing))
	box.add_child(play)
	play.visible = device.mechanism == null or not device.mechanism.has_sequence() # Those have their own keys.
	_live.append(func() -> void:
		play.text = "PAUSAR" if device.state.playing else "REPRODUZIR"
		play.disabled = not device.powered)
	if device.audio_buffer:
		box.add_child(Look.text(device.track_title, 13, "text", Look.SEMIBOLD, true))
		var bar := Kit.slider("", 0.0, maxf(0.1, _rig.duration_of(device)), 0.1, func() -> float: return _rig.position_of(device), func(value: float) -> void: _rig.seek(device, value),
			func(value: float) -> String: return "%s / %s" % [Readout.time(value), Readout.time(_rig.duration_of(device))])
		box.add_child(bar)
		_live.append(func() -> void: Kit.sync(bar))
		var line := Kit.row(6)
		line.add_child(Kit.icon_button("back", "Retroceder 10 segundos", func() -> void: _rig.seek(device, _rig.position_of(device) - 10.0)))
		line.add_child(Kit.icon_button("forward", "Avançar 10 segundos", func() -> void: _rig.seek(device, _rig.position_of(device) + 10.0)))
		var repeat := Kit.icon_button("repeat", "Repetir faixa", func() -> void: pass)
		repeat.toggle_mode = true
		repeat.button_pressed = device.state.get("repeat", false)
		repeat.toggled.connect(func(on: bool) -> void: _rig.set_repeat(device, on))
		line.add_child(repeat)
		line.add_child(Kit.spacer())
		line.add_child(Kit.icon_button("trash", "Remover arquivo de áudio", func() -> void: _rig.unload_file(device)))
		box.add_child(line)
	box.add_child(Kit.button("TROCAR ÁUDIO" if device.audio_buffer else "CARREGAR ÁUDIO", func() -> void: audio_requested.emit(device)))


func _add_listening(device: Device) -> void:
	if Library.is_listening(device.type) and not device.damaged():
		var line := Kit.row(6)
		for pair: Array in [["solo", "SOLO"], ["muted", "MUTE"]]:
			line.add_child(Kit.toggle(pair[1], func() -> bool: return device.state.get(pair[0], false), func(on: bool) -> void: _rig.set_value(device, pair[0], on)))
		section("Escuta desta saída").add_child(line)
	var output: Dictionary = Library.catalog.headphoneOutputs.get(device.type, {})
	if not output.is_empty():
		var box := section("Saída de fones")
		_fact(box, "Tensão máxima", "%s V RMS" % Readout.trimmed(output.voltsRms))
		_fact(box, "Corrente por canal", "%d mA RMS" % roundi(output.currentRms * 1000.0))
		_fact(box, "Resistência de saída", "%s Ω" % Readout.trimmed(output.outputOhms))
	if device.state.has("headphoneOhms") and device.type != "hpMax":
		_fact(section(""), "Impedância", "%s Ω" % Readout.trimmed(device.state.headphoneOhms))


func _add_signals(device: Device) -> void:
	if device.ports.is_empty():
		return
	var box := section("Sinais de entrada e saída")
	var list := Look.text("", 11, "secondary", Look.MEDIUM, true)
	box.add_child(list)
	_live.append(func() -> void:
		var lines: Array[String] = []
		for port in device.ports:
			var line := Compatibility.port_label(_rig.network, port)
			if line not in lines:
				lines.append(line)
		list.text = "\n".join(lines))


# Cables

func show_cable(cable: Cable) -> void:
	_device = null
	_clear()
	_title("Cabo %s" % Compatibility.PLUG_NAMES.get(cable.from.type, "de áudio"), "%s → %s" % [cable.from.device.name(), cable.to.device.name()])
	var box := section("")
	box.add_child(Look.text("Etiqueta", 12, "secondary"))
	var name_line := LineEdit.new()
	name_line.max_length = 60
	name_line.placeholder_text = "Nome do cabo"
	name_line.text = cable.label
	name_line.text_changed.connect(func(text: String) -> void:
		cable.label = text
		cable_edited.emit())
	name_line.text_submitted.connect(func(_text: String) -> void: name_line.release_focus())
	box.add_child(name_line)
	box.add_child(Look.text("Cor", 12, "secondary"))
	var swatches := Kit.row(5)
	for value: String in [""] + COLORS:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(25, 25)
		swatch.tooltip_text = "Cor padrão" if value == "" else value
		swatch.text = "×" if value == "" else ""
		var fill := Look.color("control") if value == "" else Color(value)
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, Look.box(fill, 13, Look.color("text", 0.9 if cable.color == value else 0.15)))
		swatch.pressed.connect(func() -> void:
			cable.color = value
			cable_edited.emit()
			show_cable(cable))
		swatches.add_child(swatch)
	box.add_child(swatches)
	box.add_child(Look.text("Folga", 12, "secondary"))
	box.add_child(Kit.choices([[0.0, "Esticado"], [5.0, "Normal"], [10.0, "Solto"]], 3, func() -> float: return cable.slack, func(value: float) -> void:
		cable.slack = value
		cable_edited.emit()))
	box.add_child(Kit.toggle("OCULTAR CABO", func() -> bool: return cable.hidden, func(on: bool) -> void:
		cable.hidden = on
		cable_edited.emit()))
	section("Sinal").add_child(Look.text("Transporta %s → entrada espera %s." % [Compatibility.signal_label(_rig.network, cable.from), Compatibility.signal_label(_rig.network, cable.to)], 12, "text", Look.MEDIUM, true))
	_body.add_child(Kit.button("REMOVER CABO", func() -> void: _rig.remove_cable(cable)))
	visible = true
