class_name Circuit
extends RefCounted
## Audio graph of one device plus the laws that translate its settings into audio parameters.
## The topology comes from the browser edition; tests/parity.gd compares every law against it.

var device: Device
var audio: LabAudio
var ids := PackedInt32Array()
var names: Dictionary = {} ## Browser name of a node -> audio id.
var player := -1
var noise := -1 ## Dust of a record or hiss of a tape.
var noise_gain := -1
var _noisy := false
var capture := -1 ## Input of the computer, on audio interfaces.
var notes := {} ## "L"/"R" -> generator of the built-in demonstration.
var warm := false
var radio: Radio
var test_signal: TestSignal

const AURENNE_VOLUME := [-INF, -70, -66, -62, -58, -54, -52, -50, -48, -46, -44, -42, -40, -38, -36, -34, -32, -30, -28, -26, -24, -22, -20, -18, -16, -14, -12, -10, -8, -6, -3, 0] ## dB of each position.
const AURENNE_OHMS := [33000.0, 47000.0, 100000.0]
const AURENNE_RANGES := {"volumeStep": [0, 31, 1], "bass": [-10, 10, 0.5], "mid": [-5, 5, 0.5], "treble": [-10, 10, 0.5], "balance": [-1, 1, 0.05],
	"source": [0, 4, 1], "tuning": [0, 1000, 1], "monitor": [0, 2, 1], "impedance1": [0, 2, 1], "impedance2": [1, 2, 1]}
const VINYL_NOISE := {"none": 0.0, "low": 0.016, "medium": 0.035, "high": 0.07}


func _init(owner: Device, engine: LabAudio) -> void:
	device = owner
	audio = engine
	var graph: Dictionary = owner.definition.audio
	for node: Dictionary in graph.nodes:
		var id := audio.create_node("tone" if node.kind == "oscillator" else node.kind, node.get("type", ""), int(node.get("channels", 2)))
		ids.append(id)
		for key: String in node.params:
			audio.set_param(id, key, node.params[key])
		if node.kind == "iir":
			audio.set_coefficients(id, node.b, node.a)
		if node.get("shape") is Dictionary:
			if node.shape.has("limit"):
				audio.set_limit_curve(id, node.shape.limit)
			else:
				audio.set_saturation_curve(id, node.shape.drive, node.shape.asymmetry, node.oversample == "2x")
		for alias: String in node.get("names", []):
			names[alias] = id
	var drift := range(graph.nodes.size()).filter(func(i: int) -> bool: # The delay of the tape deck makes its own.
		return graph.nodes[i].kind == "oscillator" or graph.nodes[i].get("names", []).any(func(alias: String) -> bool: return alias.begins_with("tapeDepths.")))
	for edge: Array in graph.edges:
		if int(edge[0]) in drift:
			continue
		audio.connect_nodes(global_id(int(edge[0])), Rig.MASTER if int(edge[1]) < 0 else global_id(int(edge[1])), int(edge[2]), int(edge[3]))
	if Radio.made_for(owner.type):
		radio = Radio.new(self)
		radio.build()
	elif TestSignal.made_for(owner.type):
		test_signal = TestSignal.new(self)
		test_signal.build()
	elif Library.is_capture(owner.type):
		_add_capture()
	elif owner.is_source() and names.has("nodes.genL"):
		player = audio.create_node("player")
		var split := audio.create_node("splitter")
		audio.connect_nodes(player, split)
		ids.append_array([player, split])
		for channel in ["L", "R"]:
			notes[channel] = audio.create_node("notes")
			ids.append(notes[channel])
			audio.connect_nodes(split, names["nodes.gen" + channel], 0 if channel == "L" else 1)
			audio.connect_nodes(notes[channel], names["nodes.gen" + channel])
		if Mechanism.made_for(owner.type):
			_add_noise(split)


## The computer pushes what it records into this node.
func _add_capture() -> void:
	capture = audio.create_node("input")
	var split := audio.create_node("splitter")
	ids.append_array([capture, split])
	audio.connect_nodes(capture, split)
	for i in 2:
		audio.connect_nodes(split, names["nodes.gen" + "LR"[i]], i)


