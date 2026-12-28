class_name MenuMusic
extends RefCounted
## Soundtrack of the start menu. It goes straight to the listening output and resumes where it stopped.

const FILE := "res://assets/audio/menu-blues.mp3"

var playing := false

var _audio: LabAudio
var _player: int
var _gain: int
var _buffer := 0
var _offset := 0.0
var _started := 0.0


func _init(rig: Rig) -> void:
	_audio = rig.audio
	_player = _audio.create_node("player")
	_gain = _audio.create_node("gain")
	_audio.set_param(_gain, "gain", 0.0)
	_audio.connect_nodes(_player, _gain)
	_audio.connect_nodes(_gain, rig.ambience_input())


func play(volume: float) -> void:
	if not _buffer:
		_buffer = _audio.load_audio(load(FILE).data)
	if not _buffer or volume <= 0.0:
		return
	_audio.set_param(_gain, "gain", volume, 0.15)
	if not playing:
		playing = true
		_started = Time.get_ticks_msec() / 1000.0
		_audio.play(_player, _buffer, fmod(_offset, _audio.audio_duration(_buffer)), true)


## Fades out; "silence" ends the playback once the fade is over.
func stop() -> void:
	if playing:
		playing = false
		_offset += Time.get_ticks_msec() / 1000.0 - _started
		_audio.set_param(_gain, "gain", 0.0, 0.06)


func silence() -> void:
	if not playing:
		_audio.stop(_player)
