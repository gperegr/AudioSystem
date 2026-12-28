class_name ProjectFile
extends RefCounted
## Reads and writes the ".audiolab" projects of the browser edition.
## Equipment that this app cannot show yet is carried along untouched, with its cables.

const FORMAT := "audio-system-project"
const VERSION := 2
const MAX_BYTES := 400 * 1024 * 1024
const RETIRED := ["lightPoint", "acousticHorizontal", "acousticVertical"]
const DEFAULT_UI := {"canvasGrid": "dots", "canvasTheme": "scene", "canvasBackdrop": "loftIllustrated", "canvasTime": "dusk", "hideCables": false, "soundVolume": 0.5, "equipmentSoundVolume": 0.5}

var error := ""
var warnings: Array[String] = []
var media := {} ## mediaKey -> PackedByteArray of the opened project.
var ui := DEFAULT_UI.duplicate()
var view := {}
var carried := {"devices": [], "connections": []}


# Writing

static func describe_device(rig: Rig, device: Device) -> Dictionary:
	var settings := device.state.duplicate(true)
	settings.playing = false
	return {
		"id": device.id, "type": device.type, "x": device.position.x, "y": device.position.y, "settings": settings,
		"powered": device.powered, "selectedSource": device.selected_source if device.selected_source != "" else null,
		"grilleOff": device.grille_off, "pairedId": device.paired.id if device.paired else null,
		"mediaKey": device.media_key if device.audio_buffer else null, "fileName": device.file_name, "trackTitle": device.track_title,
		"position": rig.position_of(device),
	}


static func describe_cable(cable: Cable) -> Dictionary:
	return {
		"from": cable.from.device.id, "out": cable.from.node, "to": cable.to.device.id, "input": cable.to.node,
		"label": cable.label, "color": cable.color if cable.color != "" else null, "hidden": cable.hidden, "slack": cable.slack,
	}


func capture(rig: Rig) -> Dictionary:
	var world := Placement.world_size()
	var saved_ui := ui.duplicate(true)
	saved_ui.environment = rig.room.duplicate()
	return {
		"format": FORMAT, "version": VERSION,
		"devices": rig.devices.map(func(device: Device) -> Dictionary: return describe_device(rig, device)) + carried.devices,
		"connections": rig.network.cables.map(describe_cable) + carried.connections,
		"vinyls": rig.records.capture(true), "albums": rig.records.capture(false),
		"view": view, "world": {"width": world.x, "height": world.y}, "ui": saved_ui,
	}


## Audio files used by the project, by key.
func collect_media(rig: Rig) -> Dictionary:
	var result := {}
	for device: Dictionary in carried.devices:
		if media.has(device.get("mediaKey")):
			result[device.mediaKey] = media[device.mediaKey]
	for device in rig.devices:
		if device.audio_buffer:
			result[device.media_key] = device.audio_bytes
	return result


func save(rig: Rig, path: String) -> bool:
	var data := capture(rig)
	data.embeddedAudio = {}
	var files := collect_media(rig)
	for key: String in files:
		data.embeddedAudio[key] = "data:application/octet-stream;base64," + Marshalls.raw_to_base64(files[key])
	return _write(path, JSON.stringify(data).to_utf8_buffer())


## Replaces a file only after the new contents are completely written.
static func _write(path: String, bytes: PackedByteArray) -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.close()
	if file.get_error() != OK or FileAccess.get_size(temporary) != bytes.size():
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)) == OK


## Working copy kept between sessions; audio files are stored once each.
func autosave(rig: Rig, folder := "user://current") -> bool:
	DirAccess.make_dir_recursive_absolute(folder + "/audio")
	var files := collect_media(rig)
	for key: String in files:
		var path := "%s/audio/%s" % [folder, key.md5_text()]
		if not FileAccess.file_exists(path) and not _write(path, files[key]):
			return false
	if not _write(folder + "/project.json", JSON.stringify(capture(rig)).to_utf8_buffer()):
		return false
	var used := files.keys().map(func(key: String) -> String: return key.md5_text())
	for name in DirAccess.get_files_at(folder + "/audio"):
		if name not in used:
			DirAccess.remove_absolute("%s/audio/%s" % [folder, name])
	return true


# Reading

