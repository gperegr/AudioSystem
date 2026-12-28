class_name HistoryPanel
extends VBoxContainer
## Input and output levels of every device in the system of the selected one, over the last seconds.

signal picked(device: Device)

const INPUT := "86bfe2"
const OUTPUT := "9ddbc6"
const HOT := "f38d91"
const FAINT := "dfbb76"
const STATES := {"spotify": "Spotify não mensurável", "unavailable": "Sem porta", "clip": "Saturação detectada", "high": "Pico alto", "silent": "Sem sinal digital", "low": "Nível baixo", "signal": "Sinal presente"}


class Trace:
	extends Control
	var side: SignalHistory.Levels
	var history: SignalHistory
	var tint: Color

	func _init() -> void:
		custom_minimum_size = Vector2(35, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _line(key: String) -> PackedVector2Array:
		var points := PackedVector2Array()
		for reading: Dictionary in side.readings:
			points.append(Vector2(size.x * (1.0 - (history.clock - reading.time) / SignalHistory.SPAN), 25.0 - 24.0 * SignalHistory.share(reading[key])))
		return points

	func _draw() -> void:
		var faint := 0.3 if side.state in ["unavailable", "spotify"] else 1.0
		for y in [1.0, 10.0, 19.0]:
			draw_line(Vector2(0, y), Vector2(size.x, y), Look.color("border", 0.35 * faint))
		draw_line(Vector2(0, 27), Vector2(size.x, 27), Look.color("border", 0.8 * faint), 2.0)
		if faint < 1.0:
			return
		var peaks := _line("peak")
		if peaks.size() < 2:
			return
		for i in peaks.size():
			if side.readings[i].clipping or side.readings[i].peak >= 0.999:
				draw_line(Vector2(peaks[i].x, 1), Vector2(peaks[i].x, 25), Color(Look.signal_ink(HOT), 0.7))
		draw_polyline(peaks, Color(tint, 0.45), 1.0, true)
		draw_polyline(_line("rms"), tint, 1.5, true)
		draw_line(Vector2(0, 27), Vector2(size.x * SignalHistory.share(side.readings.back().rms), 27), tint, 2.0)


var _history: SignalHistory
var _device: Device
var _rows := VBoxContainer.new()
var _updates: Array[Callable] = []


func _init(rig: Rig, device: Device) -> void:
	_history = SignalHistory.new(rig)
	_device = device
	add_theme_constant_override("separation", 8)
	var legend := Kit.row(6)
	for each: Array in [["Entrada", INPUT], ["Saída", OUTPUT]]:
		var dot := TextureRect.new()
		dot.texture = Icons.disc(Look.signal_ink(each[1]), 8)
		dot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		legend.add_child(dot)
		legend.add_child(Look.text(each[0], 12))
	legend.add_child(Kit.spacer())
	legend.add_child(Look.text("12 s · −60 → 0 dBFS", 11, "secondary"))
	add_child(legend)
	add_child(Look.text("Maior nível entre portas e canais. Escala digital, não volume real.", 11, "muted", Look.MEDIUM, true))
	add_child(Look.text("Spotify não passa por estes medidores.", 11, "muted", Look.MEDIUM, true))
	_rows.add_theme_constant_override("separation", 8)
	add_child(_rows)
	var clock := Timer.new()
	clock.wait_time = 0.08
	clock.autostart = true
	clock.timeout.connect(_measure)
	add_child(clock)
	tree_exiting.connect(_history.stop)


func _measure() -> void:
	if not is_visible_in_tree(): # A closed panel costs nothing.
		if not _history.entries.is_empty():
			_history.stop()
		return
	if _history.watch(_device):
		_list()
	_history.measure(0.08)
	for update in _updates:
		update.call()


func _list() -> void:
	_updates.clear()
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry in _history.entries:
		_rows.add_child(HSeparator.new())
		var name_button := Kit.button(entry.device.name(), picked.emit.bind(entry.device))
		name_button.flat = true
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.clip_text = true
		for state in ["normal", "hover", "pressed"]:
			name_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		name_button.add_theme_color_override("font_hover_color", Look.color("accent"))
		_rows.add_child(name_button)
		_rows.add_child(_reading("Entrada", entry.input, INPUT))
		_rows.add_child(_reading("Saída", entry.output, OUTPUT))


func _reading(title: String, side: SignalHistory.Levels, base: String) -> Control:
	var box := Kit.column(1)
	var line := Kit.row(8)
	var label := Look.text(title, 11, "secondary")
	label.custom_minimum_size.x = 48
	var trace := Trace.new()
	trace.side = side
	trace.history = _history
	var value := Look.text("—", 11, "text", Look.SEMIBOLD)
	value.custom_minimum_size.x = 40
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for each: Control in [label, trace, value]:
		line.add_child(each)
	box.add_child(line)
	var state := Look.text("", 10, "secondary")
	var indent := MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 56)
	indent.add_child(state)
	box.add_child(indent)
	_updates.append(func() -> void:
		var alert: String = {"clip": HOT, "high": HOT, "low": FAINT}.get(side.state, "")
		trace.tint = Look.signal_ink(alert if alert != "" else base)
		state.text = STATES[side.state]
		state.add_theme_color_override("font_color", Look.signal_ink(alert) if alert != "" else Look.color("secondary"))
		var last: Dictionary = side.readings.back()
		value.text = "—" if side.state in ["unavailable", "spotify"] else _number(last.rms)
		trace.tooltip_text = "Pico: %s dBFS" % _number(last.peak)
		trace.queue_redraw())
	return box


static func _number(value: float) -> String:
	var level := SignalHistory.decibels(value)
	return "%.1f" % level if is_finite(level) else "−∞"
