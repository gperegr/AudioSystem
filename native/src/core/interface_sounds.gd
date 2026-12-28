class_name InterfaceSounds
extends RefCounted
## Short mechanical sounds of buttons, knobs, cables and equipment being moved. They go straight to the listening
## output, apart from the equipment and its meters.

const VOICES := 10
const QUIETEST := 0.00001
const ROOM := 4.0 ## Extra level in the stored waves, taken back when they play.
const PROFILES := {
	"click": {"duration": 0.065, "frequency": 1100.0, "noise": 0.09, "tone": 210.0, "body": 0.014},
	"receiverClick": {"duration": 0.048, "frequency": 1800.0, "noise": 0.115, "tone": 155.0, "body": 0.018, "lowpass": 4300.0, "attack": 0.0015, "echoes": [[0.018, 0.38]]},
	"pickup": {"duration": 0.12, "frequency": 420.0, "noise": 0.075, "tone": 105.0, "body": 0.04, "lowpass": 1400.0, "attack": 0.0015, "fall": [[0.045, 0.72]]},
	"drop": {"duration": 0.155, "frequency": 320.0, "noise": 0.10, "tone": 85.0, "body": 0.055, "lowpass": 1400.0, "attack": 0.0015, "fall": [[0.045, 0.72]]},
	"feet": {"duration": 0.12, "frequency": 1900.0, "noise": 0.045, "tone": 980.0, "body": 0.17, "attack": 0.0015, "fall": [[0.025, 0.2653], [0.075, 0.1327]]},
	"connect": {"duration": 0.095, "frequency": 1350.0, "noise": 0.085, "tone": 240.0, "body": 0.012, "echoes": [[0.042, 0.45]]},
	"disconnect": {"duration": 0.12, "frequency": 720.0, "noise": 0.075, "tone": 165.0, "body": 0.012},
	"catalogGear": {"duration": 0.024, "frequency": 1350.0, "noise": 0.009, "tone": 185.0, "body": 0.0015, "attack": 0.0015, "lowpass": 2400.0, "ring": 2100.0, "ringLevel": 0.0006, "cooldown": 28},
	"discard": {"duration": 0.13, "frequency": 2400.0, "noise": 0.20, "tone": 95.0, "body": 0.045, "attack": 0.0015, "lowpass": 5600.0, "resonance": 1.5, "echoes": [[0.023, 0.62], [0.061, 0.35], [0.104, 0.16]]},
	"moveSlider": {"duration": 0.037, "frequency": 900.0, "noise": 0.020, "lowpass": 2100.0, "cooldown": 85, "weight": 1.8},
}
## Of the front panels, heard more softly.
const EQUIPMENT := {
	"turn:graphite": {"duration": 0.055, "frequency": 1650.0, "noise": 0.028, "attack": 0.009, "weight": 1.8},
	"turn:aluminium": {"duration": 0.055, "frequency": 2800.0, "noise": 0.025, "attack": 0.009, "lowpass": 4200.0, "weight": 1.8},
	"turn:bakelite": {"duration": 0.055, "frequency": 690.0, "noise": 0.032, "attack": 0.009, "lowpass": 1900.0, "cooldown": 75, "weight": 1.8},
	"turn:brass": {"duration": 0.055, "frequency": 1400.0, "noise": 0.024, "attack": 0.009, "cooldown": 70, "weight": 1.8},
	"turn:ivory": {"duration": 0.055, "frequency": 1150.0, "noise": 0.025, "attack": 0.009, "cooldown": 70, "weight": 1.8},
	"slide": {"duration": 0.055, "frequency": 480.0, "noise": 0.025, "attack": 0.009, "lowpass": 1400.0, "cooldown": 90, "weight": 1.8},
	"detent": {"duration": 0.023, "frequency": 1300.0, "noise": 0.022, "tone": 190.0, "body": 0.002, "attack": 0.002, "lowpass": 2600.0, "cooldown": 90, "weight": 1.8},
	"keyDown": {"duration": 0.032, "frequency": 2400.0, "noise": 0.075, "tone": 340.0, "body": 0.010, "attack": 0.001, "lowpass": 6400.0},
	"keyUp": {"duration": 0.022, "frequency": 3300.0, "noise": 0.040, "tone": 440.0, "body": 0.005, "attack": 0.001, "lowpass": 7000.0},
	"transportDown": {"duration": 0.050, "frequency": 1500.0, "noise": 0.100, "tone": 180.0, "body": 0.023, "attack": 0.001, "lowpass": 4700.0, "echoes": [[0.012, 0.22]]},
	"transportUp": {"duration": 0.028, "frequency": 2600.0, "noise": 0.045, "tone": 290.0, "body": 0.008, "attack": 0.001, "lowpass": 5600.0},
	"recessedDown": {"duration": 0.070, "frequency": 1100.0, "noise": 0.105, "tone": 125.0, "body": 0.033, "attack": 0.001, "lowpass": 3900.0, "ring": 1650.0, "ringLevel": 0.004, "echoes": [[0.017, 0.30]]},
	"recessedUp": {"duration": 0.035, "frequency": 1800.0, "noise": 0.052, "tone": 220.0, "body": 0.014, "attack": 0.001, "lowpass": 4700.0},
	"metalDown": {"duration": 0.040, "frequency": 2600.0, "noise": 0.075, "tone": 420.0, "body": 0.009, "attack": 0.001, "lowpass": 7200.0, "ring": 3400.0, "ringLevel": 0.003},
	"metalUp": {"duration": 0.025, "frequency": 3500.0, "noise": 0.038, "tone": 540.0, "body": 0.005, "attack": 0.001, "lowpass": 7400.0},
	"preload": {"duration": 0.020, "frequency": 900.0, "noise": 0.022, "tone": 100.0, "body": 0.006, "attack": 0.002, "lowpass": 2400.0},
	"leverOn": {"duration": 0.055, "frequency": 1700.0, "noise": 0.065, "tone": 180.0, "body": 0.008, "attack": 0.003, "lowpass": 3400.0, "echoes": [[0.014, 0.18]]},
	"leverOff": {"duration": 0.048, "frequency": 1300.0, "noise": 0.055, "tone": 145.0, "body": 0.007, "attack": 0.003, "lowpass": 2900.0},
	"rockerOn": {"duration": 0.075, "frequency": 1600.0, "noise": 0.130, "tone": 105.0, "body": 0.032, "attack": 0.001, "lowpass": 5100.0, "echoes": [[0.016, 0.32]]},
	"rockerOff": {"duration": 0.064, "frequency": 1250.0, "noise": 0.115, "tone": 85.0, "body": 0.029, "attack": 0.001, "lowpass": 4500.0, "echoes": [[0.012, 0.26]]},
	"slideOn": {"duration": 0.075, "frequency": 2800.0, "noise": 0.060, "tone": 370.0, "body": 0.010, "attack": 0.008, "lowpass": 5300.0, "echoes": [[0.045, 0.60]]},
	"slideOff": {"duration": 0.070, "frequency": 2300.0, "noise": 0.055, "tone": 300.0, "body": 0.011, "attack": 0.008, "lowpass": 4800.0, "echoes": [[0.040, 0.55]]},
}

