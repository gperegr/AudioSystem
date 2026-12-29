class_name Microphone
extends RefCounted
## Sound input of the computer, shared by the audio interfaces of the bench.

signal changed

const SYSTEM := "Default" ## Follows the input chosen in the system.
const RATE := 48000.0
const PATIENCE := 3.0 ## Seconds of digital silence that suggest a refused permission.

var message := "Escolha uma entrada e inicie a captura. O macOS pede a permissão do microfone na primeira vez."

var chosen := false ## An input was picked, instead of the one of the system.

var _audio: LabAudio
var _users: Array[Device] = []
var _place := 0.0 ## Reading position between two frames, when the rates differ.
var _last := Vector2.ZERO
var _silence := 0.0
var _heard := false


func _init(audio: LabAudio) -> void:
	_audio = audio


static func inputs() -> PackedStringArray:
	return AudioServer.get_input_device_list()


func current() -> String:
	return AudioServer.input_device


func choose(name: String) -> void:
	var running := not _users.is_empty()
	chosen = true
	if running:
		AudioServer.set_input_device_active(false)
	AudioServer.input_device = name
	if running:
		_begin()
	changed.emit()


func hears(device: Device) -> bool:
	return device in _users


func start(device: Device) -> bool:
	if device in _users:
		return true
	if _users.is_empty() and not _begin():
		return false
	_users.append(device)
	changed.emit()
	return true


func stop(device: Device) -> void:
	if device not in _users:
		return
	_users.erase(device)
	if _users.is_empty():
		AudioServer.set_input_device_active(false)
		message = "Captura parada."
	changed.emit()


func _begin() -> bool:
	_place = 0.0
	_last = Vector2.ZERO
	_silence = 0.0
	_heard = false
	var ready := AudioServer.set_input_device_active(true) == OK
	message = "Captura ativa. O áudio segue às saídas conectadas." if ready \
		else "Não foi possível abrir essa entrada. Confira Ajustes do Sistema → Som → Entrada."
	return ready


## Hands the sound that has arrived to the interfaces that are capturing.
func tick(delta: float) -> void:
	if _users.is_empty():
		return
	var frames := AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	if not _heard:
		for frame in frames:
			if frame != Vector2.ZERO:
				_heard = true
				break
		_silence += delta
		if not _heard and _silence > PATIENCE and _silence - delta <= PATIENCE:
			message = "Nenhum som chegou dessa entrada. Permita o Audio Lab em Ajustes do Sistema → Privacidade e Segurança → Microfone."
			changed.emit()
	if frames.is_empty():
		return
	frames = resample(frames, AudioServer.get_input_mix_rate() / RATE)
	for device in _users:
		_audio.push(device.circuit.capture, frames)


## Converts to the rate of the bench, continuing from the last frame of the previous block.
func resample(frames: PackedVector2Array, step: float) -> PackedVector2Array:
	if is_equal_approx(step, 1.0) or step <= 0.0:
		return frames
	var result := PackedVector2Array()
	while _place < frames.size():
		var index := int(_place)
		var before := frames[index - 1] if index > 0 else _last
		result.append(before.lerp(frames[index], _place - index))
		_place += step
	_place -= frames.size()
	_last = frames[-1]
	return result
