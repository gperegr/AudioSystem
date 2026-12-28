class_name Circuit
extends RefCounted
## Audio graph of one device plus the laws that translate its settings into audio parameters.
## The topology comes from the browser edition; tests/parity.gd compares every law against it.

var device: Device
var audio: LabAudio
var ids := PackedInt32Array()
var names: Dictionary = {} ## Browser name of a node -> audio id.
var player := -1
var notes := {} ## "L"/"R" -> generator of the built-in demonstration.
var warm := false


func _init(owner: Device, engine: LabAudio) -> void:
	device = owner
	audio = engine
	var graph: Dictionary = owner.definition.audio
	for node: Dictionary in graph.nodes:
		var id := audio.create_node(node.kind, node.get("type", ""), int(node.get("channels", 2)))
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
	for edge: Array in graph.edges:
		audio.connect_nodes(global_id(int(edge[0])), Rig.MASTER if int(edge[1]) < 0 else global_id(int(edge[1])), int(edge[2]), int(edge[3]))
	if owner.is_source() and names.has("nodes.genL"):
		player = audio.create_node("player")
		var split := audio.create_node("splitter")
		audio.connect_nodes(player, split)
		ids.append_array([player, split])
		for channel in ["L", "R"]:
			notes[channel] = audio.create_node("notes")
			ids.append(notes[channel])
			audio.connect_nodes(split, names["nodes.gen" + channel], 0 if channel == "L" else 1)
			audio.connect_nodes(notes[channel], names["nodes.gen" + channel])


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
	if Library.is_switch(type) and device.selected_source not in ["A", "B"]:
		device.selected_source = "A"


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
	if player >= 0:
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


func _apply_control_amp() -> void:
	var s := device.state
	var type := device.type
	var config := Library.control_amp(type)
	if type == "integratedCompact": # Bluetooth takes priority over the AUX input.
		s.integratedSource = 1 if device.paired and device.paired.powered and not device.paired.damaged() else 0
		s.balance = 0.0
		s.direct = false
	var count := Library.source_names(type).size()
	for i in count * 2:
		drive("integratedGates.%d.gate" % i, 1.0 if i % count == int(s.integratedSource) else 0.0)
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
