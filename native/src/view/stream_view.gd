class_name StreamView
extends DisplayView
## Screen of the integrated streamer: track, sources, information and the spectrum of the line input.

const COVER := preload("res://assets/artwork/stream-cover.svg")
const POINTS := 96
const LABELS := {"library": "Selecionar música", "line": "Selecionar entrada RCA estéreo", "info": "Informações da faixa", "leaveInfo": "Voltar", "seek": "Posição da faixa"}
const BRIGHT := Color("f5fbff")
const SOFT := Color("b8d1dd")
const DIM := Color("7b9eae")
const FAINT := Color("95b7c9")

var _picture: Texture2D
var _shown: Variant = null ## Tags that the picture was made for.


func animate(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and device.powered and (device.is_running() or device.state.streamInput == "line"):
		_wait = 0.1
		queue_redraw()


## Places of the screen that answer to a press: name -> area.
func buttons() -> Dictionary:
	if not device.powered:
		return {}
	var area := place("screen")
	match device.state.streamPage:
		"home":
			var width := (area.size.x - 26.0) / 2.0
			return {"library": Rect2(area.position + Vector2(9, 37), Vector2(width, 74)), "line": Rect2(area.position + Vector2(17.0 + width, 37), Vector2(width, 74))}
		"info":
			return {"leaveInfo": Rect2(area.position + Vector2(15, 80), Vector2(48, 17))}
	if device.state.streamInput == "line":
		return {}
	return {"info": Rect2(area.position + Vector2(9, 20), Vector2(73, 73)), "seek": Rect2(area.position + Vector2(9, 97), Vector2(area.size.x - 18.0, 12))}


## The control of the screen under a point, described like those of the front.
func button_at(at: Vector2) -> Dictionary:
	var places := buttons()
	for name: String in places:
		if places[name].has_point(at):
			match name:
				"library", "line":
					return {"kind": "select", "path": "streamInput", "values": [name], "label": LABELS[name]}
				"seek":
					return {"kind": "seek", "path": "seek", "label": LABELS.seek}
			return {"kind": "action", "path": name, "label": LABELS[name]}
	return {}


## Moment of the track under a point of the timeline.
func moment_at(at: Vector2) -> float:
	var line: Rect2 = buttons().get("seek", Rect2(0, 0, 1, 1))
	return clampf((at.x - line.position.x) / line.size.x, 0.0, 1.0) * _duration()


func _duration() -> float:
	return rig.duration_of(device) if device.audio_buffer else Mechanism.DEMO_SECONDS


func _format() -> String:
	if not device.audio_buffer:
		return "SÍNTESE ESTÉREO"
	return "PCM · 48 kHz · %d ch" % rig.audio.audio_channels(device.audio_buffer)


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## The mark of the volume wheel, seen while it faces forward.
func _draw_mark() -> void:
	var angle := deg_to_rad(-135.0 + device.state.volume * 270.0)
	if cos(angle) <= 0.0:
		return
	for control: Dictionary in device.definition.controls:
		if control.path == "volume":
			var wheel := Rect2(control.rect[0], control.rect[1], control.rect[2], control.rect[3])
			var squeeze := maxf(0.35, cos(angle))
			draw_rect(Rect2(wheel.get_center().x + sin(angle) * 64.0 - squeeze, wheel.position.y + 6.0, 2.0 * squeeze, 9.0), Color("f1fbff"))


func _draw() -> void:
	var s := device.state
	_draw_mark()
	if not device.powered:
		return
	var area := place("screen")
	var left := area.position + Vector2(9, 8)
	var width := area.size.x - 18.0
	var library: bool = s.streamInput == "library"
	var header := Rect2(left, Vector2(width, 6))
	write(("ARQUIVO LOCAL" if device.audio_buffer else "DEMONSTRAÇÃO") if library else "ENTRADA DE LINHA", header, 5.0, Color("a8d1e3"), 0.0, Look.MEDIUM, 0.6)
	write("MUTE" if s.streamMute else "AUX" if not library else "REPRODUZINDO" if s.playing else "PAUSADO", header, 5.0, Color("a8d1e3"), 1.0, Look.MEDIUM, 0.6)
	match s.streamPage:
		"home": _draw_home(left, width)
		"info": _draw_info(left, width)
		_:
			if library:
				_draw_track(left + Vector2(0, 12), width)
			else:
				_draw_line_input(left + Vector2(0, 12), width)


func _draw_track(at: Vector2, width: float) -> void:
	var tags := device.tags
	if _shown != tags:
		_shown = tags
		_picture = ImageTexture.create_from_image(tags.cover) if tags.get("cover") else COVER
	var frame := Rect2(at, Vector2(73, 73))
	var size := _picture.get_size()
	var side := minf(size.x, size.y)
	draw_texture_rect_region(_picture, frame, Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side)))
	draw_rect(frame, Color(1, 1, 1, 0.12), false, 0.6)
	var x := at.x + 84.0
	var room := width - 84.0
	var title := device.track_title if device.audio_buffer else "Horizonte azul"
	var artist: String = (tags.artist if tags.get("artist") else "Arquivo local") if device.audio_buffer else "Sessão de demonstração"
	var album: String = tags.get("album", "") if device.audio_buffer else "Escuta tranquila"
	write(title, Rect2(x, at.y + 5, room, 14), 12.0, BRIGHT, 0.0, Look.MEDIUM)
	write(artist, Rect2(x, at.y + 24, room, 9), 7.0, SOFT, 0.0, Look.MEDIUM)
	if album != "":
		write(album, Rect2(x, at.y + 38, room, 8), 6.0, DIM, 0.0, Look.MEDIUM)
	write(_format(), Rect2(x, at.y + 67, room, 6), 4.8, Color("88bbc9"), 0.0, Look.MEDIUM, 0.3)
	var share := clampf(rig.position_of(device) / maxf(0.1, _duration()), 0.0, 1.0)
	var line := at.y + 83.0
	draw_line(Vector2(at.x, line), Vector2(at.x + width, line), Color("537b8a"), WIRE)
	draw_circle(Vector2(at.x + 2.5 + (width - 5.0) * share, line), 2.5, Color("d4f2ff"), true, -1.0, true)
	var below := Rect2(at.x, line + 4.0, width, 9.0)
	write(clock(rig.position_of(device)), below, 5.0, FAINT, 0.0, Look.MEDIUM)
	write("MUTE" if device.state.streamMute else "VOL %d" % roundi(device.state.volume * 100.0), below, 5.0, FAINT, 0.5, Look.MEDIUM)
	write(clock(_duration()), below, 5.0, FAINT, 1.0, Look.MEDIUM)


