class_name Guide
extends PanelContainer
## Guided access: short lessons practised on the project itself. Each step watches the system until it is done.

signal closed
signal finished

const FILE_SOURCES := ["cdPlayer", "tapeDeck", "streamer"]
const HEADPHONE_AMPS := ["headphoneAmp", "headphoneAmpModern", "headphoneAmp4"]
const TOPICS := [
	{"id": "basic", "name": "Montagem básica", "icon": "cable", "steps": [
		["source", "Escolha uma fonte", "Em Equipamentos, adicione um CD Player, Tape Deck ou Streamer. Você também pode selecionar um que já esteja na sala."],
		["properties", "Abra as propriedades", "Selecione a fonte e veja seus controles no painel de propriedades."],
		["amplifier", "Conecte o amplificador", "Adicione um amplificador e conecte a fonte à entrada de linha. Nas ligações RCA estéreo, conecte L e R. Arraste entre as portas."],
		["output", "Conecte caixas ou fones", "Ligue a saída para caixas ou PHONES ao destino correspondente. Entradas de linha e de caixas não são intercambiáveis."],
		["ready", "Prepare a escuta", "Ligue os aparelhos, escolha a entrada conectada e retire o mute. Comece com volume baixo; esta etapa não inicia áudio."]]},
	{"id": "mp3", "name": "Arquivos MP3", "icon": "file", "steps": [
		["source", "Selecione uma fonte", "Adicione ou selecione um CD Player, Tape Deck ou Streamer para carregar seu arquivo."],
		["file", "Carregue sua música", "Nas propriedades da fonte, clique em Carregar áudio e escolha um arquivo do Mac."],
		["listen", "Conecte a escuta", "Conecte a fonte ao amplificador e às caixas ou fones. Você também pode usar uma caixa ativa ligada à saída de linha."],
		["play", "Inicie a faixa", "Use Play na fonte ou nas propriedades. O arquivo percorre os efeitos e equipamentos conectados."],
		["pause", "Pause a faixa", "Use o controle de pausa da mesma fonte. A posição fica guardada para continuar depois."]]},
]
const WIDTH := 380.0

var topic := 0
var step := 0

var _rig: Rig
var _selection: Callable ## Selected devices.
var _device: Device ## Source being practised with.
var _played := ""
var _title: Label
var _heading: Label
var _picture: TextureRect
var _text: Label
var _status: Label
var _back: Button
var _next: Button
var _topics: OptionButton


