class_name SignalHistory
extends RefCounted
## Levels entering and leaving every device of a system during the last seconds.

const SPAN := 12.0
const FLOOR := -60.0
const GAP := 0.5 ## Seconds without readings that break the line.


class Levels:
	var links := [] ## [source, splitter] in the sound engine.
	var taps: Array[int] = []
	var readings: Array[Dictionary] = [] ## {time, rms, peak, clipping}
	var state := "unavailable"


class Entry:
	var device: Device
	var input := Levels.new()
	var output := Levels.new()
	var clipped_until := -1.0


var entries: Array[Entry] = []
var clock := 0.0

var _rig: Rig
var _shape := ""


func _init(rig: Rig) -> void:
	_rig = rig


static func decibels(value: float) -> float:
	return linear_to_db(value) if value > 0.000001 else -INF


## Height in the graph, from 0 to 1.
static func share(value: float) -> float:
	return clampf((decibels(value) - FLOOR) / -FLOOR, 0.0, 1.0)


static func status(rms: float, peak: float, clipping: bool) -> String:
	if clipping:
		return "clip"
	if peak >= 0.999:
		return "high"
	if decibels(peak) <= FLOOR:
		return "silent"
	return "low" if decibels(rms) < -45.0 else "signal"


## Everything reached from a device by cables or by Bluetooth, closest first.
static func system_of(rig: Rig, first: Device) -> Array[Device]:
	var found: Array[Device] = [first]
	var next := 0
	while next < found.size():
		var device := found[next]
		next += 1
		var near: Array[Device] = []
		for cable in rig.network.cables:
			if cable.from.device == device:
				near.append(cable.to.device)
			elif cable.to.device == device:
				near.append(cable.from.device)
		if device.paired:
			near.append(device.paired)
		for other in near:
			if other not in found:
				found.append(other)
	return found


## Follows the system of a device. Returns whether the list of devices or cables has changed.
func watch(device: Device) -> bool:
	var devices := system_of(_rig, device)
	var facts := devices.map(func(each: Device) -> String: return "%s:%s" % [each.id, each.paired.id if each.paired else ""])
	for cable in _rig.network.cables:
		facts.append("%s.%s:%s.%s" % [cable.from.device.id, cable.from.node, cable.to.device.id, cable.to.node])
	var shape := "|".join(facts)
	if shape == _shape:
		return false
	var before := {}
	for entry in entries:
		before[entry.device] = entry
	stop()
	_shape = shape
	for each in devices:
		var entry := Entry.new()
		entry.device = each
		if each in before: # The past stays when a cable changes.
			entry.input.readings = before[each].input.readings
			entry.output.readings = before[each].output.readings
		_listen(entry)
		entries.append(entry)
	return true


func stop() -> void:
	for entry in entries:
		for side: Levels in [entry.input, entry.output]:
			for link: Array in side.links:
				_rig.audio.disconnect_nodes(link[0], link[1])
				_rig.audio.free_node(link[1])
			for tap in side.taps:
				_rig.audio.free_node(tap)
	entries.clear()
	_shape = ""


func _listen(entry: Entry) -> void:
	var seen := []
	for port in entry.device.ports:
		# An input is heard at the cable that arrives, before its gain and source selector.
		var cable: Cable = null if port.is_output else _rig.network.cable_at(port)
		var node := cable.from.audio_id if cable else port.audio_id
		if node not in seen:
			seen.append(node)
			_tap(entry.output if port.is_output else entry.input, node)
	if entry.input.taps.is_empty() and entry.device.paired and entry.device.circuit.names.has("nodes.in"):
		_tap(entry.input, entry.device.circuit.names["nodes.in"])


## Channels are measured apart: opposite sides of a stereo signal must not cancel out.
func _tap(side: Levels, node: int) -> void:
	var split := _rig.audio.create_node("splitter")
	_rig.audio.connect_nodes(node, split)
	side.links.append([node, split])
	for channel in 2:
		var tap := _rig.audio.create_node("analyser")
		_rig.audio.connect_nodes(split, tap, channel)
		side.taps.append(tap)


func measure(delta: float) -> void:
	clock += delta
	for entry in entries:
		var clipping := _rig.clipping(entry.device)
		if clipping:
			entry.clipped_until = clock + 1.2
		var spotify := _rig.records.on_platter(entry.device) != null
		for side: Levels in [entry.input, entry.output]:
			var level := Vector2.ZERO
			if not spotify:
				for tap in side.taps:
					level = level.max(_rig.audio.level(tap))
			var leaving := side == entry.output
			side.state = "spotify" if spotify else "unavailable" if side.taps.is_empty() else status(level.x, level.y, leaving and entry.clipped_until > clock)
			if not side.readings.is_empty() and clock - side.readings.back().time > GAP:
				side.readings.clear()
			side.readings.append({"time": clock, "rms": level.x, "peak": level.y, "clipping": leaving and clipping})
			while side.readings[0].time < clock - SPAN:
				side.readings.pop_front()
