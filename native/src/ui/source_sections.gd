class_name SourceSections
extends RefCounted
## Properties of tuners, streamer, signal generators and audio interfaces, and the analysis of equalizers.

const RECEIVER_SOURCES := [["line1", "Linha 1"], ["line2", "Linha 2"], ["line3", "Linha 3"], ["phono", "Phono"], ["fm", "FM"]]
const AURENNE_SOURCES := [[0, "Aux"], [1, "Phono 1"], [2, "Phono 2"], [3, "FM"], [4, "AM"]]
const NOTES := {
	"preClassic": "O monitor de fita seleciona TAPE sem alterar a posição do seletor. Os filtros atuam abaixo de 35 Hz e acima de 7 kHz. O bypass preserva os filtros e ignora a tonalidade dos dois canais.",
	"preGlass": "LOW FILTER reduz frequências abaixo de 35 Hz; HIGH FILTER suaviza a região acima de 7 kHz. LOUDNESS reforça discretamente graves e agudos em volumes baixos. TONE DEFEAT ignora os ajustes de graves e agudos, preservando os filtros e o loudness.",
	"streamIntegrated": "Fonte interna e amplificador estéreo no mesmo aparelho. Conectar fones silencia as caixas; PRE OUT mantém o volume variável.",
}

var _panel: Inspector
var _rig: Rig
var _device: Device


func _init(panel: Inspector, rig: Rig, device: Device) -> void:
	_panel = panel
	_rig = rig
	_device = device


## Whether this class writes the source controls, instead of the common playback section.
static func replaces_playback(device: Device) -> bool:
	return device.circuit.radio != null or device.circuit.test_signal != null or device.circuit.capture >= 0


func add() -> void:
	if _device.damaged():
		return
	if _device.circuit.radio:
		_add_radio()
	elif _device.circuit.test_signal:
		_add_generator()
	elif _device.circuit.capture >= 0:
		_add_capture()
	elif _device.type == "streamIntegrated":
		_choose(_panel.section("Fonte"), "", "streamInput", [["library", "Música interna"], ["line", "Entrada de linha"]])
	if NOTES.has(_device.type):
		_panel.add_note(NOTES[_device.type])


func _read(path: String) -> Callable:
	return func() -> Variant: return _device.setting(path)


func _write(path: String) -> Callable:
	return func(value: Variant) -> void: _rig.set_value(_device, path, value)


func _choose(box: Control, title: String, path: String, options: Array, columns := 2) -> void:
	if title != "":
		box.add_child(Look.text(title, 12, "secondary"))
	box.add_child(Kit.choices(options, columns, _read(path), _write(path)))


func _slide(box: Control, title: String, path: String, low: float, high: float, step: float, format := Callable()) -> void:
	box.add_child(Kit.slider(title, low, high, step, _read(path), _write(path), format if format.is_valid() else func(value: float) -> String: return Readout.value(path, value)))