## Checks a project completely before anything on the bench is touched.
func parse(text: String, read_media := Callable()) -> Dictionary:
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary or data.get("format") != FORMAT:
		return _fail("Arquivo de projeto inválido.")
	var version: Variant = data.get("version")
	if not version is float or version < 1 or version != floorf(version):
		return _fail("Versão do projeto desconhecida.")
	if version > VERSION:
		return _fail("Este projeto foi salvo por uma versão mais nova do Audio Lab.")
	if not data.get("devices") is Array or not data.get("connections") is Array:
		return _fail("Arquivo de projeto inválido ou versão incompatível.")
	if data.devices.size() > 500 or data.connections.size() > 4000:
		return _fail("O projeto excede a quantidade de equipamentos ou cabos suportada.")
	var ids := {}
	for device: Variant in data.devices:
		if not device is Dictionary or not device.get("id") is String or ids.has(device.id) or not device.get("type") is String:
			return _fail("O projeto contém um equipamento inválido.")
		if device.type.begins_with("audioInterface") and not Library.exists(device.type):
			device.type = "audioInterface1"
		if device.type in ["furnitureRecordOne", "furnitureRecordThree"]:
			device.type = "furnitureRack"
		for axis in ["x", "y"]:
			if not device.get(axis) is float or device[axis] < 0.0 or device[axis] > 20000.0:
				return _fail("O projeto contém um equipamento inválido.")
		if (not Library.exists(device.type) and device.type not in RETIRED) or not device.get("settings") is Dictionary:
			return _fail("O projeto contém um equipamento inválido.")
		if device.get("mediaKey") != null and not device.mediaKey is String:
			return _fail("Referência de áudio inválida.")
		ids[device.id] = true
	for cable: Variant in data.connections:
		if not cable is Dictionary or not ids.has(cable.get("from")) or not ids.has(cable.get("to")) or not cable.get("out") is String or not cable.get("input") is String:
			return _fail("O projeto contém uma conexão inválida.")
	media = {}
	var embedded: Variant = data.get("embeddedAudio")
	if embedded is Dictionary:
		for key: String in embedded:
			var content: Variant = embedded[key]
			if not content is String or not content.begins_with("data:") or not content.contains(";base64,"):
				return _fail("Áudio incorporado inválido.")
			media[key] = Marshalls.base64_to_raw(content.get_slice(";base64,", 1))
	if read_media.is_valid():
		for device: Dictionary in data.devices:
			if device.get("mediaKey") is String:
				media[device.mediaKey] = read_media.call(device.mediaKey)
	return data


func _fail(message: String) -> Dictionary:
	error = message
	return {}


## Replaces the whole bench with a parsed project.
func restore(rig: Rig, data: Dictionary) -> void:
	warnings = []
	for device in rig.devices.duplicate():
		rig.remove_device(device)
	rig.records.clear()
	carried = {"devices": [], "connections": []}
	view = data.view if data.get("view") is Dictionary else {}
	ui = DEFAULT_UI.duplicate()
	if data.get("ui") is Dictionary:
		ui.merge(data.ui, true)
	if ui.get("environment") is Dictionary:
		var environment: Dictionary = ui.environment
		rig.room.preset = environment.preset if Library.catalog.rooms.has(environment.get("preset")) else "small"
		rig.room.intensity = clampf(environment.intensity, 0.0, 10.0) if environment.get("intensity") is float else 5.0
		rig.apply_master()
	var world_height: float = data.world.height if data.get("world") is Dictionary and data.world.get("height") is float else Placement.world_size().y
	for saved: Dictionary in data.devices:
		if saved.type in RETIRED:
			continue
		if Library.is_ported(saved.type):
			restore_device(rig, saved, world_height)
		else:
			carried.devices.append(saved)
	for device in Placement.separate(rig.devices):
		rig.device_changed.emit(device)
	for saved: Dictionary in data.connections:
		restore_cable(rig, saved)
	restore_pairs(rig, data.devices)
	for record: Variant in _list(data, "vinyls").slice(0, Records.LIMIT):
		rig.records.restore(record, true)
	for record: Variant in _list(data, "albums").slice(0, Records.LIMIT):
		rig.records.restore(record, false)


static func _list(data: Dictionary, key: String) -> Array:
	return data[key] if data.get(key) is Array else []


