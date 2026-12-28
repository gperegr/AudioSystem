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

var _spotify := Spotify.new()
var _rain_sound := RainSound.new(rig)
var _panels := Control.new()
var _catalog: Catalog
var _inspector: Inspector
var _fine: FineControl ## Open over a knob.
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
var _home: HomeMenu ## Open at the start and from the brand in the top bar.
var _music := MenuMusic.new(rig)
var _sounds := InterfaceSounds.new(rig)
var _equipment_sounds := EquipmentSounds.new(rig)
var _calibration: Calibration
var _drift := 0.0
var _guide: Guide
var _spotlight := Guide.Spotlight.new()
var _opened_path := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_match_screen()
	_fit_window()
	Look.apply_room("loftIllustrated", "dusk")
	preferences.load_saved()
	English.use(preferences.values.language)
	rig.records.spotify = _spotify
	add_child(_spotify)
	project.open_autosave(rig, storage)
	Look.apply_room(project.ui.canvasBackdrop, project.ui.canvasTime, project.ui.canvasTheme)
	add_child(bench)
	_panels.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.z_index = 20 # Over everything on the bench.
	add_child(_panels)
	_spotlight.z_index = 25
	add_child(_spotlight)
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
	add_child(PanelSounds.new(_sounds))
	_start_sound()
	resized.connect(_arrange)
	_arrange()
	open_home()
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
		if not _home:
			project.view = {"x": bench.offset.x, "y": bench.offset.y, "zoom": bench.zoom})
	bench.message.connect(say)
	bench.reviewed.connect(_review)
	bench.dropped_outside.connect(func(devices: Array) -> void:
		history.remove(devices)
		bench.select([]))
	bench.discarded_at.connect(func(place: Vector2) -> void: add_child(DustCloud.new(place)))
	bench.moving.connect(func(count: int, dragging: bool) -> void: _catalog.offer_discard(count, dragging))
	bench.fine_wanted.connect(_open_fine)
	bench.view_changed.connect(_close_fine)
	bench.put_away.connect(func(item: Records.Item, place: Dictionary) -> void:
		history.put_away(item, place)
		say("Disco guardado na capa do álbum." if item.is_disc else "Álbum guardado na coleção."))
	bench.carrying.connect(func(item: Records.Item) -> void: _catalog.offer(item))
	rig.records.notice.connect(say)
	bench.sounded.connect(_sounds.play)
	bench.humming.connect(_sounds.hum)
	rig.cable_added.connect(func(_cable: Cable) -> void: _sounds.play("connect"))
	rig.cable_removed.connect(func(_cable: Cable) -> void: _sounds.play("disconnect"))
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
	_inspector = Inspector.new(rig, preferences)
	_inspector.picked.connect(func(device: Device) -> void: bench.select([device]))
	_inspector.notice.connect(say)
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
	_settings = _make_settings(true)
	_settings.visible = false
	_settings.guide_requested.connect(func() -> void:
		_settings.visible = false
		_open_guide())
	_settings.examples_requested.connect(func() -> void:
		_settings.visible = false
		_show_examples())
	_settings.clear_requested.connect(func() -> void:
		_settings.visible = false
		_ask_new())
	_settings.section_toggled.connect(_arrange)
	_panels.add_child(_settings)
	if _guide:
		var place := [_guide.topic, _guide.step]
		_guide = _make_guide()
		_guide.move_to(place[0], place[1])
	_toast = Kit.panel(Look.raised(Look.color("top"), 10, Look.color("border", 0.7), Vector2(16, 10)))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast.add_child(Look.text("", 13))
	_panels.add_child(_toast)
	_sync_toolbar()
	if _home:
		_home = _make_home()


func _make_settings(in_studio: bool) -> SettingsPanel:
	var result := SettingsPanel.new(project, preferences, in_studio)
	result.scene_changed.connect(_on_scene_changed)
	result.calibration_requested.connect(_calibrate)
	result.preference_changed.connect(func(key: String, value: Variant) -> void:
		if key == "language":
			_use_language(value)
			return
		preferences.store(key, value)
		_apply_preferences())
	return result


