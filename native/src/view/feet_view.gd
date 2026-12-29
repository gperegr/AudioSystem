class_name FeetView
extends Node2D
## The feet that come out when equipment is stacked and go back when it is lifted. They follow what is
## on the screen, so they also move while a device is being dragged.

const OUT := 0.24
const BACK := 0.17
const SHADE := [Color("131617"), Color("454b4e"), Color("181b1d")]

signal stepped ## Feet come out or go back.

var _feet := {} ## Device -> {rects, relative to it, at, time, leaving}
var _places := {}
var _moving := false


## "places" holds where every device is drawn.
func follow(devices: Array[Device], places: Dictionary, delta: float) -> void:
	if places == _places and not _moving:
		return
	_places = places
	var standing := Placement.feet(devices, places)
	var moved := false
	for device: Device in standing:
		var entry: Dictionary = _feet.get(device, {})
		if entry.is_empty() or entry.leaving:
			entry = {"time": 0.0, "leaving": false, "rects": []}
			_feet[device] = entry
			stepped.emit()
		if entry.rects != standing[device].rects:
			entry.rects = standing[device].rects
			moved = true
	for device: Device in _feet.keys():
		var entry: Dictionary = _feet[device]
		if device not in places:
			_feet.erase(device)
			moved = true
			continue
		if entry.get("at") != places[device]:
			entry.at = places[device]
			moved = true
		if device not in standing and not entry.leaving:
			if Placement.in_contact(devices, device, places): # No gap is left to pull them back from.
				_feet.erase(device)
				moved = true
				continue
			entry.leaving = true
			entry.time = 0.0
			stepped.emit()
		var length: float = BACK if entry.leaving else OUT
		if entry.time < length:
			entry.time = minf(length, entry.time + delta)
			moved = true
		elif entry.leaving:
			_feet.erase(device)
			moved = true
	_moving = moved
	if moved:
		queue_redraw()


## How much of a foot is out: it overshoots a little on the way out, like a spring.
static func reach(time: float, leaving: bool) -> float:
	if leaving:
		var back := pow(clampf(time / BACK, 0.0, 1.0), 1.7)
		return lerpf(1.0, 0.92, back / 0.25) if back < 0.25 else lerpf(0.92, 0.0, (back - 0.25) / 0.75)
	var t := 1.0 - pow(1.0 - clampf(time / OUT, 0.0, 1.0), 1.7)
	if t < 0.65:
		return t / 0.65
	return lerpf(1.0, 0.94, (t - 0.65) / 0.17) if t < 0.82 else lerpf(0.94, 1.0, (t - 0.82) / 0.18)


func _draw() -> void:
	for entry: Dictionary in _feet.values():
		var share := reach(entry.time, entry.leaving)
		for foot: Rect2 in entry.rects:
			var area := Rect2(entry.at + foot.position, Vector2(foot.size.x, foot.size.y * share))
			if area.size.y < 0.2:
				continue
			var middle := area.position.x + area.size.x * 0.45
			for half: Array in [[area.position.x, middle, SHADE[0], SHADE[1]], [middle, area.end.x, SHADE[1], SHADE[2]]]:
				draw_polygon(PackedVector2Array([Vector2(half[0], area.position.y), Vector2(half[1], area.position.y), Vector2(half[1], area.end.y), Vector2(half[0], area.end.y)]), PackedColorArray([half[2], half[3], half[3], half[2]]))
			var sole := minf(3.0, area.size.y)
			draw_rect(Rect2(area.position.x, area.end.y - sole, area.size.x, sole), Color("111111"))
			draw_rect(Rect2(area.position, Vector2(area.size.x, minf(4.0, area.size.y))), Color(0, 0, 0, 0.35))
