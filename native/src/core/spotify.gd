class_name Spotify
extends Node
## The person's Spotify account: collection, covers and playback. The music comes out of the Spotify application of
## this computer, which this one directs, because Spotify only gives its sound to browsers and to its own players.
## The session is kept in memory, as in the browser edition, and is lost when the application closes.

signal changed

const CLIENT_ID := "346af0eed59d4119b71d37808aec1f33"
const SCOPES := "user-library-read playlist-read-private playlist-read-collaborative user-read-playback-state user-modify-playback-state"
const PORT := 8765 ## The one of the local server of the browser edition, whose address is registered.
const LOGIN_SECONDS := 300.0
const COVER := 640
const COVERS_KEPT := 400
const LISTS_KEPT := 24
const PLAYER_SECONDS := 15.0 ## How long the Spotify application may take to open.
const POLL := 2.0
const EMPTY := {"albums": "Nenhum álbum salvo na sua biblioteca do Spotify.", "playlists": "Nenhuma playlist encontrada na sua biblioteca do Spotify."}
const PAGE := "<!doctype html><meta charset=utf-8><title>Audio Lab</title><body style='font:18px system-ui;background:#1e272a;color:#f7e8cf;display:grid;place-items:center;height:90vh'><p>%s</p>"

var api := "https://api.spotify.com/v1"
var accounts := "https://accounts.spotify.com"
var open_page := OS.shell_open ## Replaced in tests.
var open_player := _open_application
var status := "Conecte sua conta Spotify para ver sua coleção."
var collections := {"albums": [], "playlists": []}
var collection_status := {"albums": "", "playlists": ""}

var _loaded := {"albums": false, "playlists": false}
var _loading := {"albums": false, "playlists": false}
var _access := ""
var _refresh := ""
var _expires := 0.0
var _renewing := false
var _session := 0 ## Grows when the account changes, so that late answers are ignored.
var _server: TCPServer
var _visitors: Array = [] ## Connections of the browser that have not sent their request yet.
var _login := {}
var _device := ""
var _before := -1 ## Volume of Spotify before the first record, given back at the end.
var _sent_volume := -1
var _playback := {}
var _playback_at := 0.0
var _poll := 0.0
var _lists := {}
var _covers := {} ## URL -> Texture2D, or null while it is on the way.


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func connected() -> bool:
	return _access != ""


func _say(text: String) -> void:
	status = text
	changed.emit()


# Requests

## {code, data, wait}; code 0 means that nobody answered.
func _fetch(url: String, method := HTTPClient.METHOD_GET, headers := PackedStringArray(), body := "") -> Dictionary:
	var request := HTTPRequest.new()
	request.use_threads = true
	request.timeout = 20.0
	add_child(request)
	if request.request(url, headers, method, body) != OK:
		request.queue_free()
		return {"code": 0, "data": {}, "wait": 0.0, "bytes": PackedByteArray()}
	var answer: Array = await request.request_completed
	request.queue_free()
	var bytes: PackedByteArray = answer[3]
	var data: Variant = JSON.parse_string(bytes.get_string_from_utf8()) if bytes.size() and bytes[0] in [0x7b, 0x5b] else null
	var wait := 0.0
	for header: String in answer[2]:
		if header.to_lower().begins_with("retry-after:"):
			wait = header.get_slice(":", 1).to_float()
	return {"code": answer[1] if answer[0] == HTTPRequest.RESULT_SUCCESS else 0, "data": data if data is Dictionary else {}, "wait": wait, "bytes": bytes}


func _ask_token(fields: Dictionary) -> bool:
	fields.client_id = CLIENT_ID
	var session := _session
	var answer := await _fetch(accounts + "/api/token", HTTPClient.METHOD_POST, ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.new().query_string_from_dict(fields))
	if session != _session or answer.code != 200 or not answer.data.get("access_token") is String:
		return false
	_access = answer.data.access_token
	_refresh = answer.data.get("refresh_token", _refresh)
	_expires = _now() + answer.data.get("expires_in", 3600.0) - 60.0
	return true


