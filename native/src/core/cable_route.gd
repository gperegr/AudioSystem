class_name CableRoute
extends RefCounted
## Shortest route in horizontal and vertical segments around the equipment, apart from the other cables.
## Follows src/modules/orthogonal-cables.js of the browser edition.

const SPACING := 18.0
const MARGIN := 8.0
const EPS := 0.001

var _boxes := {} ## Device -> Rect2
var _lanes: Array[Rect2] = [] ## Segments already taken; flat rectangles.


## "views" gives the drawing of each device, whose position runs ahead of the device during a drag.
func _init(views: Dictionary) -> void:
	for device: Device in views:
		if not Library.is_furniture(device.type): # Cables hang in front of furniture.
			_boxes[device] = Rect2(views[device].position, device.size).grow(MARGIN)


static func _inside(point: Vector2, box: Rect2) -> bool:
	return point.x > box.position.x + EPS and point.x < box.end.x - EPS and point.y > box.position.y + EPS and point.y < box.end.y - EPS


static func _crosses(a: Vector2, b: Vector2, box: Rect2) -> bool:
	var low := a.min(b)
	var high := a.max(b)
	return high.x > box.position.x + EPS and low.x < box.end.x - EPS and high.y > box.position.y + EPS and low.y < box.end.y - EPS


static func _exit(point: Vector2, boxes: Array) -> Vector2:
	var y := point.y + 32.0
	for box: Rect2 in boxes:
		if point.x > box.position.x and point.x < box.end.x and box.position.y >= point.y:
			y = minf(y, box.position.y)
	return Vector2(point.x, y)


func find(start: Vector2, end: Vector2, source: Device, target: Device, offset: float) -> PackedVector2Array:
	var boxes := []
	for device: Device in _boxes:
		if device != source and device != target and not _inside(start, _boxes[device]) and not _inside(end, _boxes[device]):
			boxes.append(_boxes[device])
	var a := _exit(start, boxes)
	var b := _exit(end, boxes)
	var near := Rect2(a, Vector2.ZERO).expand(b).grow(72.0)
	var lanes := _lanes.filter(func(lane: Rect2) -> bool: return lane.position.x <= near.end.x and lane.end.x >= near.position.x if lane.size.y == 0.0 else lane.position.y <= near.end.y and lane.end.y >= near.position.y)
	var search := Search.new(a, b, boxes, lanes, offset)
	var best := search.run(false, INF)
	if not best.is_empty() and not lanes.is_empty(): # Keeping apart is a preference, never a reason for a long detour.
		var apart := search.run(true, best.length + SPACING * 4.0)
		if not apart.is_empty():
			best = apart
	var points: Array = [start] + (best.points if not best.is_empty() else [a, Vector2(b.x, a.y), b]) + [end]
	var result := _simplify(points)
	for i in range(1, result.size()):
		if result[i].y == result[i - 1].y or (i > 1 and i < result.size() - 1):
			_lanes.append(Rect2(result[i], Vector2.ZERO).expand(result[i - 1]))
	return result