var volume := 0.5: ## 0 silences them.
	set(value):
		volume = value
		_audio.set_param(_bus, "gain", minf(1.4, volume * 1.3))

var _audio: LabAudio
var _bus: int
var _players: Array[int] = []
var _gains: Array[int] = []
var _next := 0
var _waves := {} ## Kind -> WAV file, made aside when the app starts.
var _buffers := {}
var _last := {} ## Kind -> moment it was last heard.
var _hum_player: int
var _hum_gain: int
var _task: int


func _init(rig: Rig) -> void:
	_audio = rig.audio
	_bus = _audio.create_node("gain")
	var limiter := _audio.create_node("compressor")
	for setting: Array in [["threshold", -14.0], ["knee", 12.0], ["ratio", 6.0], ["attack", 0.003], ["release", 0.12]]:
		_audio.set_param(limiter, setting[0], setting[1])
	_audio.connect_nodes(_bus, limiter)
	_audio.connect_nodes(limiter, rig.ambience_input())
	for i in VOICES + 1:
		var player := _audio.create_node("player")
		var gain := _audio.create_node("gain")
		_audio.connect_nodes(player, gain)
		_audio.connect_nodes(gain, _bus)
		_players.append(player)
		_gains.append(gain)
	_hum_player = _players.pop_back()
	_hum_gain = _gains.pop_back()
	_audio.set_param(_hum_gain, "gain", 0.0)
	volume = volume
	_task = WorkerThreadPool.add_task(_make_all)


## Kinds of EQUIPMENT and PROFILES; "pitch" and "level" vary the sound.
func play(kind: String, level := 1.0, pitch := 1.0) -> void:
	var profile: Dictionary = PROFILES.get(kind, EQUIPMENT.get(kind, {}))
	var now := Time.get_ticks_msec()
	var wait: int = maxi(65, profile.get("cooldown", 0)) if EQUIPMENT.has(kind) else profile.get("cooldown", 55)
	if profile.is_empty() or volume <= 0.0 or now - int(_last.get(kind, -1000)) < wait:
		return
	_last[kind] = now
	_next = (_next + 1) % VOICES
	_audio.set_param(_gains[_next], "gain", level / ROOM * (0.7 if EQUIPMENT.has(kind) else 1.0))
	_audio.play(_players[_next], _buffer(kind), 0.0, false, randf_range(0.94, 1.06) * pitch)


## Mains hum while the plug of a cable is in hand.
func hum(on: bool) -> void:
	if on and volume > 0.0:
		_audio.play(_hum_player, _buffer("hum"), 0.0, true)
	_audio.set_param(_hum_gain, "gain", 0.035 if on else 0.0, 0.012 if on else 0.003)