func _call(path: String, method := HTTPClient.METHOD_GET, body: Variant = null) -> Dictionary:
	for attempt in 4:
		while _renewing:
			await get_tree().process_frame
		if _access != "" and _now() >= _expires:
			_renewing = true
			var renewed := _refresh != "" and await _ask_token({"grant_type": "refresh_token", "refresh_token": _refresh})
			_renewing = false
			if not renewed:
				_end_session("A sessão terminou. Conecte ao Spotify novamente.")
		if _access == "":
			break
		if path.begins_with("http") and not path.begins_with(api): # The session goes only to Spotify.
			break
		var headers := PackedStringArray(["Authorization: Bearer " + _access])
		if body != null:
			headers.append("Content-Type: application/json")
		elif method == HTTPClient.METHOD_PUT or method == HTTPClient.METHOD_POST:
			headers.append("Content-Length: 0")
		var session := _session
		var answer := await _fetch(path if path.begins_with("http") else api + path, method, headers, "" if body == null else JSON.stringify(body))
		if session != _session:
			break
		if answer.code == 429 and attempt < 3:
			await get_tree().create_timer(minf(10.0, maxf(1.0, answer.wait))).timeout
			continue
		if answer.code == 401:
			_end_session("A sessão terminou. Conecte novamente.")
		return answer
	return {"code": 401, "data": {}, "wait": 0.0}


static func _done(answer: Dictionary) -> bool:
	return answer.code >= 200 and answer.code < 300


# Account

