extends SceneTree
## Uses the app through mouse and keyboard events, then saves, reopens and compares the project.
## godot --headless --path native -s tests/gestures.gd

const FOLDER := "user://gesture-test"

var app: Control
var bench: Bench
var rig: Rig
var failures := 0
var frame := 0


func _initialize() -> void:
	root.size = Vector2i(1440, 900)
	app = load("res://main.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	app.storage = FOLDER + "/current" # Never touches the project of whoever runs the test.
	app.preferences.path = FOLDER + "/preferences.json"
	root.add_child(app)


func check(condition: bool, text: String) -> void:
	if not condition:
		failures += 1
		print("FAILED: ", text)


func screen(at: Vector2) -> Vector2:
	return bench.global_position + bench.offset + at * bench.zoom


func press(at: Vector2, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.shift_pressed = shift
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func move(from: Vector2, to: Vector2, held := true) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	event.position = to
	event.global_position = to
	event.relative = to - from
	root.push_input(event, true)


func drag(from: Vector2, to: Vector2) -> void:
	press(from, true)
	for i in range(1, 9):
		move(from.lerp(to, (i - 1) / 8.0), from.lerp(to, i / 8.0))
	press(to, false)


func click(at: Vector2) -> void:
	move(at, at, false)
	press(at, true)
	press(at, false)


func key(code: Key, shift := false, command := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.shift_pressed = shift
	event.meta_pressed = command and OS.has_feature("macos")
	event.ctrl_pressed = command and not OS.has_feature("macos")
	root.push_input(event, true)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		_run()
		app._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		_check_reopening()
		_remove(FOLDER)
		print("gestures: all passed" if failures == 0 else "gestures: %d failed" % failures)
		quit(1 if failures else 0)
	return false


func _run() -> void:
	bench = app.bench
	rig = app.rig
	_check_start()
	for device in rig.devices.duplicate():
		rig.remove_device(device)
	app.history.clear()
	bench.move_view(0.5, -Vector2(2700, 1500) * 0.5)

	# Placing, moving, undoing.
	bench.hold_new("cdPlayer", Vector2(300, 200), false)
	check(rig.devices.is_empty(), "a device in hand is not part of the system")
	click(screen(Vector2(3500, 1900)))
	check(rig.devices.size() == 1, "a click places the new device")
	var cd := rig.devices[0]
	check(fmod(cd.position.x, 20.0) == 0.0 and fmod(cd.position.y + cd.size.y, 20.0) == 0.0, "devices rest on the grid")
	var before := cd.position
	drag(screen(cd.position + Vector2(400, 12)), screen(cd.position + Vector2(400, 12) + Vector2(100, -120)))
	check(cd.position == before + Vector2(100, -120), "dragging moves the device: %s %s" % [before, cd.position])
	key(KEY_Z, false, true)
	check(cd.position == before, "undo returns the device")
	key(KEY_Z, true, true)
	check(cd.position == before + Vector2(100, -120), "redo moves it again")
	bench.hold_new("speaker", Vector2(300, 200), false)
	key(KEY_ESCAPE)
	check(rig.devices.size() == 1 and not bench.is_dragging_new(), "escape gives up a new device")

	# No overlap.
	bench.hold_new("integratedBlue", Vector2(100, 100), false)
	click(screen(cd.position + cd.size / 2.0))
	check(rig.devices.size() == 2 and not rig.devices[0].rect().grow(-1).intersects(rig.devices[1].rect().grow(-1)), "a device never lands on another")
	var amp := rig.devices[1]

	# Cables. The properties open beside the selected device, so nothing stays selected.
	key(KEY_ESCAPE)
	for pair: Array in [["outL", "line0L"], ["outR", "line0R"]]:
		drag(screen(cd.port(pair[0]).position()), screen(amp.port(pair[1]).position() + Vector2(6, 5)))
	check(rig.network.cables.size() == 2, "dragging between connectors joins them")
	drag(screen(cd.port("outL").position()), screen(amp.port("speakerL").position()))
	check(rig.network.cables.size() == 1, "an incompatible plug is refused and the old end stays loose")
	drag(screen(cd.port("outL").position()), screen(amp.port("line0L").position()))
	bench.hold_new("speaker", Vector2(100, 100), false)
	click(screen(amp.position + Vector2(-160, 40)))
	var speaker := rig.devices[2]
	check(app._inspector.visible and not app._inspector.get_rect().intersects(bench.seen(speaker)), "the properties open beside the device")
	key(KEY_ESCAPE)
	drag(screen(amp.port("speakerL").position()), screen(speaker.ports[0].position()))
	check(rig.network.cables.size() == 3, "the speaker is connected")

	# Controls and playback.
	var knob: Dictionary = amp.definition.controls.filter(func(control: Dictionary) -> bool: return control.path == "volume")[0]
	var center := amp.position + Vector2(knob.rect[0] + knob.rect[2] / 2.0, knob.rect[1] + knob.rect[3] / 2.0)
	rig.set_value(amp, "volume", 0.3)
	bench.select_cable(null)
	bench.cables_hidden = true
	drag(screen(center), screen(center) + Vector2(0, -30))
	check(is_equal_approx(amp.state.volume, 0.7), "turning the volume: %s" % amp.state.volume)
	key(KEY_UP)
	check(is_equal_approx(amp.state.volume, 0.8), "the arrow keys go on turning it: %s" % amp.state.volume)
	key(KEY_DOWN)
	key(KEY_ESCAPE)
	press(screen(center), true)
	bench._process(0.5)
	check(app._fine != null, "a knob held still opens its fine adjustment")
	press(screen(center), false)
	app._fine._bar.value = 0.712
	check(is_equal_approx(amp.state.volume, 0.712), "the fine adjustment goes between the steps: %s" % amp.state.volume)
	rig.set_value(amp, "volume", 0.7)
	key(KEY_ESCAPE)
	check(app._fine == null, "escape closes the fine adjustment")
	key(KEY_ESCAPE)
	var play: Dictionary = cd.definition.controls.filter(func(control: Dictionary) -> bool: return control.path == "playing")[0]
	click(screen(cd.position + Vector2(play.rect[0] + 5, play.rect[1] + 5)))
	check(cd.state.playing, "the play button starts the player")
	rig.audio.render(48000)
	check(speaker.active, "the signal reaches the speaker")
	_check_history(cd, speaker)
	key(KEY_ESCAPE)
	var corner := screen(cd.rect().merge(amp.rect()).merge(speaker.rect()).position) - Vector2(8, 8)
	press(corner, true, true)
	move(corner, screen(cd.rect().merge(amp.rect()).end))
	press(screen(cd.rect().merge(amp.rect()).end), false, true)
	check(cd in bench.selected and amp in bench.selected, "dragging with shift selects what is inside")
	var places := rig.devices.map(func(device: Device) -> Vector2: return device.position)
	key(KEY_ESCAPE)
	key(KEY_O)
	check(rig.devices.all(func(device: Device) -> bool: return Placement.can_place(rig.devices, device, device.position)) and places != rig.devices.map(func(device: Device) -> Vector2: return device.position), "everything can be lined up")
	key(KEY_Z, false, true)
	check(places == rig.devices.map(func(device: Device) -> Vector2: return device.position), "and put back")
	bench._stop_flight()
	bench.cables_hidden = false
	rig.network.cables[0].label = "Teste"
	rig.network.cables[0].color = "#60a5fa"

	# Furniture carries what stands on it.
	bench.move_view(0.5, -Vector2(5200, 1500) * 0.5)
	bench.hold_new("furnitureRack", Vector2(100, 100), false)
	click(screen(Vector2(6200, 2200)))
	var rack := rig.devices[-1]
	bench.hold_new("streamer", Vector2(100, 100), false)
	click(screen(rack.position + Vector2(rack.size.x / 2.0, -70)))
	var streamer := rig.devices[-1]
	var gap := streamer.position - rack.position
	drag(screen(rack.position + Vector2(30, 5)), screen(rack.position + Vector2(30, 5) + Vector2(-200, 0)))
	check(streamer.position - rack.position == gap, "equipment travels with its furniture: %s %s" % [gap, streamer.position - rack.position])

	# Removal and recovery.
	bench.select([amp])
	key(KEY_DELETE)
	check(rig.find(amp.id) == null and rig.network.cables.is_empty(), "delete removes the device and its cables")
	key(KEY_Z, false, true)
	amp = rig.find(amp.id)
	check(amp != null and rig.network.cables.size() == 3 and is_equal_approx(amp.state.volume, 0.7), "undo brings back the device, its cables and settings")
	_check_project()


## The levels of a system reach every device of it, channel by channel.
func _check_history(from: Device, to: Device) -> void:
	var history := SignalHistory.new(rig)
	check(history.watch(to) and history.entries.map(func(entry: SignalHistory.Entry) -> Device: return entry.device) == [to, rig.devices[1], from], "the history follows the cables")
	var heard := func(entry: SignalHistory.Entry) -> bool: return entry.output.taps.is_empty() or entry.output.state not in ["silent", "unavailable"]
	for i in 200: # The music has pauses, and the sound card plays it at the same time.
		rig.tick(0.05)
		rig.audio.render(2400)
		history.measure(0.05)
		if i >= 20 and history.entries.all(heard):
			break
	check(history.entries.all(heard), "the history hears each output: %s" % [history.entries.map(func(entry: SignalHistory.Entry) -> Array: return [entry.input.state, entry.output.state])])
	check(history.entries[0].output.state == "unavailable" and history.entries[2].input.state == "unavailable", "connectors that do not exist have no level")
	history.stop()


## The start menu, the ready-made systems and the lessons.
func _check_start() -> void:
	check(app._home != null and app._music.playing and not app._catalog.visible, "the app opens on the start menu, with music")
	click(app._home._continue.get_global_rect().get_center())
	check(app._home == null and app._catalog.visible and not app._music.playing, "the first button enters the studio")
	check(app._calibration != null, "the listening adjustment comes first")
	for step in Calibration.STEPS.size() + 1:
		app._calibration._go_on()
		app._calibration._sliding.custom_step(1.0)
	check(app._calibration._done(), "every step of the listening adjustment opens")
	key(KEY_ESCAPE)
	check(app._calibration == null, "escape leaves the listening adjustment")
	check(app._dialog != null, "the lessons are offered once")
	key(KEY_ESCAPE)
	for spec: Dictionary in Example.available():
		app._clear_bench()
		var gear := Example.build(rig, spec)
		check(rig.network.cables.size() == spec.links.size(), "%s: every cable fits" % spec.id)
		for device: Device in rig.devices:
			check(Placement.can_place(rig.devices, device, device.position), "%s: %s stands free" % [spec.id, device.type])
		if spec.id == Example.SHOWCASE:
			rig.set_value(gear[spec.autoplay], "playing", true)
			check(rig.network.cables.all(Rig.carries_signal), "the showcase plays")
			app.start_guide()
			app.bench.select([gear[spec.autoplay]])
			for step in 4:
				app._guide.move_to(0, step)
				check(app._guide.check() == null, "lesson step %d is recognised" % step)
			app.stop_guide()
	var before := JSON.stringify(app.project.capture(rig), "", true)
	app.open_home()
	check(not bench.visible and app._stage.bench.visible, "the menu has a scene of its own")
	key(KEY_ESCAPE)
	check(app._home == null and app._stage == null and bench.visible, "escape leaves the start menu")
	check(JSON.stringify(app.project.capture(rig), "", true) == before, "the menu leaves the project alone")


## Saving and opening gives the same project, including equipment that this edition does not have yet.
func _check_project() -> void:
	var project: ProjectFile = app.project
	project.carried.devices = [{"id": "dev_later", "type": "hardwareDemo", "x": 5000, "y": 1200, "settings": {"volume": 0.8}}]
	var source := rig.devices.filter(func(device: Device) -> bool: return device.type == "cdPlayer")[0] as Device
	check(rig.load_file(source, RainSound._noise(1), "ruido.wav"), "a WAV file loads")
	var first := JSON.stringify(project.capture(rig), "", true)
	check(project.save(rig, FOLDER + "/a.audiolab"), "the project is written")
	check(project.open(rig, FOLDER + "/a.audiolab"), "the project opens: " + project.error)
	source = rig.devices.filter(func(device: Device) -> bool: return device.type == "cdPlayer")[0]
	check(source.audio_buffer != 0 and is_equal_approx(rig.duration_of(source), 1.0), "the audio file travels with the project")
	var second := JSON.stringify(project.capture(rig), "", true)
	var a: Dictionary = JSON.parse_string(first)
	var b: Dictionary = JSON.parse_string(second)
	for part: String in ["devices", "connections", "ui"]:
		check(JSON.stringify(a[part], "", true) == JSON.stringify(b[part], "", true), "%s are kept:\n%s\n%s" % [part, a[part], b[part]])
	check(b.devices.any(func(saved: Dictionary) -> bool: return saved.id == "dev_later"), "unknown equipment is preserved")
	check(project.parse("{}").is_empty() and project.error != "", "a foreign file is refused")


## Starting the app again shows what was on the bench when it closed.
func _check_reopening() -> void:
	var again := Rig.new()
	var project := ProjectFile.new()
	project.open_autosave(again, FOLDER + "/current")
	check(again.devices.size() == 5 and again.network.cables.size() == 3, "the bench is saved on closing: %d devices, %d cables" % [again.devices.size(), again.network.cables.size()])
	for device in again.devices.duplicate():
		again.remove_device(device)


func _remove(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file)
	for child in DirAccess.get_directories_at(folder):
		_remove(folder + "/" + child)
	DirAccess.remove_absolute(folder)