func _add_noise(split: int) -> void:
	var tape := device.type == "tapeDeck"
	noise = audio.create_node("noise", "tape" if tape else "vinyl")
	noise_gain = audio.create_node("gain")
	audio.set_param(noise_gain, "gain", 0.0)
	var chain := [noise, audio.create_node("biquad", "highpass")]
	audio.set_param(chain[1], "frequency", 450.0 if tape else 100.0)
	if not tape:
		chain.append(audio.create_node("biquad", "lowpass"))
		audio.set_param(chain[2], "frequency", 5200.0)
	chain.append_array([noise_gain, split])
	for i in chain.size() - 1:
		audio.connect_nodes(chain[i], chain[i + 1])
		ids.append(chain[i])


func _apply_noise() -> void:
	var tape := device.type == "tapeDeck"
	var running := device.is_running()
	var level: float = device.state.tapeHiss * 0.0003 if tape else VINYL_NOISE.get(device.state.get("vinylNoiseLevel", "medium"), 0.035)
	if running != _noisy:
		_noisy = running
		if running:
			audio.start(noise)
	audio.set_param(noise_gain, "gain", level if running else 0.0, 0.02)


func global_id(local: int) -> int:
	return ids[local]


func dispose() -> void:
	for id in ids:
		audio.free_node(id)


## Moves a named parameter to a value with the given time constant.
func drive(name: String, value: float, time := 0.02, param := "gain") -> void:
	if names.has(name):
		audio.set_param(names[name], param, value, time)


## Limits applied both to controls and to values read from project files.
func normalize() -> void:
	var s := device.state
	var type := device.type
	var limit := func(key: String, low: float, high: float, fallback: float) -> void:
		var value: Variant = s.get(key)
		s[key] = clampf(value, low, high) if (value is float or value is int) and is_finite(value) else fallback
	limit.call("volume", 0.0, 1.0, 0.8)
	var control := Library.control_amp(type)
	var tone := 10.0 if not control.is_empty() else 12.0 if type == "preamp" else 15.0
	limit.call("bass", -tone, tone, 0.0)
	limit.call("treble", -tone, tone, 0.0)
	if not control.is_empty():
		limit.call("balance", -1.0, 1.0, 0.0)
		limit.call("integratedSource", 0.0, Library.source_names(type).size() - 1.0, 0.0)
		s.integratedSource = roundi(s.integratedSource)
	if Library.catalog.preamps.has(type):
		limit.call("subLevel", 0.0, 1.0, 0.8)
		limit.call("subFrequency", 40.0, 200.0, 80.0)
	if type == "prePrecision" and int(s.get("precisionGain", 0)) not in [0, 6, 12]:
		s.precisionGain = 0
	if type == "preamp":
		limit.call("preSource", 1.0, 4.0, 1.0)
		s.preSource = roundi(s.preSource)
	var defaults: Dictionary = device.definition.initial
	for key: String in ["channelVolumes", "eq", "matrixOutputs"]: # Fixed-length lists.
		if defaults.get(key) is Array:
			var saved: Variant = s.get(key)
			var list: Array = defaults[key].duplicate()
			for i in list.size():
				if saved is Array and i < saved.size() and typeof(saved[i]) in [TYPE_BOOL, TYPE_FLOAT, TYPE_INT]:
					if key == "matrixOutputs":
						list[i] = bool(saved[i])
					else:
						list[i] = clampf(saved[i], -12.0, 12.0) if key == "eq" else clampf(saved[i], 0.0, 1.0)
			s[key] = list
	if defaults.get("channelGain") is Dictionary:
		var gains: Dictionary = s.channelGain if s.get("channelGain") is Dictionary else {}
		s.channelGain = {}
		for channel in ["L", "R"]:
			var gain: Variant = gains.get(channel)
			s.channelGain[channel] = clampf(gain, 0.0, 1.0) if gain is float or gain is int else Library.DEFAULT_POWER_GAIN
	if defaults.has("matrixInput"):
		limit.call("matrixInput", 1.0, 3.0, 1.0)
		s.matrixInput = roundi(s.matrixInput)
	if defaults.has("eqLevel"):
		limit.call("eqLevel", 0.0, 1.0, 1.0)
	if type == "tapeDeck":
		limit.call("tapeVolume", 0.0, 1.0, 0.8)
		limit.call("tapeHiss", 0.0, 100.0, 35.0)
		limit.call("tapeWow", 1.0, 100.0, 35.0)
	if defaults.has("tt"):
		_normalize_deck(defaults.tt)
	if type in Radio.RECEIVERS:
		if s.get("receiverInput") not in ["line1", "line2", "line3", "phono", "fm"]:
			s.receiverInput = "line1"
		s.radioOn = s.receiverInput == "fm"
		limit.call("balance", -1.0, 1.0, 0.0)
		limit.call("radioFrequency", Radio.FM_LOW, Radio.FM_HIGH, 88.0)
		limit.call("radioStation", 89.0, 106.0, 98.0)
		s.radioFrequency = snappedf(s.radioFrequency, 0.1)
		s.radioStation = snappedf(s.radioStation, 0.5)
	if type == "preClassic":
		limit.call("classicMode", 0.0, 4.0, 2.0)
		s.classicMode = roundi(s.classicMode)
		for key: String in ["classicBassL", "classicBassR", "classicTrebleL", "classicTrebleR"]:
			limit.call(key, -10.0, 10.0, 0.0)
	if defaults.has("aurenne220"):
		_normalize_aurenne(defaults.aurenne220)
	if type == "streamIntegrated":
		s.streamInput = "line" if s.get("streamInput") == "line" else "library"
		s.streamMute = s.get("streamMute") == true
		if s.get("streamPage") not in ["home", "info"]:
			s.streamPage = "playing"
	if test_signal:
		for choice: Array in [["signalMode", TestSignal.MODES.keys()], ["signalFrequency", TestSignal.FREQUENCIES], ["signalChannel", ["both", "L", "R"]], ["sweepSeconds", TestSignal.SECONDS]]:
			var value: Variant = s.get(choice[0])
			if value is float: # Projects write every number like this.
				s[choice[0]] = int(value)
			if s.get(choice[0]) not in choice[1]:
				s[choice[0]] = defaults[choice[0]]
		limit.call("signalLevel", 0.0, 10.0, 2.0)
		s.signalLevel = roundi(s.signalLevel)
	if capture >= 0:
		for key: String in ["micGainL", "micGainR", "aiLineLevel"]:
			limit.call(key, 0.0, 1.0, 0.8)
		var saved: Variant = s.get("aiPhoneLevels")
		s.aiPhoneLevels = defaults.aiPhoneLevels.duplicate()
		for i in s.aiPhoneLevels.size():
			if saved is Array and i < saved.size() and saved[i] is float:
				s.aiPhoneLevels[i] = clampf(saved[i], 0.0, 1.0)
	if Library.is_switch(type) and device.selected_source not in ["A", "B"]:
		device.selected_source = "A"


