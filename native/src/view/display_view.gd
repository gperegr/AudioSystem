class_name DisplayView
extends Node2D
## Needles, lamps and displays that move by themselves on receivers, on the Aurenne and on measuring equipment.
## The places come from the browser edition.

const REFRESH := 0.075
const WIRE := 0.8 ## Thinnest line that stays visible.
const PIXELS := { ## Rows of the characters of the dot-matrix display, one bit per dot.
	"0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31], "3": [30, 1, 1, 14, 1, 1, 30],
	"4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 16, 30, 1, 1, 30], "6": [14, 16, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8],
	"8": [14, 17, 17, 14, 17, 17, 14], "9": [14, 17, 17, 15, 1, 1, 14], "A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30],
	"C": [15, 16, 16, 16, 16, 16, 15], "D": [30, 17, 17, 17, 17, 17, 30], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 15], "H": [17, 17, 17, 31, 17, 17, 17], "I": [14, 4, 4, 4, 4, 4, 14], "J": [1, 1, 1, 1, 17, 17, 14],
	"K": [17, 18, 20, 24, 20, 18, 17], "L": [16, 16, 16, 16, 16, 16, 31], "M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 21, 19, 17, 17, 17],
	"O": [14, 17, 17, 17, 17, 17, 14], "P": [30, 17, 17, 30, 16, 16, 16], "Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4], "U": [17, 17, 17, 17, 17, 17, 14], "V": [17, 17, 17, 17, 17, 10, 4],
	"W": [17, 17, 17, 21, 21, 21, 10], "X": [17, 17, 10, 4, 10, 17, 17], "Y": [17, 17, 10, 4, 4, 4, 4], "Z": [31, 1, 2, 4, 8, 16, 31],
	".": [0, 0, 0, 0, 0, 0, 16], "/": [1, 1, 2, 4, 8, 16, 16], "+": [0, 4, 4, 31, 4, 4, 0], "-": [0, 0, 0, 31, 0, 0, 0],
}

var device: Device
var rig: Rig
var text_scale := 2.0: set = set_text_scale

var _areas := {} ## name -> [{rect, size, color}]
var _values: Array[float] = [0.0, 0.0, 0.0, 0.5]
var _spin := 0.0
var _fan := false
var _wait := 0.0
var _clip := 0.0
var _draw_screen: Callable


static func made_for(device: Device) -> bool:
	return device.definition.has("areas")


static func create(device: Device, rig: Rig) -> DisplayView:
	return StreamView.new(device, rig) if device.type == "streamIntegrated" else DisplayView.new(device, rig)


func _init(new_device: Device, new_rig: Rig) -> void:
	device = new_device
	rig = new_rig
	for area: Dictionary in device.definition.areas:
		var place := {"rect": Rect2(area.rect[0], area.rect[1], area.rect[2], area.rect[3]), "size": area.size, "color": DeviceView._css(area.color)}
		_areas.get_or_add(area.name, []).append(place)
	_draw_screen = {"receiver": _draw_receiver, "powerAmp": _draw_power_amp, "preAurenne220": _draw_aurenne, "powerAurenne220": _draw_fan,
		"benchMeter": _draw_bench, "benchMeterVintage": _draw_bench, "signalGenerator": _draw_generator, "signalGeneratorVintage": _draw_dots}.get(device.type, Callable())


func set_text_scale(value: float) -> void:
	text_scale = value
	queue_redraw()


func place(name: String, index := 0) -> Rect2:
	return _areas[name][index].rect


func _draw() -> void:
	if _draw_screen.is_valid():
		_draw_screen.call()


## Moves a needle towards its goal, faster on the way up.
func _follow(index: int, goal: float, delta: float, attack: float, release: float) -> void:
	_values[index] += (goal - _values[index]) * (1.0 - exp(-delta / (attack if goal > _values[index] else release)))


