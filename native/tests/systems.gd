extends SceneTree
## Compares complete systems with the browser edition: parameters after cabling, connection rules and sound.
## Usage: godot --headless --path native -s tests/systems.gd -- <folder of tools/native/make-reference.cjs>

const SETTLE_SECONDS := 4 ## Lets parameter ramps and the valve warm-up finish.

var _failures := 0


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/reference.json"))
	for name: String in reference.systems:
		_compare_system(name, reference.systems[name], folder)
	_compare_rules(reference)
	print("systems: ", "%d differences" % _failures if _failures else "all equal")
	quit(1 if _failures else 0)


func _process(_delta: float) -> bool:
	return true


func _fail(text: String) -> void:
	_failures += 1
	print("  ", text)


func _compare_system(name: String, system: Dictionary, folder: String) -> void:
	var rig := Rig.new()
	for i in system.devices.size():
		var entry: Array = system.devices[i]
		var device := rig.add_device(entry[0], Vector2(1000 * i + 300, 300))
		if entry.size() > 1:
			device.state.merge(entry[1], true)
			device.circuit.apply()
	for cable: Array in system.cables:
		if rig.connect_ports(rig.devices[cable[0]].port(cable[1]), rig.devices[cable[2]].port(cable[3])) == null:
			_fail("%s: cable refused %s" % [name, cable])
	for i in rig.devices.size():
		var device := rig.devices[i]
		var expected: Dictionary = system.described[i]
		for channel: String in expected.loads:
			var ohms: float = device.channel_loads[channel]
			var known: Variant = expected.loads[channel]
			if (known == null) != is_inf(ohms) or (known != null and absf(ohms - known) > 0.001):
				_fail("%s: %s load %s is %s, expected %s" % [name, device.type, channel, ohms, known])
		var notes: Array = device.notes.map(func(note: Dictionary) -> String: return note.detail)
		if notes != expected.notes:
			_fail("%s: %s notes\n    %s\n    %s" % [name, device.type, notes, expected.notes])
		for index in device.definition.audio.nodes.size():
			for key: String in expected.params[index]:
				var actual: Variant = rig.audio.get_param(device.circuit.global_id(index), key)
				var value: float = expected.params[index][key]
				if key != "detune" and (actual == null or absf(actual - value) > 0.0005 * maxf(1.0, absf(value))):
					_fail("%s: %s %s.%s is %s, expected %s" % [name, device.type, device.definition.audio.nodes[index].get("names", [index])[0], key, actual, value])
	var source := rig.devices[0]
	rig.load_file(source, FileAccess.get_file_as_bytes(folder + "/signal.wav"), "signal.wav")
	for channel: String in ["L", "R"]: # The reference starts with the source already open.
		rig.audio.set_param(source.circuit.names["nodes.gen" + channel], "gain", 1.0)
	rig.audio.render(48000 * SETTLE_SECONDS)
	rig.set_playing(source, true)
	var wanted := FileAccess.get_file_as_bytes("%s/%s.f32" % [folder, name]).to_float32_array()
	var heard := rig.audio.render(wanted.size() / 2)
	if OS.has_environment("DUMP"):
		FileAccess.open(OS.get_environment("DUMP") + "/" + name + ".f32", FileAccess.WRITE).store_buffer(heard.to_byte_array())
	var error := 0.0
	var energy := 0.0
	var peak := 0.0
	for i in wanted.size():
		error += pow(heard[i] - wanted[i], 2.0)
		energy += pow(wanted[i], 2.0)
		peak = maxf(peak, absf(heard[i] - wanted[i]))
	var decibels := 10.0 * log(maxf(error, 1e-20) / maxf(energy, 1e-20)) / log(10.0)
	print("%-12s level %.4f, difference %.1f dB, largest %.5f" % [name, sqrt(energy / wanted.size()), decibels, peak])
	if energy <= 0.0 or decibels > -50.0:
		_fail(name + ": the sound differs")


func _compare_rules(reference: Dictionary) -> void:
	var rig := Rig.new()
	var devices := {}
	for type: String in reference.types:
		devices[type] = rig.add_device(type, Vector2(300, 300))
	for feed: Array in reference.linked:
		if rig.connect_ports(devices[feed[0]].port(feed[1]), devices[feed[2]].port(feed[3])) == null:
			_fail("feed refused: %s" % [feed])
	var different := 0
	for pair: Array in reference.pairs:
		var verdict := rig.check(devices[pair[0]].port(pair[1]), devices[pair[2]].port(pair[3]))
		if verdict.compatible != pair[4] or verdict.reason != pair[5] or (verdict.damage != null) != pair[6]:
			different += 1
			if different <= 8:
				_fail("%s\n    %s | %s | %s" % [pair, verdict.compatible, verdict.reason, verdict.damage != null])
	_failures += maxi(0, different - 8)
	print("%d connections compared, %d different" % [reference.pairs.size(), different])