func _draw_home(at: Vector2, width: float) -> void:
	write("ESCOLHA A FONTE", Rect2(at.x, at.y + 13, width, 8), 6.0, Color("87b7cb"), 0.5, Look.MEDIUM, 0.7)
	var places := buttons()
	for choice: Array in [["library", "Música", "Arquivo / demonstração", "music"], ["line", "Linha", "Entrada RCA estéreo", "plug"]]:
		var area: Rect2 = places[choice[0]]
		var chosen: bool = device.state.streamInput == choice[0]
		draw_style_box(Look.box(Color("1b4a63") if chosen else Color("123346"), 3, Color("8cc6de") if chosen else Color("527790", 0.53)), area)
		var icon := Vector2(18, 18)
		draw_texture_rect(Icons.get_icon(choice[3]), Rect2(area.get_center().x - 9.0, area.position.y + 12.0, icon.x, icon.y), false, Color("a8dbe8"))
		write(choice[1], Rect2(area.position.x, area.position.y + 36, area.size.x, 12), 9.0, Color("cbe8f5"), 0.5, Look.MEDIUM)
		write(choice[2], Rect2(area.position.x, area.position.y + 51, area.size.x, 9), 5.0, Color("91bacb"), 0.5, Look.MEDIUM)


func _draw_info(at: Vector2, width: float) -> void:
	write("Informações da reprodução", Rect2(at.x + 6, at.y + 17, width - 12, 12), 9.0, Color("bedbe8"), 0.0, Look.MEDIUM)
	var text := "Entrada RCA estéreo · sinal de linha · volume variável"
	if device.state.streamInput == "library":
		text = "%s · %s · %s" % [device.file_name if device.audio_buffer else "Demonstração interna", _format(), clock(_duration())]
	write(text, Rect2(at.x + 6, at.y + 36, width - 12, 12), 7.0, Color("bedbe8"), 0.0, Look.MEDIUM)
	var back: Rect2 = buttons().leaveInfo
	draw_style_box(Look.box(Color("142c3d"), 2, Color("4e7387")), back)
	write("VOLTAR", back, 6.0, Color("abcbd9"), 0.5, Look.MEDIUM)


