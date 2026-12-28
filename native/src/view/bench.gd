class_name Bench
extends Control
## The room where equipment is placed and wired: drawing, camera and every pointer gesture.
## Rules live in Rig and Placement; this file only turns gestures into calls.

signal selection_changed
signal view_changed
signal reviewed(from: Port, to: Port, verdict: Compatibility.Verdict) ## A connection needs confirmation.
signal message(text: String)
signal dropped_outside(devices: Array) ## Released over the catalogue: discard.
signal placement_ended
signal discarded_at(place: Vector2) ## In the window.
signal put_away(item: Records.Item, place: Dictionary) ## A sleeve or record goes back to the collection.
signal sounded(kind: String) ## A name of InterfaceSounds.
signal humming(on: bool) ## The plug of a cable is in hand.
signal carrying(item: Records.Item) ## One is in hand, or none.
signal moving(count: int, dragging: bool) ## Equipment in hand, or none.
signal fine_wanted(device: Device, control: Dictionary) ## A knob was held still.

## Order in which equipment is lined up.
const ORDER := ["turntable", "turntableVintage", "turntableLinear", "cdPlayer", "streamer", "btReceiverA", "btTransmitterPro", "receiver", "eqStudio", "eqVintage", "mixer", "mixerVintage",
	"crossover", "crossoverVintage", "rcaSwitch", "speakerSwitch", "speakerSwitchVintage", "headphoneAmp", "headphoneAmp4", "powerAmp", "spkPassiveWood", "spkPassiveCarbon", "spkPassiveGridBlack",
	"spkPassiveGridOrange", "spkActiveMonitor", "spkActiveBookshelf", "subwoofer", "subwooferCube", "subwooferPro", "subwooferPassive", "subwooferPassiveVintage", "headphone", "hpStudio", "hpClassic"]

enum Mode { IDLE, PANNING, PRESSED, MOVING, HOLDING, PORT_PRESSED, PATCHING, TURNING, SEEKING, BROWSING, CARRYING, SELECTING }

const MIN_ZOOM := 0.175
const MAX_ZOOM := 2.5
const HOLD := 0.48 ## Seconds that open the fine adjustment of a knob.
const DRAG_START := 4.0
const PORT_REACH := 36.0
const KNOB_TRAVEL := 150.0
const SHADE_REACH := 160.0 ## Farther equipment leaves no shadow on a neighbour.

var rig: Rig
var history: History
var zoom := 0.175
var offset := Vector2.ZERO
var right_angles := false: set = set_right_angles ## Cables in horizontal and vertical segments.
var bare := false: ## Without the grid, behind the start menu.
	set(value):
		bare = value
		_dots.visible = not value
var hints := true ## Names and values shown under a resting pointer.
var cables_hidden := false: set = set_cables_hidden
var grid := "dots": set = set_grid
var selected: Array[Device] = []
var selected_cable: Cable = null
var outside := Callable() ## Tells whether a global position is over the catalogue.

var _mode := Mode.IDLE
var air := Atmosphere.new()
var _dots := Node2D.new()
var _world := Node2D.new()
var _feet := FeetView.new()
var _ground_layer := Node2D.new()
var _device_layer := Node2D.new()
var _cable_layer := Node2D.new()
var _record_layer := Node2D.new()
var _overlay := Node2D.new()
var _views := {} ## Device -> DeviceView
var _grounds := {} ## Device -> GroundView
var _stood := {} ## Where everything was when the shadows between equipment were last sent.
var _cable_views := {} ## Cable -> CableView
var _record_views := {} ## Records.Item -> RecordView
var _press := Vector2.ZERO
var _pointer := Vector2.ZERO
var _press_offset := Vector2.ZERO
var _pressed_device: Device
var _pressed_control := {}
var _was_selected := false
var _moving: Array[Device] = []
var _before: Array = []
var _stuck := false ## There is no free place for what is in hand.
var _grab := Vector2.ZERO ## Pointer in the world when the movement began.
var _guest: Device = null ## New device from the catalogue, not yet part of the system.
var _patch_from: Port
var _patch_view: CableView
var _patch_target: Port
var _patch_verdicts := {} ## Port -> Verdict
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO
var _turn_value := 0.0
var _turn_anchor := Vector2.ZERO
var _turn_fine := false
var _held_still := -1.0 ## Seconds since a knob was pressed, or -1 once it has moved.
var _touched_device: Device ## Its last knob answers to the arrow keys.
var _touched_control := {}
var _hover_cable: Cable
var _shelf: CoverflowView ## Being browsed.
var _shelf_part := {}
var _shelf_from := 0.0
var _browsed := false
var _panned := 0.0
var _item: Records.Item ## Sleeve or record in hand.
var _item_place := {} ## Where it was before.
var _item_grab := Vector2.ZERO
var _opened_lid: Device ## Opened by the record over it.
var _flight: Tween
var _wall_shift := Vector2.ZERO ## Wall lamps move with the wall, not with the bench.
var _plain := [] ## Colours of a flat background; empty in a room.
var _picture := Rect2() ## The room picture in world coordinates.


func _init(new_rig: Rig, new_history: History) -> void:
	rig = new_rig
	history = new_history
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_child(air.scenery)
	add_child(air.beams)
	add_child(_world)
	for layer: Node2D in [_dots, _ground_layer, _feet, _device_layer, _record_layer, _cable_layer, _overlay]:
		_world.add_child(layer)
	add_child(air.near_beams)
	# Furniture is at 0, the sides of the equipment at 1 and its fronts at 2.
	_feet.z_index = 1
	_feet.stepped.connect(sounded.emit.bind("feet"))
	_record_layer.z_index = 3
	_cable_layer.z_index = 4
	_overlay.z_index = 5
	air.near_beams.z_index = 5
	_dots.draw.connect(_draw_grid)
	_overlay.draw.connect(_draw_overlay)
	rig.device_added.connect(_on_device_added)
	rig.device_removed.connect(_on_device_removed)
	rig.device_changed.connect(_on_device_changed)
	rig.device_turned.connect(_on_device_turned)
	rig.cable_added.connect(_on_cable_added)
	rig.cable_removed.connect(_on_cable_removed)
	rig.flow_changed.connect(_on_flow_changed)
	rig.records.changed.connect(_on_records_changed)
	resized.connect(func() -> void: move_view(zoom, offset))


# Room and camera

func set_scene(backdrop: String, time: String, theme_name := "scene") -> void:
	air.set_scene(backdrop, time)
	_plain = Look.PLAIN.get(theme_name, [])
	air.plain = not _plain.is_empty()
	queue_redraw()
	_dots.queue_redraw()
	for view: DeviceView in _views.values():
		view.refresh()
	for view: CableView in _cable_views.values():
		view.restyle()


func _draw() -> void:
	if not _plain.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), _plain[0])


func set_grid(value: String) -> void:
	grid = value
	_dots.queue_redraw()


func set_cables_hidden(value: bool) -> void:
	cables_hidden = value
	if value and selected_cable:
		select_cable(null)
	_restyle_cables()
	_overlay.queue_redraw()


