class_name TrackTitle
extends RefCounted
## Reads what an audio file says about its music.


## Longest covers and tags worth reading.
const MAX_COVER := 4 << 20
const MAX_TAG := 16 << 20


static func read(bytes: PackedByteArray) -> String:
	return tags(bytes).title


## Title, artist, album and cover, from the ID3v2 tag of an MP3 file or the comments of a FLAC file.
static func tags(bytes: PackedByteArray) -> Dictionary:
	var result := {"title": "", "artist": "", "album": "", "cover": null}
	if bytes.size() < 10:
		return result
	if bytes.slice(0, 4).get_string_from_ascii() == "fLaC":
		_read_flac(bytes, result)
	elif bytes.slice(0, 3).get_string_from_ascii() == "ID3" and bytes[3] in [2, 3, 4] and not bytes[5] & 0x80:
		_read_id3(bytes, result)
	return result


static func _read_id3(bytes: PackedByteArray, result: Dictionary) -> void:
	var version := bytes[3]
	var end := mini(mini(bytes.size(), 10 + _synchsafe(bytes, 6)), MAX_TAG)
	var offset := 10
	if bytes[5] & 0x40:
		if version == 2 or end < 14:
			return
		offset += 4 + _big_endian(bytes, 10, 4) if version == 3 else _synchsafe(bytes, 10)
	var id_length := 3 if version == 2 else 4
	var header := 6 if version == 2 else 10
	while offset + header <= end:
		var id := bytes.slice(offset, offset + id_length).get_string_from_ascii()
		var size := _big_endian(bytes, offset + 3, 3) if version == 2 else _big_endian(bytes, offset + 4, 4) if version == 3 else _synchsafe(bytes, offset + 4)
		if id.length() < id_length or size < 1 or offset + header + size > end:
			return
		if version == 2 or not bytes[offset + 9]:
			var key: String = {"TIT2": "title", "TT2": "title", "TPE1": "artist", "TP1": "artist", "TALB": "album", "TAL": "album"}.get(id, "")
			if key != "":
				result[key] = _decode(bytes.slice(offset + header, offset + header + size))
			elif id == "APIC" and result.cover == null and size <= MAX_COVER:
				result.cover = _picture(_after_description(bytes.slice(offset + header, offset + header + size)))
		offset += header + size


## A picture frame starts with its format, its use and a description of it.
static func _after_description(frame: PackedByteArray) -> PackedByteArray:
	var at := frame.find(0, 1)
	if at < 0:
		return PackedByteArray()
	at += 2
	var wide := frame[0] in [1, 2]
	while at + 1 < frame.size() and (frame[at] or (wide and frame[at + 1])):
		at += 2 if wide else 1
	return frame.slice(at + (2 if wide else 1))


static func _picture(data: PackedByteArray) -> Image:
	if data.size() < 12:
		return null
	var image := Image.new()
	var error := ERR_FILE_UNRECOGNIZED
	if data[0] == 0xff and data[1] == 0xd8:
		error = image.load_jpg_from_buffer(data)
	elif data[0] == 0x89 and data[1] == 0x50:
		error = image.load_png_from_buffer(data)
	elif data.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(data)
	if error != OK or image.is_empty():
		return null
	if maxi(image.get_width(), image.get_height()) > 512:
		var ratio := 512.0 / maxi(image.get_width(), image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * ratio)), maxi(1, roundi(image.get_height() * ratio)), Image.INTERPOLATE_LANCZOS)
	return image


static func _read_flac(bytes: PackedByteArray, result: Dictionary) -> void:
	var offset := 4
	while offset + 4 <= bytes.size() and offset < MAX_TAG:
		var kind := bytes[offset] & 127
		var last := bytes[offset] & 128
		var start := offset + 4
		var end := start + _big_endian(bytes, offset + 1, 3)
		if end > bytes.size():
			return
		if kind == 4:
			_read_comments(bytes.slice(start, end), result)
		elif kind == 6 and result.cover == null and end - start <= MAX_COVER:
			var block := bytes.slice(start, end)
			var at := 8 + _big_endian(block, 4, 4) if block.size() >= 8 else block.size()
			at = at + 4 + _big_endian(block, at, 4) + 16 if at + 4 <= block.size() else block.size()
			if at + 4 <= block.size():
				result.cover = _picture(block.slice(at + 4))
		offset = end
		if last:
			return


static func _read_comments(block: PackedByteArray, result: Dictionary) -> void:
	if block.size() < 8:
		return
	var at := 4 + block.decode_u32(0)
	if at + 4 > block.size():
		return
	var count := mini(1000, block.decode_u32(at))
	at += 4
	for i in count:
		if at + 4 > block.size():
			return
		var length := block.decode_u32(at)
		at += 4
		if at + length > block.size():
			return
		var entry := block.slice(at, at + length).get_string_from_utf8()
		var key := entry.get_slice("=", 0).to_lower()
		if key in ["title", "artist", "album"]:
			result[key] = entry.substr(key.length() + 1).left(240)
		at += length


static func _decode(frame: PackedByteArray) -> String:
	var body := frame.slice(1)
	var text := ""
	match frame[0]:
		0:
			for byte in body: # Latin-1 code points match Unicode.
				text += char(byte) if byte else " "
		1, 2:
			var big := frame[0] == 2 or (body.size() > 1 and body[0] == 0xfe and body[1] == 0xff)
			if big:
				for i in range(0, body.size() - 1, 2):
					var low := body[i]
					body[i] = body[i + 1]
					body[i + 1] = low
			text = body.get_string_from_utf16()
		_:
			text = body.get_string_from_utf8()
	return text.replace("\ufeff", "").strip_edges().left(240)


static func _big_endian(bytes: PackedByteArray, at: int, count: int) -> int:
	var value := 0
	for i in count:
		value = value << 8 | bytes[at + i]
	return value


static func _synchsafe(bytes: PackedByteArray, at: int) -> int:
	return bytes[at] << 21 | bytes[at + 1] << 14 | bytes[at + 2] << 7 | bytes[at + 3]
