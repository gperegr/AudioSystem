class_name Radio
extends RefCounted
## Tuner of the receivers and of the Aurenne preamplifier. The only station is the audio file loaded into it.

const RECEIVERS := ["receiver", "powerAmp"]
const FM_LOW := 87.5
const FM_HIGH := 108.0
const STATIONS := {"fm": 98.0, "am": 1000.0} ## Of the Aurenne.
const SCALES := { ## Percentages of the dial and the frequency printed there.
	"fm": [[0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100], [88, 90, 92, 94, 96, 98, 100, 102, 104, 106, 108]],
	"am": [[0, 13, 26, 39, 58, 74, 88, 100], [530, 600, 700, 800, 1000, 1200, 1400, 1600]],
}
const BANDS := ["aux", "phono1", "phono2", "fm", "am"] ## Positions of the selector of the Aurenne.

var device: Device
var armed := false ## The Aurenne stays quiet until its tuner is used.
var reception := 0.0
var drift := 0.0 ## Distance from the station, in widths of its signal.
var audible := false
var stereo := false

var _circuit: Circuit
var _voice := false
var _noise := -1
var _hissing := false


static func made_for(type: String) -> bool:
	return type in RECEIVERS or type == "preAurenne220"


static func random_station() -> float:
	return 89.0 + (randi() % 35) * 0.5


## Position of a frequency on the dial, from 0 to 1.
static func dial_position(frequency: float) -> float:
	return 0.05 + inverse_lerp(FM_LOW, FM_HIGH, frequency) * 0.9


static func scale_frequency(band: String, share: float) -> float:
	var places: Array = SCALES[band][0]
	var values: Array = SCALES[band][1]
	for i in range(1, places.size()):
		if share * 100.0 <= places[i]:
			return lerpf(values[i - 1], values[i], (share * 100.0 - places[i - 1]) / float(places[i] - places[i - 1]))
	return values[-1]


static func band_of(of: Device) -> String:
	return BANDS[int(of.state.aurenne220.source)]


func _init(circuit: Circuit) -> void:
	_circuit = circuit
	device = circuit.device


func is_receiver() -> bool:
	return device.type in RECEIVERS


## Connects the station and the noise between stations to the inputs that the circuit reserves for them.
func build() -> void:
	var audio := _circuit.audio
	_circuit.player = audio.create_node("player")
	_noise = audio.create_node("noise", "white")
	var split := audio.create_node("splitter")
	_circuit.ids.append_array([_circuit.player, _noise, split])
	audio.connect_nodes(_circuit.player, split)
	var music := ["radioMusic.L", "radioMusic.R"] if is_receiver() else ["aurenneRadio.music.0", "aurenneRadio.music.1"]
	for i in 2:
		audio.connect_nodes(split, _circuit.names[music[i]], i)
	audio.connect_nodes(_noise, _circuit.names["radioNoiseFilter" if is_receiver() else "aurenneRadio.noiseFilter"])


## Whether the tuner is the selected source.
func selected() -> bool:
	return device.state.receiverInput == "fm" if is_receiver() else band_of(device) in STATIONS


func playing() -> bool:
	return selected() and device.powered and not device.damaged() and (is_receiver() or armed)


## Reception of the station at a frequency, from 0 to 1.
func reception_at(frequency: float) -> float:
	return exp(-pow((frequency - device.state.radioStation) / 0.24, 2.0))


func frequency() -> float:
	if is_receiver():
		return device.state.radioFrequency
	return scale_frequency("am" if band_of(device) == "am" else "fm", device.state.aurenne220.tuning / 1000.0)


func frequency_text() -> String:
	if not is_receiver() and band_of(device) == "am":
		return "%d kHz" % roundi(frequency())
	return "%.1f MHz" % frequency()


func has_station() -> bool:
	return device.audio_buffer != 0 and (is_receiver() or band_of(device) == device.state.aurenne220.stationBand)


## Starts and stops the station and the noise, and sets their levels.
func apply() -> void:
	var on := playing()
	if on != _hissing:
		_hissing = on
		if on:
			_circuit.audio.start(_noise)
	var voice := on and has_station()
	if voice != _voice:
		_voice = voice
		_circuit.audio.stop(_circuit.player)
		if voice:
			_circuit.audio.play(_circuit.player, device.audio_buffer, 0.0, true)
	if is_receiver():
		_apply_receiver(on)
	else:
		_apply_aurenne(on)


## Forgets a station that is about to be replaced.
func silence() -> void:
	_voice = false
	_circuit.audio.stop(_circuit.player)


func _apply_receiver(on: bool) -> void:
	audible = on
	reception = reception_at(device.state.radioFrequency) if device.audio_buffer else 0.0
	for channel: String in ["L", "R"]:
		_circuit.drive("radioLine." + channel, 0.0 if selected() else 1.0, 0.025)
		_circuit.drive("radioMusic." + channel, reception * 0.7 if on else 0.0, 0.03)
	_circuit.drive("radioNoiseGain", 0.055 * pow(1.0 - reception, 1.4) if on else 0.0, 0.025)


func _apply_aurenne(on: bool) -> void:
	var am := band_of(device) == "am"
	var station := on and has_station()
	drift = (frequency() - STATIONS[band_of(device)]) / (12.0 if am else 0.2) if station else 0.0
	reception = exp(-drift * drift) if station else 0.0
	audible = on and (am or not device.state.aurenne220.fmMuting or reception > 0.24)
	var mono := am or (device.audio_buffer and _circuit.audio.audio_channels(device.audio_buffer) == 1)
	var width := 0.0 if mono else maxf(0.0, (reception - 0.25) / 0.75)
	stereo = audible and width > 0.75
	const TIME := 0.018
	_circuit.drive("aurenneRadio.noiseFilter", 4000.0 if am else 6500.0, TIME, "frequency")
	_circuit.drive("aurenneRadio.noiseGain", (0.022 if am else 0.032) * pow(1.0 - reception, 1.4) if audible else 0.0, TIME)
	for i in 2:
		var stage := "aurenneRadio.stages.%d." % i
		var music := reception * 0.3 if audible else 0.0
		_circuit.drive(stage + "radio", 8500.0 if am else 15000.0, TIME, "frequency")
		_circuit.drive(stage + "radioDirect", music * (0.5 + width / 2.0), TIME)
		_circuit.drive(stage + "radioCross", music * (0.5 - width / 2.0), TIME)