func set_right_angles(value: bool) -> void:
	if value != right_angles:
		right_angles = value
		_reshape_cables()


func to_world(at: Vector2) -> Vector2:
	return (at - offset) / zoom


func _clamp_zoom(value: float) -> float:
	var world := Placement.world_size()
	return clampf(value, maxf(MIN_ZOOM, maxf(size.x / world.x, size.y / world.y)), MAX_ZOOM)


func move_view(new_zoom: float, new_offset: Vector2) -> void:
	if size.x <= 0.0:
		return
	var world := Placement.world_size()
	zoom = _clamp_zoom(new_zoom)
	offset = new_offset.clamp((size - world * zoom).min(Vector2.ZERO), Vector2.ZERO)
	_world.transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, offset)
	_place_room()
	_dots.queue_redraw()
	for view: DeviceView in _views.values():
		var scale := clampf(snappedf(zoom * get_tree().root.content_scale_factor * 2.0, 0.5), 1.0, 5.0) if is_inside_tree() else 2.0
		if view.text_scale != scale:
			view.text_scale = scale
	view_changed.emit()


## The wall is far behind the equipment, so it moves less than the bench across the whole room.
func _place_room() -> void:
	var world := Placement.world_size()
	var seen := Rect2(-offset / zoom, size / zoom)
	var from_center := seen.get_center() - world / 2.0
	var far := Vector2(clampf(from_center.x * 0.115, -520, 520), clampf(from_center.y * 0.06, -90, 90)) * air.depth
	var far_scale := clampf(1.0 - (zoom - 1.0) * 0.08, 0.9, 1.08)
	seen = seen.grow(3.0 / zoom)
	var cover := maxf(1.0, maxf(seen.size.x / (world.x * 1.12 * far_scale), seen.size.y / (world.y * 1.12 * far_scale)))
	var area := world * 1.12 * far_scale * cover
	var shift := (550.0 - Atmosphere.HORIZON) * world.y * 1.12 / 720.0 * far_scale + 260.0
	var at := Vector2(world.x / 2.0 - area.x / 2.0 + far.x, world.y - area.y + far.y + shift)
	at.x += minf(seen.position.x - at.x, maxf(0.0, seen.end.x - at.x - area.x))
	at.y += minf(seen.position.y - at.y, maxf(0.0, seen.end.y - at.y - area.y))
	_picture = Rect2(at, area)
	_wall_shift = far
	for layer: ColorRect in [air.scenery, air.beams, air.near_beams]:
		layer.position = offset + at * zoom
		layer.size = area * zoom
	for device: Device in _views:
		if Library.is_wall_lamp(device.type) and device not in _moving:
			_put(device, device.position)
	_arrange_lights()


func _arrange_lights() -> void:
	var lamps := []
	for device: Device in _views:
		if Library.is_lamp(device.type):
			lamps.append([device.type, _views[device].position])
		elif BenchScene.lamp_of(device) != Vector2.INF:
			lamps.append([BenchScene.LAMP, _views[device].position + BenchScene.lamp_of(device)])
	air.arrange(_picture, lamps)


## Moves the drawing of a device without changing the system.
func _put(device: Device, at: Vector2) -> void:
	_grounds[device].position = at
	_views[device].position = at + (_wall_shift if Library.is_wall_lamp(device.type) else Vector2.ZERO)
	if Library.is_lamp(device.type) or BenchScene.made_for(device.type):
		_arrange_lights()
	else:
		air.changed = true


func _drawn_position(device: Device) -> Vector2:
	return _views[device].position - (_wall_shift if Library.is_wall_lamp(device.type) else Vector2.ZERO)


func opening_view() -> void:
	var least := _clamp_zoom(MIN_ZOOM)
	move_view(least, (size - Placement.world_size() * least) / 2.0)


func zoom_at(new_zoom: float, at: Vector2) -> void:
	_stop_flight()
	var fixed := to_world(at)
	new_zoom = _clamp_zoom(new_zoom)
	move_view(new_zoom, at - fixed * new_zoom)


func fit() -> void:
	var devices := selected if not selected.is_empty() else rig.devices
	if devices.is_empty():
		var least := _clamp_zoom(MIN_ZOOM)
		_fly(least, (size - Placement.world_size() * least) / 2.0)
		return
	var bounds := devices[0].rect()
	for device in devices:
		bounds = bounds.merge(device.rect())
	var goal := _clamp_zoom(minf((size.x - 96.0) / maxf(1.0, bounds.size.x), (size.y - 96.0) / maxf(1.0, bounds.size.y)))
	_fly(goal, size / 2.0 - bounds.get_center() * goal)


func _fly(new_zoom: float, new_offset: Vector2) -> void:
	_stop_flight()
	var from_zoom := zoom
	var from := offset
	_flight = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_flight.tween_method(func(progress: float) -> void: move_view(lerpf(from_zoom, new_zoom, progress), from.lerp(new_offset, progress)), 0.0, 1.0, 0.28)


func _stop_flight() -> void:
	if _flight:
		_flight.kill()


func _draw_grid() -> void:
	if grid == "hidden" or size.x <= 0.0:
		return
	var step := Library.GRID
	while step * zoom < 9.0: # Keep the dots apart when seen from afar.
		step *= 2.0
	var seen := Rect2(-offset / zoom, size / zoom)
	var first := (seen.position / step).floor() * step
	var tint := Color(0.863, 0.906, 0.875, (0.3 if grid == "dots" else 0.16) * (1.0 - 0.5 * air.now.night)) if _plain.is_empty() else Color(_plain[1], 1.0 if grid == "dots" else 0.6)
	if grid == "lines":
		var x := first.x
		while x < seen.end.x:
			_dots.draw_line(Vector2(x, seen.position.y), Vector2(x, seen.end.y), tint, 1.0 / zoom)
			x += step
		var y := first.y
		while y < seen.end.y:
			_dots.draw_line(Vector2(seen.position.x, y), Vector2(seen.end.x, y), tint, 1.0 / zoom)
			y += step
		return
	var side := maxf(1.4, 1.4 / zoom)
	var lines := PackedVector2Array()
	var row := first.y
	while row < seen.end.y:
		var column := first.x
		while column < seen.end.x:
			lines.append(Vector2(column, row))
			lines.append(Vector2(column + side, row))
			column += step
		row += step
	if not lines.is_empty():
		_dots.draw_multiline(lines, tint, side)


# Views of the system

func _on_device_added(device: Device) -> void:
	_views[device] = _make_view(device)
	_put(device, device.position)
	_order_devices()


func _make_view(device: Device) -> DeviceView:
	var view := DeviceView.new(device, rig)
	_device_layer.add_child(view)
	_grounds[device] = GroundView.new(device)
	_ground_layer.add_child(_grounds[device])
	return view


## Its picture and shadow are made again.
func _on_device_turned(device: Device) -> void:
	if not _views.has(device):
		return
	_views[device].queue_free()
	_grounds[device].queue_free()
	_views[device] = _make_view(device)
	_views[device].set_selected(device in selected)
	_put(device, device.position)
	_order_devices()