func _use_language(language: String) -> void:
	preferences.store("language", language)
	English.use(language)
	bench.propagate_call("queue_redraw") # Lettering and displays of the equipment.
	Kit.sync(_panels)
	_arrange.call_deferred()


func _make_top_bar() -> Control:
	var bar := Kit.panel(Look.box(Look.color("top"), 0, Color.TRANSPARENT, Vector2(14, 8)))
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size.y = TOP
	var line := Kit.row(6)
	bar.add_child(line)
	var brand := Button.new()
	brand.icon = Icons.get_icon("mark", 26)
	brand.text = "Audio Lab"
	brand.tooltip_text = "Menu inicial"
	brand.focus_mode = Control.FOCUS_NONE
	brand.add_theme_font_override("font", Look.BOLD)
	brand.add_theme_font_size_override("font_size", 16)
	brand.add_theme_constant_override("h_separation", 9)
	for state in ["normal", "hover", "pressed"]:
		brand.add_theme_stylebox_override(state, Look.box(Look.color("hover", 0.6) if state == "hover" else Color.TRANSPARENT, 8, Color.TRANSPARENT, Vector2(6, 4)))
		brand.add_theme_color_override("icon_%s_color" % state, Look.color("accent"))
	brand.pressed.connect(open_home)
	line.add_child(brand)
	line.add_child(Kit.spacer())
	line.add_child(Kit.icon_button("new", "Novo projeto", _ask_new))
	line.add_child(Kit.icon_button("open", "Abrir projeto (⌘O)", _choose_project))
	line.add_child(Kit.icon_button("save", "Exportar projeto (⌘S)", _choose_destination))
	line.add_child(Kit.icon_button("settings", "Configurações", func() -> void:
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
	line.add_child(Kit.icon_button("fit", "Enquadrar a seleção ou tudo (C)", bench.fit))
	line.add_child(Kit.icon_button("zoom_out", "Diminuir zoom", func() -> void: bench.zoom_at(bench.zoom / 1.15, bench.size / 2.0)))
	_zoom_label = Look.text("%d%%" % roundi(bench.zoom * 100.0), 12, "text", Look.SEMIBOLD)
	_zoom_label.custom_minimum_size.x = 44
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(_zoom_label)
	line.add_child(Kit.icon_button("zoom_in", "Aumentar zoom", func() -> void: bench.zoom_at(bench.zoom * 1.15, bench.size / 2.0)))
	_status_label = Look.text("", 12, "secondary")
	_status_label.custom_minimum_size.x = 116
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(_status_label)
	_eye = Kit.icon_button("eye", "Ocultar cabos", func() -> void: _on_scene_changed("hideCables", not project.ui.hideCables))
	line.add_child(_eye)
	return bar


func _arrange() -> void:
	for child: Control in _panels.get_children(): # The start menu has the room to itself.
		if child not in [_toast, _settings, _inspector] and not child.is_queued_for_deletion():
			child.visible = child == _home if _home else true
	bench.bare = _home != null
	bench.position = Vector2.ZERO if _home else Vector2(0, TOP)
	bench.size = size if _home else Vector2(size.x, maxf(100.0, size.y - TOP - Catalog.HEIGHT + Catalog.INSET))
	_catalog.position = Vector2(0, size.y - Catalog.HEIGHT)
	_catalog.size = Vector2(size.x, Catalog.HEIGHT)
	_toolbar.reset_size()
	_toolbar.position = Vector2(roundf((size.x - _toolbar.size.x) / 2.0), TOP + GAP)
	_settings.fit(bench.size.y - GAP * 2.0)
	_settings.position = Vector2(size.x - _settings.size.x - GAP, TOP + GAP)
	_place_inspector()
	if _guide:
		_guide.reset_size()
		_guide.position = Vector2(GAP, TOP + GAP)
	_toast.reset_size()
	_toast.position = Vector2(roundf((size.x - _toast.size.x) / 2.0), (size.y if _home else size.y - Catalog.HEIGHT + Catalog.INSET) - _toast.size.y - GAP)


## Beside the selected device, wherever there is room; the properties of a cable stay at the right.
func _place_inspector() -> void:
	if not _inspector.visible:
		return
	var left := size.x - Inspector.WIDTH - GAP
	var device: Device = bench.selected[0] if bench.selected.size() == 1 and not bench.selected_cable else null
	var beside := bench.seen(device) if device else Rect2()
	if device:
		var gap := 16.0
		if left >= beside.end.x + gap:
			left = beside.end.x + gap
		elif beside.position.x - Inspector.WIDTH - gap >= GAP:
			left = beside.position.x - Inspector.WIDTH - gap
		else:
			left = clampf(beside.get_center().x - Inspector.WIDTH / 2.0, GAP, left)
		left = maxf(left, GAP)
	var top := TOP + GAP
	if left < _toolbar.position.x + _toolbar.size.x + GAP and left + Inspector.WIDTH > _toolbar.position.x - GAP:
		top += _toolbar.size.y + GAP
	var bottom := bench.position.y + bench.size.y - GAP
	_inspector.fit(bottom - top)
	_inspector.position = Vector2(left, clampf(beside.get_center().y - _inspector.size.y / 2.0, top, bottom - _inspector.size.y) if device else top).round()


func _open_fine(device: Device, control: Dictionary) -> void:
	_close_fine()
	_fine = FineControl.new(rig, device, control)
	_panels.add_child(_fine)
	_fine.reset_size()
	var seen := bench.seen(device)
	var knob := Rect2(seen.position + Vector2(control.rect[0], control.rect[1]) * bench.zoom, Vector2(control.rect[2], control.rect[3]) * bench.zoom)
	_fine.position = Vector2(clampf(knob.get_center().x - _fine.size.x / 2.0, 8.0, size.x - _fine.size.x - 8.0), clampf(knob.position.y - _fine.size.y - 10.0, TOP + 8.0, size.y - _fine.size.y - 8.0))


func _close_fine() -> void:
	if _fine:
		_fine.visible = false
		_fine.queue_free()
		_fine = null


func _restore_view() -> void:
	if _home:
		_frame_home()
		return
	var saved := project.view
	if saved.get("zoom") is float and saved.get("x") is float and saved.get("y") is float:
		bench.move_view(saved.zoom, Vector2(saved.x, saved.y))
	else:
		bench.opening_view()


func _show_selection() -> void:
	_close_fine()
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
	_status_label.text = "Cabo selecionado" if bench.selected_cable else ("%d selecionados" if count > 1 else "%d selecionado") % count if count else ("%d aparelho" if rig.devices.size() == 1 else "%d aparelhos") % rig.devices.size()
	_eye.icon = Icons.get_icon("eye_off" if project.ui.hideCables else "eye", 18)
	_eye.tooltip_text = "Mostrar cabos" if project.ui.hideCables else "Ocultar cabos"


func say(text: String) -> void:
	_toast.get_child(0).text = text
	_toast.visible = true
	_toast_timer.start()
	_arrange()


# Start menu

func open_home() -> void:
	bench.cancel()
	bench.select([])
	stop_guide()
	_settings.visible = false
	HomeMenu.in_settings = false
	if _home:
		_home.queue_free()
	_home = _make_home()
	_arrange()
	_frame_home()
	_play_music()


func enter_studio() -> void:
	if not _home:
		return
	_home.visible = false
	_home.queue_free()
	_home = null
	_music.stop()
	get_tree().create_timer(0.5).timeout.connect(_music.silence)
	_arrange()
	bench.opening_view()
	bench.grab_focus()
	if not preferences.values.calibrated:
		_calibrate()
	else:
		_invite()


func _invite() -> void:
	if not preferences.values.invited:
		preferences.store("invited", true)
		_offer_guide()


## Listening adjustment with headphones, step by step.
func _calibrate() -> void:
	if _calibration:
		return
	_settings.visible = false
	_calibration = Calibration.new(rig, preferences, project, _sounds)
	_calibration.changed.connect(func() -> void:
		_apply_preferences()
		_apply_sounds())
	_calibration.finished.connect(func() -> void:
		_calibration.visible = false
		_calibration.queue_free()
		_calibration = null
		preferences.store("calibrated", true)
		_save_soon()
		if not _home:
			bench.grab_focus()
			_invite())
	add_child(_calibration)


func _make_home() -> HomeMenu:
	var settings := _make_settings(false)
	var result := HomeMenu.new(project, preferences, settings, not rig.devices.is_empty())
	_panels.add_child(result)
	result.entered.connect(enter_studio)
	result.new_requested.connect(_ask_new)
	result.open_requested.connect(_choose_project)
	result.scene_changed.connect(_on_scene_changed)
	result.showcase_requested.connect(func() -> void: _confirm_example(Example.named(Example.SHOWCASE)))
	result.guide_requested.connect(func() -> void:
		preferences.store("invited", true)
		enter_studio()
		_offer_guide())
	result.language_chosen.connect(_use_language)
	result.music_toggled.connect(func(on: bool) -> void:
		preferences.store("music", on)
		if on and preferences.values.music_volume <= 0.0:
			preferences.store("music_volume", Preferences.DEFAULTS.music_volume)
		_play_music())
	result.music_volume_changed.connect(func(value: float) -> void:
		preferences.store("music_volume", value)
		_play_music())
	return result


func _play_music() -> void:
	if _home and preferences.values.music and preferences.values.music_volume > 0.0:
		_music.play(preferences.values.music_volume)
	else:
		_music.stop()


## The system stands in the open right-hand side of the menu; an empty room drifts slowly instead.
func _frame_home() -> void:
	if rig.devices.is_empty():
		_drift_home(0.0)
		return
	var bounds := rig.devices[0].rect()
	for device in rig.devices:
		bounds = bounds.merge(device.rect())
	var area := Rect2(size.x * 0.3, size.y * 0.06, size.x * 0.66, size.y * 0.82)
	var goal := minf(1.0, minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y))
	bench.move_view(goal, area.get_center() - bounds.get_center() * goal)


func _drift_home(delta: float) -> void:
	_drift += delta
	var world := Placement.world_size()
	var phase := 0.5 - 0.5 * cos(_drift * PI / 48.0)
	var goal := maxf(size.x / world.x, size.y / world.y) * lerpf(1.25, 1.36, phase)
	bench.move_view(goal, size / 2.0 - world * Vector2(lerpf(0.54, 0.57, phase), 0.6) * goal)


# Guided access and examples

func _offer_guide() -> void:
	_show_dialog("Quer conhecer o programa?", "Aprenda montando: conexões, Spotify, entrada externa e MP3.", [["Agora não", Callable()], ["Começar tutorial", start_guide]])


func _open_guide() -> void:
	var again := func() -> void: start_guide()
	if preferences.values.guide[0] + preferences.values.guide[1] == 0 or _guide:
		again.call()
	else:
		_show_dialog("Acesso guiado", "Pratique no projeto atual. As alterações que você fizer ficam na montagem.", [["Agora não", Callable()], ["Recomeçar", again], ["Continuar", start_guide.bind(preferences.values.guide)]])


func start_guide(from: Array = [0, 0]) -> void:
	stop_guide()
	_guide = _make_guide()
	var lesson := clampi(from[0], 0, Guide.TOPICS.size() - 1)
	_guide.move_to(lesson, clampi(from[1], 0, Guide.TOPICS[lesson].steps.size() - 1))
	_arrange()


func stop_guide() -> void:
	if _guide:
		_guide.visible = false
		_guide.queue_free()
		_guide = null
		_spotlight.show_at(Rect2())


func _make_guide() -> Guide:
	var result := Guide.new(rig, func() -> Array: return bench.selected)
	result.closed.connect(stop_guide)
	result.moved.connect(func(place: Array) -> void: preferences.store("guide", place))
	result.finished.connect(func() -> void:
		preferences.store("guide", [0, 0])
		stop_guide()
		_show_dialog("Tutorial concluído", "Sua montagem fica no projeto. As montagens de exemplo estão nas configurações.", [["Fechar", Callable()]]))
	_panels.add_child(result)
	return result


func _follow_guide() -> void:
	var target: Variant = _guide.check()
	var area := Rect2()
	if target is Device:
		area = Rect2(bench.position + bench.offset + target.position * bench.zoom, target.size * bench.zoom).intersection(Rect2(bench.position, bench.size).grow(-6.0))
	elif target is String:
		area = Rect2(_catalog.position + Vector2(Catalog.BAY + 8.0, Catalog.INSET + 8.0), _catalog.size - Vector2(Catalog.BAY + 16.0, Catalog.INSET + 14.0)) if target == "catalog" else Rect2(_inspector.position, _inspector.size)
	_spotlight.z_index = 19 if target is Device else 25 # The bench is behind the panels.
	_spotlight.show_at(area)


func _show_examples() -> void:
	var cards := Kit.column(8)
	for spec: Dictionary in Example.available():
		var card := Kit.button("", func() -> void: _confirm_example(spec))
		card.custom_minimum_size.y = 74
		card.accessibility_name = spec.name
		var line := Kit.row(14)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture := HomeMenu.make_mark(24)
		picture.texture = Icons.get_icon(spec.icon, 24)
		line.add_child(picture)
		var words := Kit.column(2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(Look.text(spec.name, 13, "text", Look.SEMIBOLD))
		words.add_child(Look.text(spec.diagram, 12, "secondary"))
		words.add_child(Look.text(spec.needs, 11, "muted"))
		line.add_child(words)
		card.add_child(line)
		cards.add_child(card)
	_show_dialog("Montagens de exemplo", "Cada exemplo substitui a montagem atual.", [["Fechar", Callable()]], cards)


func _confirm_example(spec: Dictionary) -> void:
	if rig.devices.is_empty():
		_load_example(spec)
	else:
		_ask("Substituir a montagem?", "Todo o conteúdo da sala será removido para carregar “%s”. Exporte seu projeto antes se quiser guardá-lo." % spec.name, "Substituir", _load_example.bind(spec))


func _load_example(spec: Dictionary) -> void:
	_clear_bench()
	var gear := Example.build(rig, spec)
	history.clear()
	if spec.has("time"):
		project.ui.canvasTheme = "scene"
		project.ui.canvasTime = spec.time
		_apply_scene()
	preferences.store("invited", true)
	enter_studio()
	bench.fit()
	if spec.has("autoplay"):
		rig.set_value(gear[spec.autoplay], "playing", true)
	else:
		bench.select([gear[0]])
	_autosave()
	_show_dialog(spec.name, spec.hint, [["Explorar", Callable()]])


# Room and listening

func _on_scene_changed(key: String, value: Variant) -> void:
	project.ui[key] = value
	_apply_scene()
	_save_soon()


func _apply_scene() -> void:
	var ui := project.ui
	var before := Look.palette.duplicate()
	Look.apply_room(ui.canvasBackdrop, ui.canvasTime, ui.canvasTheme)
	bench.set_scene(ui.canvasBackdrop, ui.canvasTime, ui.canvasTheme)
	bench.grid = ui.canvasGrid
	bench.cables_hidden = ui.hideCables
	_apply_sounds()
	if Look.palette != before: # Every colour of the interface follows the room.
		var open := _settings.visible
		_build_panels()
		_settings.visible = open
		_show_selection()
	elif _home: # Marks the chosen room.
		_home.queue_free()
		_home = _make_home()
		_arrange()
	Kit.sync(_panels)
	_sync_toolbar()


## The acoustics of the room travel with the project.
func _adopt_acoustics() -> void:
	if project.ui.get("environment") is Dictionary:
		preferences.store("room", rig.room.preset)
		preferences.store("room_intensity", rig.room.intensity)


func _apply_sounds() -> void:
	_sounds.volume = project.ui.soundVolume
	_equipment_sounds.volume = project.ui.equipmentSoundVolume


func _apply_preferences() -> void:
	var values := preferences.values
	rig.output_level = values.output_level
	rig.tone = {"bass": values.bass, "treble": values.treble}
	rig.room = {"preset": values.room, "intensity": values.room_intensity}
	rig.apply_master()
	var air := bench.air
	air.rain_goal = values.rain_level if values.rain else 0.0
	var plain: bool = values.quality == "low"
	air.dust = 0.0 if plain else values.dust
	RenderingServer.global_shader_parameter_set(&"texture_detail", 0.0 if plain else 1.0)
	air.depth = 1.0 if values.parallax else 0.0
	air.lighting = values.lighting and not plain
	air.changed = true
	bench.move_view(bench.zoom, bench.offset)
	Compatibility.guided = values.guided
	bench.hints = values.hints
	bench.right_angles = values.right_angles
	_rain_sound.set_intensity(air.rain_goal if values.rain_sound and not air.plain else 0.0, values.output_level)
	Kit.sync(_panels)


# Dialogs

## "buttons" are [label, action]; the last one is the suggestion. Every button closes the dialog first.
func _show_dialog(title: String, text: String, buttons: Array, content: Control = null) -> void:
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
	if content:
		box.add_child(content)
	var line := Kit.row(10)
	var last: Button
	for each: Array in buttons:
		last = Kit.button(each[0], func() -> void:
			_close_dialog()
			if each[1].is_valid():
				each[1].call())
		line.add_child(last)
	last.add_theme_stylebox_override("normal", Look.box(Look.color("active"), 8, Look.color("accent", 0.8), Vector2(12, 8)))
	box.add_child(line)
	_dialog.z_index = 30
	add_child(_dialog)
	last.grab_focus()


func _ask(title: String, text: String, confirm: String, action: Callable) -> void:
	_show_dialog(title, text, [["Cancelar", Callable()], [confirm, action]])


func _close_dialog() -> void:
	if _dialog:
		_dialog.visible = false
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
	_sounds.volume = 0.0 # Everything is unplugged and plugged at once.
	var opened := project.open(rig, path)
	_apply_sounds()
	if not opened:
		say(project.error)
		return
	_opened_path = path
	history.clear()
	_adopt_acoustics()
	enter_studio()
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
		enter_studio()
		return
	_ask("Nova montagem", "Substituir a montagem atual? Exporte uma cópia se quiser guardá-la.", "Começar nova montagem", func() -> void:
		_clear_bench()
		_autosave()
		enter_studio()
		bench.opening_view())


func _clear_bench() -> void:
	bench.select([])
	_sounds.volume = 0.0
	for device in rig.devices.duplicate():
		rig.remove_device(device)
	_apply_sounds()
	rig.records.clear()
	project.carried = {"devices": [], "connections": []}
	_opened_path = ""
	history.clear()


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
	var sources := bench.selected.filter(func(device: Device) -> bool: return device.takes_files())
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
	_place_inspector()
	_equipment_sounds.tick(delta)
	_meter_time += delta
	if _meter_time >= 0.08:
		_meter_time = 0.0
		rig.measure()
		if _guide:
			_follow_guide()
	if _home and rig.devices.is_empty():
		_drift_home(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and bench.is_dragging_new():
		bench.follow(event)
	if _fine and event is InputEventMouseButton and event.pressed and not _fine.get_global_rect().has_point(event.position):
		_close_fine()
	elif _fine and event is InputEventMouseButton and not event.pressed:
		_fine.focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	var key := event as InputEventKey
	var command := key.is_command_or_control_pressed()
	var used := true
	if _calibration:
		if key.keycode == KEY_ESCAPE:
			_calibration.finished.emit()
			get_viewport().set_input_as_handled()
		return
	if _home and not _dialog and not (command and key.keycode == KEY_O):
		if key.keycode == KEY_ESCAPE:
			_home.go_back()
			get_viewport().set_input_as_handled()
		return
	match key.keycode:
		KEY_ESCAPE:
			if _fine:
				_close_fine()
			elif _dialog:
				_close_dialog()
			elif _guide:
				stop_guide()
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
		KEY_C when not command and not _dialog: bench.fit()
		KEY_O when not command and not _dialog: bench.organize()
		_: used = false
	if used:
		get_viewport().set_input_as_handled()
