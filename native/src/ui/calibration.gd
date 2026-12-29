class_name Calibration
extends ColorRect
## Listening adjustment with headphones: six short steps with sounds to judge by ear.

signal changed ## A level was written to the preferences or to the project.
signal finished

const STEPS := [
	["Som forte", "Toque e ajuste até soar forte e confortável.", "volume"],
	["Detalhe sutil", "Sem mexer no volume do fone, o detalhe deve ser audível.", "detail"],
	["Esquerda e direita", "Os dois lados devem soar equilibrados.", "stereo"],
	["Graves", "Ajuste até sentir o corpo do som, sem abafar os detalhes.", "bass_wave"],
	["Agudos", "Ajuste até ouvir os detalhes, sem aspereza.", "treble_wave"],
	["Sons de interação", "Ajuste o controle e toque para ouvir. Pare quando ficar confortável.", "touch"],
]
const ANSWERS := [["Baixo", "Bom", "Alto"], ["Não ouvi", "Ouvi", "Alto"]]
const TONES := [ ## [frequency, delay, level, side] of each step.
	[[440.0, 0.0, 0.24, 0.0], [660.0, 0.72, 0.2, 0.0]],
	[[900.0, 0.0, 0.024, 0.0], [1200.0, 0.72, 0.021, 0.0]],
	[[520.0, 0.0, 0.06, -1.0], [620.0, 0.72, 0.06, 1.0]],
	[[90.0, 0.0, 0.12, 0.0], [140.0, 0.72, 0.1, 0.0]],
	[[3200.0, 0.0, 0.025, 0.0], [4800.0, 0.72, 0.02, 0.0]],
]
const LOOPED := [0, 1, 3, 4]
const TONE_SECONDS := 0.55
const REPEAT := 1.69
const STAGE := Vector2(396, 292)
const SLIDE := 0.39

var step := -1

var _rig: Rig
var _preferences: Preferences
var _project: ProjectFile
var _sounds: InterfaceSounds
var _player: int
var _gain: int
var _buffers := {}
var _bases := {} ## Step -> level of the app when it opened.
var _playing := false
var _window := Control.new()
var _stage: Control
var _status: Label
var _back: Button
var _skip: Button
var _play: Button
var _next: Button
var _sliding: Tween
var _preview := Timer.new()


func _init(rig: Rig, preferences: Preferences, project: ProjectFile, sounds: InterfaceSounds) -> void:
	_rig = rig
	_preferences = preferences
	_project = project
	_sounds = sounds
	_player = rig.audio.create_node("player")
	_gain = rig.audio.create_node("gain")
	rig.audio.connect_nodes(_player, _gain)
	rig.audio.connect_nodes(_gain, Rig.MASTER)
	color = Color(0, 0, 0, 0.55)
	z_index = 30
	theme = Look.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := Kit.panel(Look.raised(Look.color("panel"), 18, Look.color("border", 0.6), Vector2(26, 22)))
	center.add_child(card)
	var box := Kit.column(12)
	card.add_child(box)
	box.add_child(Look.text("Escuta com fones", 12, "accent", Look.SEMIBOLD))
	_window.custom_minimum_size = STAGE
	_window.clip_contents = true
	box.add_child(_window)
	var note := Look.text("Comece baixo e pare se incomodar. O programa não mede o volume real do fone.", 12, "secondary", Look.MEDIUM, true)
	note.custom_minimum_size.x = STAGE.x
	box.add_child(note)
	var line := Kit.row(8)
	_back = _picture_button("arrow_back", "Voltar à etapa anterior", _go_back)
	_skip = Kit.button("Pular", _finish)
	_play = Kit.button("Tocar", _toggle)
	_play.icon = Icons.get_icon("play", 16)
	_next = _picture_button("arrow", "Iniciar ajuste", _go_on)
	_next.add_theme_stylebox_override("normal", Look.box(Look.color("active"), 8, Look.color("accent", 0.8)))
	for button: Button in [_back, _skip, _play, _next]:
		button.custom_minimum_size.y = 42
		button.focus_mode = Control.FOCUS_ALL
		line.add_child(button)
	box.add_child(line)
	_preview.one_shot = true
	_preview.wait_time = 0.12
	add_child(_preview)
	_show(0)


