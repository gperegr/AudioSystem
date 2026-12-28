class_name Shelf
extends RefCounted
## The collection as one piece of furniture shows it: order, place along the shelf and the album taken half out.

const TYPE := "furnitureCoverflow"
const SORTS := {"albums": {"added": "Recentes", "artist": "Artista", "name": "Título", "year": "Ano"}, "playlists": {"added": "Recentes", "artist": "Criador", "name": "Título", "year": "Faixas"}}
const NAMES := {"albums": "Álbuns", "playlists": "Playlists"}

var device: Device
var records: Records

var _ordered: Array = []
var _seen := []


func _init(new_device: Device, new_records: Records) -> void:
	device = new_device
	records = new_records
	_adopt_old_settings()


## Projects of older editions keep only one collection.
func _adopt_old_settings() -> void:
	var state := device.state
	if state.get("coverflowMode") != "playlists":
		state.coverflowMode = "albums"
	var saved: Dictionary = state.coverflowCollections if state.get("coverflowCollections") is Dictionary else {}
	var result := {}
	for mode: String in SORTS:
		var entry: Dictionary = saved[mode] if saved.get(mode) is Dictionary else {}
		var first := mode == "albums"
		var sort: Variant = entry.get("sort", state.get("coverflowSort") if first else null)
		var position: Variant = entry.get("position", state.get("coverflowPosition") if first else null)
		var chosen: Variant = entry.get("selected", state.get("coverflowAlbum") if first else null)
		result[mode] = {"sort": sort if sort in SORTS[mode] else "artist" if first else "added", "position": float(position) if position is float or position is int else 0.0, "selected": chosen if chosen is String else null}
	state.coverflowCollections = result
	for key in ["coverflowSort", "coverflowPosition", "coverflowAlbum"]:
		state.erase(key)


func mode() -> String:
	return device.state.coverflowMode


func place() -> Dictionary:
	return device.state.coverflowCollections[mode()]


func set_mode(value: String) -> void:
	device.state.coverflowMode = value
	if records.spotify:
		records.spotify.load_collection(value)
	records.changed.emit()


func set_sort(value: String) -> void:
	place().sort = value
	records.changed.emit()


## Albums on the shelf; the sleeves that are out on the bench are missing.
func albums() -> Array:
	if records.spotify == null:
		return []
	var source: Array = records.spotify.collections[mode()]
	var out := records.items.filter(func(item: Records.Item) -> bool: return not item.is_disc).map(func(item: Records.Item) -> String: return item.uri)
	var now := [mode(), place().sort, source.size(), out]
	if now != _seen:
		_seen = now
		_ordered = source.filter(func(album: Dictionary) -> bool: return album.uri not in out)
		_ordered.sort_custom(_before)
	return _ordered


func _before(a: Dictionary, b: Dictionary) -> bool:
	match place().sort:
		"artist":
			var order: int = a.by.naturalnocasecmp_to(b.by)
			return order < 0 if order else a.name.naturalnocasecmp_to(b.name) < 0
		"name": return a.name.naturalnocasecmp_to(b.name) < 0
		"year":
			var key := "count" if mode() == "playlists" else "year"
			if a[key] != b[key]:
				return a[key] > b[key]
	return a.order < b.order


## Index of the album half out, or -1.
func chosen() -> int:
	var uri: Variant = place().selected
	var all := albums()
	for i in all.size() if uri else 0:
		if all[i].uri == uri:
			return i
	return -1


func center() -> float:
	var index := chosen()
	return float(index) if index >= 0 else _clamp(place().position)


func _clamp(value: float) -> float:
	return clampf(value, 0.0, maxf(0.0, albums().size() - 1.0))


func move_to(value: float) -> void:
	place().selected = null
	place().position = _clamp(value)


func shift(amount: int) -> void:
	move_to(roundf(center()) + amount)


## Takes an album half out, or puts it back.
func press(index: int) -> void:
	if index < 0 or index >= albums().size():
		return
	var back := chosen() == index
	place().position = float(index)
	place().selected = null if back else albums()[index].uri


func title() -> String:
	return albums()[chosen()].name if chosen() >= 0 else "Sua coleção de discos" if mode() == "albums" else "Suas playlists"


func subtitle() -> String:
	if chosen() >= 0:
		return albums()[chosen()].details
	if albums().is_empty():
		return "Álbuns salvos no Spotify" if mode() == "albums" else "Playlists do Spotify"
	return "Arraste ou role as capas para escolher %s" % ("um álbum" if mode() == "albums" else "uma playlist")


## What the account says; empty when there is nothing to tell.
func message() -> String:
	var spotify := records.spotify
	return "" if spotify == null else spotify.status if spotify.status else spotify.collection_status[mode()]


func count() -> String:
	return "%d / %d" % [roundi(center()) + 1, albums().size()] if albums() else ""


## A sleeve or record of this collection, to take it out.
func describe(index: int) -> Dictionary:
	var album: Dictionary = albums()[index]
	return {"uri": album.uri, "name": album.name, "image": Spotify.cover_url(album, 640.0), "origin": device.id}
