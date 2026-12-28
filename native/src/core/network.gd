class_name Network
extends RefCounted
## Cables between devices and every question answered by following them:
## which signal a connector carries, which loads an amplifier sees and which channels feed a speaker.

var cables: Array[Cable] = []


func cable_at(port: Port) -> Cable:
	for cable in cables:
		if cable.from == port or cable.to == port:
			return cable
	return null


func is_free(port: Port) -> bool:
	return cable_at(port) == null


## Existing cables plus one that is being considered, which replaces those on the same connectors.
func with(prospective: Cable) -> Array[Cable]:
	if prospective == null:
		return cables
	var result: Array[Cable] = []
	for cable in cables:
		if cable.from != prospective.from and cable.to != prospective.to:
			result.append(cable)
	result.append(prospective)
	return result


## False for the outputs that a selector or matrix is not feeding.
static func output_selected(port: Port) -> bool:
	var device := port.device
	if Library.in_group(device.type, "MATRIX_TYPES"):
		return device.state.matrixOutputs[int(port.node.substr(3, 1)) - 1] == true
	if Library.is_switch(device.type):
		return port.node.begins_with("out" + device.selected_source)
	if device.type == "powerAurenne220":
		return device.state.aurenne220[port.node.left(-1)]
	return true


static func routed_inputs(output: Port, channel_hint := "") -> Array[Port]:
	var device := output.device
	var channel := output.lane() if output.lane() != "" else channel_hint
	var result: Array[Port] = []
	var aurenne := device.type == "preAurenne220"
	var prefix := aurenne_input(device, output) if aurenne else ""
	if aurenne and device.state.aurenne220.mono and not output.node.begins_with("rec"):
		channel = ""
	for port in device.ports:
		if port.is_output or (channel != "" and port.lane() != "" and port.lane() != channel):
			continue
		if aurenne and port.node.left(-1) != prefix:
			continue
		if Library.in_group(device.type, "MATRIX_TYPES") and not port.node.begins_with("in%d" % int(device.state.matrixInput)):
			continue
		result.append(port)
	return result


## Input of the Aurenne that feeds one of its outputs; recordings ignore the tape monitor.
static func aurenne_input(device: Device, output: Port) -> String:
	var monitor := int(device.state.aurenne220.monitor)
	return "tape%d" % monitor if monitor > 0 and not output.node.begins_with("rec") else Radio.band_of(device)


## Kind of signal on a connector: line, phono, headphone, amplified, interconnect, mixed or unknown.
## Passive equipment reports what its source supplies.
func signal_of(port: Port, prospective: Cable = null, channel_hint := "", visited: Array = []) -> String:
	var device := port.device
	var type := device.type
	var converter: Dictionary = Library.catalog.interfaces.get(type, {})
	if not converter.is_empty() and not converter.get("passive", false):
		return converter.outputSignal if port.is_output else converter.inputSignal
	if converter.get("passive", false) or Library.in_group(type, "RCA_SWITCH_TYPES") or Library.in_group(type, "MATRIX_TYPES"):
		if not port.is_output:
			return "interconnect"
		if device in visited:
			return "unknown"
		var routed := routed_inputs(port, channel_hint)
		var found := {}
		var sources := cables.filter(func(cable: Cable) -> bool: return cable.to in routed and (prospective == null or cable.to != prospective.to))
		if prospective and prospective.to in routed:
			sources.append(prospective)
		for cable: Cable in sources:
			var hint: String = [cable.to.lane(), port.lane(), channel_hint].reduce(func(a: String, b: String) -> String: return a if a != "" else b)
			var kind := signal_of(cable.from, prospective, hint, visited + [device])
			if kind != "unknown":
				found[kind] = true
		return "mixed" if found.size() > 1 else found.keys()[0] if found.size() == 1 else "unknown"
	if Library.in_group(type, "TURNTABLE_TYPES"):
		return device.state.tt.output
	if port.role.begins_with("lfe-"):
		return "line"
	if port.signal_kind != "":
		return port.signal_kind
	if not port.is_output:
		if Library.in_group(type, "HP_TYPES"):
			return "headphone"
		return "amplified" if Library.is_passive_load(type) or Library.in_group(type, "SPEAKER_SWITCH_TYPES") else "line"
	if Library.in_group(type, "SPEAKER_SWITCH_TYPES") or (type in ["powerStereo", "powerVintage"] and port.node in ["outL", "outR", "speakerL", "speakerR"]):
		return "amplified"
	if type in ["headphoneAmp", "headphoneAmpModern", "headphoneAmp4"] and (port.node.begins_with("outPhone") or port.node == "outAux"):
		return "headphone"
	return "line"


func input_ohms(port: Port) -> float:
	var type := port.device.type
	if Library.is_passive_load(type):
		return Library.catalog.passive[type].ohms
	if Library.in_group(type, "HP_TYPES"):
		return Library.catalog.headphones[type].ohms
	if type == "preAurenne220" and port.node.begins_with("phono"):
		return Circuit.AURENNE_OHMS[int(port.device.state.aurenne220["impedance" + port.node[5]])]
	return Library.catalog.electrical.converterInputOhms if type == "speakerConverter" else Library.LINE_OHMS


