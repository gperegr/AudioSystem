class_name History
extends RefCounted
## Undo and redo of movements and removals, as in the browser edition.

signal changed

const LIMIT := 100

var undone: Array[Dictionary] = []
var done: Array[Dictionary] = []
var _rig: Rig
var _project: ProjectFile


func _init(rig: Rig, project: ProjectFile) -> void:
	_rig = rig
	_project = project


func clear() -> void:
	done.clear()
	undone.clear()
	changed.emit()


func _record(entry: Dictionary) -> void:
	done.append(entry)
	if done.size() > LIMIT:
		done.pop_front()
	undone.clear()
	changed.emit()


func moved(devices: Array, before: Array, after: Array) -> void:
	if before != after:
		_record({"kind": "move", "ids": devices.map(func(device: Device) -> String: return device.id), "before": before, "after": after})


func remove(devices: Array) -> void:
	if devices.is_empty():
		return
	var entry := {"kind": "remove", "devices": [], "cables": [], "media": {}, "records": {}}
	for device: Device in devices:
		entry.devices.append(ProjectFile.describe_device(_rig, device).duplicate(true))
		var record := _rig.records.on_platter(device)
		if record:
			entry.records[device.id] = record.uri
		if device.audio_buffer:
			entry.media[device.media_key] = device.audio_bytes
	for cable in _rig.network.cables:
		if cable.from.device in devices or cable.to.device in devices:
			entry.cables.append(ProjectFile.describe_cable(cable))
	_record(entry)
	_delete(entry)


## A sleeve or record put away. "place" is where it was when it was picked up.
func put_away(item: Records.Item, place: Dictionary) -> void:
	_record({"kind": "record", "disc": item.is_disc, "record": place})
	_rig.records.remove(item)


func undo() -> void:
	_replay(done, undone, false)


func redo() -> void:
	_replay(undone, done, true)


func label(stack: Array[Dictionary]) -> String:
	return "última ação" if stack.is_empty() else {"move": "movimento", "remove": "remoção de equipamento", "record": "remoção de álbum ou disco"}[stack[-1].kind]


func _replay(from: Array[Dictionary], to: Array[Dictionary], forward: bool) -> void:
	if from.is_empty():
		return
	var entry: Dictionary = from.pop_back()
	if entry.kind == "move":
		for i in entry.ids.size():
			var device := _rig.find(entry.ids[i])
			if device:
				device.position = entry.after[i] if forward else entry.before[i]
				_rig.device_changed.emit(device)
		_separate(entry.ids)
		_rig.edited.emit()
	elif entry.kind == "record":
		if forward:
			var item := _rig.records.find(entry.record.uri, entry.disc)
			if item:
				_rig.records.remove(item)
		else:
			_rig.records.restore(entry.record, entry.disc)
			_rig.edited.emit()
	elif forward:
		_delete(entry)
	else:
		_project.media.merge(entry.media, true)
		for saved: Dictionary in entry.devices:
			if _rig.find(saved.id) == null:
				_project.restore_device(_rig, _json(saved))
		for saved: Dictionary in entry.cables:
			if _rig.find(saved.from) and _rig.find(saved.to):
				_project.restore_cable(_rig, _json(saved))
		ProjectFile.restore_pairs(_rig, entry.devices)
		for id: String in entry.records:
			var record := _rig.records.find(entry.records[id], true)
			if record and record.platter == null and _rig.find(id):
				_rig.records.place(record, _rig.find(id), true)
		_separate(entry.devices.map(func(saved: Dictionary) -> String: return saved.id))
	to.append(entry)
	changed.emit()


## Something new may stand where these devices were.
func _separate(ids: Array) -> void:
	var devices := ids.map(_rig.find).filter(func(device: Device) -> bool: return device != null)
	var positions := devices.map(func(device: Device) -> Vector2: return device.position)
	var free := Placement.settle(_rig.devices, devices, positions)
	if free.is_empty(): # Too crowded for the whole group: smaller things give way.
		Placement.separate(_rig.devices).map(_rig.device_changed.emit)
		return
	if free == positions:
		return
	for i in devices.size():
		devices[i].position = free[i]
		_rig.device_changed.emit(devices[i])


## Same value types as a project read from disk.
static func _json(value: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(value))


func _delete(entry: Dictionary) -> void:
	for saved: Dictionary in entry.devices:
		var device := _rig.find(saved.id)
		if device:
			_rig.remove_device(device)