func _normalize_deck(defaults: Dictionary) -> void:
	var tt: Dictionary = defaults.duplicate()
	var saved: Dictionary = device.state.tt if device.state.get("tt") is Dictionary else {}
	for key in ["pitch", "trim33", "trim45"]:
		if tt.has(key) and (saved.get(key) is float or saved.get(key) is int) and is_finite(saved[key]):
			tt[key] = clampf(saved[key], -1.0, 1.0)
	for choice: Array in [["speed", 33, 45], ["size", 12, 7], ["pitchRange", 8, 16]]:
		if tt.has(choice[0]):
			tt[choice[0]] = float(choice[2] if saved.get(choice[0]) in [choice[2], float(choice[2])] else choice[1])
	if tt.has("disc") and saved.get("disc") in ["lp", "single", "none"]:
		tt.disc = saved.disc
	if tt.has("stylusLight"):
		tt.stylusLight = saved.get("stylusLight") == true
	if device.type == "turntableAutomatic":
		tt.pitch = 0.0
	if device.type != "turntableLinear" and saved.get("output") == "phono":
		tt.output = "phono"
	device.state.tt = tt
	device.state.lidOpen = device.state.get("lidOpen") == true
	if device.state.get("vinylNoiseLevel") not in VINYL_NOISE:
		device.state.vinylNoiseLevel = "medium"


func _normalize_aurenne(defaults: Dictionary) -> void:
	var saved: Dictionary = device.state.aurenne220 if device.state.get("aurenne220") is Dictionary else {}
	var settings := defaults.duplicate()
	for key: String in defaults:
		var value: Variant = saved.get(key)
		if defaults[key] is bool:
			if value is bool:
				settings[key] = value
		elif key == "stationBand":
			if value in Radio.STATIONS:
				settings[key] = value
		elif (value is float or value is int) and is_finite(value):
			var limits: Array = AURENNE_RANGES[key]
			settings[key] = snappedf(clampf(snappedf(value, limits[2]), limits[0], limits[1]), 0.01)
	device.state.aurenne220 = settings