func _ready() -> void:
	_next.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_stop()


func _exit_tree() -> void:
	_stop()
	_rig.audio.free_node(_player)
	_rig.audio.free_node(_gain)
	for buffer: int in _buffers.values():
		_rig.audio.free_audio(buffer)


static func _picture_button(icon: String, tip: String, action: Callable) -> Button:
	var button := Kit.icon_button(icon, tip, action, 42)
	button.add_theme_stylebox_override("normal", Look.box(Look.color("control"), 8, Look.color("border", 0.5)))
	return button


# Steps

func _done() -> bool:
	return step == STEPS.size()


func _go_on() -> void:
	if _sliding and _sliding.is_running():
		return
	_stop()
	if _done():
		_finish()
		return
	step += 1
	_show(1)


func _go_back() -> void:
	if _sliding and _sliding.is_running():
		return
	_stop()
	if _bases.has(step): # Its answer is given up.
		_set_level(_bases[step])
		_bases.erase(step)
	step = maxi(-1, step - 1)
	_show(-1)


func _finish() -> void:
	_stop()
	finished.emit()


func _show(direction: int) -> void:
	if step in [0, 1] and not _bases.has(step):
		_bases[step] = _preferences.values.output_level
	var old := _stage
	_stage = _make_stage()
	_window.add_child(_stage)
	_back.visible = step >= 0
	_skip.visible = not _done()
	_play.visible = step >= 0 and not _done()
	_next.icon = Icons.get_icon("check" if _done() else "arrow", 18)
	_next.tooltip_text = "Concluir" if _done() else "Próxima etapa" if step >= 0 else "Iniciar ajuste"
	_next.accessibility_name = _next.tooltip_text
	_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _done() else Control.SIZE_FILL
	if old == null:
		return
	var distance := STAGE.x * 0.18
	_stage.position.x = direction * distance
	_stage.modulate.a = 0.0
	_sliding = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sliding.tween_property(old, "position:x", -direction * distance, SLIDE)
	_sliding.tween_property(old, "modulate:a", 0.0, SLIDE)
	_sliding.tween_property(_stage, "position:x", 0.0, SLIDE)
	_sliding.tween_property(_stage, "modulate:a", 1.0, SLIDE)
	_sliding.chain().tween_callback(old.queue_free)


