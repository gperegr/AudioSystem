class_name Rig
extends RefCounted
## The assembled system: devices, cables, Bluetooth links, playback, electrical loads and master output.
## Nothing here draws; a 2D or 3D view listens to the signals and calls the methods.

signal device_added(device: Device)
signal device_removed(device: Device)
signal device_changed(device: Device)
signal device_turned(device: Device) ## An adapter lies in another direction.
signal cable_added(cable: Cable)
signal cable_removed(cable: Cable)
signal flow_changed
signal edited ## Something worth saving has changed.

const MASTER := 1
const NOTE_SECONDS := 0.3
const MELODY := {"R": [261.63, 329.63, 392.0, 523.25], "L": [329.63, 392.0, 523.25, 659.25]}
const WAVES := {"cdPlayer": "sine", "btReceiverA": "sawtooth"}

var audio := LabAudio.new()
var devices: Array[Device] = []
var network := Network.new()
var pairing: Device = null ## Device searching for a Bluetooth partner.
var microphone := Microphone.new(audio)
var records := Records.new(self)
var output_level := 1.0
var tone := {"bass": 0.0, "treble": 0.0}
var room := {"preset": "small", "intensity": 5.0}
var clock := 0.0

var _room := {}
var _applied_room := ""
var _step := 0
var _next_note := 0.0


func _init() -> void:
	var master := audio.create_node("gain")
	assert(master == MASTER)
	for part in [["dry", "gain", ""], ["wet", "gain", ""], ["delay", "delay", ""], ["hall", "convolver", ""], ["damp", "biquad", "lowpass"], ["bass", "biquad", "lowshelf"], ["treble", "biquad", "highshelf"], ["guard", "compressor", ""]]:
		_room[part[0]] = audio.create_node(part[1], part[2])
	audio.set_param(MASTER, "gain", 0.7)
	audio.set_param(_room.bass, "frequency", 140.0)
	audio.set_param(_room.treble, "frequency", 4500.0)
	for setting in [["threshold", -4.0], ["knee", 0.0], ["ratio", 12.0], ["attack", 0.003], ["release", 0.12]]:
		audio.set_param(_room.guard, setting[0], setting[1])
	for link in [[MASTER, _room.dry], [_room.dry, _room.bass], [MASTER, _room.delay], [_room.delay, _room.hall], [_room.hall, _room.damp], [_room.damp, _room.wet], [_room.wet, _room.bass], [_room.bass, _room.treble], [_room.treble, _room.guard], [_room.guard, 0]]:
		audio.connect_nodes(link[0], link[1])
	apply_master()


func apply_master() -> void:
	audio.set_param(MASTER, "gain", 0.7 * output_level, 0.04)
	audio.set_param(_room.bass, "gain", tone.bass, 0.045)
	audio.set_param(_room.treble, "gain", tone.treble, 0.045)
	var preset: Dictionary = Library.catalog.rooms.get(room.preset, Library.catalog.rooms.small)
	if _applied_room != room.preset:
		_applied_room = room.preset
		audio.set_room(_room.hall, preset.decay)
	audio.set_param(_room.delay, "delayTime", preset.predelay, 0.03)
	audio.set_param(_room.damp, "frequency", preset.tone, 0.03)
	audio.set_param(_room.dry, "gain", 1.0 - room.intensity * 0.018, 0.04)
	audio.set_param(_room.wet, "gain", room.intensity * 0.045, 0.04)


# Devices

func add_device(type: String, position: Vector2, id := "") -> Device:
	var device := Device.new(id if id != "" else _new_id(), type, audio)
	device.position = position
	devices.append(device)
	if Mechanism.made_for(type):
		device.mechanism = Mechanism.new(device, self)
		device.mechanism.changed.connect(func() -> void: device_changed.emit(device))
	if device.state.get("playing", false): # The belt drive has no other switch than its power.
		device.demo_started = clock
	if type in Radio.RECEIVERS:
		device.state.radioStation = Radio.random_station()
	if Device.turns(type):
		device.state.adapterRotation = 0
	device.circuit.apply()
	device_added.emit(device)
	refresh()
	edited.emit()
	return device


func _new_id() -> String:
	var id := ""
	while id == "" or find(id):
		id = "dev_%08x" % randi()
	return id


func find(id: String) -> Device:
	for device in devices:
		if device.id == id:
			return device
	return null


