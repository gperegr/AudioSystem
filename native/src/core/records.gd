class_name Records
extends RefCounted
## Spotify sleeves and records outside the collection: where they lie, which turntable carries each one and how
## loud Spotify should be through the cables and controls of the bench.

signal changed
signal notice(text: String)

const DISC := 534.0 ## Side of a record.
const SLEEVE := 550.0
const LIMIT := 200
const STEP := 0.1 ## Seconds between changes of volume, and how much it changes at a time.
const SEND := 0.45 ## Seconds between volume commands, which Spotify limits.


## A sleeve, or a record out of its sleeve.
class Item extends RefCounted:
	var is_disc := false
	var uri := ""
	var name := ""
	var image := ""
	var origin: Variant = null ## Collection it came from.
	var id := ""
	var position := Vector2.ZERO
	var open := false ## The sleeve shows its record.
	var platter: Device = null ## Turntable that carries the record.

	func size() -> Vector2:
		return Vector2.ONE * (DISC if is_disc else SLEEVE)


var items: Array[Item] = [] ## From back to front.
var spotify: Spotify ## Not present in tests of the rules.
var playing: Device = null ## Turntable that has Spotify.

var _rig: Rig:
	get: return _owner.get_ref()
var _owner: WeakRef
var _volume := 0.0
var _wait := 0.0
var _send := 0.0
var _starting := 0 ## Grows with each start and stop, so that a late answer does not undo the last one.
var _fresh := {} ## Turntables whose record has not played yet.


func _init(rig: Rig) -> void:
	_owner = weakref(rig)


static func _valid(uri: Variant) -> bool:
	return uri is String and RegEx.create_from_string("^spotify:(album|playlist):[A-Za-z0-9]+$").search(uri) != null


func find(uri: String, disc: bool) -> Item:
	for item in items:
		if item.uri == uri and item.is_disc == disc:
			return item
	return null


func on_platter(device: Device) -> Item:
	for item in items:
		if item.platter == device and device:
			return item
	return null


# Moving

## Area where they may lie; they lie on nothing in particular, as in the browser edition.
static func clamp_place(item: Item, at: Vector2) -> Vector2:
	var world := Placement.world_size()
	return at.clamp(Vector2.ZERO, Vector2(world.x, Placement.bounds().end.y) - item.size())


func add(record: Dictionary, disc: bool) -> Item:
	if not _valid(record.get("uri")) or find(record.uri, disc) or items.size() >= LIMIT * 2:
		return null
	var item := Item.new()
	item.is_disc = disc
	item.uri = record.uri
	item.name = str(record.get("name", "Disco do Spotify" if disc else "Álbum")).left(160)
	item.image = record.image if record.get("image") is String and record.image.begins_with("https://") else ""
	item.origin = record.get("origin")
	item.id = str(record.get("id", ("vinyl_%08x" if disc else "album_%08x") % randi()))
	item.open = record.get("open") == true
	item.position = clamp_place(item, Vector2(float(record.get("x", 0.0)), float(record.get("y", 0.0))))
	items.append(item)
	changed.emit()
	return item


func remove(item: Item) -> void:
	lift(item)
	items.erase(item)
	changed.emit()
	_rig.edited.emit()


## Leaves it aligned with the grid.
func put_down(item: Item, at: Vector2) -> void:
	item.position = clamp_place(item, Vector2(Library.snap(at.x), Library.snap(at.y)))
	items.erase(item)
	items.append(item)
	changed.emit()
	_rig.edited.emit()


## Takes a record off its turntable, which stops.
func lift(item: Item) -> void:
	var device := item.platter
	if device == null:
		return
	_rig.set_playing(device, false)
	item.platter = null
	_fresh.erase(device)
	changed.emit()
	_rig.device_changed.emit(device)


func place(item: Item, device: Device, quiet := false) -> bool:
	if not Library.in_group(device.type, "TURNTABLE_TYPES"):
		return false
	var other := on_platter(device)
	if other and other != item:
		notice.emit("Este prato já tem um disco.")
		return false
	lift(item)
	_rig.set_playing(device, false)
	item.platter = device
	_fresh[device] = true
	if device.type == "turntableLinear" and device.state.tt.disc == "none":
		device.state.tt.disc = "lp"
	if device.state.has("lidOpen"):
		device.state.lidOpen = true
	changed.emit()
	_rig.device_changed.emit(device)
	if not quiet:
		notice.emit("O Play controla o Spotify. Cabos e volumes determinam se você o ouve. O ruído do vinil pode tocar junto, mas os demais efeitos dos aparelhos não alteram a música.")
		_rig.edited.emit()
	return true