## Wall lamps, furniture, equipment, whatever is in hand and hanging lamps, from back to front.
func _order_devices() -> void:
	var views := _device_layer.get_children()
	var rank := func(view: DeviceView) -> int:
		var device := view.device
		return 0 if Library.is_wall_lamp(device.type) else 4 if device.type == "pendantLamp" else 1 if Library.is_furniture(device.type) else 3 if device in _moving else 2
	var order := {}
	for view: DeviceView in views:
		order[view] = rank.call(view) * 10000 + view.get_index()
	views.sort_custom(func(a: DeviceView, b: DeviceView) -> bool: return order[a] < order[b])
	for i in views.size():
		_device_layer.move_child(views[i], i)
		views[i].z_index = 0 if rank.call(views[i]) < 2 else 3 if views[i].device in _moving else 2


func _on_device_removed(device: Device) -> void:
	_views[device].queue_free()
	_views.erase(device)
	_grounds[device].queue_free()
	_grounds.erase(device)
	_arrange_lights()
	if device in _moving:
		_moving.clear()
		_mode = Mode.IDLE
	if device in selected:
		selected.erase(device)
		selection_changed.emit()


func _on_device_changed(device: Device) -> void:
	if device in _views:
		_views[device].refresh()
		if device not in _moving:
			_put(device, device.position)
	_reshape_cables()


func _on_cable_added(cable: Cable) -> void:
	var view := CableView.new(cable.from.type, cable)
	_cable_layer.add_child(view)
	_cable_views[cable] = view
	_reshape_cables()


func _on_cable_removed(cable: Cable) -> void:
	_cable_views[cable].queue_free()
	_cable_views.erase(cable)
	if cable == _hover_cable:
		_hover_cable = null
	if cable == selected_cable:
		select_cable(null)
	_reshape_cables()


func _on_flow_changed() -> void:
	for device: Device in _views:
		_views[device].refresh()
	_restyle_cables()


func _on_records_changed() -> void:
	var items := rig.records.items
	for item: Records.Item in _record_views.keys():
		if item not in items:
			_record_views[item].queue_free()
			_record_views.erase(item)
	for i in items.size():
		if not _record_views.has(items[i]):
			_record_views[items[i]] = RecordView.new(items[i], rig.records)
			_record_layer.add_child(_record_views[items[i]])
			air.changed = true
		var view: RecordView = _record_views[items[i]]
		if items[i] != _item and items[i].platter == null:
			view.position = items[i].position
		view.refresh()
	for view: RecordView in _record_views.values(): # Records lie over sleeves.
		view.z_index = 1 if view.item.is_disc else 0


func _reshape_cables() -> void:
	var bundles := {}
	for cable: Cable in _cable_views:
		var ends := [cable.from.device.id, cable.to.device.id]
		ends.sort()
		bundles.get_or_add("|".join(ends), []).append(cable)
	var route := CableRoute.new(_views) if right_angles else null
	for bundle: Array in bundles.values():
		for i in bundle.size():
			var view: CableView = _cable_views[bundle[i]]
			view.bundle = (i - (bundle.size() - 1) / 2.0) * 14.0
			view.slack = bundle[i].slack
			var from := _port_position(bundle[i].from)
			var to := _port_position(bundle[i].to)
			if route:
				view.follow(route.find(from, to, bundle[i].from.device, bundle[i].to.device, view.bundle))
			else:
				view.shape(from, to)
	_restyle_cables()
	_overlay.queue_redraw()


## Ports follow the drawn position, which runs ahead of the stored one during a drag.
func _port_position(port: Port) -> Vector2:
	var view: DeviceView = _views.get(port.device)
	return (view.position if view else port.device.position) + port.anchor()


func _restyle_cables() -> void:
	for cable: Cable in _cable_views:
		var view: CableView = _cable_views[cable]
		view.visible = not cables_hidden and not cable.hidden
		view.active = Rig.carries_signal(cable)
		view.signal_kind = rig.network.signal_of(cable.from)
		view.selected = cable == selected_cable
		view.hovered = cable == _hover_cable
		view.restyle()


func cable_changed() -> void:
	_reshape_cables()


# Selection

func select(devices: Array) -> void:
	selected.assign(devices)
	for device: Device in _views:
		_views[device].selected = device in selected
	if not devices.is_empty() and selected_cable:
		selected_cable = null
		_restyle_cables()
	selection_changed.emit()


func select_cable(cable: Cable) -> void:
	selected_cable = cable
	if cable and not selected.is_empty():
		selected.clear()
		for view: DeviceView in _views.values():
			view.selected = false
	_restyle_cables()
	selection_changed.emit()


func delete_selection() -> void:
	if selected_cable:
		rig.remove_cable(selected_cable)
	elif not selected.is_empty():
		sounded.emit("discard")
		for device in selected:
			discarded_at.emit(global_position + offset + device.rect().get_center() * zoom)
		history.remove(selected.duplicate())
		select([])


# Pointer

func _views_from_top() -> Array:
	var result := _device_layer.get_children().filter(func(view: Node) -> bool: return not view.is_queued_for_deletion())
	result.reverse()
	return result


func _port_under(at: Vector2) -> Port:
	for view: DeviceView in _views_from_top():
		var port := view.port_at(at - view.position)
		if port:
			return port
	return null


func _device_under(at: Vector2) -> DeviceView:
	for view: DeviceView in _views_from_top():
		if view.covers(at - view.position):
			return view
	return null


func _cable_under(at: Vector2) -> Cable:
	var best: Cable = null
	var nearest := 6.0 / zoom + 2.0
	for cable: Cable in _cable_views:
		var view: CableView = _cable_views[cable]
		var distance := view.distance_to(at) if view.visible else INF
		if distance < nearest:
			nearest = distance
			best = cable
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = event.position
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					grab_focus()
					_stop_flight()
					_pointer_down(button)
				else:
					_pointer_up(button)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var shelf := _shelf_under(to_world(button.position))
				if button.pressed and shelf:
					shelf.shelf.shift(-1 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
					shelf.refresh()
				elif button.pressed:
					var direction := -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
					zoom_at(zoom * exp(-direction * 100.0 * maxf(0.05, button.factor) * 0.001), button.position)
		accept_event()
	elif event is InputEventMouseMotion:
		_pointer_moved(event)
	elif event is InputEventKey and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]:
		if event.pressed:
			_nudge(event.keycode)
		accept_event() # Otherwise the focus would leave the bench.
	elif event is InputEventMagnifyGesture:
		zoom_at(zoom * event.factor, event.position)
	elif event is InputEventPanGesture and _shelf_under(to_world(event.position)):
		_pan_shelf(event)
	elif event is InputEventPanGesture: # Two fingers on the trackpad scroll like the wheel.
		zoom_at(zoom * exp(-clampf(event.delta.y * 16.0, -160.0, 160.0) * 0.001), event.position)