static func _simplify(raw: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point: Vector2 in raw:
		if not points.is_empty() and points[-1] == point:
			continue
		points.append(point)
		while points.size() >= 3:
			var a := points[-3]
			var b := points[-2]
			if not ((a.x == b.x and b.x == point.x) or (a.y == b.y and b.y == point.y)):
				break
			points.remove_at(points.size() - 2)
			if points[-1] == points[-2]:
				points.remove_at(points.size() - 1)
	return points


## Search over the lines through the corners of the obstacles.
class Search:
	var _a: Vector2
	var _b: Vector2
	var _boxes: Array
	var _lanes: Array
	var _xs: Array
	var _ys: Array
	var _clear := {}
	var _heap := []

	func _init(a: Vector2, b: Vector2, boxes: Array, lanes: Array, offset: float) -> void:
		_a = a
		_b = b
		_boxes = boxes
		_lanes = lanes
		var xs := {}
		var ys := {}
		for shift: float in [0.0, -SPACING, SPACING]:
			for end: Vector2 in [a, b]:
				xs[end.x + shift] = true
				ys[end.y + shift] = true
		ys[maxf(a.y, b.y) + absf(offset)] = true
		for box: Rect2 in boxes:
			for corner: Vector2 in [box.position, box.end]:
				xs[corner.x] = true
				ys[corner.y] = true
		for lane: Rect2 in lanes:
			for shift: float in [-SPACING, SPACING]:
				if lane.size.y == 0.0:
					ys[lane.position.y + shift] = true
				else:
					xs[lane.position.x + shift] = true
		_xs = xs.keys()
		_ys = ys.keys()
		_xs.sort()
		_ys.sort()

	func _point(node: int) -> Vector2:
		return Vector2(_xs[node / _ys.size()], _ys[node % _ys.size()])

	func _is_clear(from: int, to: int, p: Vector2, q: Vector2) -> bool:
		var key := Vector2i(mini(from, to), maxi(from, to))
		if key not in _clear:
			_clear[key] = not _boxes.any(func(box: Rect2) -> bool: return CableRoute._crosses(p, q, box))
		return _clear[key]

	func _congestion(p: Vector2, q: Vector2) -> float:
		var level := p.y == q.y
		var penalty := 0.0
		for lane: Rect2 in _lanes:
			if level != (lane.size.y == 0.0):
				continue
			var separation := absf(p.y - lane.position.y) if level else absf(p.x - lane.position.x)
			if separation >= SPACING - EPS:
				continue
			var overlap := minf(maxf(p.x, q.x), lane.end.x) - maxf(minf(p.x, q.x), lane.position.x) if level else minf(maxf(p.y, q.y), lane.end.y) - maxf(minf(p.y, q.y), lane.position.y)
			penalty += maxf(0.0, overlap) * 0.35 * (1.0 - separation / SPACING)
		return penalty

	func _push(entry: Array) -> void:
		var i := _heap.size()
		_heap.append(entry)
		while i:
			var parent := (i - 1) >> 1
			if _heap[parent][0] <= entry[0]:
				break
			_heap[i] = _heap[parent]
			i = parent
		_heap[i] = entry

	func _pop() -> Array:
		var result: Array = _heap[0]
		var last: Array = _heap.pop_back()
		if not _heap.is_empty():
			var i := 0
			while i * 2 + 1 < _heap.size():
				var child := i * 2 + 1
				if child + 1 < _heap.size() and _heap[child + 1][0] < _heap[child][0]:
					child += 1
				if _heap[child][0] >= last[0]:
					break
				_heap[i] = _heap[child]
				i = child
			_heap[i] = last
		return result

	static func _distance(p: Vector2, q: Vector2) -> float:
		return absf(p.x - q.x) + absf(p.y - q.y)

	func run(separate: bool, longest: float) -> Dictionary:
		var rows := _ys.size()
		var source := _xs.find(_a.x) * rows + _ys.find(_a.y)
		var target := _xs.find(_b.x) * rows + _ys.find(_b.y)
		var best := {source * 3 + 2: [0.0, 0.0, -1]} # Cost, length and previous step.
		_heap = []
		_push([_distance(_a, _b), source * 3 + 2, 0.0])
		while not _heap.is_empty():
			var entry := _pop()
			var key: int = entry[1]
			var current: Array = best[key]
			if current[0] != entry[2]:
				continue
			var node := key / 3
			var heading := key % 3
			if node == target:
				var points := []
				var step := key
				while step >= 0:
					points.push_front(_point(step / 3))
					step = best[step][2]
				return {"points": points, "length": current[1]}
			var p := _point(node)
			var row := node % rows
			for next: int in [node - rows if node >= rows else -1, node + rows if node / rows + 1 < _xs.size() else -1, node - 1 if row else -1, node + 1 if row + 1 < rows else -1]:
				if next < 0:
					continue
				var q := _point(next)
				var axis := 0 if p.y == q.y else 1
				if (node == source and q.y < p.y) or (next == target and q.y > p.y): # Both plugs leave downwards.
					continue
				var length: float = current[1] + _distance(p, q)
				if length + _distance(q, _b) > longest + EPS or not _is_clear(node, next, p, q):
					continue
				var cost: float = entry[2] + _distance(p, q) + (6.0 if heading != 2 and axis != heading else 0.0) + (_congestion(p, q) if separate else 0.0)
				var next_key := next * 3 + axis
				if best.has(next_key) and best[next_key][0] <= cost:
					continue
				best[next_key] = [cost, length, key]
				_push([cost + _distance(q, _b), next_key, cost])
		return {}