## Final inputs reached from an output, through any adapters and selectors: [{port, channel, ohms}].
func terminal_loads(output: Port, prospective: Cable = null, seen: Array = [], source_channel := "", routing_channel := "") -> Array:
	if output in seen:
		return []
	var result := []
	var channel := source_channel if source_channel != "" else output.lane()
	var local := output.lane() if output.lane() != "" else routing_channel
	for cable in with(prospective):
		if cable.from != output:
			continue
		var input := cable.to
		if not Library.is_passthrough(input.device.type):
			result.append({"port": input, "channel": channel if channel != "" else input.lane(), "ohms": input_ohms(input)})
			continue
		var next := input.lane() if input.lane() != "" else local
		for port in input.device.ports:
			if not port.is_output or (next != "" and port.lane() != "" and port.lane() != next):
				continue
			if output_selected(port) and input in routed_inputs(port):
				result.append_array(terminal_loads(port, prospective, seen + [output], channel, next))
	return result


func unique_loads(outputs: Array, prospective: Cable = null) -> Array:
	var found := {}
	for output: Port in outputs:
		for load: Dictionary in terminal_loads(output, prospective):
			found[[load.port, load.channel]] = load
	return found.values()


static func total_ohms(loads: Array) -> float:
	return Library.parallel(loads.map(func(load: Dictionary) -> float: return load.ohms))


func amplified_outputs(device: Device, channel: String) -> Array:
	return device.ports.filter(func(port: Port) -> bool:
		return port.is_output and port.lane() == channel and signal_of(port) == "amplified" and output_selected(port))


## Amplifier channels that end up on an output: [{amp, channel}].
func origins(output: Port, seen: Array = [], channel_hint := "") -> Array:
	var device := output.device
	if output in seen or not output_selected(output):
		return []
	var channel := output.lane() if output.lane() != "" else channel_hint
	if Library.catalog.amps.has(device.type) and signal_of(output) == "amplified":
		return [{"amp": device, "channel": channel}]
	if not Library.is_passthrough(device.type):
		return []
	var inputs := routed_inputs(output, channel)
	var result := []
	for cable in cables:
		if cable.to in inputs:
			result.append_array(origins(cable.from, seen + [output], cable.to.lane() if cable.to.lane() != "" else channel))
	return result


func amplifier_routes(device: Device) -> Array:
	var found := {}
	for cable in cables:
		if cable.to.device == device:
			for route: Dictionary in origins(cable.from):
				found[[route.amp, route.channel]] = route
	return found.values()


## Whether closing a cable from output to input would feed equipment back into itself.
func closes_loop(output: Port, input: Port) -> bool:
	var pending: Array[Device] = [input.device]
	var seen := {}
	while not pending.is_empty():
		var device: Device = pending.pop_back()
		if device == output.device:
			return true
		if seen.has(device):
			continue
		seen[device] = true
		for cable in cables:
			if cable.to != input and cable.from != output and cable.from.device == device:
				pending.append(cable.to.device)
	return false


## Whether the current settings of a device let sound out of this connector.
static func port_open(port: Port) -> bool:
	var device := port.device
	var state := device.state
	var type := device.type
	if device.damaged() or not output_selected(port):
		return false
	if Library.catalog.amps.has(type) and port.type == "wire" and device.channel_loads.get(port.lane(), 8.0) < Library.catalog.amps[type].minOhms - 0.01:
		return false
	if type == "streamIntegrated" and (state.streamMute or state.volume <= 0 or (port.node.begins_with("speaker") and device.phones_in)):
		return false
	if type == "preAurenne220" and not port.node.begins_with("rec") and Circuit.aurenne_gain(state.aurenne220, port.lane()) <= 0.0:
		return false
	if TestSignal.made_for(type) and (state.signalLevel == 0 or (port.lane() != "" and state.signalChannel not in ["both", port.lane()])):
		return false
	if type in ["preamp", "headphoneAmp", "headphoneAmpModern", "receiver", "powerAmp"] and state.volume <= 0:
		return false
	if type == "headphoneAmp4" and port.node.begins_with("outPhone"):
		return state.channelVolumes[int(port.node.trim_prefix("outPhone")) - 1] > 0
	if type in ["powerValve", "powerDual", "powerBias"]:
		return state.channelGain.get(port.lane(), 1.0) > 0
	if not Library.control_amp(type).is_empty():
		return state.volume > 0 and not state.get("preMuted", false)
	if Library.in_group(type, "MIXER_TYPES"):
		return state.channelVolumes.any(func(value: float) -> bool: return value > 0)
	return true


## Whether the settings of a device let sound in through this connector.
static func input_selected(port: Port) -> bool:
	var device := port.device
	var control := Library.control_amp(device.type)
	if not control.is_empty():
		var source := int(device.state.integratedSource)
		return port.node.begins_with("phono" if source == 3 and control.get("phono", true) else "line%d" % source)
	if device.type in Radio.RECEIVERS:
		return port.node.left(-1) == ("in" if device.state.receiverInput == "line1" else device.state.receiverInput)
	if device.type == "streamIntegrated":
		return device.state.streamInput == "line"
	if device.type == "preAurenne220":
		return port.node.left(-1) in [Radio.band_of(device), "tape%d" % int(device.state.aurenne220.monitor)]
	if device.type == "preamp":
		return port.node.begins_with("in%d" % int(device.state.preSource))
	if Library.in_group(device.type, "MATRIX_TYPES"):
		return port.node.begins_with("in%d" % int(device.state.matrixInput))
	return true