func remove_device(device: Device) -> void:
	if device not in devices:
		return
	audio.free_audio(device.audio_buffer)
	microphone.stop(device)
	records.forget(device)
	if pairing == device:
		pairing = null
	unpair(device)
	for cable in network.cables.duplicate():
		if cable.touches(device):
			remove_cable(cable)
	devices.erase(device)
	device.circuit.dispose()
	device.mechanism = null
	device_removed.emit(device)
	refresh()
	edited.emit()


## Changes a setting; "turned" tells that it was by its knob on the front.
func set_value(device: Device, path: String, value: Variant, turned := false) -> void:
	match path:
		"powered": set_power(device, value)
		"playing": set_playing(device, value)
		"trayOpen":
			device.state.trayOpen = value
			if value:
				set_playing(device, false)
		"tt.disc":
			device.state.tt.disc = value
			device.mechanism.change_record()
		_:
			if path == "tt.pitch" and absf(value) < 0.06: # Rests at zero.
				value = 0.0
			if path == "aurenne220.source" or path == "aurenne220.tuning":
				device.circuit.radio.armed = device.powered
			elif path == "radioFrequency" and turned:
				device.state.receiverInput = "fm"
			elif path == "streamInput":
				device.state.streamPage = "playing"
				if value == "line":
					start_sound(device, false)
			if path.begins_with("channelGain.") and device.type == "powerBias":
				value = roundf(value * 10.0) / 10.0
			if path.begins_with("tt."):
				change_speed(device, func() -> void:
					device.store(path, value)
					if device.state.tt.has("trim33"):
						device.state.tt.pitch = device.state.tt["trim%d" % int(device.state.tt.speed)])
			else:
				device.store(path, value)
			device.circuit.apply()
	device_changed.emit(device)
	revalidate()
	refresh()
	edited.emit()


## Puts every control back where it is on a new device; playback, files and Bluetooth stay.
## Returns what to tell the person.
func restore_settings(device: Device) -> String:
	var initial: Dictionary = device.definition.initial
	var output: String = device.state.tt.output if device.state.has("tt") else ""
	var fitting := network.cables.filter(func(cable: Cable) -> bool: return Compatibility.check(network, devices, cable.from, cable.to, false).compatible)
	if device.is_source():
		set_playing(device, false)
		device.offset = 0.0
		set_repeat(device, false)
	if device.mechanism and device.mechanism.has_sequence():
		start_sound(device, false)
		device.offset = 0.0
		device.mechanism.reset()
	for key: String in initial:
		if key in ["playing", "powered", "repeat", "damage", "radioStation", "adapterRotation"]:
			continue
		var value: Variant = initial[key]
		if key == "selectedSource" and value == null:
			value = ""
		if key == "aurenne220" and value.has("stationBand"):
			value = value.merged({"stationBand": device.state.aurenne220.stationBand}, true)
		device.store(key, value.duplicate(true) if value is Dictionary or value is Array else value)
	if device.circuit.radio:
		device.circuit.radio.armed = false
	device.circuit.apply()
	var kept := output == "phono" and fitting.any(func(cable: Cable) -> bool: return not Compatibility.check(network, devices, cable.from, cable.to, false).compatible)
	if kept: # Going back to LINE would unplug cables.
		device.store("tt", device.state.tt.merged({"output": output}, true))
		device.circuit.apply()
	device_changed.emit(device)
	revalidate()
	refresh()
	edited.emit()
	return "Ajustes restaurados; saída PHONO mantida para preservar as conexões existentes." if kept else "Configurações padrão restauradas."


func set_power(device: Device, on: bool) -> void:
	device.powered = on and not device.damaged()
	if not device.powered:
		if pairing == device and device.type == "integratedCompact":
			pairing = null
		set_playing(device, false)
	elif device.type == "turntableBelt":
		set_playing(device, true)
	device.circuit.apply()
	if device.paired:
		device.paired.circuit.apply()


func apply_damage(device: Device) -> void:
	if device.damaged():
		return
	device.state.damage = {"kind": "speaker-level-overload"}
	set_power(device, false)
	unpair(device)
	for cable in network.cables.duplicate():
		if cable.touches(device):
			remove_cable(cable)
	device_changed.emit(device)
	refresh()
	edited.emit()


# Cables

func check(a: Port, b: Port) -> Compatibility.Verdict:
	return Compatibility.check(network, devices, a, b)