func animate(delta: float) -> void:
	_wait -= delta
	var before := _values.duplicate()
	var due := _wait <= 0.0
	match device.type:
		"receiver":
			for side in 2:
				_follow(side, clampf((_decibels(rig.level(device, side).x) + 48.0) / 48.0, 0.0, 1.0), delta, 0.09, 0.6)
		"powerAmp":
			for side in 2:
				_values[side] = maxf(clampf((_decibels(rig.level(device, side).x) + 60.0) / 60.0, 0.0, 1.0), _values[side] - 6.0 * delta)
			due = due and device.circuit.radio.audible
		"preAurenne220":
			var radio := device.circuit.radio
			var goals := [0.0, 0.0, 0.0, 0.5]
			if device.powered:
				for side in 2:
					goals[side] = clampf((_decibels(rig.level(device, side).y) + 22.0) / 25.0, 0.0, 1.0)
				goals[2] = radio.reception
				goals[3] = 0.5 + clampf(-radio.drift * 0.2, -0.45, 0.45)
			for i in 4:
				_follow(i, goals[i], delta, 0.12, 0.32)
		"powerAurenne220":
			var watts := maxf(rig.channel_watts(device, "L"), rig.channel_watts(device, "R"))
			_fan = device.powered and watts > (18.0 if _fan else 30.0)
			_spin = fmod(_spin + delta / 0.23, 1.0) if _fan else _spin
			due = _fan
		"benchMeter", "benchMeterVintage":
			for side in 2: # Average level, calibrated as a sine.
				_values[side] += (rig.level(device, side).x - _values[side]) * (1.0 - exp(-delta / 0.065))
				if rig.level(device, side).y >= 0.99:
					_clip = 1.8
			_clip -= delta
			due = due and (device.powered or _values[0] > 1e-6)
		"signalGenerator", "signalGeneratorVintage":
			due = due and device.is_running()
	if due or range(4).any(func(i: int) -> bool: return absf(_values[i] - before[i]) > 0.0004):
		if due:
			_wait = REFRESH
		queue_redraw()


static func _decibels(level: float) -> float:
	return linear_to_db(maxf(level, 1e-7))


# Drawing

## Writes one line; "along" is 0 for the left of the area, 0.5 for its middle and 1 for its right.
func write(text: String, area: Rect2, size: float, ink: Color, along := 0.0, font: Font = Look.MONO, spacing := 0.0) -> float:
	var line := TextLine.new()
	if spacing > 0.0:
		var spaced := FontVariation.new()
		spaced.base_font = font
		spaced.spacing_glyph = roundi(spacing * text_scale)
		font = spaced
	line.add_string(English.of(text), font, maxi(1, roundi(size * text_scale)))
	var width := line.get_line_width() / text_scale
	if width > area.size.x and area.size.x > 0.0:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.width = area.size.x * text_scale
		width = area.size.x
	draw_set_transform(Vector2(area.position.x + (area.size.x - width) * along, area.get_center().y - line.get_size().y / text_scale / 2.0), 0.0, Vector2.ONE / text_scale)
	line.draw(get_canvas_item(), Vector2.ZERO, ink)
	draw_set_transform(Vector2.ZERO)
	return width


func _curve(points: PackedVector2Array, ink: Color, width := WIRE) -> void:
	draw_polyline(points, ink, width, true)


func _draw_receiver() -> void:
	for side in 2:
		var pivot := place("needle", side).end
		draw_line(pivot, pivot + Vector2.UP.rotated(deg_to_rad(-45.0 + 75.0 * _values[side])) * 32.5, Color("26211a"), 1.2, true)
	var dial := place("dial")
	var x := dial.position.x + dial.size.x * Radio.dial_position(device.state.radioFrequency)
	var tall := place("pointer")
	if device.powered:
		draw_rect(Rect2(x - 3.0, tall.position.y, 6.0, tall.size.y), Color(1.0, 0.35, 0.16, 0.18))
	draw_rect(Rect2(x - 1.0, tall.position.y, 2.0, tall.size.y), Color("ff6240") if device.powered else Color("7c3325"))