static func _base64(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


## Address to register for the application in the Spotify dashboard.
static func return_address(port := PORT) -> String:
	return "http://127.0.0.1:%d/" % port


## Opens the Spotify page in the browser, which comes back to an address of this computer.
func login() -> void:
	_stop_waiting()
	_server = TCPServer.new()
	if _server.listen(PORT, "127.0.0.1") != OK and _server.listen(0, "127.0.0.1") != OK:
		_server = null
		_say("Não foi possível preparar a conexão neste computador.")
		return
	var random := Crypto.new()
	_login = {"verifier": _base64(random.generate_random_bytes(48)), "state": _base64(random.generate_random_bytes(24)),
		"address": return_address(_server.get_local_port()), "until": _now() + LOGIN_SECONDS}
	open_page.call(accounts + "/authorize?" + HTTPClient.new().query_string_from_dict({
		"response_type": "code", "client_id": CLIENT_ID, "scope": SCOPES, "redirect_uri": _login.address, "code_challenge_method": "S256",
		"code_challenge": _base64(_login.verifier.sha256_buffer()), "state": _login.state}))
	_say("Autorize o Audio Lab na página do Spotify que abriu no navegador.")


func _stop_waiting() -> void:
	if _server:
		_server.stop()
	_server = null
	_visitors.clear()
	_login = {}


func _welcome() -> void:
	if _now() > _login.until:
		_stop_waiting()
		_say("A autorização não chegou a tempo. Tente conectar novamente.")
		return
	while _server.is_connection_available():
		_visitors.append([_server.take_connection(), ""])
	for visitor: Array in _visitors.duplicate():
		var peer: StreamPeerTCP = visitor[0]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or visitor[1].length() > 8192:
			_visitors.erase(visitor)
			continue
		var waiting := peer.get_available_bytes()
		if waiting:
			visitor[1] += peer.get_data(waiting)[1].get_string_from_ascii()
		if "\r\n\r\n" in visitor[1]:
			_visitors.erase(visitor)
			_receive(peer, visitor[1].get_slice(" ", 1))
			if _server == null:
				return


func _receive(peer: StreamPeerTCP, address: String) -> void:
	var fields := {}
	for pair in address.get_slice("?", 1).split("&"):
		fields[pair.get_slice("=", 0)] = pair.get_slice("=", 1).uri_decode()
	var ours: bool = fields.get("state") == _login.state and (fields.has("code") or fields.has("error"))
	var text := "Você já pode voltar ao Audio Lab." if ours else "Página não encontrada."
	var body := (PAGE % text).to_utf8_buffer()
	peer.put_data(("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if ours else "404 Not Found", body.size()]).to_ascii_buffer() + body)
	if not ours:
		return
	var login_data := _login
	_stop_waiting()
	if fields.has("error"):
		_say("O Spotify não autorizou a conexão.")
		return
	_say("Conectando…")
	DisplayServer.window_move_to_foreground()
	if await _ask_token({"grant_type": "authorization_code", "code": fields.code, "redirect_uri": login_data.address, "code_verifier": login_data.verifier}):
		_say("")
		load_collection("albums")
	else:
		_say("Não foi possível concluir a conexão.")


func _end_session(reason: String) -> void:
	_session += 1
	_access = ""
	_refresh = ""
	_device = ""
	_playback = {}
	_lists.clear()
	_loading = {"albums": false, "playlists": false}
	_say(reason)


func logout() -> void:
	pause()
	_end_session("Conta desconectada.")
	for mode: String in collections:
		collections[mode] = []
		_loaded[mode] = false
		collection_status[mode] = ""
	changed.emit()


# Collection

func load_collection(mode: String) -> void:
	if not connected() or _loaded[mode] or _loading[mode]:
		return
	_loading[mode] = true
	var plural := "álbuns" if mode == "albums" else "playlists"
	collection_status[mode] = "Carregando %s…" % plural
	changed.emit()
	var session := _session
	var found := []
	var next: Variant = "/me/%s?limit=50" % mode
	while next is String:
		var answer := await _call(next)
		if session != _session:
			return
		if not _done(answer):
			collection_status[mode] = "Permissão insuficiente. Desconecte e conecte o Spotify novamente." if answer.code == 403 else "Não foi possível carregar %s %s (%d)." % ["os" if mode == "albums" else "as", plural, answer.code]
			_loading[mode] = false
			changed.emit()
			return
		for entry: Variant in answer.data.get("items", []):
			var item: Variant = entry.get("album") if entry is Dictionary and mode == "albums" else entry
			if item is Dictionary and item.get("uri") is String:
				found.append(_summary(item, mode, found.size()))
		next = answer.data.get("next")
		collections[mode] = found.duplicate()
		collection_status[mode] = "Carregando %s… %d de %d" % [plural, found.size(), answer.data.get("total", found.size())]
		changed.emit()
	collections[mode] = found
	_loaded[mode] = true
	_loading[mode] = false
	collection_status[mode] = "" if found else EMPTY[mode]
	changed.emit()


## What the shelf shows of an album or playlist.
static func _summary(item: Dictionary, mode: String, order: int) -> Dictionary:
	var images := []
	for image: Variant in item.images if item.get("images") is Array else []:
		if image is Dictionary and str(image.get("url", "")).begins_with("http"):
			images.append([image.width if image.get("width") else INF, image.url])
	images.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var by := ", ".join((item.get("artists", []) as Array).map(func(artist: Dictionary) -> String: return str(artist.get("name", ""))))
	if mode == "playlists":
		var owner: Variant = item.get("owner")
		by = str(owner.get("display_name") if owner.get("display_name") else owner.get("id", "")) if owner is Dictionary else ""
	var contents: Variant = item.get("items", item.get("tracks")) # Renamed by Spotify in 2026.
	var count := int(contents.get("total", 0)) if contents is Dictionary else 0
	var year := str(item.get("release_date", "")).left(4)
	return {"uri": item.uri, "name": str(item.get("name", "")), "by": by, "year": year, "count": count, "images": images, "order": order,
		"details": "%s · %s" % [by, "%d faixas" % count if mode == "playlists" else year]}


## Address of the smallest cover that is large enough.
static func cover_url(album: Dictionary, width: float) -> String:
	for image: Array in album.images:
		if image[0] >= width:
			return image[1]
	return album.images[-1][1] if album.images else ""


## The picture, or null until it arrives; "changed" tells when it does.
func cover(url: String) -> Texture2D:
	if url == "":
		return null
	if not _covers.has(url):
		_covers[url] = null
		_load_cover(url)
	return _covers[url]


func _load_cover(url: String) -> void:
	var answer := await _fetch(url)
	var bytes: PackedByteArray = answer.bytes
	var image := Image.new()
	var error := ERR_FILE_UNRECOGNIZED
	if answer.code == 200 and bytes.size() > 12:
		if bytes[0] == 0xff and bytes[1] == 0xd8:
			error = image.load_jpg_from_buffer(bytes)
		elif bytes[0] == 0x89:
			error = image.load_png_from_buffer(bytes)
		elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
			error = image.load_webp_from_buffer(bytes)
	if error != OK or image.is_empty():
		return
	if maxi(image.get_width(), image.get_height()) > COVER:
		image.resize(COVER, COVER, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	_covers[url] = ImageTexture.create_from_image(image)
	if _covers.size() > COVERS_KEPT:
		_covers.erase(_covers.keys()[0])
	changed.emit()


## Tracks of a record, or a message when they cannot be read.
func load_tracks(uri: String) -> Variant:
	if _lists.has(uri):
		return _lists[uri]
	var kind := uri.get_slice(":", 1)
	var tracks := []
	var next: Variant = "/albums/%s/tracks?limit=50" % uri.get_slice(":", 2) if kind == "album" else "/playlists/%s/items?limit=50" % uri.get_slice(":", 2)
	while next is String:
		var answer := await _call(next)
		if not _done(answer):
			return "Não foi possível carregar as faixas (%d)." % answer.code
		for entry: Variant in answer.data.get("items", []):
			var track: Variant = entry if kind == "album" else entry.get("item", entry.get("track")) if entry is Dictionary else null
			if track is Dictionary and track.get("uri") is String:
				tracks.append({"uri": track.uri, "name": str(track.get("name", "Faixa sem título")), "seconds": track.get("duration_ms", 0) / 1000.0, "index": tracks.size()})
			else:
				tracks.append(null)
		next = answer.data.get("next")
	_lists[uri] = tracks
	if _lists.size() > LISTS_KEPT:
		_lists.erase(_lists.keys()[0])
	return tracks


# Playback

static func _open_application() -> void:
	if OS.get_name() == "macOS":
		OS.create_process("/usr/bin/open", ["-g", "-a", "Spotify"])
	else:
		OS.shell_open("spotify:")


static func _computer_name() -> String:
	var output := []
	if OS.get_name() == "macOS":
		OS.execute("/usr/sbin/scutil", ["--get", "ComputerName"], output)
	return output[0].strip_edges().to_lower() if output else ""


## Finds the Spotify application of this computer, opening it if necessary. Returns a message when there is none.
func _find_player() -> String:
	var until := _now() + PLAYER_SECONDS
	var opened := false
	var here := _computer_name()
	while true:
		var answer := await _call("/me/player/devices")
		if answer.code == 403:
			return "Permissão insuficiente. Desconecte e conecte o Spotify novamente."
		if answer.code == 401:
			return status
		var computers: Array = answer.data.get("devices", []).filter(func(each: Dictionary) -> bool: return each.get("type") == "Computer" and each.get("id") and not each.get("is_restricted", false))
		computers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.get("is_active", false) and not b.get("is_active", false))
		for each: Dictionary in computers:
			if here != "" and str(each.get("name", "")).to_lower() == here:
				computers.push_front(each)
				break
		if computers:
			_device = computers[0].id
			if _before < 0 and computers[0].get("volume_percent") != null:
				_before = int(computers[0].volume_percent)
			return ""
		if _now() > until:
			return "Abra o aplicativo do Spotify neste computador e tente novamente. É ele que toca os discos."
		if not opened:
			opened = true
			open_player.call()
			_say("Abrindo o Spotify…")
		await get_tree().create_timer(1.0).timeout
	return ""


## Path of a command with the player that receives it.
func _to_player(command: String, fields := "") -> String:
	return "/me/player/%s?%sdevice_id=%s" % [command, fields + "&" if fields else "", _device.uri_encode()]


func _explain(answer: Dictionary, otherwise: String) -> String:
	if _done(answer):
		return ""
	var reason := str(answer.data.error.get("reason", "")) if answer.data.get("error") is Dictionary else ""
	if reason == "PREMIUM_REQUIRED" or answer.code == 403 and reason == "":
		return "Reprodução exige Spotify Premium."
	return "O Spotify não respondeu. Confira a internet." if answer.code == 0 else otherwise % answer.code


## Starts a record, from one of its tracks if "track" is not negative, or goes on where it stopped.
## Returns a message when it was not possible.
func play(uri: String, track: int, resume: bool, volume: float) -> String:
	if not connected():
		return "Conecte ao Spotify para tocar este disco."
	var trouble := await _find_player()
	if status == "Abrindo o Spotify…":
		_say("")
	if trouble:
		return trouble
	await set_volume(volume)
	var going_on: bool = resume and track < 0 and _playback.get("context") == uri
	var body := {}
	if not going_on:
		body = {"context_uri": uri}
		if track >= 0:
			body.offset = {"position": track}
	var answer := await _call(_to_player("play"), HTTPClient.METHOD_PUT, body)
	if answer.code == 404: # The application was closed meanwhile.
		_device = ""
	trouble = _explain(answer, "Não foi possível tocar o disco (%d).")
	if trouble == "":
		if not going_on:
			_playback = {"context": uri, "position": 0.0, "duration": 0.0, "track": "", "track_uri": "", "repeat": _playback.get("repeat", false), "shuffle": _playback.get("shuffle", false)}
		_playback.paused = false
		_playback_at = _now()
		_poll = 0.6
		changed.emit()
	return trouble


func pause() -> void:
	if _device == "" or _playback.get("paused", true):
		return
	_playback.position = position()
	_playback.paused = true
	changed.emit()
	await _call(_to_player("pause"), HTTPClient.METHOD_PUT)
	if _before >= 0 and _playback.get("paused", true): # The person's own music comes back at its volume.
		await _call(_to_player("volume", "volume_percent=%d" % _before), HTTPClient.METHOD_PUT)
		_sent_volume = -1
		_before = -1


func set_volume(value: float) -> void:
	var percent := roundi(clampf(value, 0.0, 1.0) * 100.0)
	if _device != "" and percent != _sent_volume:
		_sent_volume = percent
		await _call(_to_player("volume", "volume_percent=%d" % percent), HTTPClient.METHOD_PUT)


func skip(command: String) -> void:
	if _device != "":
		await _call(_to_player(command), HTTPClient.METHOD_POST)
		_poll = 0.4


func seek(seconds: float) -> String:
	if _device == "" or not _playback.get("duration"):
		return "A faixa do Spotify ainda não está pronta."
	seconds = clampf(seconds, 0.0, _playback.duration)
	_playback.position = seconds
	_playback_at = _now()
	changed.emit()
	return _explain(await _call(_to_player("seek", "position_ms=%d" % int(seconds * 1000.0)), HTTPClient.METHOD_PUT), "Não foi possível mudar a posição da faixa (%d).")


func set_repeat(on: bool) -> String:
	return await _set_mode("repeat", on, "track" if on else "off", "Não foi possível mudar a repetição (%d).")


func set_shuffle(on: bool) -> String:
	return await _set_mode("shuffle", on, "true" if on else "false", "Não foi possível mudar a ordem aleatória (%d).")


func _set_mode(mode: String, on: bool, value: String, otherwise: String) -> String:
	if _device == "":
		return "O player do Spotify não está conectado."
	var trouble := _explain(await _call(_to_player(mode, "state=" + value), HTTPClient.METHOD_PUT), otherwise)
	if trouble == "":
		_playback[mode] = on
	changed.emit()
	return trouble


## What is playing: context, track, track_uri, duration, paused, repeat and shuffle.
func playback() -> Dictionary:
	return _playback


func position() -> float:
	var elapsed := 0.0 if _playback.get("paused", true) else _now() - _playback_at
	var duration: float = _playback.get("duration", 0.0)
	return minf(duration, _playback.get("position", 0.0) + elapsed)


func _read_playback() -> void:
	var session := _session
	var asked := _now()
	var answer := await _call("/me/player")
	if session != _session or answer.code != 200 or _playback_at > asked:
		return
	var item: Variant = answer.data.get("item")
	var context: Variant = answer.data.get("context")
	_playback = {"context": str(context.get("uri", "")) if context is Dictionary else "", "track": str(item.get("name", "")) if item is Dictionary else "",
		"track_uri": str(item.get("uri", "")) if item is Dictionary else "", "duration": item.get("duration_ms", 0) / 1000.0 if item is Dictionary else 0.0,
		"position": (answer.data.progress_ms if answer.data.get("progress_ms") else 0) / 1000.0, "paused": not answer.data.get("is_playing", false),
		"repeat": answer.data.get("repeat_state") == "track", "shuffle": answer.data.get("shuffle_state", false) == true}
	_playback_at = _now()
	changed.emit()


func _process(delta: float) -> void:
	if _server:
		_welcome()
	if connected() and _device != "" and not _playback.get("paused", true):
		_poll -= delta
		if _poll <= 0.0:
			_poll = POLL
			_read_playback()