## Joins two compatible connectors, replacing whatever occupied them.
func connect_ports(a: Port, b: Port) -> Cable:
	if not check(a, b).compatible:
		return null
	var cable := Cable.new(a if a.is_output else b, b if a.is_output else a)
	for port: Port in [cable.from, cable.to]:
		var previous := network.cable_at(port)
		if previous:
			remove_cable(previous)
	network.cables.append(cable)
	audio.connect_nodes(cable.from.audio_id, cable.to.audio_id)
	cable_added.emit(cable)
	refresh()
	edited.emit()
	return cable


func remove_cable(cable: Cable) -> void:
	if cable not in network.cables:
		return
	network.cables.erase(cable)
	audio.disconnect_nodes(cable.from.audio_id, cable.to.audio_id)
	cable_removed.emit(cable)
	refresh()
	edited.emit()


## Removes cables that a change of source or route has made invalid.
func revalidate() -> void:
	for i in range(network.cables.size() - 1, -1, -1):
		var cable := network.cables[i]
		if not Compatibility.check(network, devices, cable.from, cable.to, false).compatible:
			remove_cable(cable)


# Bluetooth

static func can_pair(a: Device, b: Device) -> bool:
	if a == null or b == null or a == b or a.damaged() or b.damaged():
		return false
	var transmits := func(device: Device) -> bool: return Library.in_group(device.type, "BT_TX_TYPES")
	var receives := func(device: Device) -> bool: return Library.in_group(device.type, "BT_PAIR_RECEIVERS")
	return (transmits.call(a) and receives.call(b)) or (receives.call(a) and transmits.call(b))


func press_pair(device: Device) -> void:
	if device.type == "integratedCompact" and not device.powered:
		return
	if device.paired:
		unpair(device)
	elif pairing == device:
		pairing = null
	elif can_pair(pairing, device):
		pair(pairing, device)
	else:
		pairing = device
	device_changed.emit(device)
	refresh()
	edited.emit()


func pair(a: Device, b: Device) -> void:
	if not can_pair(a, b):
		return
	unpair(a)
	unpair(b)
	a.paired = b
	b.paired = a
	pairing = null
	var link := _radio_link(a)
	audio.connect_nodes(link[0], link[1])
	for device: Device in [a, b]:
		device.circuit.apply()
		device_changed.emit(device)
	refresh()


func unpair(device: Device) -> void:
	var other := device.paired
	if other == null:
		return
	var link := _radio_link(device)
	audio.disconnect_nodes(link[0], link[1])
	device.paired = null
	other.paired = null
	for each: Device in [device, other]:
		each.circuit.apply()
		device_changed.emit(each)
	refresh()


func _radio_link(device: Device) -> Array[int]:
	var sender := device if Library.in_group(device.type, "BT_TX_TYPES") else device.paired
	return [sender.circuit.global_id(int(sender.definition.audio.pairing)), sender.paired.circuit.global_id(int(sender.paired.definition.audio.pairing))]


## Turns an adapter around its middle, unless something is in the way.
func rotate_adapter(device: Device, angle: float) -> bool:
	var before: float = device.state.get("adapterRotation", 0)
	var middle := device.position + device.size / 2.0
	device.turn(before + angle)
	var at := Placement.snap_to_grid(device, middle - device.size / 2.0)
	if not Placement.can_place(devices, device, at):
		device.turn(before)
		return false
	device.position = at
	device_turned.emit(device)
	device_changed.emit(device)
	edited.emit()
	return true


# Playback

## Presses play or stop; automatic turntables move the arm first.
func set_playing(device: Device, playing: bool) -> void:
	if device.mechanism and device.mechanism.has_sequence():
		if playing:
			device.mechanism.start()
		elif device.mechanism.phase != "idle":
			device.mechanism.stop()
	else:
		start_sound(device, playing)


## Changes something that alters the speed without losing the place in the recording.
func change_speed(device: Device, change: Callable) -> void:
	device.offset = position_of(device)
	device.demo_started = clock if device.demo_started >= 0.0 else -1.0
	change.call()
	if device.state.get("playing", false) and plays_file(device):
		audio.stop(device.circuit.player)
		_start_file(device)


