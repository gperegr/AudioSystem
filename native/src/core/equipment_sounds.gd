class_name EquipmentSounds
extends RefCounted
## Quiet hum, fans and motors of equipment that is on, apart from the simulated signal and its meters.

const KINDS := {
	"hum": {"level": 0.0024, "frequency": 60.0, "rate": 1.0},
	"fan": {"level": 0.008, "frequency": 420.0, "rate": 1.0},
	"motor": {"level": 0.004, "frequency": 150.0, "rate": 0.72},
}
const HUMMING := ["powerValve", "powerBias", "receiver", "integratedSilver", "preClassic"]
const EVERY := 0.25

var volume := 0.5

var _rig: Rig
var _audio: LabAudio
var _bus: int
var _players := {}
var _gains := {}
var _wait := 0.0


func _init(rig: Rig) -> void:
	_rig = rig
	_audio = rig.audio
	_bus = _audio.create_node("gain")
	_audio.set_param(_bus, "gain", 0.0)
	_audio.connect_nodes(_bus, rig.ambience_input())
	for kind: String in KINDS:
		var filter := _audio.create_node("biquad", "lowpass")
		_audio.set_param(filter, "frequency", KINDS[kind].frequency)
		_audio.set_param(filter, "Q", 0.5)
		_players[kind] = _audio.create_node("player")
		_gains[kind] = _audio.create_node("gain")
		_audio.set_param(_gains[kind], "gain", 0.0)
		_audio.connect_nodes(_players[kind], filter)
		_audio.connect_nodes(filter, _gains[kind])
		_audio.connect_nodes(_gains[kind], _bus)


static func activity(device: Device) -> String:
	if not device.powered or device.damaged():
		return ""
	if device.type in HUMMING:
		return "hum"
	if device.type == "powerDual":
		return "fan"
	var turns := Library.in_group(device.type, "TURNTABLE_TYPES") or device.type in ["tapeDeck", "cdPlayer"]
	return "motor" if turns and device.is_running() else ""


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var counts := {"hum": 0, "fan": 0, "motor": 0}
	if volume > 0.0:
		for device in _rig.devices:
			var kind := activity(device)
			if kind:
				counts[kind] += 1
	for kind: String in KINDS:
		if counts[kind] and _players[kind]:
			_start(kind)
		_audio.set_param(_gains[kind], "gain", KINDS[kind].level * minf(1.35, 1.0 + 0.08 * (counts[kind] - 1)) if counts[kind] else 0.0, 0.5 if counts[kind] else 0.12)
	_audio.set_param(_bus, "gain", clampf(volume, 0.0, 1.0) * 0.75, 0.25)


## Each keeps running, silent when nothing makes it.
func _start(kind: String) -> void:
	_audio.play(_players[kind], _audio.load_audio(WaveFile.from_floats(_hum() if kind == "hum" else _noise())), 0.0, true, KINDS[kind].rate)
	_players[kind] = 0


static func _hum() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(WaveFile.RATE / 60)
	for i in samples.size():
		var angle := TAU * i / samples.size()
		samples[i] = (sin(angle) + 0.12 * sin(2.0 * angle) + 0.045 * sin(3.0 * angle) + 0.015 * sin(4.0 * angle)) / 1.05
	return samples


static func _noise() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(WaveFile.RATE * 3)
	var smooth := 0.0
	for i in samples.size():
		smooth = 0.96 * smooth + 0.04 * randf_range(-1.0, 1.0)
		samples[i] = smooth * minf(1.0, minf(i, samples.size() - 1 - i) / 2047.0) # Quiet where the loop closes.
	return samples