func _draw_power_amp() -> void:
	if not device.powered:
		return
	var names := {"line1": "LINHA 1", "line2": "LINHA 2", "line3": "LINHA 3", "phono": "PHONO"}
	var title := "FM · %.1f MHz" % device.state.radioFrequency if device.state.radioOn else "STEREO · " + str(names.get(device.state.receiverInput, ""))
	write(title, place("title"), 12.0, Color("68d3fa"), 0.5, Look.MONO, 0.8)
	write("VOLUME · %d%%" % roundi(device.state.volume * 100.0), place("caption"), 7.0, Color("68d3fa"), 0.5)
	for side in 2:
		var bar := place("bar", side)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * _values[side], bar.size.y)), Color("8dd4e8"))
	var radio := device.circuit.radio
	var on := radio.audible
	var strength := radio.reception if on else 0.0
	var scale_to := place("wave").size.y / 24.0
	var origin := Vector2(place("wave").get_center().x - 90.0 * scale_to, place("wave").position.y)
	var fade := 1.0 if on else 0.2
	var at := func(x: float, y: float) -> Vector2: return origin + Vector2(x, y) * scale_to
	draw_line(at.call(90, 1), at.call(90, 23), Color("c2f0ff", 0.6 * fade), 0.6)
	draw_rect(Rect2(at.call(1, 22), Vector2(178, 2) * scale_to), Color("24516d", fade))
	if strength > 0.0:
		draw_rect(Rect2(at.call(1, 22), Vector2(178.0 * strength, 2) * scale_to), Color("8edfb9", fade))
	var points := PackedVector2Array()
	var time := rig.clock * 1000.0
	for x in range(0, 181, 4):
		var level: float = radio.reception_at(device.state.radioFrequency + (x / 180.0 - 0.5) * 1.8) if on and device.audio_buffer else 0.0
		var jitter := (sin(x * 1.73 + time * 0.013) + sin(x * 0.57 - time * 0.009)) * 1.3 * (1.0 - level) if on else 0.0
		points.append(at.call(x, 21.0 - level * 17.0 - jitter))
	_curve(points, Color("72d6f0", fade), 1.0)


func _draw_aurenne() -> void:
	for i in 4:
		var glass := place("meter", i)
		var unit := glass.size.x / 176.0
		var pivot := glass.position + Vector2(88, 93) * unit
		var direction := Vector2.UP.rotated((_values[i] - 0.5) * 1.66)
		var from := pivot + direction * ((pivot.y - glass.end.y + 0.5) / -direction.y)
		draw_line(from, pivot + direction * 75.0 * unit, Color("772a21"), 1.0, true)
	var ruler := place("scales")
	var tall := place("pointer")
	var x: float = ruler.position.x + ruler.size.x * device.state.aurenne220.tuning / 1000.0
	draw_line(Vector2(x + 1.4, tall.position.y), Vector2(x + 1.4, tall.end.y), Color("4b3918", 0.45), 1.4)
	draw_rect(Rect2(x - 1.0, tall.position.y, 2.0, tall.size.y), Color("a53b27"))
	draw_rect(Rect2(x - 4.0, tall.position.y, 8.0, 3.0), Color("b65736"))
	if device.powered and device.circuit.radio.stereo:
		var lamp := place("stereo").get_center()
		draw_circle(lamp, 4.0, Color("58c978", 0.3), true, -1.0, true)
		draw_circle(lamp, 2.0, Color("7dea96"), true, -1.0, true)


## Blades seen through the grille.
func _draw_fan() -> void:
	var middle := place("fan").get_center()
	var radius := place("fan").size.x / 2.0 - 6.0
	for blade in 7:
		var points := PackedVector2Array([middle])
		var start := TAU * (_spin + blade / 7.0)
		for i in 6:
			points.append(middle + Vector2.from_angle(start + TAU / 7.0 * 0.62 * i / 5.0) * radius)
		draw_colored_polygon(points, Color(0.03, 0.05, 0.045, 0.34))
	draw_circle(middle, radius * 0.17, Color(0.05, 0.07, 0.06, 0.5), true, -1.0, true)
	var lamp := place("lamp").get_center()
	if _fan:
		draw_circle(lamp, 4.5, Color("d9a258", 0.3), true, -1.0, true)
	draw_circle(lamp, 2.0, Color("d9a258") if _fan else Color("4b4a40"), true, -1.0, true)