## A key of the transport that acts once: start, stop, lift, back, forward…
func act(device: Device, action: String, amount := 1.0) -> void:
	var mechanism := device.mechanism
	match action:
		"resetPitch":
			set_value(device, "tt.pitch", 0.0)
			return
		"lower", "raise":
			set_value(device, "signalFrequency", TestSignal.step_frequency(device.state.signalFrequency, -1 if action == "lower" else 1))
			return
		"home":
			device.state.streamPage = "playing" if device.state.streamPage == "home" else "home"
		"info":
			device.state.streamPage = "info"
		"leaveInfo":
			device.state.streamPage = "playing"
		"listen": # Turns the tuner on, or goes to the band of the station.
			if device.circuit.radio.selected():
				device.circuit.radio.armed = device.powered
				device.circuit.apply()
				refresh()
			else:
				set_value(device, "aurenne220.source", Radio.BANDS.find(device.state.aurenne220.stationBand))
				return
		"back", "forward":
			skip(device, -10.0 if action == "back" else 10.0)
		"stop" when mechanism == null or not mechanism.has_sequence():
			start_sound(device, false)
			device.offset = 0.0
		"start": mechanism.start()
		"stop": mechanism.stop()
		"lift": mechanism.raise_or_lower()
		"cueIn": mechanism.cue(-amount)
		"cueOut": mechanism.cue(amount)
	device_changed.emit(device)
	edited.emit()


func skip(device: Device, seconds: float) -> void:
	seek(device, position_of(device) + seconds)


func start_sound(device: Device, playing: bool) -> void:
	if not device.is_source() or (playing and (device.damaged() or not device.powered)):
		return
	var circuit := device.circuit
	if playing and device.type == "cdPlayer":
		device.state.trayOpen = false
	if device.state.get("playing", false) == playing:
		return
	if device.circuit.capture >= 0:
		if not playing:
			microphone.stop(device)
		elif not microphone.start(device):
			device_changed.emit(device)
			return
	var record := records.on_platter(device)
	if record and playing and records.busy(device):
		return
	device.offset = position_of(device)
	device.state.playing = playing
	device.demo_started = clock if playing and not plays_file(device) else -1.0
	if circuit.player >= 0:
		audio.stop(circuit.player)
	if record and playing:
		records.start(device, device.track_wanted)
		device.track_wanted = -1
	elif record:
		records.stop(device)
	elif playing and plays_file(device):
		if device.offset >= audio.audio_duration(device.audio_buffer):
			device.offset = 0.0
		_start_file(device)
	circuit.apply()
	device_changed.emit(device)
	refresh()


func _start_file(device: Device) -> void:
	audio.play(device.circuit.player, device.audio_buffer, device.offset, device.state.get("repeat", false), Mechanism.rate(device))
	device.demo_started = clock


## A Spotify record on the platter takes the place of the loaded file.
func plays_file(device: Device) -> bool:
	return device.audio_buffer != 0 and records.on_platter(device) == null


## Seconds into the loaded file, or into the demonstration.
func position_of(device: Device) -> float:
	var elapsed := (clock - device.demo_started) * Mechanism.rate(device) if device.state.get("playing", false) and device.demo_started >= 0.0 else 0.0
	var position := device.offset + elapsed
	if plays_file(device):
		var duration := audio.audio_duration(device.audio_buffer)
		return fmod(position, duration) if device.state.get("repeat", false) else clampf(position, 0.0, duration)
	return position


func duration_of(device: Device) -> float:
	return audio.audio_duration(device.audio_buffer) if plays_file(device) else 0.0


func seek(device: Device, seconds: float) -> void:
	if not plays_file(device):
		device.offset = clampf(seconds, 0.0, Mechanism.DEMO_SECONDS)
		device.demo_started = clock if device.demo_started >= 0.0 else -1.0
		return
	device.offset = clampf(seconds, 0.0, duration_of(device))
	device.demo_started = clock
	if device.state.get("playing", false):
		if device.offset >= duration_of(device) and not device.state.get("repeat", false):
			set_playing(device, false)
		else:
			audio.stop(device.circuit.player)
			_start_file(device)
	edited.emit()


func set_repeat(device: Device, on: bool) -> void:
	device.offset = position_of(device)
	device.state.repeat = on
	seek(device, device.offset)
	device_changed.emit(device)