func _pointer_down(event: InputEventMouseButton) -> void:
	_press = event.position
	_press_offset = offset
	var at := to_world(event.position)
	if _mode == Mode.HOLDING:
		_drop()
		return
	if _press_record(at, event):
		return
	var port := _port_under(at)
	if port:
		_patch_from = port
		_mode = Mode.PORT_PRESSED
		return
	var view := _device_under(at)
	var control := view.control_at(at - view.position) if view else {}
	if view and view.on_pair_button(at - view.position):
		control = {"kind": "pair"}
	var cable := _cable_under(at)
	if cable and control.is_empty():
		select_cable(cable)
		_mode = Mode.PANNING
		return
	if view == null:
		if not event.shift_pressed:
			if selected_cable:
				select_cable(null)
			if not selected.is_empty():
				select([])
		_mode = Mode.SELECTING if event.shift_pressed else Mode.PANNING
		return
	_pressed_device = view.device
	_pressed_control = control
	_was_selected = view.device in selected
	if event.shift_pressed or event.is_command_or_control_pressed():
		var devices := selected.duplicate()
		if _was_selected:
			devices.erase(view.device)
		else:
			devices.append(view.device)
		select(devices)
		_mode = Mode.IDLE
		return
	if not _was_selected:
		select([view.device])
	_sound_key(true)
	if control.get("kind") in ["knob", "fader", "dial"]:
		_start_turning(event)
	elif control.get("kind") == "seek":
		_mode = Mode.SEEKING
		view.seek_at(at - view.position)
	else:
		if control.get("path", "").begins_with("cue"):
			rig.act(view.device, control.path, 3.0 if event.shift_pressed else 1.0)
		_mode = Mode.PRESSED


func _pointer_moved(event: InputEventMouseMotion) -> void:
	var travelled := event.position.distance_to(_press)
	match _mode:
		Mode.PANNING:
			move_view(zoom, _press_offset + event.position - _press)
		Mode.SELECTING:
			_overlay.queue_redraw()
		Mode.PRESSED:
			if travelled > DRAG_START:
				_start_moving(to_world(_press), Mode.MOVING)
				_move_held(event.position)
		Mode.MOVING, Mode.HOLDING:
			_move_held(event.position)
		Mode.PORT_PRESSED:
			if travelled > DRAG_START:
				_start_patch(event.position)
		Mode.PATCHING:
			_move_patch(event)
		Mode.TURNING:
			if travelled > 8.0:
				_held_still = -1.0
			_turn(event)
		Mode.BROWSING:
			_browse(event)
		Mode.CARRYING:
			_carry(event.position)
		Mode.SEEKING:
			_views[_pressed_device].seek_at(to_world(event.position) - _pressed_device.position)
		Mode.IDLE:
			var at := to_world(event.position)
			var cable := _cable_under(at)
			if cable != _hover_cable:
				_hover_cable = cable
				_restyle_cables()
			var view := _device_under(at)
			var on_control := view != null and (not view.control_at(at - view.position).is_empty() or view.on_pair_button(at - view.position))
			if _record_at(at) or _shelf_under(at):
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				return
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on_control or cable or _port_under(at) else Control.CURSOR_DRAG if view else Control.CURSOR_ARROW


func _release_cue() -> void:
	if _pressed_control.get("path", "").begins_with("cue"):
		rig.act(_pressed_device, _pressed_control.path, 0.0)
		_pressed_control = {"kind": "action", "path": "cue"}


func _pointer_up(event: InputEventMouseButton) -> void:
	_release_cue()
	match _mode:
		Mode.PRESSED:
			_mode = Mode.IDLE
			if not _pressed_control.is_empty():
				_press_control(_pressed_device, _pressed_control)
				_sound_key(false)
			elif _was_selected and selected.size() == 1: # A second click picks the device up.
				_start_moving(to_world(event.position), Mode.HOLDING)
		Mode.MOVING:
			_drop()
		Mode.SELECTING:
			_mode = Mode.IDLE
			_overlay.queue_redraw()
			_select_inside(event.position)
		Mode.PATCHING:
			_end_patch()
		Mode.TURNING:
			_mode = Mode.IDLE
			_overlay.queue_redraw()
		Mode.BROWSING:
			_end_browsing()
		Mode.CARRYING:
			_release_item()
		Mode.HOLDING:
			pass
		_:
			_mode = Mode.IDLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _mode in [Mode.MOVING, Mode.PATCHING, Mode.TURNING, Mode.PANNING, Mode.SELECTING, Mode.BROWSING, Mode.CARRYING]:
		cancel()


## Escape: gives up the current gesture, then the selection.
func cancel() -> bool:
	_release_cue()
	match _mode:
		Mode.MOVING, Mode.HOLDING:
			if _guest:
				_discard_guest()
			else:
				for i in _moving.size():
					_put(_moving[i], _before[i])
				_end_moving()
			return true
		Mode.PATCHING:
			_clear_patch()
			return true
		Mode.BROWSING:
			_shelf.dragging = false
		Mode.CARRYING:
			_give_back()
			return true
		Mode.TURNING:
			rig.set_value(_pressed_device, _pressed_control.path, _turn_value)
			_mode = Mode.IDLE
			_overlay.queue_redraw()
			return true
	_mode = Mode.IDLE
	if selected_cable:
		select_cable(null)
		return true
	if not selected.is_empty():
		select([])
		return true
	return false


func _marquee(at: Vector2) -> Rect2:
	return Rect2(to_world(_press), to_world(at) - to_world(_press)).abs()


func _select_inside(at: Vector2) -> void:
	if at.distance_to(_press) <= 3.0:
		return
	var area := _marquee(at)
	var devices := selected.duplicate()
	for device in rig.devices:
		if device not in devices and area.intersects(Rect2(_drawn_position(device), device.size), true):
			devices.append(device)
	select(devices)


## Where a device is seen, in the coordinates of whatever holds the bench.
func seen(device: Device) -> Rect2:
	return Rect2(position + offset + _drawn_position(device) * zoom, device.size * zoom)


## A new unit lands with a little weight.
func _land(device: Device) -> void:
	if Library.is_lamp(device.type):
		return
	var view: DeviceView = _views[device]
	var fall := view.create_tween()
	for step: Array in [[-14.0, 1.5, 0.33], [1.5, -0.6, 0.12], [-0.6, 0.0, 0.15]]:
		fall.tween_method(func(lift: float) -> void:
			if device not in _moving:
				view.position = device.position + Vector2(0, lift), step[0], step[1], step[2]).set_trans(Tween.TRANS_SINE)


