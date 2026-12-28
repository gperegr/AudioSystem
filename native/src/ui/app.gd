extends Control
## The window: joins the bench, the panels, the project on disk and the sound output.

const TOP := 52.0
const GAP := 14.0
const SAVE_DELAY := 0.7

var rig := Rig.new()
var project := ProjectFile.new()
var history := History.new(rig, project)
var preferences := Preferences.new()
var storage := "user://current" ## Folder of the project that is saved by itself.
var bench := Bench.new(rig, history)

var _rain_sound := RainSound.new(rig)
var _panels := Control.new()
var _catalog: Catalog
var _inspector: Inspector
var _settings: SettingsPanel
var _toolbar: PanelContainer
var _zoom_label: Label
var _status_label: Label
var _undo: Button
var _redo: Button
var _eye: Button
var _toast: PanelContainer
var _toast_timer := Timer.new()
var _dialog: Control
var _save_timer := Timer.new()
var _meter_time := 0.0
var _opened_path := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_match_screen()
	_fit_window()
	Look.apply_room("loftIllustrated", "dusk")
	preferences.load_saved()
	project.open_autosave(rig, storage)
	Look.apply_room(project.ui.canvasBackdrop, project.ui.canvasTime)
	add_child(bench)
	_panels.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.z_index = 20 # Over everything on the bench.
	add_child(_panels)
	for timer: Timer in [_save_timer, _toast_timer]:
		timer.one_shot = true
		add_child(timer)
	_save_timer.wait_time = SAVE_DELAY
	_save_timer.timeout.connect(_autosave)
	_toast_timer.wait_time = 4.0
	_toast_timer.timeout.connect(func() -> void: _toast.visible = false)
	_adopt_acoustics()
	_build_panels()
	_apply_scene()
	_apply_preferences()
	_connect_signals()
	_start_sound()
	resized.connect(_arrange)
	_arrange()
	_restore_view()
	bench.grab_focus()
	if not project.warnings.is_empty():
		say(project.warnings[0])


## Windows are measured in physical pixels, so Retina screens need everything drawn at twice the size.
func _match_screen() -> void:
	var window := get_window()
	var scale := DisplayServer.screen_get_scale(window.current_screen)
	window.content_scale_factor = scale
	window.min_size = Vector2i(Vector2(980, 640) * scale)
	bench.air.scenery.material.set_shader_parameter("focus", 1.6 * scale)


func _fit_window() -> void:
	var window := get_window()
	var room := DisplayServer.screen_get_usable_rect(window.current_screen)
	window.size = Vector2i((Vector2(1440, 900) * window.content_scale_factor).min(Vector2(room.size) * 0.94))
	window.position = room.position + (room.size - window.size) / 2


func _connect_signals() -> void:
	bench.selection_changed.connect(_show_selection)
	bench.view_changed.connect(func() -> void:
		_zoom_label.text = "%d%%" % roundi(bench.zoom * 100.0)
		project.view = {"x": bench.offset.x, "y": bench.offset.y, "zoom": bench.zoom})
	bench.message.connect(say)
	bench.reviewed.connect(_review)
	bench.dropped_outside.connect(func(devices: Array) -> void:
		history.remove(devices)
		bench.select([]))
	bench.outside = func(at: Vector2) -> bool: return _catalog.covers(at)
	history.changed.connect(_sync_toolbar)
	rig.edited.connect(_save_soon)
	rig.device_added.connect(func(_device: Device) -> void: _sync_toolbar())
	rig.device_removed.connect(func(_device: Device) -> void: _sync_toolbar())
	get_window().files_dropped.connect(_on_files_dropped)


func _start_sound() -> void:
	var stream := LabStream.new()
	stream.set_audio(rig.audio)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.play()


# Layout

func _build_panels() -> void:
	theme = Look.theme()
	for child in _panels.get_children():
		_panels.remove_child(child)
		child.queue_free()
	_panels.add_child(_make_top_bar())
	_toolbar = _make_toolbar()
	_panels.add_child(_toolbar)
	_inspector = Inspector.new(rig)
	_inspector.audio_requested.connect(_choose_audio)
	_inspector.cable_edited.connect(func() -> void:
		bench.cable_changed()
		rig.edited.emit())
	_inspector.resized_content.connect(_arrange)
	_panels.add_child(_inspector)
	_catalog = Catalog.new(preferences)
	_catalog.chosen.connect(func(type: String, dragging: bool) -> void:
		_settings.visible = false
		bench.hold_new(type, bench.get_local_mouse_position(), dragging)
		bench.grab_focus())
	_panels.add_child(_catalog)
	_settings = SettingsPanel.new(project, preferences)
	_settings.visible = false
	_settings.scene_changed.connect(_on_scene_changed)
	_settings.preference_changed.connect(func(key: String, value: Variant) -> void:
		preferences.store(key, value)
		_apply_preferences())
	_panels.add_child(_settings)
	_toast = Kit.panel(Look.raised(Look.color("top"), 10, Look.color("border", 0.7), Vector2(16, 10)))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast.add_child(Look.text("", 13))
	_panels.add_child(_toast)
	_sync_toolbar()