func load_file(device: Device, bytes: PackedByteArray, file_name: String, key := "", title := "") -> bool:
	var buffer := audio.load_audio(bytes)
	if not buffer:
		return false
	set_playing(device, false)
	if device.circuit.radio:
		device.circuit.radio.silence()
	audio.free_audio(device.audio_buffer)
	device.audio_buffer = buffer
	device.audio_bytes = bytes
	device.media_key = key if key != "" else "audio_%d_%08x" % [Time.get_unix_time_from_system() * 1000, randi()]
	device.file_name = file_name
	device.tags = TrackTitle.tags(bytes)
	device.track_title = title if title != "" else device.tags.title if device.tags.title != "" else file_name.get_basename()
	device.offset = 0.0
	if device.circuit.radio:
		_new_station(device, key != "")
	device_changed.emit(device)
	edited.emit()
	return true


## A receiver finds each new file somewhere else on the dial and leaves the needle away from it.
func _new_station(device: Device, restored: bool) -> void:
	device.circuit.radio.silence()
	if device.circuit.radio.is_receiver() and not restored:
		device.state.receiverInput = "fm"
		device.state.radioStation = Radio.random_station()
		if absf(device.state.radioFrequency - device.state.radioStation) < 1.0:
			device.state.radioFrequency = Radio.FM_LOW
	device.circuit.apply()
	refresh()


func unload_file(device: Device) -> void:
	set_playing(device, false)
	if device.circuit.radio:
		device.circuit.radio.silence()
	audio.free_audio(device.audio_buffer)
	device.audio_buffer = 0
	device.audio_bytes = PackedByteArray()
	device.media_key = ""
	device.file_name = ""
	device.track_title = ""
	device.tags = {}
	device.offset = 0.0
	if device.circuit.radio:
		device.circuit.apply()
		refresh()
	device_changed.emit(device)
	edited.emit()


## Input of the tone controls, for ambient sounds that belong to no equipment.
func ambience_input() -> int:
	return _room.bass


## Advances the demonstration melody, file endings and clock.
func tick(delta: float) -> void:
	clock += delta
	microphone.tick(delta)
	records.tick(delta)
	var running := devices.filter(func(device: Device) -> bool: return device.is_running())
	for device: Device in running:
		if device.mechanism and device.mechanism.has_sequence():
			continue # Its arm notices the end of the record.
		if plays_file(device) and not device.state.get("repeat", false) and clock - device.demo_started > 0.1 and audio.finished(device.circuit.player):
			set_playing(device, false)
			device.offset = 0.0
		if device.type == "streamIntegrated" and not device.audio_buffer and position_of(device) >= Mechanism.DEMO_SECONDS:
			device.offset = 0.0
			device.demo_started = clock
			if not device.state.get("repeat", false):
				start_sound(device, false)
				device.offset = 0.0
	for device in devices:
		if device.mechanism:
			device.mechanism.advance(delta)
	if running.is_empty():
		_step = 0
		_next_note = clock + NOTE_SECONDS
	elif clock >= _next_note:
		_next_note = maxf(_next_note + NOTE_SECONDS, clock)
		for device: Device in running:
			if device.audio_buffer or records.on_platter(device) or device.circuit.notes.is_empty() or device.type == "tapeDeck":
				continue
			if Library.in_group(device.type, "TURNTABLE_TYPES"):
				_play_beat(device)
			else:
				for channel: String in MELODY:
					audio.note(device.circuit.notes[channel], WAVES.get(device.type, "triangle"), MELODY[channel][_step % 4], 0.25, 0.22)
		_step += 1


## The demonstration record: a low beat and a click that show changes of speed.
func _play_beat(device: Device) -> void:
	var speed := Mechanism.rate(device)
	for channel: String in device.circuit.notes:
		if _step % 4 == 0:
			audio.note(device.circuit.notes[channel], "sine", 50.0 * speed, 0.4, 0.8)
		if _step % 2 == 1:
			audio.note(device.circuit.notes[channel], "square", 400.0 * speed, 0.1, 0.08)


# Electrical simulation and signal flow

func refresh() -> void:
	_update_amplifiers()
	_update_output_loads()
	_update_listening()
	_update_flow()
	flow_changed.emit()


func _update_amplifiers() -> void:
	for amp in devices:
		if not Library.catalog.amps.has(amp.type):
			continue
		var minimum: float = Library.catalog.amps[amp.type].minOhms
		for stage: Dictionary in amp.definition.audio.stages:
			var ohms := Network.total_ohms(network.unique_loads(network.amplified_outputs(amp, stage.channel)))
			var key := int(stage.gate)
			amp.channel_loads[stage.channel] = ohms
			if amp.applied_loads.get(key) == ohms:
				continue
			amp.applied_loads[key] = ohms
			var reference := ohms if is_finite(ohms) else 8.0
			var limit := Library.peak_limit(Library.amp_power(amp.type, reference), reference)
			amp.peak_limits[int(stage.shaper)] = limit
			audio.set_limit_curve(amp.circuit.global_id(int(stage.shaper)), limit)
			audio.set_param(amp.circuit.global_id(int(stage.gate)), "gain", 0.0 if ohms < minimum - 0.01 else 1.0, 0.025)