func _draw_line_input(at: Vector2, width: float) -> void:
	write("LINHA", Rect2(at.x, at.y + 2, width, 12), 10.0, SOFT, 0.0, Look.MEDIUM, 1.7)
	write("ESPECTRO · ENTRADA RCA", Rect2(at.x, at.y + 2, width, 12), 4.8, Color("93b5c5"), 1.0, Look.MEDIUM, 0.4)
	for side in 2:
		var ink := Color("e9ac78") if side else Color("68d9e9")
		var graph := Rect2(at.x + 14.0, at.y + 19.0 + side * 34.0, width - 14.0, 28.0)
		write("LR"[side], Rect2(at.x, graph.position.y, 10, graph.size.y), 7.0, ink, 0.0, Look.BOLD)
		for i in 4:
			draw_line(Vector2(graph.position.x, graph.end.y - i * graph.size.y / 3.0), Vector2(graph.end.x, graph.end.y - i * graph.size.y / 3.0), Color("54788b", 0.3), 0.4)
		for i in [1, 2]:
			draw_line(Vector2(graph.position.x + graph.size.x * i / 3.0, graph.position.y), Vector2(graph.position.x + graph.size.x * i / 3.0, graph.end.y), Color("54788b", 0.3), 0.4)
		var points := _trace(side, graph)
		var fill := points.duplicate()
		fill.append_array([graph.end + Vector2(0, 0.1), Vector2(graph.position.x, graph.end.y + 0.1)])
		if points[0].y < graph.end.y or points[POINTS / 3].y < graph.end.y - 0.5:
			draw_colored_polygon(fill, Color(ink, 0.13))
		_curve(points, ink, 0.9)
	var scale_row := Rect2(at.x + 14.0, at.y + 84.0, width - 14.0, 7.0)
	write("20 Hz", scale_row, 4.4, Color("8ca9b8"), 0.0, Look.MEDIUM)
	write("1 kHz", Rect2(scale_row.position.x + scale_row.size.x * 0.5663 - 20.0, scale_row.position.y, 40, 7), 4.4, Color("8ca9b8"), 0.5, Look.MEDIUM)
	write("20 kHz", scale_row, 4.4, Color("8ca9b8"), 1.0, Look.MEDIUM)


## Highest level of each of the bands, from 20 Hz to 20 kHz.
func _trace(side: int, graph: Rect2) -> PackedVector2Array:
	var bins := rig.audio.spectrum(device.circuit.names["streamSpectra.%d.analyzer" % side], 0.72)
	var points := PackedVector2Array()
	for i in POINTS + 1:
		var first := clampi(int(20.0 * pow(1000.0, i / float(POINTS)) / 24000.0 * bins.size()), 1, bins.size() - 1)
		var last := clampi(ceili(20.0 * pow(1000.0, (i + 1) / float(POINTS)) / 24000.0 * bins.size()) - 1, first, bins.size() - 1)
		var peak := -90.0
		for bin in range(first, last + 1):
			peak = maxf(peak, bins[bin])
		points.append(Vector2(graph.position.x + graph.size.x * i / POINTS, graph.end.y - clampf((peak + 90.0) / 80.0, 0.0, 1.0) * graph.size.y))
	return points
