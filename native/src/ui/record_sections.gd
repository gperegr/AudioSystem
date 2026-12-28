class_name RecordSections
extends RefCounted
## Properties of the Spotify collection and of a turntable that carries one of its records.

const TRACK_HEIGHT := 34.0
const LIST_HEIGHT := 260.0

var disc: Records.Item ## Record on this turntable.

var _panel: Inspector
var _rig: Rig
var _device: Device
var _spotify: Spotify
var _shelf: Shelf


func _init(panel: Inspector, rig: Rig, device: Device) -> void:
	_panel = panel
	_rig = rig
	_device = device
	_spotify = rig.records.spotify
	disc = rig.records.on_platter(device)


func _say(trouble: String) -> void:
	if trouble:
		_rig.records.notice.emit(trouble)


# Collection

func add_collection() -> void:
	if _device.type != Shelf.TYPE or _spotify == null:
		return
	_shelf = Shelf.new(_device, _rig.records)
	var box := _panel.section("Coleção de discos")
	var write := func(change: Callable) -> Callable: return func(value: Variant) -> void:
		change.call(value)
		_rig.edited.emit()
	box.add_child(Kit.choices(Shelf.NAMES.keys().map(func(mode: String) -> Array: return [mode, Shelf.NAMES[mode]]), 2, _shelf.mode, write.call(_shelf.set_mode)))
	var title := Look.text("", 14, "text", Look.BOLD, true)
	var subtitle := Look.text("", 12, "secondary", Look.MEDIUM, true)
	var status := Look.text("", 12, "accent", Look.SEMIBOLD, true)
	for line: Label in [title, subtitle, status]:
		box.add_child(line)
	var connect := Kit.button("CONECTAR SPOTIFY", _spotify.login)
	var leave := Kit.button("DESCONECTAR SPOTIFY", _spotify.logout)
	box.add_child(connect)
	box.add_child(leave)
	var help := Look.text("Os discos tocam pelo aplicativo do Spotify deste Mac, com uma conta Premium. Se a página do Spotify recusar o endereço de retorno, cadastre %s no painel do Spotify para desenvolvedores." % Spotify.return_address(), 11, "muted", Look.MEDIUM, true)
	box.add_child(help)
	box.add_child(Look.text("Ordenar", 12, "secondary"))
	var sorts := {}
	for mode: String in Shelf.SORTS:
		sorts[mode] = Kit.choices(Shelf.SORTS[mode].keys().map(func(key: String) -> Array: return [key, Shelf.SORTS[mode][key]]), 2, func() -> String: return _device.state.coverflowCollections[mode].sort, write.call(_shelf.set_sort))
		box.add_child(sorts[mode])
	var place := Kit.slider("Posição na coleção", 0.0, 1.0, 1.0, _shelf.center, func(value: float) -> void:
		_shelf.move_to(value)
		_rig.records.changed.emit(), func(_value: float) -> String: return _shelf.count(), _rig.edited.emit)
	box.add_child(place)
	var bar: HSlider = place.get_child(1)
	_watch(box, func() -> void:
		title.text = _shelf.title()
		subtitle.text = _shelf.subtitle()
		status.text = _shelf.message()
		status.visible = status.text != ""
		connect.visible = not _spotify.connected()
		help.visible = connect.visible
		leave.visible = not connect.visible
		for mode: String in sorts:
			sorts[mode].visible = mode == _shelf.mode()
		bar.max_value = maxf(1.0, _shelf.albums().size() - 1.0)
		bar.editable = _shelf.albums().size() > 1
		Kit.sync(box))


## Runs now and whenever the account or the records change, while "box" is shown.
func _watch(box: Control, update: Callable) -> void:
	for source: Signal in [_spotify.changed, _rig.records.changed]:
		source.connect(update)
		box.tree_exiting.connect(source.disconnect.bind(update), CONNECT_ONE_SHOT)
	update.call()


# Record on a turntable