## Lines everything up in columns, sources first. With several selected, only those.
func organize() -> void:
	var devices: Array = (selected if selected.size() > 1 else rig.devices).duplicate()
	if devices.is_empty() or _mode != Mode.IDLE:
		return
	devices.sort_custom(func(a: Device, b: Device) -> bool:
		var ranks := [a, b].map(func(device: Device) -> int: return ORDER.find(device.type) if device.type in ORDER else 99)
		return ranks[0] < ranks[1] if ranks[0] != ranks[1] else a.name().naturalnocasecmp_to(b.name()) < 0)
	var columns := mini(4, ceili(sqrt(devices.size())))
	var widths: Array[float] = []
	var heights: Array[float] = []
	widths.resize(columns)
	widths.fill(0.0)
	heights.resize(ceili(devices.size() / float(columns)))
	heights.fill(0.0)
	for i in devices.size():
		widths[i % columns] = maxf(widths[i % columns], devices[i].size.x)
		heights[i / columns] = maxf(heights[i / columns], devices[i].size.y)
	var wanted := []
	for i in devices.size():
		var at := Vector2(48.0, 52.0)
		for column in i % columns:
			at.x += widths[column] + 52.0
		for row in i / columns + 1:
			at.y += heights[row] + (52.0 if row > 0 else 0.0)
		wanted.append(Vector2(at.x, at.y - devices[i].size.y))
	var positions := Placement.settle(rig.devices, devices, wanted)
	if positions.is_empty():
		message.emit("Não há espaço livre para esse conjunto.")
		return
	var before := devices.map(func(device: Device) -> Vector2: return device.position)
	for i in devices.size():
		devices[i].position = positions[i]
		_put(devices[i], positions[i])
	_reshape_cables()
	history.moved(devices, before, positions)
	rig.edited.emit()
	fit()


# Moving equipment

func _start_moving(grab: Vector2, mode: Mode) -> void:
	var devices: Array = selected if _pressed_device in selected else ([_pressed_device] as Array[Device])
	_moving.assign(Placement.with_contents(rig.devices, devices))
	_before = _moving.map(func(device: Device) -> Vector2: return device.position)
	_grab = grab
	_mode = mode
	_order_devices()
	sounded.emit("pickup")
	moving.emit(_moving.size(), mode == Mode.MOVING)


## Holds a new device from the catalogue under the pointer until it is placed or cancelled.
func hold_new(type: String, at: Vector2, dragging: bool) -> void:
	cancel()
	_pointer = at
	_guest = Device.new("guest", type, rig.audio)
	_views[_guest] = _make_view(_guest)
	_moving = [_guest]
	_grab = to_world(at)
	_before = [_grab - _guest.size / 2.0]
	_mode = Mode.MOVING if dragging else Mode.HOLDING
	moving.emit(1, dragging)
	_order_devices()
	_move_held(at)


## Follows a pointer that started on the catalogue, outside this control.
func follow(event: InputEvent) -> void:
	var local := make_input_local(event)
	if local is InputEventMouse:
		_pointer = local.position
	if local is InputEventMouseMotion and _mode in [Mode.MOVING, Mode.HOLDING]:
		_move_held(local.position)
	elif local is InputEventMouseButton and not local.pressed and _mode == Mode.MOVING:
		_drop()


func is_dragging_new() -> bool:
	return _guest != null and _mode == Mode.MOVING


func _held_positions(at: Vector2) -> Array:
	var shift := to_world(at) - _grab
	var lead := _moving[0]
	var goal: Vector2 = _before[0] + shift
	if _moving.size() == 1:
		goal = Placement.snap(rig.devices, lead, goal, zoom)
	goal = Placement.snap_to_grid(lead, goal)
	var wanted := _before.map(func(before: Vector2) -> Vector2: return before + goal - _before[0])
	# Solid things meet and stop: what is in hand stays in the free place closest to the pointer.
	var free := Placement.settle(rig.devices, _moving, wanted)
	_stuck = free.is_empty()
	return wanted if _stuck else free


func _move_held(at: Vector2) -> void:
	var positions := _held_positions(at)
	for i in _moving.size():
		var view: DeviceView = _views[_moving[i]]
		_put(_moving[i], positions[i])
		view.blocked = _stuck
	_reshape_cables()


func _drop() -> void:
	var pointer := get_global_transform() * _pointer
	if outside.is_valid() and outside.call(pointer):
		if _guest:
			_discard_guest()
			return
		discarded_at.emit(pointer)
		var discarded := _moving.duplicate()
		cancel()
		sounded.emit("discard")
		dropped_outside.emit(discarded)
		return
	var wanted := _moving.map(func(device: Device) -> Vector2: return _drawn_position(device))
	var others: Array[Device] = rig.devices
	var positions := Placement.settle(others, _moving, wanted)
	if positions.is_empty():
		message.emit("Não há espaço livre para esse conjunto.")
		cancel()
		return
	if _guest:
		var type := _guest.type
		_discard_guest()
		sounded.emit("drop")
		var device := rig.add_device(type, positions[0])
		select([device])
		_land(device)
		return
	var moved := _moving.duplicate()
	var before := _before
	for i in moved.size():
		moved[i].position = positions[i]
	_end_moving()
	sounded.emit("drop")
	history.moved(moved, before, positions)
	rig.edited.emit()


func _end_moving() -> void:
	for device in _moving:
		if device in _views:
			_views[device].blocked = false
	_moving.clear()
	_mode = Mode.IDLE
	moving.emit(0, false)
	for device: Device in _views:
		_views[device].refresh()
		_put(device, device.position)
	_order_devices()
	_reshape_cables()


func _discard_guest() -> void:
	_views[_guest].queue_free()
	_views.erase(_guest)
	_grounds[_guest].queue_free()
	_grounds.erase(_guest)
	_guest.circuit.dispose()
	_guest = null
	_end_moving()
	placement_ended.emit()


# Sleeves and records

func _record_at(at: Vector2) -> RecordView:
	var views := _record_views.values()
	views.sort_custom(func(a: RecordView, b: RecordView) -> bool: return rig.records.items.find(a.item) + a.z_index * 1000 > rig.records.items.find(b.item) + b.z_index * 1000)
	for view: RecordView in views:
		if view.part_at(at) != "":
			return view
	return null


## The record on the platter of a turntable, under a point of the bench.
func _platter_at(at: Vector2) -> Records.Item:
	for item in rig.records.items:
		if item.platter and _views.has(item.platter):
			var middle: Vector2 = _views[item.platter].position + DeckView.platter_of(item.platter)
			if Rect2(middle - Vector2(Records.DISC / 2.0, 14.0), Vector2(Records.DISC, 24.0)).has_point(at):
				return item
	return null


func _shelf_under(at: Vector2) -> CoverflowView:
	var view := _device_under(at)
	return view.shelf if view and view.shelf and not view.shelf.part_at(at - view.position).is_empty() and _record_at(at) == null else null


func _press_record(at: Vector2, event: InputEventMouseButton) -> bool:
	var view := _record_at(at)
	if view:
		if view.item.is_disc:
			_pick_up(view.item, at)
		elif view.part_at(at) == "disc":
			_take_disc(rig.records.describe(view.item), at)
		else:
			_pick_up(view.item, at)
		return true
	var item := _platter_at(at)
	if item and _port_under(at) == null:
		_pick_up(item, at)
		return true
	var shelf := _shelf_under(at)
	if shelf == null or event.shift_pressed:
		return false
	var device := shelf.shelf.device
	if device not in selected:
		select([device])
	_shelf = shelf
	_shelf_part = shelf.part_at(at - _views[device].position)
	if _shelf_part.part == "disc":
		_take_disc(shelf.shelf.describe(_shelf_part.index), at)
	else:
		_shelf_from = shelf.shelf.center()
		_browsed = false
		_mode = Mode.BROWSING
	return true


