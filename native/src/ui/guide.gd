class_name Guide
extends PanelContainer
## Guided access: short lessons practised on the project itself. Each step watches the system until it is done.

signal closed
signal finished
signal moved(place: Array) ## [topic, step], to go on from another day.

const FILE_SOURCES := ["cdPlayer", "tapeDeck", "streamer"]
const HEADPHONE_AMPS := ["headphoneAmp", "headphoneAmpModern", "headphoneAmp4"]
const TOPICS := [
	{"id": "basic", "name": "Montagem básica", "icon": "cable", "steps": [
		["source", "Escolha uma fonte", "Em Equipamentos, adicione um CD Player, Tape Deck ou Streamer. Você também pode selecionar um que já esteja na sala."],
		["properties", "Abra as propriedades", "Selecione a fonte e veja seus controles no painel de propriedades."],
		["amplifier", "Conecte o amplificador", "Adicione um amplificador e conecte a fonte à entrada de linha. Nas ligações RCA estéreo, conecte L e R. Arraste entre as portas."],
		["output", "Conecte caixas ou fones", "Ligue a saída para caixas ou PHONES ao destino correspondente. Entradas de linha e de caixas não são intercambiáveis."],
		["ready", "Prepare a escuta", "Ligue os aparelhos, escolha a entrada conectada e retire o mute. Comece com volume baixo; esta etapa não inicia áudio."]]},
	{"id": "spotify", "name": "Spotify", "icon": "record", "note": "O áudio do Spotify não pode ser processado pelos equipamentos. Equalizadores e outros efeitos não são aplicados; a cadeia controla apenas audibilidade e volume.", "steps": [
		["account", "Conecte o Spotify", "Adicione Coleção de Discos · Spotify. Nas propriedades, clique em Conectar Spotify. A reprodução exige Premium. Sem conta disponível? Pule este tópico."],
		["cover", "Abra uma capa", "Percorra a coleção com rolagem ou arraste e clique em uma capa para abri-la."],
		["vinyl", "Coloque o vinil no prato", "Retire o disco exposto e leve-o até um toca-discos com o prato vazio. Solte e aguarde a colocação."],
		["audible", "Conecte a cadeia", "Ligue o toca-discos ao amplificador e às caixas ou fones. Ligue os aparelhos e selecione a entrada conectada."],
		["spin", "Use o Play do toca-discos", "Acione Play no aparelho. O Spotify inicia pelo toca-discos; o caminho conectado determina se você ouve."]]},
	{"id": "capture", "name": "Entrada externa", "icon": "usb", "steps": [
		["interface", "Adicione a interface", "Conecte sua interface física ao Mac. Depois, adicione uma Interface USB à sala e selecione-a."],
		["input", "Escolha o dispositivo", "Selecione sua entrada na lista das propriedades. Para usar a entrada padrão, clique em Iniciar captura. Sem dispositivo ou permissão? Pule o tópico."],
		["capture", "Inicie a captura", "Clique em Iniciar captura e permita o microfone quando o macOS pedir. A entrada pode estar ativa mesmo quando não há sinal chegando."],
		["route", "Conecte a saída", "Use LINE para um amplificador ou caixa ativa, ou PHONES para fones. Verifique energia, entrada selecionada e mute."],
		["level", "Ajuste o nível", "Mova um controle de ganho ou volume da interface aos poucos. O modelo Central tem apenas volume compartilhado."]]},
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
var _levels := "" ## Of the audio interface when the step began.
var _note: Label
var _skip: Button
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
	_note = Look.text("", 12, "muted", Look.MEDIUM, true)
	_note.custom_minimum_size.x = WIDTH - 32.0
	box.add_child(_note)
	var foot := Kit.row(6)
	_back = Kit.icon_button("arrow_back", "Passo anterior", _go_back)
	_next = Kit.icon_button("arrow", "Próximo passo", _go_on)
	foot.add_child(_back)
	foot.add_child(_next)
	_skip = Kit.button("Pular tópico", _skip_topic)
	_skip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	foot.add_child(_skip)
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
	_note.text = lesson.get("note", "")
	_note.visible = _note.text != ""
	_back.disabled = topic == 0 and step == 0
	_levels = ""
	moved.emit([topic, step])
	check()


func _go_back() -> void:
	if step:
		move_to(topic, step - 1)
	elif topic:
		move_to(topic - 1, TOPICS[topic - 1].steps.size() - 1)


func _skip_topic() -> void:
	if topic + 1 < TOPICS.size():
		move_to(topic + 1, 0)
	else:
		closed.emit()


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
	var name_of_step: String = TOPICS[topic].steps[step][0]
	if selected.size() == 1 and _suits(selected[0], name_of_step):
		_device = selected[0]
	if _device not in _rig.devices or not _suits(_device, name_of_step):
		_device = null
		for device in _rig.devices:
			if _suits(device, name_of_step):
				_device = device
				break
	var target: Variant = _device if _device else "catalog"
	var done := false
	if _device:
		match name_of_step:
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
			"account":
				done = _rig.records.spotify != null and _rig.records.spotify.connected()
				target = "properties" if _device in selected else _device
			"cover": done = _device.state.coverflowCollections[_device.state.coverflowMode].get("selected") != null or _rig.records.items.any(func(item: Records.Item) -> bool: return item.open)
			"vinyl": done = _rig.records.on_platter(_device) != null
			"audible": done = _is_audible()
			"spin": done = _device.is_running() and not _rig.records.spotify.playback().get("paused", true) and _is_audible()
			"interface": done = _device in selected
			"input":
				done = _rig.microphone.chosen or _rig.microphone.hears(_device)
				target = "properties" if _device in selected else _device
			"capture": done = _rig.microphone.hears(_device)
			"route": done = _rig.microphone.hears(_device) and _is_audible()
			"level":
				var levels := "%s %s" % [_device.id, ["micGainL", "micGainR", "aiLineLevel", "aiPhoneLevels", "volume"].map(func(key: String) -> Variant: return _device.state.get(key))]
				if not _levels.begins_with(_device.id + " "):
					_levels = levels
				done = _rig.microphone.hears(_device) and levels != _levels
	_next.disabled = not done
	_status.text = "✓ Concluído" if done else "Faça a ação indicada" if _device else "Adicione o aparelho necessário"
	_status.add_theme_color_override("font_color", Look.color("accent" if done else "muted"))
	return null if done else target


## Whether a device is the one a step is about.
static func _suits(device: Device, name_of_step: String) -> bool:
	match name_of_step:
		"account", "cover": return device.type == Shelf.TYPE
		"vinyl", "audible", "spin": return Library.in_group(device.type, "TURNTABLE_TYPES")
		"interface", "input", "capture", "route", "level": return device.circuit.capture >= 0
	return device.type in FILE_SOURCES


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