## Voltage divider between each low-level output and what is plugged into it.
func _update_output_loads() -> void:
	for device in devices:
		if device.type == "streamIntegrated":
			device.phones_in = not network.is_free(device.port("outPhone"))
			for i in 2:
				device.circuit.drive("streamChannels.%d.speaker" % i, 0.0 if device.phones_in else 1.0)
		var circuits: Array = device.definition.audio.circuits
		for index in circuits.size():
			var signal_kind := network.signal_of(device.port(circuits[index].ports[0]))
			if signal_kind == "amplified":
				continue
			var outputs := []
			for other: Dictionary in circuits:
				# The connectors of a source share one output buffer per channel.
				if other == circuits[index] or (device.is_source() and network.signal_of(device.port(other.ports[0])) == signal_kind):
					outputs.append_array(other.ports.map(device.port))
			var loads := network.unique_loads(outputs)
			for path: Dictionary in circuits[index].paths:
				var ohms := Network.total_ohms(loads.filter(func(load: Dictionary) -> bool: return path.channel == "" or load.channel == "" or load.channel == path.channel))
				var key := int(path.gain)
				if device.applied_loads.get(key) == [signal_kind, ohms]:
					continue
				device.applied_loads[key] = [signal_kind, ohms]
				var phones: bool = path.shaper != null
				var spec: Dictionary = Library.catalog.headphoneOutputs.get(device.type, {"voltsRms": 2.0, "currentRms": 0.06, "outputOhms": 5.0})
				var source: float = spec.outputOhms if phones else 0.0 if Library.is_passthrough(device.type) else 600.0 if signal_kind == "phono" else 100.0
				audio.set_param(device.circuit.global_id(int(path.gain)), "gain", ohms / (ohms + source) if is_finite(ohms) else 1.0, 0.025)
				if phones:
					var volts: float = minf(spec.voltsRms, spec.currentRms * ohms if is_finite(ohms) else spec.voltsRms)
					device.peak_limits[int(path.shaper)] = sqrt(2.0) * volts / Library.LINE_VOLTS
					audio.set_limit_curve(device.circuit.global_id(int(path.shaper)), device.peak_limits[int(path.shaper)])


func _update_listening() -> void:
	var solo := devices.any(func(device: Device) -> bool: return Library.is_listening(device.type) and device.state.get("solo", false))
	for device in devices:
		device.notes = []
	for device in devices:
		if not Library.is_listening(device.type):
			continue
		var gain := 1.0
		device.routes = []
		if Library.is_passive_load(device.type):
			device.routes = network.amplifier_routes(device)
			if device.routes.is_empty():
				device.notes = [{"state": "waiting", "detail": "Conecte a uma saída amplificada para calcular a carga."}]
			for route: Dictionary in device.routes:
				var note := _load_note(route.amp, route.channel, device)
				if note.state == "protection":
					gain = 0.0
				device.notes.append(note)
				route.amp.notes.append(note)
		var audible: bool = not device.damaged() and not device.state.get("muted", false) and (not solo or device.state.get("solo", false))
		device.base_gain = gain if audible else 0.0
		device.circuit.drive("listeningGain", device.base_gain, 0.06 if Library.is_passive_load(device.type) else 0.025)
		device.circuit.drive("outputPan", _pan(device), 0.015, "pan")
	for device in devices:
		if device.type == "powerValve" and device.channel_loads.values().any(func(ohms: float) -> bool: return ohms > 16.0):
			device.notes.append({"state": "attention", "detail": "Valvulado: use uma carga de caixa adequada; circuito aberto não equivale a 8 Ω."})