func _add_radio() -> void:
	var radio := _device.circuit.radio
	var receiver := radio.is_receiver()
	var box := _panel.section("Fonte do receiver" if receiver else "Fonte")
	if receiver:
		_choose(box, "", "receiverInput", RECEIVER_SOURCES)
	else:
		_choose(box, "", "aurenne220.source", AURENNE_SOURCES)
	box = _panel.section("Rádio")
	var path := "radioFrequency" if receiver else "aurenne220.tuning"
	var tune := Kit.row(6)
	var move := func(steps: int) -> void: _rig.set_value(_device, path, clampf(_device.setting(path) + steps * (0.1 if receiver else 1.0), 87.5 if receiver else 0.0, 108.0 if receiver else 1000.0))
	tune.add_child(Kit.icon_button("minus", "Diminuir frequência", move.bind(-1)))
	var dial := Kit.slider("Sintonia", 87.5 if receiver else 0.0, 108.0 if receiver else 1000.0, 0.1 if receiver else 1.0, _read(path), _write(path), func(_value: float) -> String: return radio.frequency_text())
	dial.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tune.add_child(dial)
	tune.add_child(Kit.icon_button("plus", "Aumentar frequência", move.bind(1)))
	box.add_child(tune)
	if not receiver:
		var listen := Kit.button("OUVIR RÁDIO", func() -> void: _rig.act(_device, "listen"))
		box.add_child(listen)
		_panel.follow(func() -> void: listen.disabled = not _device.powered)
		_choose(box, "Faixa da estação local", "aurenne220.stationBand", [["fm", "FM"], ["am", "AM"]])
	var status := Look.text("", 12, "accent", Look.SEMIBOLD, true)
	box.add_child(status)
	_panel.follow(func() -> void: status.text = _reception(radio))
	box.add_child(Kit.button("CARREGAR ÁUDIO COMO ESTAÇÃO", func() -> void: _panel.audio_requested.emit(_device)))
	if _device.audio_buffer:
		box.add_child(Kit.button("REMOVER ESTAÇÃO LOCAL", func() -> void: _rig.unload_file(_device)))
	box.add_child(Look.text("Varra a faixa com o seletor ou arraste o visor até o chiado desaparecer. A faixa toca em repetição na estação encontrada.", 11, "muted", Look.MEDIUM, true))


func _reception(radio: Radio) -> String:
	if not _device.audio_buffer:
		return "Nenhuma estação carregada."
	if not radio.playing() or not radio.has_station():
		return _device.track_title
	return "%s · %s" % [_device.track_title, "Sintonizado" if radio.reception > 0.75 else "Sinal fraco" if radio.reception > 0.08 else "Fora de sintonia"]


func _add_generator() -> void:
	var box := _panel.section("Gerador de sinais")
	box.add_child(_play_button("PARAR", "INICIAR"))
	_choose(box, "Sinal", "signalMode", [["sine", "Senoide"], ["sweep", "Varredura"], ["pink", "Ruído rosa"]], 3)
	_choose(box, "Frequência da senoide", "signalFrequency", TestSignal.FREQUENCIES.map(func(hertz: int) -> Array: return [hertz, DisplayView.thousands(hertz) + " Hz"]), 3)
	_choose(box, "Duração da varredura", "sweepSeconds", TestSignal.SECONDS.map(func(seconds: int) -> Array: return [seconds, "%d s" % seconds]), 4)
	_choose(box, "Canal", "signalChannel", [["both", "L + R"], ["L", "Só L"], ["R", "Só R"]], 3)
	_slide(box, "Nível", "signalLevel", 0, 10, 1, func(value: float) -> String: return "%d/10" % roundi(value))
	box.add_child(Look.text("Saída de linha RCA. Varredura logarítmica de 20 Hz a 20 kHz em repetição. Use o espectro de um equalizador ou medidor para observar a resposta.", 11, "muted", Look.MEDIUM, true))


func _play_button(stop: String, start: String) -> Button:
	var result := Kit.button("", func() -> void: _rig.set_value(_device, "playing", not _device.state.playing))
	_panel.follow(func() -> void:
		result.text = stop if _device.state.playing else start
		result.disabled = not _device.powered)
	return result


