class_name TestSignal
extends RefCounted
## Sine, sweep and pink noise of the signal generators.

const FREQUENCIES := [20, 50, 100, 200, 440, 1000, 2000, 5000, 10000, 20000]
const SECONDS := [10, 20, 30, 60]
const MODES := {"sine": "SENOIDE", "sweep": "VARREDURA", "pink": "RUÍDO ROSA"}

var _circuit: Circuit
var _tone := -1
var _noise := -1
var _gains := {}
var _running := "" ## Signal now being made.


static func made_for(type: String) -> bool:
	return type in ["signalGenerator", "signalGeneratorVintage"]


func _init(circuit: Circuit) -> void:
	_circuit = circuit


func build() -> void:
	var audio := _circuit.audio
	_tone = audio.create_node("tone")
	_noise = audio.create_node("noise", "pink")
	var low := audio.create_node("biquad", "highpass")
	var high := audio.create_node("biquad", "lowpass")
	audio.set_param(low, "frequency", 20.0)
	audio.set_param(high, "frequency", 20000.0)
	_circuit.ids.append_array([_tone, _noise, low, high])
	for key: String in ["tone", "noise", "L", "R"]:
		_gains[key] = audio.create_node("gain")
		audio.set_param(_gains[key], "gain", 0.0)
		_circuit.ids.append(_gains[key])
	for link: Array in [[_tone, _gains.tone], [_noise, low], [low, high], [high, _gains.noise]]:
		audio.connect_nodes(link[0], link[1])
	for channel: String in ["L", "R"]:
		audio.connect_nodes(_gains.tone, _gains[channel])
		audio.connect_nodes(_gains.noise, _gains[channel])
		audio.connect_nodes(_gains[channel], _circuit.names["nodes.gen" + channel])


func apply() -> void:
	var s := _circuit.device.state
	var audio := _circuit.audio
	var wanted := ""
	if _circuit.device.is_running():
		wanted = "%s %s" % [s.signalMode, {"sine": s.signalFrequency, "sweep": s.sweepSeconds}.get(s.signalMode, "")]
	if wanted != _running:
		_running = wanted
		if wanted != "":
			if s.signalMode == "pink":
				audio.start(_noise)
			else:
				audio.start(_tone, 20.0 if s.signalMode == "sweep" else float(s.signalFrequency), float(s.sweepSeconds) if s.signalMode == "sweep" else 0.0)
	var level: float = s.signalLevel / 10.0 * 0.2 if wanted != "" else 0.0
	audio.set_param(_gains.tone, "gain", 0.0 if s.signalMode == "pink" else level, 0.015 if level > 0.0 else 0.004)
	audio.set_param(_gains.noise, "gain", level if s.signalMode == "pink" else 0.0, 0.015 if level > 0.0 else 0.004)
	for channel: String in ["L", "R"]:
		audio.set_param(_gains[channel], "gain", 1.0 if s.signalChannel in ["both", channel] else 0.0, 0.015)


## Place in the sweep, from 0 to 1.
func progress() -> float:
	var s := _circuit.device.state
	return minf(1.0, _circuit.audio.position(_tone) / s.sweepSeconds) if s.signalMode == "sweep" and _running != "" else 0.0


func frequency() -> float:
	var s := _circuit.device.state
	return 20.0 * pow(1000.0, progress()) if s.signalMode == "sweep" else float(s.signalFrequency)


static func step_frequency(from: float, direction: int) -> float:
	return FREQUENCIES[clampi(FREQUENCIES.find(int(from)) + direction, 0, FREQUENCIES.size() - 1)]