func _draw_bench() -> void:
	var modern := device.type == "benchMeter"
	if modern:
		for side in 2:
			var vu := _decibels(_values[side] * sqrt(2.0)) + 18.0
			var bar := place("bar", side)
			var lit := roundi(clampf((vu + 20.0) / 23.0, 0.0, 1.0) * 46.0) if device.powered else 0
			for i in lit:
				var step := bar.size.x / 46.0
				draw_rect(Rect2(bar.position.x + step * i, bar.position.y, step * 0.7, bar.size.y), Color("e8c06f") if i >= 40 else Color("82d9c8"))
			var silent := _values[side] < 1e-6
			write("—" if not device.powered else "−∞" if silent else ("%+.1f" % vu).replace("-", "−"), place("value", side), 7.0, Color("9ae5d7"), 1.0)
		write("CLIP", place("clip"), 5.0, Color("ff8c7b") if _clip > 0.0 and device.powered else Color("42615f"), 1.0)
	var graph := place("spectrum")
	draw_rect(graph, Color("071316"))
	for y in [12.0, 32.0, 52.0]:
		var at: float = graph.position.y + graph.size.y * y / 72.0
		draw_line(Vector2(graph.position.x, at), Vector2(graph.end.x, at), Color("213b42"), WIRE)
	for side in 2:
		var bins := rig.audio.spectrum(device.circuit.names["meters.channels.%d.0.analyzer" % side]) if device.powered else PackedFloat32Array()
		var points := PackedVector2Array()
		for x in range(0, 361, 3):
			var level: float = bins[mini(bins.size() - 1, int(20.0 * pow(1000.0, x / 360.0) / 24000.0 * bins.size()))] if bins else -100.0
			points.append(graph.position + Vector2(x / 360.0, (68.0 - clampf((level + 90.0) / 90.0, 0.0, 1.0) * 64.0) / 72.0) * graph.size)
		_curve(points, Color("f2bd65") if side else Color("65cbe1"))
	var correlation := rig.audio.correlation(device.circuit.names["meters.channels.0.0.analyzer"], device.circuit.names["meters.channels.1.0.analyzer"]) if device.powered else 2.0
	var known := correlation <= 1.0
	write("CORR · " + ("%.2f" % correlation if known else "SEM SINAL"), place("correlation"), 6.0, Color("78c9d9") if modern else Color("b9cf8d"), 0.5)
	var track := place("track")
	var dot := place("dot").size
	draw_rect(Rect2(track.position.x + track.size.x * ((correlation if known else 0.0) + 1.0) / 2.0 - dot.x / 2.0, place("dot").position.y, dot.x, dot.y),
		Color("f87171") if known and correlation < 0.0 else Color("6ee7b7", 1.0 if known else 0.2))