func restore_device(rig: Rig, saved: Dictionary, world_height := 0.0) -> Device:
	var device := rig.add_device(saved.type, Vector2.ZERO, saved.id)
	var area := Placement.area_for(device)
	var at := Vector2(saved.x, saved.y)
	if world_height and absf(at.y + device.size.y - (world_height - 196.0)) < 1.0: # Floor line of older projects.
		at.y = area.end.y - device.size.y
	device.position = at.clamp(area.position, area.end - device.size)
	var settings: Dictionary = saved.settings.duplicate(true)
	var damage: Variant = settings.get("damage")
	if not (damage is Dictionary and damage.get("kind") in ["speaker-level-overload", "speaker-thermal-overload"]):
		settings.erase("damage")
	for key: String in ["ratedWatts", "ratedOhms", "minOhms", "speakerWatts", "speakerOhms"]:
		settings.erase(key) # Fixed by the model.
	device.state.merge(settings, true)
	device.state.playing = false
	if device.type in Radio.RECEIVERS:
		device.state.receiverInput = "line1" if device.state.get("receiverInput") == "fm" else device.state.get("receiverInput")
	if Device.turns(device.type):
		device.turn(device.state.get("adapterRotation", 0))
		rig.device_turned.emit(device)
	device.selected_source = "B" if saved.get("selectedSource") == "B" else "A" if Library.is_switch(device.type) else ""
	device.grille_off = saved.get("grilleOff") == true
	device.track_title = saved.trackTitle if saved.get("trackTitle") is String else ""
	device.file_name = saved.fileName if saved.get("fileName") is String else ""
	device.offset = maxf(0.0, saved.position) if saved.get("position") is float else 0.0
	if saved.get("mediaKey") is String and (device.is_source() or device.circuit.radio):
		var offset := device.offset
		var bytes: Variant = media.get(saved.mediaKey)
		if bytes is PackedByteArray and rig.load_file(device, bytes, device.file_name, saved.mediaKey, device.track_title):
			device.offset = minf(offset, rig.duration_of(device))
		else:
			device.offset = 0.0
			warnings.append(device.file_name if device.file_name != "" else device.name())
	device.powered = saved.get("powered") != false and not device.damaged()
	device.circuit.apply()
	rig.device_changed.emit(device)
	return device


func restore_cable(rig: Rig, saved: Dictionary) -> Cable:
	var from := rig.find(saved.from)
	var to := rig.find(saved.to)
	if from == null or to == null:
		carried.connections.append(saved) # Belongs to equipment that is not shown.
		return null
	var output := from.port(saved.out)
	var input := to.port(saved.input)
	if output == null or input == null or not rig.network.is_free(output) or not rig.network.is_free(input) or not rig.check(output, input).compatible:
		warnings.append("conexão incompatível")
		return null
	var cable := rig.connect_ports(output, input)
	cable.label = saved.label.left(60) if saved.get("label") is String else ""
	cable.color = saved.color if saved.get("color") is String and saved.color.length() == 7 and saved.color.is_valid_html_color() else ""
	cable.hidden = saved.get("hidden") == true
	cable.slack = clampf(roundf(saved.slack), 0.0, 10.0) if saved.get("slack") is float else 5.0
	return cable


static func restore_pairs(rig: Rig, saved_devices: Array) -> void:
	for saved: Dictionary in saved_devices:
		if saved.get("pairedId") is String:
			var device := rig.find(saved.id)
			if device and device.paired == null:
				rig.pair(device, rig.find(saved.pairedId))


func open(rig: Rig, path: String) -> bool:
	if FileAccess.get_size(path) > MAX_BYTES:
		error = "Arquivo de projeto muito grande."
		return false
	var data := parse(FileAccess.get_file_as_string(path))
	if data.is_empty():
		return false
	restore(rig, data)
	return true


func open_autosave(rig: Rig, folder := "user://current") -> bool:
	if not FileAccess.file_exists(folder + "/project.json"):
		return false
	var data := parse(FileAccess.get_file_as_string(folder + "/project.json"), func(key: String) -> PackedByteArray:
		return FileAccess.get_file_as_bytes("%s/audio/%s" % [folder, key.md5_text()]))
	if data.is_empty():
		return false
	restore(rig, data)
	return true