func _make_top_bar() -> Control:
	var bar := Kit.panel(Look.box(Look.color("top"), 0, Color.TRANSPARENT, Vector2(14, 8)))
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size.y = TOP
	var line := Kit.row(6)
	bar.add_child(line)
	var mark := TextureRect.new()
	mark.texture = Icons.get_icon("mark", 24)
	mark.modulate = Look.color("accent")
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(mark)
	line.add_child(Look.text("Audio Lab", 16, "text", Look.BOLD))
	line.add_child(Kit.spacer())
	line.add_child(Kit.icon_button("new", "Novo projeto", _ask_new))
	line.add_child(Kit.icon_button("open", "Abrir projeto (⌘O)", _choose_project))
	line.add_child(Kit.icon_button("save", "Exportar projeto (⌘S)", _choose_destination))
	line.add_child(Kit.icon_button("settings", "Ajustes", func() -> void:
		_settings.visible = not _settings.visible
		_arrange()))
	return bar


func _make_toolbar() -> PanelContainer:
	var bar := Kit.panel(Look.raised(Look.color("panel", 0.96), 22, Look.color("border", 0.45), Vector2(8, 4)))
	var line := Kit.row(2)
	bar.add_child(line)
	_undo = Kit.icon_button("undo", "Desfazer", history.undo)
	_redo = Kit.icon_button("redo", "Refazer", history.redo)
	line.add_child(_undo)
	line.add_child(_redo)
	line.add_child(Kit.icon_button("fit", "Enquadrar", bench.fit))
	line.add_child(Kit.icon_button("minus", "Afastar", func() -> void: bench.zoom_at(bench.zoom / 1.15, bench.size / 2.0)))
	_zoom_label = Look.text("%d%%" % roundi(bench.zoom * 100.0), 12, "text", Look.SEMIBOLD)
	_zoom_label.custom_minimum_size.x = 44
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(_zoom_label)
	line.add_child(Kit.icon_button("plus", "Aproximar", func() -> void: bench.zoom_at(bench.zoom * 1.15, bench.size / 2.0)))
	_status_label = Look.text("", 12, "secondary")
	_status_label.custom_minimum_size.x = 116
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(_status_label)
	_eye = Kit.icon_button("eye", "Ocultar cabos", func() -> void: _on_scene_changed("hideCables", not project.ui.hideCables))
	line.add_child(_eye)
	return bar


func _arrange() -> void:
	bench.position = Vector2(0, TOP)
	bench.size = Vector2(size.x, maxf(100.0, size.y - TOP - Catalog.HEIGHT + Catalog.INSET))
	_catalog.position = Vector2(0, size.y - Catalog.HEIGHT)
	_catalog.size = Vector2(size.x, Catalog.HEIGHT)
	_toolbar.reset_size()
	_toolbar.position = Vector2(roundf((size.x - _toolbar.size.x) / 2.0), TOP + GAP)
	_settings.reset_size()
	_settings.position = Vector2(size.x - _settings.size.x - GAP, TOP + GAP)
	_inspector.fit(bench.size.y - GAP * 2.0)
	_inspector.position = Vector2(size.x - Inspector.WIDTH - GAP, TOP + GAP)
	_toast.reset_size()
	_toast.position = Vector2(roundf((size.x - _toast.size.x) / 2.0), size.y - Catalog.HEIGHT + Catalog.INSET - _toast.size.y - GAP)


func _restore_view() -> void:
	var saved := project.view
	if saved.get("zoom") is float and saved.get("x") is float and saved.get("y") is float:
		bench.move_view(saved.zoom, Vector2(saved.x, saved.y))
	else:
		bench.opening_view()


func _show_selection() -> void:
	if bench.selected_cable:
		_inspector.show_cable(bench.selected_cable)
	elif bench.selected.size() == 1:
		_inspector.show_device(bench.selected[0])
	else:
		_inspector.show_nothing()
	_sync_toolbar()
	_arrange()