func _draw_generator() -> void:
	var s := device.state
	var maker := device.circuit.test_signal
	var running := device.is_running()
	var ink := Color("92dbc8", 1.0 if device.powered else 0.35)
	var quiet := Color("7daaa1", ink.a)
	write(TestSignal.MODES[s.signalMode], place("mode"), 7.0, ink)
	var status := place("status")
	write("DESLIGADO" if not device.powered else ("ATIVO" if s.signalLevel > 0 else "NÍVEL ZERO") if running else "PAUSADO", Rect2(status.end.x - 60.0, status.position.y, 60.0, status.size.y), 5.0, quiet, 1.0)
	write("— — —" if not device.powered else "20 Hz — 20 kHz" if s.signalMode == "pink" else thousands(roundi(maker.frequency())) + " Hz", place("frequency"), 14.0, ink)
	var channel := "%s · NÍVEL %d/10" % ["L + R" if s.signalChannel == "both" else s.signalChannel, s.signalLevel]
	write(channel + (" · %d s" % s.sweepSeconds if s.signalMode == "sweep" else ""), place("channel"), 5.0, quiet)
	var area := place("wave")
	var unit := area.size.x / 180.0
	var points := PackedVector2Array()
	for x in range(0, 181, 3):
		points.append(Vector2(area.position.x + x * unit, area.get_center().y - _wave_at(x, 180.0) * (s.signalLevel / 10.0 * 9.0 if device.powered else 0.0) * unit))
	_curve(points, ink, 1.0)
	if s.signalMode == "sweep" and device.powered:
		var track := Rect2(area.position.x, area.end.y - 1.0, area.size.x, 1.5)
		draw_rect(track, Color("28504a"))
		draw_rect(Rect2(track.position, Vector2(track.size.x * maker.progress(), track.size.y)), ink)


func _wave_at(x: float, width: float) -> float:
	var maker := device.circuit.test_signal
	var phase := rig.clock * 2.0 if device.is_running() else 0.0
	if device.state.signalMode == "pink":
		return sin(x * 1.73 + phase) * 0.4 + sin(x * 0.41 + phase * 0.7) * 0.35 + sin(x * 0.097 + phase * 0.2) * 0.25
	return sin(x / width * TAU * (1.0 + clampf(log(maker.frequency() / 20.0) / log(1000.0), 0.0, 1.0) * 7.0) - phase)


## Dot-matrix display of 168 by 62 cells.
func _draw_dots() -> void:
	var s := device.state
	var on := device.powered
	var area := place("screen")
	var cell := area.size / Vector2(168, 62)
	var lit := Color("bccb72") if on else Color("414b30")
	draw_rect(area, Color("29321f") if on else Color("24281e"))
	for y in range(1, 62, 2): # Unlit cells show between the dots.
		draw_dashed_line(area.position + Vector2(1, y + 0.5) * cell, area.position + Vector2(168, y + 0.5) * cell, Color("354027"), cell.y, cell.x, false)
	var dot := func(x: float, y: float, width: float, height: float, ink: Color) -> void: draw_rect(Rect2(area.position + Vector2(x, y) * cell, Vector2(width, height) * cell), ink)
	var text := func(content: String, x: int, y: int, size := 1) -> void:
		for character in content:
			var rows: Array = PIXELS.get(character, [])
			for row in rows.size():
				for column in 5:
					if rows[row] & (16 >> column):
						dot.call(x + column * size, y + row * size, size, size, lit)
			x += 6 * size
	if not on:
		text.call("STANDBY", 8, 26)
		return
	var maker := device.circuit.test_signal
	var running := device.is_running()
	text.call(str(TestSignal.MODES[s.signalMode]).replace("Í", "I"), 3, 2)
	text.call(("ON" if s.signalLevel > 0 else "ZERO") if running else "PAUSA", 126, 2)
	text.call("20HZ-20KHZ" if s.signalMode == "pink" else thousands(roundi(maker.frequency())) + " HZ", 3, 14, 2)
	text.call("%s NIVEL %d/10" % ["L+R" if s.signalChannel == "both" else s.signalChannel, s.signalLevel], 3, 33)
	if s.signalMode == "sweep":
		text.call("%dS" % s.sweepSeconds, 138, 33)
		dot.call(2, 60, 164, 1, Color("55613b"))
		dot.call(2, 60, roundi(164.0 * maker.progress()), 1, lit)
	for x in range(0, 164, 2):
		dot.call(x + 2, roundi(50.0 - _wave_at(x, 164.0) * s.signalLevel / 10.0 * 6.0), 2, 2, lit)


static func thousands(value: int) -> String:
	return "%d.%03d" % [value / 1000, value % 1000] if value >= 1000 else str(value)
