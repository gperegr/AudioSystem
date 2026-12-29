extends SceneTree
## Compares every audio parameter with the browser edition for every recorded control position.
## Usage: godot --headless --path native -s tests/laws.gd -- <export folder of tools/native/export-equipment.cjs>

const IGNORED := ["detune"]


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var checked := 0
	var failures := 0
	for type in DirAccess.get_directories_at(folder):
		var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/cases.json" % [folder, type]))
		var different := {}
		for case: Dictionary in cases:
			var rig := Rig.new()
			var device := rig.add_device(type, Vector2(1000, 1000))
			var state: Dictionary = case.state.duplicate(true)
			device.powered = state.powered
			device.selected_source = state.selectedSource if state.selectedSource is String else ""
			for key in ["powered", "selectedSource", "grilleOff"]:
				state.erase(key)
			device.state.merge(state, true)
			if device.circuit.radio:
				device.circuit.radio.armed = true
			device.circuit.apply()
			rig.refresh()
			for i in device.definition.audio.nodes.size(): # Later nodes belong to interface sounds.
				if device.definition.audio.nodes[i].kind == "oscillator": # The delay of the tape deck drifts by itself.
					continue
				for key: String in case.params[i]:
					if key in IGNORED or case.params[i][key] == null:
						continue
					checked += 1
					var expected: float = case.params[i][key]
					var actual: Variant = rig.audio.get_param(device.circuit.global_id(i), key)
					if actual == null or absf(actual - expected) > 0.0005 * maxf(1.0, absf(expected)):
						failures += 1
						different["%s.%s" % [device.definition.audio.nodes[i].get("names", [i])[0], key]] = [expected, actual]
		if different:
			print(type, " ", different)
	print("%d parameters compared, %d different" % [checked, failures])
	quit(1 if failures else 0)


func _process(_delta: float) -> bool:
	return true