func _buffer(kind: String) -> int:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not _buffers.has(kind):
		_buffers[kind] = _audio.load_audio(_waves[kind])
	return _buffers[kind]


func _make_all() -> void:
	for kind: String in PROFILES:
		_waves[kind] = WaveFile.from_floats(_make(PROFILES[kind]))
	for kind: String in EQUIPMENT:
		var profile: Dictionary = EQUIPMENT[kind].duplicate()
		profile.noise *= 0.8
		profile.body = profile.get("body", 0.0) * 0.75
		profile.lowpass = minf(4200.0, profile.get("lowpass", 2600.0))
		profile.ringLevel = profile.get("ringLevel", 0.0) * 0.45
		profile.weight = profile.get("weight", 1.5)
		_waves[kind] = WaveFile.from_floats(_make(profile))
	_waves["hum"] = WaveFile.from_floats(_make_hum())


static func _make_hum() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(WaveFile.RATE)
	var peak := 0.0
	for i in samples.size():
		var value := 0.0
		for harmonic in 6:
			value += [1.0, 0.28, 0.16, 0.07, 0.03, 0.02][harmonic] * sin(TAU * 60.0 * (harmonic + 1) * i / WaveFile.RATE)
		samples[i] = value
		peak = maxf(peak, absf(value))
	for i in samples.size():
		samples[i] /= peak
	return samples


static func _make(profile: Dictionary) -> PackedFloat32Array:
	var bursts: Array = [[0.0, 1.0]] + profile.get("echoes", [])
	var samples := PackedFloat32Array()
	samples.resize(ceili((bursts[-1][0] + profile.duration + 0.01) * WaveFile.RATE))
	for burst: Array in bursts:
		_add_burst(samples, profile, roundi(burst[0] * WaveFile.RATE), burst[1] * profile.get("weight", 1.35) * ROOM)
	return samples


static func _add_burst(samples: PackedFloat32Array, profile: Dictionary, from: int, level: float) -> void:
	var rate := float(WaveFile.RATE)
	var length := roundi(profile.duration * rate)
	var fallback := minf(0.012, profile.duration * 0.18)
	var attack: float = profile.get("attack", fallback)
	var body_attack: float = profile.get("attack", 0.008)
	var scattered: bool = profile.has("resonance")
	var frequency: float = profile.frequency * (randf_range(0.7, 1.6) if scattered else 1.0)
	var band := _filter(frequency, profile.get("resonance", 0.65), true)
	var low := _filter(profile.get("lowpass", 2200.0), pow(10.0, 1.0 / 20.0), false)
	var tone: float = profile.get("tone", 0.0)
	var ring: float = profile.get("ring", 0.0)
	var a := [0.0, 0.0, 0.0, 0.0] # Past inputs and outputs of the band filter, then of the low one.
	var b := [0.0, 0.0, 0.0, 0.0]
	var smooth := 0.0
	var phase := 0.0
	for i in length:
		var time := i / rate
		smooth = 0.65 * smooth + 0.35 * randf_range(-1.0, 1.0)
		var heard := _pass(low, b, _pass(band, a, smooth))
		var value: float = heard * _envelope(time, attack, profile.duration, profile.noise * level)
		if tone > 0.0:
			phase += TAU * tone * _fall(profile.get("fall", []), time) / rate
			value += sin(phase) * _envelope(time, body_attack, profile.duration, profile.body * level)
		if ring > 0.0:
			value += sin(TAU * ring * time) * _envelope(time, 0.001, profile.duration, profile.ringLevel * level)
		samples[from + i] += value


## Straight up to the peak, then an exponential fall.
static func _envelope(time: float, attack: float, duration: float, peak: float) -> float:
	if time < attack:
		return peak * time / attack
	return peak * pow(QUIETEST / peak, (time - attack) / (duration - attack))


## Share of the pitch left at a moment; "steps" are [seconds, share].
static func _fall(steps: Array, time: float) -> float:
	var before := [0.0, 1.0]
	for step: Array in steps:
		if time < step[0]:
			return before[1] * pow(step[1] / before[1], (time - before[0]) / (step[0] - before[0]))
		before = step
	return before[1]


static func _filter(frequency: float, q: float, band: bool) -> PackedFloat64Array:
	var angle := TAU * frequency / WaveFile.RATE
	var alpha := sin(angle) / (2.0 * q)
	var whole := 1.0 + alpha
	var side := (1.0 - cos(angle)) / 2.0
	var feed: Array = [alpha, 0.0, -alpha] if band else [side, side * 2.0, side]
	return PackedFloat64Array([feed[0] / whole, feed[1] / whole, feed[2] / whole, -2.0 * cos(angle) / whole, (1.0 - alpha) / whole])


static func _pass(filter: PackedFloat64Array, past: Array, value: float) -> float:
	var result: float = filter[0] * value + filter[1] * past[0] + filter[2] * past[1] - filter[3] * past[2] - filter[4] * past[3]
	past[1] = past[0]
	past[0] = value
	past[3] = past[2]
	past[2] = result
	return result
