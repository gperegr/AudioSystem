class_name Placement
extends RefCounted
## Where equipment may stand: room limits, furniture, stacking feet and collisions.

const CLEARANCE := 0.5
const WALL_BOTTOM := 450.0 ## Wall lamps stay this far above the bottom of the world.


static func world_size() -> Vector2:
	return Vector2(Library.catalog.world[0], Library.catalog.world[1])


## Area in which equipment may be placed; its bottom is the floor line.
static func bounds() -> Rect2:
	var world := world_size()
	var inset: float = Library.catalog.sideInset
	return Rect2(inset, 0.0, world.x - inset * 2.0, floorf((world.y - Library.catalog.floor) / Library.GRID) * Library.GRID)


static func area_for(device: Device) -> Rect2:
	var area := bounds()
	if Library.is_wall_lamp(device.type):
		area.end.y = floorf((world_size().y - WALL_BOTTOM) / Library.GRID) * Library.GRID
	return area


## Front panels in the shared chassis widths, which stack on feet.
static func is_chassis(device: Device) -> bool:
	return device.size.x in [380.0, 560.0, 760.0] and not Library.is_furniture(device.type)


static func has_feet(device: Device) -> bool:
	return not Library.is_furniture(device.type) and not Library.is_lamp(device.type) and not Library.catalog.interfaces.get(device.type, {}).get("passive", false) \
			and device.size.x >= 300.0 and (device.size.y < device.size.x * 0.8 or device.type == "tapeDeck")


static func _overlap(ax: float, aw: float, bx: float, bw: float) -> float:
	return minf(ax + aw, bx + bw) - maxf(ax, bx)


static func _stacks(ax: float, aw: float, bx: float, bw: float) -> bool:
	return _overlap(ax, aw, bx, bw) >= minf(aw, bw) * 0.7


## Pulls a chassis onto the one below it, directly or on its feet.
static func snap(devices: Array[Device], device: Device, at: Vector2, zoom: float) -> Vector2:
	if not is_chassis(device):
		return at
	var best := at
	var nearest := 14.0 / zoom
	for lower in devices:
		if lower == device or not is_chassis(lower) or not _stacks(at.x, device.size.x, lower.position.x, lower.size.x):
			continue
		if absf(at.y + device.size.y - lower.position.y) <= maxf(4.0, 4.0 / zoom):
			return Vector2(at.x, lower.position.y - device.size.y)
		var y := Library.snap(lower.position.y - Library.FOOT_HEIGHT) - device.size.y
		if y >= 0.0 and absf(at.y - y) <= nearest:
			nearest = absf(at.y - y)
			best = Vector2(at.x, y)
	return best


## Aligns the left and bottom edges to the grid, inside the room.
static func snap_to_grid(device: Device, at: Vector2) -> Vector2:
	var area := area_for(device)
	var x := clampf(Library.snap(at.x), ceilf(area.position.x / Library.GRID) * Library.GRID, floorf((area.end.x - device.size.x) / Library.GRID) * Library.GRID)
	var bottom := clampf(Library.snap(at.y + device.size.y), ceilf(device.size.y / Library.GRID) * Library.GRID, area.end.y)
	return Vector2(x, bottom - device.size.y)


static func _obstacles(devices: Array[Device], ignored: Array) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for device in devices:
		if device not in ignored and not Library.is_lamp(device.type): # Lamps hang in front of or behind anything.
			for shape in device.shapes(device.position):
				result.append(shape.grow(-CLEARANCE))
	return result


static func _fits(moving: Array, positions: Array, offset: Vector2, obstacles: Array[Rect2]) -> bool:
	for i in moving.size():
		var at: Vector2 = positions[i] + offset
		if not area_for(moving[i]).encloses(Rect2(at, moving[i].size)):
			return false
		if Library.is_lamp(moving[i].type):
			continue
		for shape: Rect2 in moving[i].shapes(at):
			for obstacle in obstacles:
				if shape.intersects(obstacle):
					return false
	return true


static func can_place(devices: Array[Device], device: Device, at: Vector2) -> bool:
	return _fits([device], [at], Vector2.ZERO, _obstacles(devices, [device]))


## Nearest free positions for a group that keeps its arrangement; empty when nothing fits.
static func settle(devices: Array[Device], moving: Array, positions: Array) -> Array:
	# Every pair of a moving part and an obstacle forbids a rectangle of displacements.
	var forbidden: Array[Rect2] = []
	var obstacles := _obstacles(devices, moving)
	var low := Vector2(-INF, -INF)
	var high := Vector2(INF, INF)
	for i in moving.size():
		var room := area_for(moving[i])
		low = low.max(room.position - positions[i])
		high = high.min(room.end - moving[i].size - positions[i])
		if not Library.is_lamp(moving[i].type):
			for shape: Rect2 in moving[i].shapes(positions[i]):
				for obstacle in obstacles:
					forbidden.append(Rect2(obstacle.position - shape.end, obstacle.size + shape.size))
	var best := Vector2.INF
	var rows := ceili(world_size().y / Library.GRID)
	for row in range(0, rows * 2 + 1): # 0, -1, 1, -2, 2…
		var y := (-(row + 1) / 2 if row % 2 else row / 2) * Library.GRID
		if absf(y) >= best.length():
			break
		if y < low.y or y > high.y:
			continue
		var blocked := forbidden.filter(func(area: Rect2) -> bool: return area.position.y < y and y < area.end.y)
		for side: float in [-1.0, 1.0]:
			var x := _first_free(blocked, side, low.x, high.x)
			if is_finite(x) and Vector2(x, y).length() < best.length():
				best = Vector2(x, y)
	return [] if best == Vector2.INF else positions.map(func(at: Vector2) -> Vector2: return at + best)