func _sync_toolbar() -> void:
	_undo.disabled = history.done.is_empty()
	_redo.disabled = history.undone.is_empty()
	_undo.tooltip_text = "Desfazer %s (⌘Z)" % history.label(history.done)
	_redo.tooltip_text = "Refazer %s (⇧⌘Z)" % history.label(history.undone)
	var count := bench.selected.size()
	_status_label.text = "Cabo selecionado" if bench.selected_cable else "%d selecionado%s" % [count, "s" if count > 1 else ""] if count else "%d aparelho%s" % [rig.devices.size(), "" if rig.devices.size() == 1 else "s"]
	_eye.icon = Icons.get_icon("eye_off" if project.ui.hideCables else "eye", 18)
	_eye.tooltip_text = "Mostrar cabos" if project.ui.hideCables else "Ocultar cabos"


func say(text: String) -> void:
	_toast.get_child(0).text = text
	_toast.visible = true
	_toast_timer.start()
	_arrange()


# Room and listening

func _on_scene_changed(key: String, value: Variant) -> void:
	project.ui[key] = value
	_apply_scene()
	_save_soon()


func _apply_scene() -> void:
	var ui := project.ui
	var before := Look.palette.duplicate()
	Look.apply_room(ui.canvasBackdrop, ui.canvasTime)
	bench.set_scene(ui.canvasBackdrop, ui.canvasTime)
	bench.grid = ui.canvasGrid
	bench.cables_hidden = ui.hideCables
	if Look.palette != before: # Every colour of the interface follows the room.
		var open := _settings.visible
		_build_panels()
		_settings.visible = open
		_show_selection()
	Kit.sync(_settings)
	_sync_toolbar()


## The acoustics of the room travel with the project.
func _adopt_acoustics() -> void:
	if project.ui.get("environment") is Dictionary:
		preferences.store("room", rig.room.preset)
		preferences.store("room_intensity", rig.room.intensity)


func _apply_preferences() -> void:
	var values := preferences.values
	rig.output_level = values.output_level
	rig.tone = {"bass": values.bass, "treble": values.treble}
	rig.room = {"preset": values.room, "intensity": values.room_intensity}
	rig.apply_master()
	var air := bench.air
	air.rain_goal = values.rain_level if values.rain else 0.0
	air.dust = values.dust
	air.depth = 1.0 if values.parallax else 0.0
	air.lighting = values.lighting
	air.changed = true
	bench.move_view(bench.zoom, bench.offset)
	_rain_sound.set_intensity(air.rain_goal if values.rain_sound else 0.0, values.output_level)
	Kit.sync(_settings)


# Dialogs

func _ask(title: String, text: String, confirm: String, action: Callable) -> void:
	_close_dialog()
	_dialog = ColorRect.new()
	_dialog.color = Color(0, 0, 0, 0.5)
	_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var card := Kit.panel(Look.raised(Look.color("panel"), 16, Look.color("border", 0.6), Vector2(22, 20)))
	card.custom_minimum_size.x = 440
	center.add_child(card)
	var box := Kit.column(14)
	card.add_child(box)
	box.add_child(Look.text(title, 17, "text", Look.BOLD, true))
	box.add_child(Look.text(text, 13, "secondary", Look.MEDIUM, true))
	var line := Kit.row(10)
	line.add_child(Kit.button("Cancelar", _close_dialog))
	var accept := Kit.button(confirm, func() -> void:
		_close_dialog()
		action.call())
	accept.add_theme_stylebox_override("normal", Look.box(Look.color("active"), 8, Look.color("accent", 0.8), Vector2(12, 8)))
	line.add_child(accept)
	box.add_child(line)
	_dialog.z_index = 30
	add_child(_dialog)
	accept.grab_focus()


func _close_dialog() -> void:
	if _dialog:
		_dialog.queue_free()
		_dialog = null
		bench.grab_focus()


func _review(from: Port, to: Port, verdict: Compatibility.Verdict) -> void:
	if verdict.damage:
		_ask("%s · risco de dano" % verdict.damage.name(), verdict.reason, "Simular dano", func() -> void: rig.apply_damage(verdict.damage))
	else:
		_ask("Revisar ligação", "\n\n".join(verdict.warnings), "Conectar", func() -> void: rig.connect_ports(from, to))


# Projects and files