func _browse(event: InputEventMouseMotion) -> void:
	var travel := event.position - _press
	if _shelf_part.part == "cover":
		if travel.length() >= 9.0: # Takes the album out.
			var data := _shelf.shelf.describe(_shelf_part.index)
			_shelf.shelf.move_to(_shelf_part.index)
			var item := _add_item(data, false, to_world(event.position))
			if item:
				_hold(item, item.size() / 2.0, {})
				_carry(event.position)
		return
	if absf(travel.x) < DRAG_START and not _browsed:
		return
	_browsed = true
	_shelf.shelf.move_to(_shelf_from - travel.x / (CoverflowView.PITCH * zoom))
	_shelf.dragging = true


func _end_browsing() -> void:
	_mode = Mode.IDLE
	if _browsed:
		_shelf.shelf.move_to(roundf(_shelf.shelf.center()))
		_shelf.dragging = false
	else:
		_shelf.shelf.press(_shelf_part.index)
	_shelf.refresh()
	rig.edited.emit()


func _pan_shelf(event: InputEventPanGesture) -> void:
	_panned += event.delta.x if absf(event.delta.x) > absf(event.delta.y) else event.delta.y
	var steps := int(_panned / 0.8)
	if steps:
		_panned -= steps * 0.8
		var shelf := _shelf_under(to_world(event.position))
		shelf.shelf.shift(steps)
		shelf.refresh()


func _add_item(data: Dictionary, disc: bool, at: Vector2) -> Records.Item:
	var middle := Vector2.ONE * (Records.DISC if disc else Records.SLEEVE) / 2.0
	return rig.records.add(data.merged({"x": at.x - middle.x, "y": at.y - middle.y, "open": false, "id": "%s_%08x" % ["vinyl" if disc else "album", randi()]}, true), disc)


## Takes the record out of a sleeve.
func _take_disc(data: Dictionary, at: Vector2) -> void:
	var item := _add_item(data, true, at)
	if item:
		_hold(item, item.size() / 2.0, {})


func _pick_up(item: Records.Item, at: Vector2) -> void:
	var place := rig.records.describe(item)
	if item.platter:
		var was := item.platter
		rig.records.lift(item)
		item.position = at - item.size() / 2.0
		select([was])
	_hold(item, at - item.position, place)


## "place" tells where it goes back to; it is empty when it has just left the collection.
func _hold(item: Records.Item, grab: Vector2, place: Dictionary) -> void:
	_item = item
	_item_grab = grab
	_item_place = place
	_browsed = false
	_mode = Mode.CARRYING
	var view: RecordView = _record_views[item]
	view.held = true
	view.position = item.position
	view.refresh()
	view.z_index = 2
	carrying.emit(item)


func _carry(at: Vector2) -> void:
	if not _browsed and not _item_place.is_empty() and at.distance_to(_press) < 8.0:
		return
	_browsed = true
	var pointer := to_world(at)
	_record_views[_item].position = Records.clamp_place(_item, pointer - _item_grab)
	var under := _device_under(pointer)
	var deck := under.device if under and _item.is_disc and Library.in_group(under.device.type, "TURNTABLE_TYPES") else null
	if deck != _opened_lid:
		_close_lid()
		if deck and deck.state.get("lidOpen") == false:
			rig.set_value(deck, "lidOpen", true)
			_opened_lid = deck


func _close_lid() -> void:
	if _opened_lid and _opened_lid in rig.devices:
		rig.set_value(_opened_lid, "lidOpen", false)
	_opened_lid = null


func _let_go() -> Records.Item:
	var item := _item
	_item = null
	_mode = Mode.IDLE
	if _record_views.has(item):
		_record_views[item].held = false
	carrying.emit(null)
	return item


func _release_item() -> void:
	var at: Vector2 = _record_views[_item].position
	var moved := _browsed
	var pointer := to_world(_pointer)
	var place := _item_place if not _item_place.is_empty() else rig.records.describe(_item)
	var fresh := _item_place.is_empty()
	var item := _let_go()
	if not moved and not fresh:
		if not item.is_disc:
			item.open = not item.open
			rig.edited.emit()
		if place.get("turntableId"): # Only touched.
			rig.records.place(item, rig.find(place.turntableId), true)
		rig.records.changed.emit()
		return
	var under := _device_under(pointer)
	var kept: Device = _opened_lid
	if item.is_disc and under:
		item.position = at
		if rig.records.place(item, under.device):
			if kept == under.device:
				_opened_lid = null
			_close_lid()
			select([under.device])
			return
	_close_lid()
	if outside.is_valid() and outside.call(get_global_transform() * _pointer) or under and under.shelf:
		sounded.emit("discard")
		put_away.emit(item, place)
	else:
		rig.records.put_down(item, at)


## Escape: it goes back to where it was.
func _give_back() -> void:
	var place := _item_place
	var item := _let_go()
	_close_lid()
	if place.is_empty():
		rig.records.remove(item)
		return
	item.position = Vector2(place.x, place.y)
	if place.get("turntableId") and rig.find(place.turntableId):
		rig.records.place(item, rig.find(place.turntableId), true)
	rig.records.changed.emit()


# Controls on the front panels

func _press_control(device: Device, control: Dictionary) -> void:
	match control.kind:
		"action":
			if not control.path.begins_with("cue"): # Those act while they are held.
				rig.act(device, control.path)
		"pair":
			rig.press_pair(device)
		"select":
			rig.set_value(device, control.path, control.values[0])
		"cycle":
			var index: int = control.values.find(device.setting(control.path))
			rig.set_value(device, control.path, control.values[(index + 1) % control.values.size()])


## What the pressed control looks like on the front panel, if it stands out from it.
func _hardware() -> Dictionary:
	var index: int = _pressed_device.definition.controls.find(_pressed_control)
	for part: Dictionary in _pressed_device.definition.hardware:
		if part.shape != "jack" and (part.pair if _pressed_control.kind == "pair" else index >= 0 and part.control == index):
			return part
	return {}


## Keys answer when they go down and when they come back; switches, when they change sides.
func _sound_key(down: bool) -> void:
	if _pressed_control.get("kind") not in ["cycle", "select", "action", "pair"]:
		return
	var part := _hardware()
	var shape: String = part.get("shape", "")
	if shape in ["rocker", "lever", "slide"]:
		if down:
			if shape != "slide":
				sounded.emit("preload")
		else:
			var setting: Variant = _pressed_device.setting(_pressed_control.path)
			sounded.emit(shape + ("Off" if setting == _pressed_control.values[0] else "On"))
	elif shape == "knob":
		if not down:
			sounded.emit("detent")
	elif shape == "key":
		var kind := "transport" if _pressed_control.kind == "action" or _pressed_control.get("path") == "playing" else {"aluminium": "metal", "brass": "metal", "ivory": "recessed"}.get(part.finish, "key") as String
		sounded.emit(kind + ("Down" if down else "Up"))
	elif down:
		sounded.emit("click")