func _add_capture() -> void:
	var microphone := _rig.microphone
	var box := _panel.section("Entrada do computador")
	box.add_child(Look.text("Dispositivo de captura", 12, "secondary"))
	var list := OptionButton.new()
	list.clip_text = true
	list.custom_minimum_size.y = 34
	var fill := func() -> void:
		list.clear()
		for name in Microphone.inputs():
			list.add_item("Entrada padrão do sistema" if name == Microphone.SYSTEM else name)
			list.set_item_metadata(-1, name)
			if name == microphone.current():
				list.select(list.item_count - 1)
	fill.call()
	list.pressed.connect(fill)
	list.item_selected.connect(func(index: int) -> void: microphone.choose(list.get_item_metadata(index)))
	box.add_child(list)
	box.add_child(_play_button("PARAR CAPTURA", "INICIAR CAPTURA"))
	var status := Look.text("", 12, "accent", Look.SEMIBOLD, true)
	box.add_child(status)
	_panel.follow(func() -> void: status.text = microphone.message)
	var shared := _device.type == "audioInterface2"
	box.add_child(Look.text("A captura é encaminhada sem efeitos para as saídas conectadas. " + ("Esta interface não tem ganho de entrada; o volume compartilhado oferece até +12 dB." if shared else "Os ganhos L/R e volumes de saída oferecem até +12 dB para compensar entradas baixas.") + " Todas as interfaces da bancada usam o mesmo dispositivo.", 11, "muted", Look.MEDIUM, true))


# Analysis of equalizers, crossovers and bench meters

const ANALYSED := ["eqStudio", "eqVintage", "crossover", "crossoverVintage", "benchMeter", "benchMeterVintage"]

var _side := "L"
var _band := "Low"
var _taps: Array[int] = []
var _sources: Array[int] = []


func add_spectrum() -> void:
	if _device.type not in ANALYSED or _device.damaged():
		return
	var box := _panel.section("Analisador de espectro")
	var crossover := Library.in_group(_device.type, "CROSSOVER_TYPES")
	box.add_child(Kit.choices([["L", "Esquerdo · L"], ["R", "Direito · R"]], 2, func() -> String: return _side, func(side: String) -> void:
		_side = side
		_listen()))
	if crossover:
		box.add_child(Kit.choices([["Low", "Graves"], ["Mid", "Médios"], ["High", "Agudos"]], 3, func() -> String: return _band, func(band: String) -> void:
			_band = band
			_listen()))
	else:
		_band = ""
	var chart := Chart.new(-90.0, 0.0, 30.0)
	box.add_child(chart)
	var note := Look.text("", 11, "muted", Look.MEDIUM, true)
	box.add_child(note)
	var clock := Timer.new()
	clock.wait_time = 0.066
	clock.autostart = true
	box.add_child(clock)
	clock.timeout.connect(func() -> void:
		var curves := _taps.map(_bands_of)
		if curves.size() < 2:
			return
		chart.draw_curves([[curves[0], Look.color("secondary"), 1.2], [curves[1], Look.color("accent"), 1.8]])
		note.text = "Comparação ao vivo em dBFS. Cinza: entrada. Destaque: saída." if Array(curves[0]).max() > -85.0 else "Sem áudio na entrada. Reproduza uma fonte conectada para comparar o som antes e depois do processamento.")
	box.tree_exiting.connect(_stop_listening)
	_listen()


func _listen() -> void:
	_stop_listening()
	for name in ["nodes.in" + _side, "nodes.out" + _band + _side]:
		if not _device.circuit.names.has(name):
			continue
		var tap := _rig.audio.create_node("analyser")
		_rig.audio.connect_nodes(_device.circuit.names[name], tap)
		_sources.append(_device.circuit.names[name])
		_taps.append(tap)


func _stop_listening() -> void:
	for i in _taps.size():
		_rig.audio.disconnect_nodes(_sources[i], _taps[i])
		_rig.audio.free_node(_taps[i])
	_taps.clear()
	_sources.clear()


func _bands_of(tap: int) -> PackedFloat32Array:
	var bins := _rig.audio.spectrum(tap, 0.65)
	var result := PackedFloat32Array()
	for i in Response.POINTS:
		var first := clampi(int(Response.frequency(i) / 24000.0 * bins.size()), 1, bins.size() - 1)
		var last := clampi(ceili(Response.frequency(i + 1) / 24000.0 * bins.size()), first, bins.size() - 1)
		var peak := -100.0
		for bin in range(first, last + 1):
			peak = maxf(peak, bins[bin])
		result.append(peak)
	return result