func _choose_file(mode: FileDialog.FileMode, title: String, filters: Array, action: Callable, suggestion := "") -> void:
	var dialog := FileDialog.new()
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = mode
	dialog.title = title
	dialog.filters = PackedStringArray(filters)
	dialog.current_file = suggestion
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	dialog.file_selected.connect(func(path: String) -> void:
		action.call(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(860, 560))


func _choose_project() -> void:
	_choose_file(FileDialog.FILE_MODE_OPEN_FILE, "Abrir projeto", ["*.audiolab,*.json ; Projeto do Audio Lab"], open_project)


func _choose_destination() -> void:
	_choose_file(FileDialog.FILE_MODE_SAVE_FILE, "Exportar projeto", ["*.audiolab ; Projeto do Audio Lab"], save_project, _opened_path.get_file() if _opened_path != "" else "Meu sistema.audiolab")


func _choose_audio(device: Device) -> void:
	_choose_file(FileDialog.FILE_MODE_OPEN_FILE, "Carregar áudio", ["*.mp3,*.wav,*.flac,*.ogg ; Áudio"], func(path: String) -> void: load_audio(device, path))


func open_project(path: String) -> void:
	bench.cancel()
	bench.select([])
	if not project.open(rig, path):
		say(project.error)
		return
	_opened_path = path
	history.clear()
	_adopt_acoustics()
	_apply_scene()
	_restore_view()
	_autosave()
	say(project.warnings[0] if not project.warnings.is_empty() else "Projeto aberto.")


func save_project(path: String) -> void:
	if path.get_extension() == "":
		path += ".audiolab"
	if project.save(rig, path):
		_opened_path = path
		say("Projeto exportado em %s." % path.get_file())
	else:
		say("Não foi possível gravar o projeto nesse local.")


func _ask_new() -> void:
	if rig.devices.is_empty():
		return
	_ask("Começar um projeto novo?", "Todos os aparelhos e cabos da sala serão retirados. Exporte o projeto antes se quiser guardá-lo.", "Começar", func() -> void:
		bench.select([])
		for device in rig.devices.duplicate():
			rig.remove_device(device)
		project.carried = {"devices": [], "connections": [], "vinyls": [], "albums": []}
		_opened_path = ""
		history.clear()
		bench.opening_view()
		_autosave())


func load_audio(device: Device, path: String) -> void:
	if device not in rig.devices:
		return
	if not rig.load_file(device, FileAccess.get_file_as_bytes(path), path.get_file()):
		say("Esse arquivo não pôde ser lido. Use MP3, WAV, FLAC ou OGG.")


func _on_files_dropped(files: PackedStringArray) -> void:
	var path := files[0]
	if path.get_extension().to_lower() in ["audiolab", "json"]:
		open_project(path)
		return
	var sources := bench.selected.filter(func(device: Device) -> bool: return device.is_source())
	if sources.is_empty():
		say("Selecione uma fonte de áudio e solte o arquivo de novo.")
	else:
		load_audio(sources[0], path)


func _save_soon() -> void:
	_save_timer.start()


func _autosave() -> void:
	_save_timer.stop()
	if not project.autosave(rig, storage):
		say("Não foi possível salvar o projeto automaticamente.")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			bench.cancel()
			_autosave()
			for device in rig.devices.duplicate(): # Devices, ports and circuits refer to each other.
				rig.remove_device(device)
			get_tree().quit()
		NOTIFICATION_WM_DPI_CHANGE:
			if is_inside_tree():
				_match_screen()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			Engine.max_fps = 20
		NOTIFICATION_APPLICATION_FOCUS_IN:
			Engine.max_fps = 0


# Every frame and keyboard

func _process(delta: float) -> void:
	rig.tick(delta)
	_meter_time += delta
	if _meter_time >= 0.08:
		_meter_time = 0.0
		rig.measure()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and bench.is_dragging_new():
		bench.follow(event)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	var key := event as InputEventKey
	var command := key.is_command_or_control_pressed()
	var used := true
	match key.keycode:
		KEY_ESCAPE:
			if _dialog:
				_close_dialog()
			elif _settings.visible:
				_settings.visible = false
			else:
				bench.cancel()
		KEY_DELETE, KEY_BACKSPACE when not _dialog:
			bench.delete_selection()
		KEY_Z when command:
			bench.cancel()
			if key.shift_pressed:
				history.redo()
			else:
				history.undo()
		KEY_S when command: _choose_destination()
		KEY_O when command: _choose_project()
		KEY_N when command: _ask_new()
		KEY_A when command: bench.select(rig.devices.duplicate())
		_: used = false
	if used:
		get_viewport().set_input_as_handled()