func _start_turning(event: InputEventMouseButton) -> void:
	_mode = Mode.TURNING
	_held_still = 0.0
	_touched_device = _pressed_device
	_touched_control = _pressed_control
	_turn_value = _pressed_device.setting(_pressed_control.path)
	if event.double_click and _pressed_control.path == "tt.pitch":
		rig.set_value(_pressed_device, "tt.pitch", 0.0)
		_mode = Mode.IDLE
		return
	if event.double_click and _pressed_device.type == "streamIntegrated": # Its wheel silences.
		rig.set_value(_pressed_device, "streamMute", not _pressed_device.state.streamMute)
		_mode = Mode.IDLE
		return
	if event.double_click and _pressed_control.kind == "knob":
		var neutral: float = 0.0 if _pressed_control.min < 0.0 else _pressed_device.definition.initial.get(_pressed_control.path, _turn_value)
		rig.set_value(_pressed_device, _pressed_control.path, neutral)
		_turn_value = neutral
	_turn_anchor = event.position
	_turn_fine = event.shift_pressed
	if _pressed_control.kind == "fader":
		_turn_to(_fader_value(event.position))
	_overlay.queue_redraw()


func _fader_value(at: Vector2) -> float:
	var area: Array = _pressed_control.rect
	var y := to_world(at).y - _pressed_device.position.y
	var ends := 7.0 # The handle stops half its height before the end of the slot.
	return lerpf(_pressed_control.max, _pressed_control.min, clampf(inverse_lerp(area[1] + ends, area[1] + area[3] - ends, y), 0.0, 1.0))


func _turn(event: InputEventMouseMotion) -> void:
	if _pressed_control.kind == "fader":
		var goal := _fader_value(event.position)
		_turn_to(_turn_value + (goal - _turn_value) * 0.2 if event.shift_pressed else goal)
		return
	if _pressed_control.kind == "dial":
		_turn_to(_turn_value + (event.position.x - _turn_anchor.x) / (zoom * 12.0))
		return
	if _turn_fine != event.shift_pressed: # Shift makes the knob five times slower from here on.
		_turn_fine = event.shift_pressed
		_turn_anchor = event.position
		_turn_value = _pressed_device.setting(_pressed_control.path)
	var travel := _turn_anchor.y - event.position.y + (event.position.x - _turn_anchor.x) * 0.35
	_turn_to(_turn_value + travel * (_pressed_control.max - _pressed_control.min) / (KNOB_TRAVEL * maxf(0.1, zoom)) * (0.2 if _turn_fine else 1.0))


func _turn_to(value: float) -> void:
	var control := _pressed_control
	var stepped: float = clampf(control.min + roundf((value - control.min) / control.step) * control.step, control.min, control.max)
	stepped = snappedf(stepped, 0.000001)
	if not is_equal_approx(stepped, _pressed_device.setting(control.path)):
		rig.set_value(_pressed_device, control.path, stepped, true)
		sounded.emit("slide" if control.kind == "fader" else "turn:%s" % _hardware().get("finish", "graphite"))
	_overlay.queue_redraw()


## Arrow keys, Page Up, Page Down, Home and End move the last knob or fader used.
func _nudge(key: Key) -> void:
	if _mode != Mode.IDLE or _touched_device not in rig.devices or _touched_device not in selected:
		return
	var control := _touched_control
	var now: float = _touched_device.setting(control.path)
	var way := 1.0 if key in [KEY_UP, KEY_RIGHT, KEY_PAGEUP] else -1.0
	var goal: float = control.min if key == KEY_HOME else control.max if key == KEY_END else now + way * control.step * (5.0 if key in [KEY_PAGEUP, KEY_PAGEDOWN] else 1.0)
	_pressed_device = _touched_device
	_pressed_control = control
	_turn_to(goal)


# Cables

func _start_patch(at: Vector2) -> void:
	var existing := rig.network.cable_at(_patch_from)
	if existing: # Pulling a plug takes that end in hand.
		_patch_from = existing.to if existing.from == _patch_from else existing.from
		rig.remove_cable(existing)
	else:
		sounded.emit("pickup")
	humming.emit(true)
	_mode = Mode.PATCHING
	_patch_view = CableView.new(_patch_from.type)
	_patch_view.active = true
	_patch_view.signal_kind = rig.network.signal_of(_patch_from)
	_cable_layer.add_child(_patch_view)
	_patch_view.restyle()
	_swing = Vector2.ZERO
	_swing_speed = Vector2.ZERO
	_patch_verdicts.clear()
	for device in rig.devices:
		for port in device.ports:
			if port != _patch_from:
				_patch_verdicts[port] = rig.check(_patch_from, port)
	_aim_patch(at)


func _move_patch(event: InputEventMouseMotion) -> void:
	var speed := event.relative
	_swing_speed = (_swing_speed - speed * Vector2(0.27, 0.16)).clamp(Vector2(-35, -35), Vector2(35, 35))
	_aim_patch(event.position)


func _aim_patch(at: Vector2) -> void:
	var pointer := to_world(at)
	_patch_target = null
	var nearest := PORT_REACH / maxf(zoom, 0.6)
	var fallback: Port = null
	for port: Port in _patch_verdicts:
		var distance := pointer.distance_to(_port_position(port))
		if distance < nearest and _patch_verdicts[port].compatible:
			nearest = distance
			_patch_target = port
		elif distance < 14.0:
			fallback = port
	if _patch_target == null:
		_patch_target = fallback
	var end := _port_position(_patch_target) if _patch_target and _patch_verdicts[_patch_target].compatible else pointer
	_patch_view.swing = _swing
	_patch_view.shape(_port_position(_patch_from), end)
	_overlay.queue_redraw()


func _end_patch() -> void:
	var from := _patch_from
	var target := _patch_target
	var verdict: Compatibility.Verdict = _patch_verdicts.get(target) if target else null
	_clear_patch()
	if target == null:
		return
	if verdict.damage or (verdict.compatible and not verdict.warnings.is_empty()):
		reviewed.emit(from, target, verdict)
	elif verdict.compatible:
		rig.connect_ports(from, target)
	else:
		message.emit(verdict.reason)


func _clear_patch() -> void:
	humming.emit(false)
	_mode = Mode.IDLE
	if _patch_view:
		_patch_view.queue_free()
	_patch_view = null
	_patch_target = null
	_patch_verdicts.clear()
	_overlay.queue_redraw()


# Animation and overlays