func apply() -> void:
	normalize()
	var s := device.state
	var type := device.type
	_apply_power()
	if not Library.control_amp(type).is_empty():
		_apply_control_amp()
	elif type == "preamp":
		for i in 8: # Four inputs per channel, left first.
			drive("preGates.%d.gate" % i, 1.0 if i % 4 + 1 == int(s.preSource) else 0.0, 0.015)
		for i in 2:
			drive("preFilters.%d.low" % i, s.bass)
			drive("preFilters.%d.high" % i, s.treble)
			drive("preFilters.%d.volume" % i, s.volume, 0.015)
	elif type in Radio.RECEIVERS:
		_apply_receiver()
	elif type == "preAurenne220":
		_apply_aurenne()
	elif type == "powerAurenne220":
		for i in 4: # Both channels of the first pair of speakers come first in each channel.
			drive("modelAudioNodes.%d" % [6, 7, 14, 15][i], 1.0 if s.aurenne220["speakerA" if i % 2 == 0 else "speakerB"] else 0.0, 0.018)
	elif type == "streamIntegrated":
		for i in 2:
			drive("streamChannels.%d.internalGate" % i, 1.0 if s.streamInput == "library" else 0.0)
			drive("streamChannels.%d.lineGate" % i, 1.0 if s.streamInput == "line" else 0.0)
			drive("streamChannels.%d.volume" % i, 0.0 if s.streamMute else s.volume)
	elif capture >= 0:
		_apply_interface()
	elif s.get("channelGain") is Dictionary:
		for channel: String in ["L", "R"]:
			drive("channelGain." + channel, s.channelGain[channel])
	elif type in ["headphoneAmp", "headphoneAmpModern"]:
		drive("nodes.vol", s.volume, 0.015)
	elif type == "headphoneAmp4":
		for i in 4:
			drive("channelVolumes.%d" % i, s.channelVolumes[i] if s.get("channelVolumes") is Array else 0.8, 0.015)
	elif Library.in_group(type, "MIXER_TYPES"):
		for i in 3:
			for channel: String in ["L", "R"]:
				drive("channelGains.%d.%s" % [i, channel], s.channelVolumes[i], 0.015)
	elif Library.in_group(type, "EQ_TYPES"):
		for i in 7:
			for channel: String in ["L", "R"]:
				drive("eqFilters%s.%d" % [channel, i], s.eq[i], 0.015)
		_set_all("eqLevel", s.eqLevel, 0.015)
	elif Library.in_group(type, "ACTIVE_SPK") or Library.in_group(type, "SUB_TYPES"):
		drive("volumeNode", s.volume * 1.25, 0.015)
	elif Library.in_group(type, "MATRIX_TYPES"):
		for n in range(1, 4):
			_set_all("matrixIn.%d" % n, 1.0 if n == int(s.matrixInput) else 0.0, 0.015)
		for n in range(1, 5):
			_set_all("matrixOut.%d" % n, 1.0 if s.matrixOutputs[n - 1] else 0.0, 0.015)
	elif Library.is_switch(type):
		for source: String in ["A", "B"]:
			for channel: String in ["L", "R"]:
				drive("nodes.route" + source + channel, 1.0 if source == device.selected_source else 0.0, 0.015)
	if s.has("tt"):
		var phono: bool = s.tt.output == "phono"
		_set_all("phonoLow", -9.0 if phono else 0.0, 0.015)
		_set_all("phonoHigh", 9.0 if phono else 0.0, 0.015)
		_set_all("phonoLevel", 0.01 if phono else 1.0, 0.015)
	elif type == "tapeDeck":
		for i in 2:
			drive("tapeLevels.%d" % i, s.tapeVolume)
			drive("tapeDepths.%d" % (i * 2), 0.00045 * s.tapeWow / 100.0, 0.04)
			drive("tapeDepths.%d" % (i * 2 + 1), 0.000025 * s.tapeWow / 100.0, 0.04)
			drive("tapeNodes.%d" % (i * 5), 0.00045 * s.tapeWow / 100.0, 0.04, "wow")
			drive("tapeNodes.%d" % (i * 5), 0.000025 * s.tapeWow / 100.0, 0.04, "flutter")
	if noise >= 0:
		_apply_noise()
	if radio:
		radio.apply()
	if test_signal:
		test_signal.apply()
	if names.has("nodes.genL") and capture < 0:
		for channel: String in ["L", "R"]:
			drive("nodes.gen" + channel, 1.0 if s.get("playing", false) else 0.0, 0.015)


