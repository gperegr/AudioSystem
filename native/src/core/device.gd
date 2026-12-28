class_name Device
extends RefCounted
## State of one piece of equipment. Views read it; Circuit turns it into sound.

var id: String
var type: String
var definition: Dictionary
var position := Vector2.ZERO
var size := Vector2.ZERO
var state: Dictionary = {}
var powered := true
var selected_source := "" ## "A" or "B" on selectors.
var grille_off := false
var paired: Device = null
var track_wanted := -1 ## Track of a Spotify record to begin with.
var ports: Array[Port] = []
var circuit: Circuit
var mechanism: Mechanism ## Only on turntables and tape decks.

# Audio file loaded into a source.
var audio_buffer := 0
var audio_bytes := PackedByteArray()
var media_key := ""
var file_name := ""
var track_title := ""
var tags := {} ## Artist, album and cover written in the file.
var offset := 0.0
var demo_started := -1.0

# Results of the electrical simulation, refreshed by Rig.
var channel_loads := {"L": INF, "R": INF}
var applied_loads := {} ## Audio node -> load its level was last calculated for.
var peak_limits := {} ## Audio node that saturates -> highest peak it lets through.
var routes: Array = [] ## Amplifier channels feeding a passive speaker: [{amp, channel}].
var base_gain := 1.0
var overloaded := false
var current_watts := 0.0
var notes: Array = [] ## [{state, detail}]
var live_inputs := {} ## Inputs that a signal is reaching, on the Aurenne preamplifier.
var phones_in := false ## Headphones plugged into the integrated streamer silence its speakers.
var active := false ## A signal is reaching or leaving the device.


func _init(new_id: String, new_type: String, audio: LabAudio) -> void:
	id = new_id
	type = new_type
	definition = Library.definition(type)
	size = Vector2(definition.size[0], definition.size[1])
	state = definition.initial.duplicate(true)
	selected_source = state.selectedSource if state.get("selectedSource") is String else ""
	grille_off = state.grilleOff
	for key in ["powered", "selectedSource", "grilleOff"]:
		state.erase(key)
	circuit = Circuit.new(self, audio)
	for data: Dictionary in definition.ports:
		ports.append(Port.new(self, data, circuit.global_id))


static func turns(of_type: String) -> bool:
	return of_type.begins_with("adapter")


## Lies the adapter in another direction, in steps of 90 degrees; its connectors follow it.
func turn(angle: float) -> void:
	var quarters := posmod(roundi(angle / 90.0), 4)
	state.adapterRotation = quarters * 90
	definition = Library.definition(type)
	if quarters:
		definition = definition.duplicate(true)
		for i in quarters:
			_turn_definition()
	size = Vector2(definition.size[0], definition.size[1])
	for i in ports.size():
		var place: Array = definition.ports[i].rect
		ports[i].rect = Rect2(place[0], place[1], place[2], place[3])


func _turn_definition() -> void:
	var height: float = definition.size[1]
	definition.size = [height, definition.size[0]]
	for data: Dictionary in definition.ports:
		data.rect = [height - data.rect[1] - data.rect[3], data.rect[0], data.rect[3], data.rect[2]]
	var area: Array = definition.atlas[0]
	definition.origin = [height - definition.origin[1] - area[3] / definition.scale, definition.origin[0]]
	definition.atlas = [[0, 0, area[3], area[2]]]


func rect() -> Rect2:
	return Rect2(position, size)


func name() -> String:
	return Library.display_name(type)


func port(node: String) -> Port:
	for candidate in ports:
		if candidate.node == node:
			return candidate
	return null


func damaged() -> bool:
	return state.get("damage") is Dictionary


## One knob of the Aurenne sets the impedance of whichever phono input is selected.
func _place_of(path: String) -> String:
	return "aurenne220.impedance2" if path == "aurenne220.impedance1" and Radio.band_of(self) == "phono2" else path


## Reads a setting by the same path that the exported controls use, such as "channelGain.L" or "eq.2".
func setting(path: String) -> Variant:
	path = _place_of(path)
	match path:
		"powered": return powered
		"selectedSource": return selected_source
		"grilleOff": return grille_off
	var value: Variant = state
	for key in path.split("."):
		if value is Array:
			value = value[int(key)] if int(key) < value.size() else null
		elif value is Dictionary:
			value = value.get(key)
		else:
			return null
	return value


func store(path: String, value: Variant) -> void:
	path = _place_of(path)
	match path:
		"selectedSource": selected_source = value
		"grilleOff": grille_off = value
		_:
			var keys := path.split(".")
			var target: Variant = state
			for i in keys.size() - 1:
				target = target[int(keys[i])] if target is Array else target[keys[i]]
			if target is Array:
				target[int(keys[-1])] = value
			else:
				target[keys[-1]] = value


func is_source() -> bool:
	return Library.in_group(type, "SOURCE_TYPES")


## Whether an audio file can be played by this device.
func takes_files() -> bool:
	return circuit.radio != null or (is_source() and circuit.test_signal == null and circuit.capture < 0)


func is_running() -> bool:
	return is_source() and powered and not damaged() and state.get("playing", false) == true


## Solid parts used for placement; furniture is only solid where it has boards and legs.
func shapes(at: Vector2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if Library.is_furniture(type) and type != Shelf.TYPE and not definition.parts.is_empty(): # The collection fills its furniture.
		for part: Array in definition.parts:
			result.append(Rect2(at + Vector2(part[0], part[1]), Vector2(part[2], part[3])))
	else:
		result.append(Rect2(at, size))
	return result
