class_name RainSound
extends RefCounted
## Quiet filtered noise that accompanies the rain, independent of the equipment and its meters.

var _audio: LabAudio
var _player: int
var _gain: int
var _buffer := 0


func _init(rig: Rig) -> void:
	_audio = rig.audio
	_player = _audio.create_node("player")
	_gain = _audio.create_node("gain")
	var highpass := _audio.create_node("biquad", "highpass")
	var lowpass := _audio.create_node("biquad", "lowpass")
	for setting: Array in [[highpass, 170.0], [lowpass, 4800.0]]:
		_audio.set_param(setting[0], "frequency", setting[1])
		_audio.set_param(setting[0], "Q", 0.5)
	_audio.set_param(_gain, "gain", 0.0)
	_audio.connect_nodes(_player, highpass)
	_audio.connect_nodes(highpass, lowpass)
	_audio.connect_nodes(lowpass, _gain)
	_audio.connect_nodes(_gain, rig.ambience_input())


func set_intensity(amount: float, output_level: float) -> void:
	if amount > 0.0 and not _buffer:
		_buffer = _audio.load_audio(_noise(4))
		_audio.play(_player, _buffer, 0.0, true)
	_audio.set_param(_gain, "gain", 0.035 * pow(amount * 0.15, 1.4) * output_level, 0.16)


## White noise as a stereo WAV file.
static func _noise(seconds: int) -> PackedByteArray:
	var samples := Crypto.new().generate_random_bytes(seconds * 48000 * 4)
	var file := StreamPeerBuffer.new()
	file.put_data("RIFF".to_ascii_buffer())
	file.put_u32(36 + samples.size())
	file.put_data("WAVEfmt ".to_ascii_buffer())
	file.put_u32(16)
	file.put_u16(1)
	file.put_u16(2)
	file.put_u32(48000)
	file.put_u32(48000 * 4)
	file.put_u16(4)
	file.put_u16(16)
	file.put_data("data".to_ascii_buffer())
	file.put_u32(samples.size())
	file.put_data(samples)
	return file.data_array