## A name shared by several nodes, such as both channels of one gate.
func _set_all(name: String, value: float, time: float) -> void:
	var nodes: Array = device.definition.audio.nodes
	for i in nodes.size():
		if name in nodes[i].get("names", []):
			audio.set_param(ids[i], "gain", value, time)


func _apply_power() -> void:
	var on := 1.0 if device.powered and not device.damaged() else 0.0
	drive("powerGain", on, 0.0)
	for name: String in names:
		if name.begins_with("powerNodes.") or (name.begins_with("outputCircuits.") and name.ends_with(".gate")):
			drive(name, on, 0.0)
	if device.type == "powerValve" and (on > 0.0) != warm: # Valves take three seconds to warm up.
		warm = on > 0.0
		for name: String in names:
			if name.begins_with("valveWarmGains."):
				audio.ramp_param(names[name], "gain", on, 3.0 if warm else 0.03)


func _apply_receiver() -> void:
	var s := device.state
	for i in 8:
		drive("receiverInputGates.%d.gate" % i, 1.0 if ["line1", "line2", "line3", "phono"][i % 4] == s.receiverInput else 0.0, 0.025)
	for i in 2:
		var channel: String = "LR"[i]
		if device.type == "powerAmp":
			drive("receiverRadioTargets." + channel, 1.35 * s.volume, 0.015)
			continue
		drive("nodes.bass" + channel, s.bass, 0.015)
		drive("nodes.treble" + channel, s.treble, 0.015)
		drive("nodes.vol" + channel, s.volume * (1.0 - maxf(0.0, s.balance) if i == 0 else 1.0 + minf(0.0, s.balance)), 0.015)


## Gain from the inputs to the main output. The auxiliary input asks for 150 mV and gives 1.5 V.
static func aurenne_gain(settings: Dictionary, channel: String) -> float:
	var side := 1.0 - maxf(0.0, settings.balance) if channel == "L" else 1.0 + minf(0.0, settings.balance) if channel == "R" else 1.0
	return db_to_linear(20.0 + AURENNE_VOLUME[int(settings.volumeStep)] - (20.0 if settings.muted else 0.0)) * side


func _apply_aurenne() -> void:
	const TIME := 0.018
	var s: Dictionary = device.state.aurenne220
	var loudness: float = minf(1.0, -AURENNE_VOLUME[int(s.volumeStep)] / 30.0) if s.loudness else 0.0
	for i in 2:
		var stage := "aurenneRadio.stages.%d." % i
		for input in 5: # Two nodes per line input, ten in each phono stage, from the tenth on.
			var gate: int = [10, 12, 19, 26, 28][input] + 49 * i
			drive("modelAudioNodes.%d" % gate, 1.0 if (input == int(s.source) if input < 3 else input - 2 == int(s.monitor)) else 0.0, TIME)
		var switches := {"sourceGate": s.monitor == 0, "monitorGate": s.monitor > 0, "stereo": not s.mono, "mono": s.mono,
			"lowCut.dry": not s.subsonic, "lowCut.wet": s.subsonic, "highCut.dry": not s.highFilter, "highCut.wet": s.highFilter}
		for name: String in switches:
			drive(stage + name, 1.0 if switches[name] else 0.0, TIME)
		drive(stage + "bass", 400.0 if s.bassTurn else 200.0, TIME, "frequency")
		drive(stage + "treble", 5000.0 if s.trebleTurn else 2500.0, TIME, "frequency")
		for band: String in ["bass", "mid", "treble"]:
			drive(stage + band, s[band] if s.tone else 0.0, TIME)
		drive(stage + "bassBoost", loudness * 8.0, TIME)
		drive(stage + "trebleBoost", loudness * 6.0, TIME)
		drive(stage + "volume", aurenne_gain(s, "LR"[i]), TIME)


## The first four fifths of a level control reach the original level; the rest adds up to 12 dB.
static func interface_gain(level: float) -> float:
	return level / 0.8 if level <= 0.8 else db_to_linear((level - 0.8) / 0.2 * 12.0)


