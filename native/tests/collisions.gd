extends SceneTree
## Drops, drags, removes and brings back every kind of equipment at random, through the pointer, and checks
## that nothing ever goes through anything else, not even while it is in hand. Only when the room has no place
## left does something in hand pass over the rest, in red, and it cannot be put down there.
## godot --headless --path native -s tests/collisions.gd -- [seed]

const ROUNDS := 45

var rig := Rig.new()
var history := History.new(rig, ProjectFile.new())
var bench := Bench.new(rig, history)
var chance := RandomNumberGenerator.new()
var failures := 0
var checks := 0
var refusals := 0 ## Moments in a full room with no place at all for what is in hand.


func _initialize() -> void:
	Look.apply_room("loftIllustrated", "dusk")
	root.size = Vector2i(1440, 900)
	bench.size = Vector2(1440, 900)
	root.add_child(bench)


func _process(_delta: float) -> bool:
	var arguments := OS.get_cmdline_user_args()
	chance.seed = int(arguments[0]) if arguments else 1
	var types: Array = Library.catalog.names.keys().filter(Library.is_ported)
	for i in types.size(): # Every type once, in random order.
		var other := chance.randi_range(i, types.size() - 1)
		var type: String = types[i]
		types[i] = types[other]
		types[other] = type
	for start in range(0, types.size(), ROUNDS):
		for device: Device in rig.devices.duplicate():
			rig.remove_device(device)
		history.clear()
		for type: String in ["furnitureRackTall", "furnitureTable"] + types.slice(start, start + ROUNDS):
			_place(type)
			if chance.randf() < 0.6:
				_drag(rig.devices[chance.randi() % rig.devices.size()])
			if chance.randf() < 0.15: # Something new takes the place of what was removed, which then returns.
				var gone: Device = rig.devices[chance.randi() % rig.devices.size()]
				var at := gone.position
				history.remove([gone])
				_place(types[chance.randi() % types.size()], at)
				history.undo()
				_check("undo")
	_open_overlapped(types)
	print("%d arrangements checked, %d with overlaps, %d times without a free place" % [checks, failures, refusals])
	quit(1 if failures else 0)
	return true


func _anywhere() -> Vector2:
	var area := Placement.bounds()
	return area.position + area.size * Vector2(chance.randf(), sqrt(chance.randf()))


func _place(type: String, at := _anywhere()) -> void:
	bench.hold_new(type, bench.offset + at * bench.zoom, false)
	for i in 3:
		bench._move_held(bench.offset + (at + Vector2(chance.randf_range(-300, 300), chance.randf_range(-300, 300)) * (2 - i)) * bench.zoom)
		_check("holding " + type)
	var stuck := bench._stuck
	var count := rig.devices.size()
	bench._drop()
	if stuck and rig.devices.size() != count:
		failures += 1
		print("FAILED: %s was put down without a free place" % type)
	_check("placing " + type)


func _drag(device: Device) -> void:
	bench.select([device])
	bench._pressed_device = device
	var from := device.position + device.size / 2.0
	var to := _anywhere()
	bench._start_moving(from, Bench.Mode.MOVING)
	for i in 5:
		bench._move_held(bench.offset + from.lerp(to, (i + 1) / 5.0) * bench.zoom)
		_check("dragging " + device.type)
	bench._drop()
	_check("dropping " + device.type)
	if chance.randf() < 0.3:
		history.undo()
		_check("undoing a movement")


## A project of an older edition with everything in one place.
func _open_overlapped(types: Array) -> void:
	var saved := types.slice(0, 40).map(func(type: String) -> Dictionary:
		return {"id": type, "type": type, "x": 3000.0, "y": 1800.0, "settings": {}})
	ProjectFile.new().restore(rig, {"devices": saved, "connections": []})
	_check("opening an overlapped project")


func _check(moment: String) -> void:
	checks += 1
	if bench._stuck and not bench._moving.is_empty() and bench._moving.all(func(device: Device) -> bool: return bench._views[device].blocked):
		refusals += 1
		return
	var solids := []
	for device: Device in bench._views:
		if not Library.is_lamp(device.type):
			for shape in device.shapes(bench._drawn_position(device)):
				solids.append([device, shape.grow(-Placement.CLEARANCE)])
	for i in solids.size():
		for j in range(i + 1, solids.size()):
			if solids[i][0] != solids[j][0] and solids[i][1].intersects(solids[j][1]):
				failures += 1
				if failures <= 12:
					print("FAILED %s: %s goes through %s" % [moment, solids[i][0].type, solids[j][0].type])
				return