func _process(delta: float) -> void:
	if _mode == Mode.TURNING and _held_still >= 0.0:
		_held_still += delta
		if _held_still >= HOLD:
			_held_still = -1.0
			fine_wanted.emit(_pressed_device, _pressed_control)
	for view: DeviceView in _views.values():
		view.animate(delta)
	for view: RecordView in _record_views.values():
		view.animate(delta)
	_follow_feet(delta)
	var world := Placement.world_size()
	var pointer := (_pointer / size * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	air.advance(delta, pointer, (to_world(size / 2.0) / world * 2.0 - Vector2.ONE).clampf(-1.0, 1.0))
	air.view_middle = global_position + size / 2.0
	RenderingServer.global_shader_parameter_set(&"view_middle", air.view_middle)
	RenderingServer.global_shader_parameter_set(&"view_eye", air.eye * air.depth)
	if air.changed:
		_arrange_lights()
		for view: DeviceView in _views.values():
			view.held = view.device in _moving
			view.light(air, global_position + offset, zoom)
		for ground: GroundView in _grounds.values():
			ground.light(air, global_position + offset, zoom)
		for view: RecordView in _record_views.values():
			for each: ShaderMaterial in view.materials():
				air.light_material(each, global_position + offset, zoom)
		_feet.modulate = air.ambient() if air.lighting else Color.WHITE
		_cable_layer.modulate = Color.WHITE.lerp(air.ambient(), 0.45) if air.lighting else Color.WHITE
		air.changed = false
	if _mode == Mode.PATCHING:
		var steps := clampf(delta * 60.0, 0.2, 3.0)
		_swing_speed = (_swing_speed - _swing * 0.095 * steps) * pow(0.8, steps)
		if _swing.length() > 0.05 or _swing_speed.length() > 0.05:
			_swing += _swing_speed * steps
			_aim_patch(_pointer)
	if not _radio_links().is_empty():
		_overlay.queue_redraw()


func _follow_feet(delta: float) -> void:
	var places := {}
	var devices: Array[Device] = []
	for device: Device in _views:
		devices.append(device)
		places[device] = _drawn_position(device)
	_feet.follow(devices, places, delta)
	if places != _stood:
		_stood = places
		_shade_neighbours()


func _headroom(device: Device) -> float:
	var top: float = _stood[device].y
	var result := INF
	for other: Device in _stood:
		if other != device and not Library.is_lamp(other.type):
			for shape in other.shapes(_stood[other]):
				if shape.end.y <= top + 1.0 and shape.position.x < _stood[device].x + device.size.x and shape.end.x > _stood[device].x:
					result = minf(result, top - shape.end.y)
	return result


## Tells each cabinet and piece of furniture which boxes stand close enough to shade it.
func _shade_neighbours() -> void:
	var boxes := {}
	for device: Device in _stood:
		boxes[device] = Solids.of(device)
	for device: Device in _stood:
		var area := Rect2(_stood[device], device.size).grow(SHADE_REACH)
		var near := []
		for other: Device in _stood:
			if other == device or Library.is_furniture(other.type) or not area.intersects(Rect2(_stood[other], other.size)):
				continue
			var shift: Vector2 = _stood[other] - _stood[device]
			for box: Array in boxes[other]:
				near.append([box[0] + shift.x, box[1] + shift.y] + box.slice(2, 6))
		_views[device].shade(near)
		_views[device].fold_antenna(near)
		if device.state.has("lidOpen"):
			_views[device].leave_headroom(_headroom(device))


func _radio_links() -> Array:
	return rig.devices.filter(func(device: Device) -> bool: return device.paired != null and Library.in_group(device.type, "BT_TX_TYPES"))


func _draw_overlay() -> void:
	for device: Device in _radio_links():
		var from: Vector2 = _views[device].position + device.size / 2.0
		var to: Vector2 = _views[device.paired].position + device.paired.size / 2.0
		var arch := Vector2(0, -clampf(from.distance_to(to) * 0.25, 40.0, 180.0))
		var phase := fmod(Time.get_ticks_msec() / 1000.0 * 24.0, 12.0)
		var curve := Curve2D.new()
		curve.add_point(from, Vector2.ZERO, (to - from) * 0.25 + arch)
		curve.add_point(to, (from - to) * 0.25 + arch)
		var length := curve.get_baked_length()
		var along := phase - 12.0
		while along < length:
			_overlay.draw_line(curve.sample_baked(maxf(0.0, along)), curve.sample_baked(clampf(along + 6.0, 0.0, length)), Color("38bdf8"), 2.5, true)
			along += 12.0
	if rig.pairing and rig.pairing in _views:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
		_overlay.draw_rect(Rect2(_views[rig.pairing].position, rig.pairing.size).grow(5.0), Color(Color("38bdf8"), 0.35 + pulse * 0.5), false, 2.5 / maxf(zoom, 0.4))
	for port: Port in _patch_verdicts:
		var verdict: Compatibility.Verdict = _patch_verdicts[port]
		var at := _port_position(port)
		var radius := maxf(12.0, 7.0 / zoom)
		if verdict.compatible:
			var tint := Color("fbbf24") if not verdict.warnings.is_empty() else Color("22c55e")
			_overlay.draw_circle(at, radius, Color(tint, 0.45 if port == _patch_target else 0.16))
			_overlay.draw_arc(at, radius, 0, TAU, 28, tint, 2.0 / maxf(zoom, 0.5), true)
		elif port == _patch_target:
			_overlay.draw_circle(at, radius, Color(Color("ef4444"), 0.3))
			_overlay.draw_arc(at, radius, 0, TAU, 28, Color("ef4444"), 2.5 / maxf(zoom, 0.5), true)
	if _mode == Mode.SELECTING:
		var area := _marquee(_pointer)
		_overlay.draw_rect(area, Look.color("accent", 0.14))
		_overlay.draw_rect(area, Look.color("accent"), false, 1.5 / zoom)
	if _mode == Mode.TURNING:
		_draw_readout()


func _draw_readout() -> void:
	var area: Array = _pressed_control.rect
	var content := "%s  %s" % [English.of(_pressed_control.label), English.of(Readout.of(_pressed_device, _pressed_control.path))]
	var width := Look.SEMIBOLD.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20.0
	var at: Vector2 = _pressed_device.position + Vector2(area[0] + area[2] / 2.0, area[1] - 8.0)
	_overlay.draw_set_transform(at, 0.0, Vector2.ONE / zoom)
	_overlay.draw_style_box(Look.raised(Look.color("top"), 7, Look.color("accent", 0.6)), Rect2(-width / 2.0, -28, width, 26))
	_overlay.draw_string(Look.SEMIBOLD, Vector2(-width / 2.0 + 10.0, -11), content, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.color("text"))
	_overlay.draw_set_transform(Vector2.ZERO)


func _get_tooltip(at_position: Vector2) -> String:
	if _mode != Mode.IDLE or not hints:
		return ""
	var at := to_world(at_position)
	var record := _record_at(at)
	if record:
		return record.item.name + (" · arraste ao toca-discos ou de volta ao móvel" if record.item.is_disc else " · arraste ou clique para abrir")
	var on_shelf := _shelf_under(at)
	if on_shelf:
		var part := on_shelf.part_at(at - on_shelf.get_parent().position)
		if part.index < 0:
			return ""
		var album: Dictionary = on_shelf.shelf.albums()[part.index]
		return "Retirar disco da capa" if part.part == "disc" else "%s — %s" % [album.name, album.by]
	var port := _port_under(at)
	if port:
		return Compatibility.port_label(rig.network, port)
	var view := _device_under(at)
	if view == null:
		return ""
	if view.on_pair_button(at - view.position):
		return "Desconectar Bluetooth" if view.device.paired else "Parear Bluetooth"
	var control := view.control_at(at - view.position)
	if control.is_empty():
		return ""
	return "%s · %s" % [control.label, Readout.of(view.device, control.path)] if control.kind in ["knob", "fader", "dial"] else str(control.label)
