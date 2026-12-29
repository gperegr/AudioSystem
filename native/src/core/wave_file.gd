class_name WaveFile
## Sounds made by the app, as WAV files in memory.

const RATE := 48000


static func from_bytes(samples: PackedByteArray, channels: int) -> PackedByteArray:
	var file := StreamPeerBuffer.new()
	file.put_data("RIFF".to_ascii_buffer())
	file.put_u32(36 + samples.size())
	file.put_data("WAVEfmt ".to_ascii_buffer())
	file.put_u32(16)
	file.put_u16(1)
	file.put_u16(channels)
	file.put_u32(RATE)
	file.put_u32(RATE * 2 * channels)
	file.put_u16(2 * channels)
	file.put_u16(16)
	file.put_data("data".to_ascii_buffer())
	file.put_u32(samples.size())
	file.put_data(samples)
	return file.data_array


## "samples" holds one value per frame and channel, from -1 to 1.
static func from_floats(samples: PackedFloat32Array, channels := 1) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
	return from_bytes(bytes, channels)