func _init(rig: Rig, selection: Callable) -> void:
	_rig = rig
	_selection = selection
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", Look.raised(Look.color("panel", 0.98), 14, Look.color("accent", 0.5), Vector2(16, 14)))
	var box := Kit.column(10)
	add_child(box)
	var head := Kit.row(8)
	_title = Look.text("", 12, "accent", Look.SEMIBOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_topics = OptionButton.new()
	for each: Dictionary in TOPICS:
		_topics.add_item(each.name)
	_topics.add_theme_font_size_override("font_size", 12)
	_topics.item_selected.connect(func(index: int) -> void: move_to(index, 0))
	head.add_child(_topics)
	head.add_child(Kit.icon_button("close", "Sair do tutorial", closed.emit, 28))
	box.add_child(head)
	var line := Kit.row(8)
	_picture = TextureRect.new()
	_picture.modulate = Look.color("accent")
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(_picture)
	_heading = Look.text("", 15, "text", Look.BOLD)
	line.add_child(_heading)
	box.add_child(line)
	_text = Look.text("", 13, "secondary", Look.MEDIUM, true)
	_text.custom_minimum_size.x = WIDTH - 32.0
	box.add_child(_text)
	var foot := Kit.row(6)
	_back = Kit.icon_button("arrow_back", "Passo anterior", _go_back)
	_next = Kit.icon_button("arrow", "Próximo passo", _go_on)
	foot.add_child(_back)
	foot.add_child(_next)
	foot.add_child(Kit.spacer())
	_status = Look.text("", 12, "muted")
	foot.add_child(_status)
	box.add_child(foot)
	move_to(0, 0)


func move_to(new_topic: int, new_step: int) -> void:
	topic = new_topic
	step = new_step
	var lesson: Dictionary = TOPICS[topic]
	_title.text = "%s · %d/%d" % [lesson.name, step + 1, lesson.steps.size()]
	_topics.select(topic)
	_picture.texture = Icons.get_icon(lesson.icon, 20)
	_heading.text = lesson.steps[step][1]
	_text.text = lesson.steps[step][2]
	_back.disabled = topic == 0 and step == 0
	check()


func _go_back() -> void:
	if step:
		move_to(topic, step - 1)
	elif topic:
		move_to(topic - 1, TOPICS[topic - 1].steps.size() - 1)


func _go_on() -> void:
	if step + 1 < TOPICS[topic].steps.size():
		move_to(topic, step + 1)
	elif topic + 1 < TOPICS.size():
		move_to(topic + 1, 0)
	else:
		finished.emit()


## Finds out whether the step is done. Returns what deserves attention: a device, "catalog" or "properties".
func check() -> Variant:
	var selected: Array = _selection.call()
	if selected.size() == 1 and selected[0].type in FILE_SOURCES:
		_device = selected[0]
	if _device not in _rig.devices:
		_device = null
		for device in _rig.devices:
			if device.type in FILE_SOURCES:
				_device = device
				break
	var target: Variant = _device if _device else "catalog"
	var done := false
	if _device:
		match TOPICS[topic].steps[step][0]:
			"source": done = true
			"properties": done = _device in selected
			"amplifier":
				done = _amplifier() != null
				target = _device if _has_amplifier() else "catalog"
			"output":
				done = _amplifier() != null and _reaches(_device)
				if _rig.devices.any(func(device: Device) -> bool: return Library.is_listening(device.type)):
					target = _amplifier() if _amplifier() else _device
				else:
					target = "catalog"
			"ready": done = _amplifier() != null and _is_audible()
			"file":
				done = _device.audio_buffer != 0
				target = "properties" if _device in selected else _device
			"listen": done = _device.audio_buffer != 0 and _is_audible()
			"play":
				done = _device.audio_buffer != 0 and _device.is_running() and _is_audible()
				if done:
					_played = _device.media_key
			"pause": done = _device.audio_buffer != 0 and _played == _device.media_key and not _device.is_running()
	_next.disabled = not done
	_status.text = "✓ Concluído" if done else "Faça a ação indicada" if _device else "Adicione o aparelho necessário"
	_status.add_theme_color_override("font_color", Look.color("accent" if done else "muted"))
	return null if done else target


static func _is_amplifier(device: Device) -> bool:
	return Library.in_group(device.type, "POWER_OUTPUT_TYPES") or device.type in HEADPHONE_AMPS


func _has_amplifier() -> bool:
	return _rig.devices.any(_is_amplifier)


## Both channels must arrive, unless one plug carries them.
func _feeds(from: Device, to: Device) -> bool:
	var lanes := {}
	for cable in _rig.network.cables:
		if cable.from.device == from and cable.to.device == to:
			lanes[cable.from.lane()] = true
	return lanes.has("") or (lanes.has("L") and lanes.has("R"))


func _amplifier() -> Device:
	for device in _rig.devices:
		if _is_amplifier(device) and _feeds(_device, device):
			return device
	return null


func _reaches(device: Device, audible := false, seen: Array = []) -> bool:
	if device in seen:
		return false
	if audible and (not device.powered or device.state.get("muted", false) or device.damaged() or _is_silent(device)):
		return false
	if Library.is_listening(device.type):
		return not audible or device.base_gain > 0.0
	for cable in _rig.network.cables:
		if cable.from.device == device and (not audible or Network.input_selected(cable.to)) and _reaches(cable.to.device, audible, seen + [device]):
			return true
	return false


static func _is_silent(device: Device) -> bool:
	var volume: Variant = device.state.get("volume")
	return volume is float and volume <= 0.0


func _is_audible() -> bool:
	return _reaches(_device, true)


## Ring around whatever the step is about.
class Spotlight extends Control:
	var area := Rect2()

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_at(new_area: Rect2) -> void:
		if new_area != area:
			area = new_area
			queue_redraw()

	func _draw() -> void:
		if not area.has_area():
			return
		var ring := Look.box(Color.TRANSPARENT, 10, Look.color("accent"))
		ring.set_border_width_all(3)
		draw_style_box(ring, area.grow(5.0))
		var at := area.position + Vector2(-5, -31)
		draw_style_box(Look.box(Look.color("accent"), 6), Rect2(at, Vector2(44, 21)))
		draw_string(Look.BOLD, at + Vector2(9, 15), English.of("Aqui"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Look.color("side"))