func add_record() -> void:
	if _spotify == null:
		return
	var box := _panel.section("Spotify")
	box.add_child(Look.text(disc.name, 13, "text", Look.BOLD, true))
	var track := Look.text("", 12, "secondary", Look.MEDIUM, true)
	box.add_child(track)
	var ours := func() -> bool: return _spotify.playback().get("context") == disc.uri
	var ready := func() -> bool: return ours.call() and _spotify.playback().get("duration", 0.0) > 0.0
	var time := func() -> float: return _spotify.position() if ours.call() else 0.0
	var wanted := [-1.0]
	var bar := Kit.slider("", 0.0, 1.0, 0.1, func() -> float: return time.call() if wanted[0] < 0.0 else wanted[0], func(value: float) -> void: wanted[0] = value,
		func(value: float) -> String: return "%s / %s" % [Readout.time(value), Readout.time(_spotify.playback().get("duration", 0.0) if ours.call() else 0.0)])
	var slider: HSlider = bar.get_child(1)
	var jump := func() -> void:
		if wanted[0] >= 0.0:
			var goal: float = wanted[0]
			wanted[0] = -1.0
			_say(await _spotify.seek(goal))
	slider.drag_ended.connect(func(_changed: bool) -> void: jump.call())
	box.add_child(bar)
	var line := Kit.row(6)
	var play := Kit.icon_button("play", "Reproduzir", func() -> void:
		if _device.powered:
			_rig.set_value(_device, "playing", not _device.state.playing)
		else:
			_say("Ligue o toca-discos para reproduzir."))
	line.add_child(play)
	var back := Kit.icon_button("back", "Retroceder 10 segundos", func() -> void: _say(await _spotify.seek(_spotify.position() - 10.0)))
	var forward := Kit.icon_button("forward", "Avançar 10 segundos", func() -> void: _say(await _spotify.seek(_spotify.position() + 10.0)))
	var repeat := Kit.icon_button("repeat", "Repetir faixa", func() -> void: _say(await _spotify.set_repeat(not _spotify.playback().get("repeat", false))))
	var shuffle := Kit.icon_button("shuffle", "Ordem aleatória", func() -> void: _say(await _spotify.set_shuffle(not _spotify.playback().get("shuffle", false))))
	for button: Button in [back, forward, repeat, shuffle]:
		line.add_child(button)
	repeat.toggle_mode = true
	shuffle.toggle_mode = true
	box.add_child(line)
	_panel.follow(func() -> void:
		slider.max_value = maxf(0.1, _spotify.playback().get("duration", 0.0) if ours.call() else 0.0)
		slider.editable = ready.call()
		Kit.sync(bar))
	_watch(box, func() -> void:
		var name: String = _spotify.playback().get("track", "") if ours.call() else ""
		track.text = name if name else "Aguardando faixa do Spotify"
		play.icon = Icons.get_icon("pause" if _device.state.playing else "play", 18)
		play.tooltip_text = "Pausar" if _device.state.playing else "Reproduzir"
		for button: Button in [back, forward, repeat, shuffle]:
			button.disabled = not ready.call()
		repeat.set_pressed_no_signal(_spotify.playback().get("repeat", false))
		shuffle.set_pressed_no_signal(_spotify.playback().get("shuffle", false)))
	_panel.follow(func() -> void: play.icon = Icons.get_icon("pause" if _device.state.playing else "play", 18))
	_add_tracks()


func _add_tracks() -> void:
	var box := _panel.section("Faixas do disco")
	var list := Kit.column(2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	var note := Look.text("Carregando faixas…" if _spotify.connected() else "Conecte ao Spotify para ver as faixas.", 12, "secondary", Look.MEDIUM, true)
	box.add_child(note)
	box.add_child(scroll)
	if not _spotify.connected():
		return
	var tracks: Variant = await _spotify.load_tracks(disc.uri)
	if not is_instance_valid(box) or not box.is_inside_tree():
		return
	if tracks is String:
		note.text = tracks
		return
	note.visible = tracks.any(func(each: Variant) -> bool: return each != null) == false
	note.text = "Nenhuma faixa disponível neste disco."
	var buttons := {}
	for each: Variant in tracks:
		if each == null:
			continue
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size.y = TRACK_HEIGHT
		button.accessibility_name = each.name
		button.add_theme_stylebox_override("normal", Look.box(Color.TRANSPARENT, 6))
		button.pressed.connect(func() -> void: _rig.records.choose(_device, each.index))
		var words := Kit.row(8)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(Look.text("%02d" % (each.index + 1), 11, "muted", Look.MONO))
		var title := Look.text(each.name, 12, "text")
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(title)
		words.add_child(Look.text(Readout.time(each.seconds), 11, "secondary", Look.MONO))
		button.add_child(words)
		list.add_child(button)
		buttons[each.uri] = button
	scroll.custom_minimum_size.y = minf(LIST_HEIGHT, buttons.size() * (TRACK_HEIGHT + 2.0))
	_watch(list, func() -> void:
		var now: String = _spotify.playback().get("track_uri", "") if _spotify.playback().get("context") == disc.uri else ""
		for uri: String in buttons:
			buttons[uri].set_pressed_no_signal(uri == now))