func _apply_interface() -> void:
	var s := device.state
	if device.type == "audioInterface2":
		s.aiPhoneLevels[0] = s.aiLineLevel
	for channel: String in ["L", "R"]:
		drive("nodes.gen" + channel, interface_gain(s["micGain" + channel]) if device.is_running() else 0.0)
		drive("nodes.out" + channel, interface_gain(s.aiLineLevel))
	for i in s.aiPhoneLevels.size(): # Unnamed nodes: two gains and the plug of each output.
		for side in 2:
			audio.set_param(ids[7 + i * 3 + side], "gain", interface_gain(s.aiPhoneLevels[i]), 0.02)


func _apply_control_amp() -> void:
	var s := device.state
	var type := device.type
	var config := Library.control_amp(type)
	if type == "integratedCompact": # Bluetooth takes priority over the AUX input.
		s.integratedSource = 1 if device.paired and device.paired.powered and not device.paired.damaged() else 0
		s.balance = 0.0
		s.direct = false
	var count := Library.source_names(type).size()
	var source := 2 if s.get("classicMonitor", false) else int(s.integratedSource)
	for i in count * 2:
		drive("integratedGates.%d.gate" % i, 1.0 if i % count == source else 0.0)
	var flat: bool = s.get("direct", false) or not config.get("tone", false)
	var loudness: float = 1.0 - s.volume if s.get("utilityLoudness", false) else 0.0
	var balance: float = s.balance if config.get("tone", false) or config.get("balance", false) else 0.0
	for i in 2:
		var side := 1.0 - maxf(0.0, balance) if i == 0 else 1.0 + minf(0.0, balance)
		drive("integratedFilters.%d.bass" % i, (0.0 if flat else s.bass) + 6.0 * loudness, 0.025)
		drive("integratedFilters.%d.treble" % i, (0.0 if flat else s.treble) + 2.0 * loudness, 0.025)
		drive("integratedFilters.%d.volume" % i, 0.0 if s.get("preMuted", false) else s.volume * side)
	var mono: bool = s.get("preMono", false) or s.get("utilityMono", false)
	var level := (-1.0 if s.get("preInvert", false) else 1.0) * pow(10.0, float(s.get("precisionGain", 0)) / 20.0)
	for input in 2:
		for output in 2:
			drive("matrix.%d.%d" % [input, output], (0.5 if mono else 1.0 if input == output else 0.0) * level)
	if s.has("subLevel"):
		drive("subLevel", s.subLevel)
		drive("subFrequency", s.subFrequency, 0.03, "frequency")
	if type in ["preClassic", "preGlass"]:
		var classic := type == "preClassic"
		for i in 2:
			drive("modelAudioNodes.%d" % (10 + i * 2), 35.0 if s["classicLowCut" if classic else "glassLowCut"] else 0.01, 0.03, "frequency")
			drive("modelAudioNodes.%d" % (11 + i * 2), 7000.0 if s["classicHighCut" if classic else "glassHighCut"] else 24000.0, 0.03, "frequency")
		if classic:
			_apply_classic()
		elif s.glassLoudness:
			for i in 2:
				drive("integratedFilters.%d.bass" % i, (0.0 if flat else s.bass) + 5.0 * (1.0 - s.volume), 0.025)
				drive("integratedFilters.%d.treble" % i, (0.0 if flat else s.treble) + 2.0 * (1.0 - s.volume), 0.025)


## Tone per channel, and a selector that sends the channels to either side.
func _apply_classic() -> void:
	const ROUTES := [[1.0, 1.0, 0.0, 0.0], [0.5, 0.5, 0.5, 0.5], [1.0, 0.0, 0.0, 1.0], [0.0, 1.0, 1.0, 0.0], [0.0, 0.0, 1.0, 1.0]]
	var s := device.state
	for i in 2:
		drive("integratedFilters.%d.volume" % i, 0.0 if s.preMuted else s.volume)
		drive("integratedFilters.%d.bass" % i, 0.0 if s.direct else s["classicBass" + "LR"[i]], 0.025)
		drive("integratedFilters.%d.treble" % i, 0.0 if s.direct else s["classicTreble" + "LR"[i]], 0.025)
		for output in 2:
			var side := 1.0 - maxf(0.0, s.balance) if output == 0 else 1.0 + minf(0.0, s.balance)
			drive("matrix.%d.%d" % [i, output], ROUTES[int(s.classicMode)][i * 2 + output] * side * (-1.0 if s.preInvert else 1.0))