func _make_stage() -> Control:
	var box := Kit.column(12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var inside := step >= 0 and not _done()
	if inside:
		_centred(box, "%d/%d" % [step + 1, STEPS.size()], 12, "secondary")
	var icon := TextureRect.new()
	icon.texture = Icons.get_icon(STEPS[step][2] if inside else "check" if _done() else "sound", 44)
	icon.modulate = Look.color("accent")
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(icon)
	_centred(box, STEPS[step][0] if inside else "Pronto para ouvir" if _done() else "Ajuste a escuta", 21, "text", Look.BOLD)
	_centred(box, STEPS[step][1] if inside else "Na primeira música, confira o volume novamente." if _done() else "Fones ajudam a ouvir nuances. Pause a música e comece com volume baixo.", 13, "secondary")
	if step in [0, 1]:
		box.add_child(_make_answers())
	elif step in [3, 4]:
		var key := "bass" if step == 3 else "treble"
		box.add_child(Kit.slider(STEPS[step][0], -6.0, 6.0, 1.0, func() -> float: return _preferences.values[key], func(value: float) -> void:
			_preferences.store(key, value)
			changed.emit()
			if not _playing:
				_start(true), func(value: float) -> String: return Readout.value("bass", value)))
		_centred(box, "Busque clareza sem desconforto.", 12, "muted")
	elif step == 5:
		var slider := Kit.slider("Volume dos sons de interação", 0.0, 1.0, 0.05, func() -> float: return _project.ui.soundVolume, func(value: float) -> void:
			_project.ui.soundVolume = value
			changed.emit()
			if _preview.is_stopped():
				_preview.start()
				_sounds.play("receiverClick"), Kit.sound_level)
		slider.get_child(1).set_meta("silent", true) # It is heard through the sound it adjusts.
		box.add_child(slider)
	_status = _centred(box, "", 12, "accent")
	_status.custom_minimum_size.y = 34
	box.size = STAGE
	return box


static func _centred(box: Control, text: String, size: int, tint: String, font: Font = Look.MEDIUM) -> Label:
	var label := Look.text(text, size, tint, font, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = STAGE.x # Its height is known before it is laid out.
	box.add_child(label)
	return label


func _make_answers() -> Control:
	var line := Kit.row(8)
	var buttons: Array[Button] = []
	for i in 3:
		var button := Kit.button(ANSWERS[step][i], func() -> void:
			for each in buttons:
				each.set_pressed_no_signal(each == buttons[i])
			_answer(i - 1))
		button.toggle_mode = true
		button.icon = Icons.get_icon(["volume_low", "check", "volume"][i], 17)
		button.custom_minimum_size.y = 42
		buttons.append(button)
		line.add_child(button)
	return line


## -1 = too quiet, 0 = good, 1 = too loud.
func _answer(heard: int) -> void:
	var base: float = _bases[step]
	if step == 0:
		if heard:
			_set_level(base + (0.1 if heard < 0 else -0.15))
		else:
			_stop()
		_status.text = "Nível escolhido mantido." if heard == 0 else "Limite de ajuste atingido; priorize o volume físico confortável." if is_equal_approx(_preferences.values.output_level, base) else "Saída do programa levemente ampliada." if heard < 0 else "Saída do programa suavizada."
	else:
		_set_level(base - heard * 0.1)
		_start(_playing, [1.8, 1.0, 0.45][heard + 1])
		_status.text = "Nível de escuta mantido." if heard == 0 else "Limite de ajuste atingido; priorize o conforto." if is_equal_approx(_preferences.values.output_level, base) else "Detalhes ampliados; confira se o som forte continua confortável." if heard < 0 else "Nível de escuta suavizado."


func _set_level(value: float) -> void:
	_preferences.store("output_level", clampf(value, 0.5, 1.2))
	changed.emit()


# Sound

func _toggle() -> void:
	if _playing:
		_stop()
		_status.text = "Reprodução parada."
	elif step == 5:
		if _project.ui.soundVolume <= 0.0:
			_status.text = "Sons de interação desligados. Aumente o controle para ouvi-los."
			return
		_sounds.play("receiverClick")
		get_tree().create_timer(0.4).timeout.connect(_sounds.play.bind("connect"))
		_status.text = "Tocando um clique e uma conexão da interface."
	else:
		_start(step in LOOPED)
		_status.text = "Repetindo com pausa curta." if _playing else "Tocando primeiro à esquerda, depois à direita."


func _start(looped: bool, level := 1.0) -> void:
	if not _buffers.has(step):
		_buffers[step] = _rig.audio.load_audio(WaveFile.from_floats(_make_tones(TONES[step]), 2))
	_rig.audio.set_param(_gain, "gain", level)
	_rig.audio.play(_player, _buffers[step], 0.0, looped)
	_playing = looped
	_sync_play()


func _stop() -> void:
	_rig.audio.stop(_player)
	_playing = false
	_sync_play()


func _sync_play() -> void:
	_play.text = "Parar" if _playing else "Tocar"
	_play.icon = Icons.get_icon("stop" if _playing else "play", 16)


static func _make_tones(tones: Array) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(roundi(REPEAT * WaveFile.RATE) * 2)
	for tone: Array in tones:
		var from := roundi((tone[1] + 0.04) * WaveFile.RATE)
		for i in roundi(TONE_SECONDS * WaveFile.RATE):
			var time := float(i) / WaveFile.RATE
			var value: float = tone[2] * sin(TAU * tone[0] * time) * minf(1.0, minf(time / 0.06, (TONE_SECONDS - time) / 0.12))
			var angle: float = (tone[3] + 1.0) * PI / 4.0
			samples[(from + i) * 2] = value * cos(angle)
			samples[(from + i) * 2 + 1] = value * sin(angle)
	return samples