func _load_note(amp: Device, channel: String, speaker: Device) -> Dictionary:
	var ohms: float = amp.channel_loads[channel]
	var spec: Dictionary = Library.catalog.passive[speaker.type]
	var delivered: float = Library.amp_power(amp.type, ohms) * ohms / spec.ohms
	var text := "Canal %s: Carga %.1f Ω · até %d W nominais nesta caixa." % [channel, ohms, roundi(delivered)]
	if ohms < Library.catalog.amps[amp.type].minOhms - 0.01:
		return {"state": "protection", "channel": channel, "ohms": ohms, "watts": roundi(delivered), "detail": text + " Proteção: carga abaixo do mínimo do amplificador."}
	if delivered > spec.watts:
		return {"state": "attention", "channel": channel, "ohms": ohms, "watts": roundi(delivered), "detail": text + " Atenção ao nível: reserva do amplificador acima da referência desta caixa."}
	return {"state": "compatible", "channel": channel, "ohms": ohms, "watts": roundi(delivered), "detail": text + " Conjunto compatível."}


## A mono speaker takes the side of the output that feeds it.
func _pan(device: Device) -> float:
	if device.type != "spkActiveCompact":
		for cable in network.cables:
			if cable.to.device == device:
				return {"L": -1.0, "R": 1.0}.get(cable.from.lane(), 0.0)
	return 0.0


func _update_flow() -> void:
	for device in devices:
		device.live_inputs = {}
		device.active = device.is_running() and device.state.get("signalLevel", 1) > 0 or device.circuit.radio and device.circuit.radio.audible
	var changed := true
	while changed:
		changed = false
		for cable in network.cables:
			var target := cable.to.device
			if target.damaged() or target.live_inputs.has(cable.to) or (target.active and target.type != "preAurenne220"):
				continue
			if not carries_signal(cable) or not Network.input_selected(cable.to):
				continue
			if target.powered or Library.is_passive_load(target.type) or Library.in_group(target.type, "HP_TYPES"):
				target.active = true
				target.live_inputs[cable.to] = true
				changed = true
		for device in devices:
			var receiver := device.paired
			if receiver and Library.in_group(device.type, "BT_TX_TYPES") and device.active and device.powered and receiver.powered and not receiver.active:
				receiver.active = true
				changed = true


static func carries_signal(cable: Cable) -> bool:
	return cable.from.device.powered and is_live(cable.from) and Network.port_open(cable.from)


## The outputs of the Aurenne preamplifier can carry different sources.
static func is_live(output: Port) -> bool:
	var device := output.device
	if device.type != "preAurenne220":
		return device.active
	if device.circuit.radio.audible and (output.node.begins_with("rec") or int(device.state.aurenne220.monitor) == 0):
		return true
	return Network.routed_inputs(output).any(func(input: Port) -> bool: return device.live_inputs.has(input))


# Meters

## RMS and peak of one side of a device, 0 = left.
func level(device: Device, side: int) -> Vector2:
	var result := Vector2.ZERO
	if device.powered:
		for index in 4:
			var id: int = device.circuit.names.get("meters.channels.%d.%d.analyzer" % [side, index], -1)
			if id < 0:
				break
			result = result.max(audio.level(id))
	return result


## An amplifier or a headphone output has reached its limit.
func clipping(device: Device) -> bool:
	if not device.powered or device.damaged():
		return false
	var paths: Array = device.definition.audio.stages.duplicate()
	for circuit: Dictionary in device.definition.audio.circuits:
		paths.append_array(circuit.paths)
	return paths.any(func(path: Dictionary) -> bool:
		return path.shaper != null and audio.level(device.circuit.global_id(int(path.meter))).y > device.peak_limits.get(int(path.shaper), INF) * 0.94)


func channel_rms(amp: Device, channel: String) -> float:
	if amp.powered and not amp.damaged():
		for stage: Dictionary in amp.definition.audio.stages:
			if stage.channel == channel:
				return audio.level(amp.circuit.global_id(int(stage.meter))).x
	return 0.0


func channel_watts(amp: Device, channel: String) -> float:
	return Library.watts(channel_rms(amp, channel), amp.channel_loads[channel])


## Refreshes the power reaching each passive speaker.
func measure() -> void:
	for device in devices:
		if not Library.is_passive_load(device.type):
			continue
		var spec: Dictionary = Library.catalog.passive[device.type]
		var power := 0.0
		for route: Dictionary in device.routes:
			var delivered := Library.watts(channel_rms(route.amp, route.channel), spec.ohms)
			power = power + delivered if Library.in_group(device.type, "PASSIVE_SUB_TYPES") else maxf(power, delivered)
		device.current_watts = power
		device.overloaded = not Library.recommended_power(device.type) and power > spec.watts