func forget(device: Device) -> void:
	var item := on_platter(device)
	if item:
		item.position = clamp_place(item, device.position + Vector2((device.size.x - DISC) / 2.0, -DISC))
		lift(item)


func clear() -> void:
	for item: Item in items.duplicate():
		lift(item)
	items.clear()
	changed.emit()


# Project

func describe(item: Item) -> Dictionary:
	var result := {"id": item.id, "uri": item.uri, "name": item.name, "image": item.image, "origin": item.origin, "x": item.position.x, "y": item.position.y}
	if item.is_disc:
		result.turntableId = item.platter.id if item.platter else null
	else:
		result.open = item.open
	return result


func capture(disc: bool) -> Array:
	return items.filter(func(item: Item) -> bool: return item.is_disc == disc).map(describe)


func restore(record: Variant, disc: bool) -> Item:
	if not record is Dictionary:
		return null
	for axis in ["x", "y"]:
		if not (record.get(axis) is float or record.get(axis) is int):
			return null
	var item := add(record, disc)
	if item and disc and record.get("turntableId") is String:
		var device := _rig.find(record.turntableId)
		if device:
			place(item, device, true)
	return item


# Playback

## Whether another turntable already has Spotify, telling so.
func busy(device: Device) -> bool:
	if playing and playing != device:
		notice.emit("Pare o outro toca-discos do Spotify antes de reproduzir este.")
		return true
	return false


## The turntable has started; "track" chooses one of the record.
func start(device: Device, track := -1) -> void:
	var item := on_platter(device)
	playing = device
	_starting += 1
	var turn := _starting
	_volume = path_volume(device)
	if spotify == null:
		return
	var trouble := await spotify.play(item.uri, track, not _fresh.has(device), _volume)
	if turn != _starting: # It was stopped, or another one started, before Spotify answered.
		return
	if trouble:
		notice.emit(trouble)
		_rig.set_playing(device, false)
	else:
		_fresh.erase(device)


func stop(device: Device) -> void:
	if playing != device:
		return
	playing = null
	_starting += 1
	if spotify:
		spotify.pause()


## Plays one track of the record on this turntable.
func choose(device: Device, track: int) -> void:
	if not device.powered:
		notice.emit("Ligue o toca-discos para reproduzir a faixa.")
	elif not busy(device):
		if device.state.playing:
			start(device, track)
		else:
			device.track_wanted = track
			_rig.set_playing(device, true)


func tick(delta: float) -> void:
	if playing == null or spotify == null:
		return
	_wait += delta
	_send += delta
	if _wait >= STEP:
		_wait = 0.0
		_volume = move_toward(_volume, path_volume(playing), 0.08)
	if _send >= SEND:
		_send = 0.0
		spotify.set_volume(_volume)


## Loudest way from the turntable to something that is heard.
func path_volume(source: Device) -> float:
	var solo := _rig.devices.any(func(device: Device) -> bool: return Library.is_listening(device.type) and device.state.get("solo", false))
	return minf(0.65, _loudest(source, source, null, 1.0, solo, {}) * 0.55 * minf(1.0, _rig.output_level))


func _loudest(source: Device, device: Device, input: Port, gain: float, solo: bool, seen: Dictionary) -> float:
	if not device.powered or device.damaged():
		return 0.0
	if device != source:
		if device.state.get("muted", false) or device.state.get("streamMute", false) or device.state.get("preMuted", false):
			return 0.0
		if device.state.get("volume") is float and not device.type.ends_with("Aurenne220"):
			gain *= clampf(device.state.volume, 0.0, 1.0)
		if device.state.get("channelVolumes") is Array:
			gain *= clampf(device.state.channelVolumes.max(), 0.0, 1.0)
	if Library.is_listening(device.type):
		return gain if not solo or device.state.get("solo", false) else 0.0
	var best := 0.0
	for output in device.ports:
		if not output.is_output or (input and input not in Network.routed_inputs(output)) or not Network.port_open(output):
			continue
		var cable := _rig.network.cable_at(output)
		if cable == null or seen.has(cable.to) or not Network.input_selected(cable.to):
			continue
		var level := gain
		if device.type == "preAurenne220" and not output.node.begins_with("rec"):
			level *= minf(1.0, Circuit.aurenne_gain(device.state.aurenne220, output.lane()))
		seen[cable.to] = true
		best = maxf(best, _loudest(source, cable.to.device, cable.to, level, solo, seen))
		seen.erase(cable.to)
	return best