## First displacement along a row, going to one side in steps of the grid, outside every blocked stretch.
static func _first_free(blocked: Array, side: float, low: float, high: float) -> float:
	var x := maxf(0.0, ceilf(low / Library.GRID) * Library.GRID) if side > 0.0 else minf(0.0, floorf(high / Library.GRID) * Library.GRID)
	var settled := false
	while not settled:
		settled = true
		for area: Rect2 in blocked:
			if area.position.x < x and x < area.end.x:
				x = ceilf(area.end.x / Library.GRID) * Library.GRID if side > 0.0 else floorf(area.position.x / Library.GRID) * Library.GRID
				settled = false
	return x if x >= low and x <= high else INF


## Moves whatever overlaps the rest to the nearest free place, such as in projects of older editions.
static func separate(devices: Array[Device]) -> Array[Device]:
	var moved: Array[Device] = []
	var placed: Array[Device] = []
	var order := devices.duplicate()
	order.sort_custom(func(a: Device, b: Device) -> bool: return Library.is_furniture(a.type) and not Library.is_furniture(b.type))
	for device: Device in order:
		var free := settle(placed, [device], [device.position])
		if not free.is_empty() and free[0] != device.position:
			device.position = free[0]
			moved.append(device)
		placed.append(device)
	return moved


## Moving furniture carries everything standing on or inside it, and whatever is stacked on that.
static func with_contents(devices: Array[Device], selected: Array) -> Array:
	var result := selected.duplicate()
	if not result.any(func(device: Device) -> bool: return Library.is_furniture(device.type)):
		return result
	var index := 0
	while index < result.size():
		for device in devices:
			if device not in result and _belongs_to(device, result[index]):
				result.append(device)
		index += 1
	return result


static func _belongs_to(device: Device, base: Device) -> bool:
	var box := device.rect()
	var below := base.rect()
	var overlap := _overlap(box.position.x, box.size.x, below.position.x, below.size.x)
	var touches := func(y: float) -> bool: return y - box.end.y >= -CLEARANCE and y - box.end.y <= Library.FOOT_HEIGHT + CLEARANCE
	if overlap <= CLEARANCE:
		return false
	if not Library.is_furniture(base.type):
		return touches.call(below.position.y) and overlap >= minf(box.size.x, below.size.x) * 0.7
	var config: Dictionary = Library.catalog.furniture[base.type]
	var surfaces: Array = config.surfaces
	if config.get("back", false) and box.position.x >= below.position.x + config.inset - CLEARANCE and box.end.x <= below.end.x - config.inset + CLEARANCE:
		var board := 16.0 if config.get("rack", false) else 20.0
		for i in range(1, surfaces.size()): # Inside a bay, even when not resting on it.
			if box.position.y >= below.position.y + surfaces[i - 1] + board - CLEARANCE and box.end.y <= below.position.y + surfaces[i] + CLEARANCE:
				return true
	return surfaces.any(func(surface: float) -> bool: return touches.call(below.position.y + surface))


## Surface directly below a device, touching or within the height of its feet: {device, y}. "places" says
## where devices are drawn when that is not where they stand.
static func support(devices: Array[Device], device: Device, places := {}) -> Dictionary:
	var at: Vector2 = places.get(device, device.position)
	var bottom := at.y + device.size.y
	var best := {}
	var consider := func(lower: Device, y: float) -> void:
		if y >= bottom and y - bottom <= Library.FOOT_HEIGHT and (best.is_empty() or y < best.y):
			best.device = lower
			best.y = y
	for lower in devices:
		if lower == device or Library.is_lamp(lower.type):
			continue
		var base: Vector2 = places.get(lower, lower.position)
		if Library.is_furniture(lower.type):
			var config: Dictionary = Library.catalog.furniture[lower.type]
			if at.x >= base.x + config.inset - 1.0 and at.x + device.size.x <= base.x + config.width - config.inset + 1.0:
				for surface: float in config.surfaces:
					consider.call(lower, base.y + surface)
		elif has_feet(lower) and _stacks(at.x, device.size.x, base.x, lower.size.x):
			consider.call(lower, base.y)
	return best


static func in_contact(devices: Array[Device], device: Device, places := {}) -> bool:
	var below := support(devices, device, places)
	return not below.is_empty() and below.y - places.get(device, device.position).y - device.size.y <= CLEARANCE


## Feet that hold stacked equipment, relative to each device: device -> {rects, support}.
static func feet(devices: Array[Device], places := {}) -> Dictionary:
	var result := {}
	for device in devices:
		if not has_feet(device):
			continue
		var below := support(devices, device, places)
		var bottom: float = places.get(device, device.position).y + device.size.y
		if below.is_empty() or below.y - bottom <= CLEARANCE:
			continue
		var inset := maxf(16.0, device.size.x * 0.1)
		var rects: Array[Rect2] = []
		for x: float in [inset, device.size.x - inset - 22.0]:
			rects.append(Rect2(x, device.size.y, 22.0, below.y - bottom))
		result[device] = {"rects": rects, "support": below.device}
	return result
