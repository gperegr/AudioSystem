class_name HomeScene
extends RefCounted
## The tidy system behind the start menu. It has a bench of its own, so the saved project is never touched.

const ASIDE := 2400.0

var bench: Bench

var _rig := Rig.new()
var _history := History.new(_rig, ProjectFile.new())


func _init() -> void:
	bench = Bench.new(_rig, _history)
	bench.bare = true
	bench.cables_hidden = true
	bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bench.focus_mode = Control.FOCUS_NONE
	Example.build(_rig, Example.named(Example.SHOWCASE))
	for device in _rig.devices: # Away from the end of the room, where the view would stop.
		device.position.x += ASIDE
		_rig.device_changed.emit(device)


## Everything stands on the floor of the open right-hand side.
func frame(room: Vector2) -> void:
	bench.size = room
	var bounds := _rig.devices[0].rect()
	for device in _rig.devices:
		bounds = bounds.merge(device.rect())
	var area := Rect2(room.x * 0.52, room.y * 0.09, room.x * 0.44, room.y * 0.745)
	var goal := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	bench.move_view(goal, Vector2(area.get_center().x - bounds.get_center().x * goal, area.end.y - bounds.end.y * goal))


func dispose() -> void:
	for device in _rig.devices.duplicate(): # Devices, ports and circuits refer to each other.
		_rig.remove_device(device)
	bench.hide()
	bench.queue_free()
