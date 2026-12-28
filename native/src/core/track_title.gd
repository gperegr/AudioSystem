class_name TrackTitle
extends RefCounted
## Reads the title from the ID3v2 tag of an MP3 file.


static func read(bytes: PackedByteArray) -> String:
	if bytes.size() < 10 or bytes.slice(0, 3).get_string_from_ascii() != "ID3" or bytes[3] not in [2, 3, 4] or bytes[5] & 0x80:
		return ""
	var version := bytes[3]
	var end := mini(mini(bytes.size(), 10 + _synchsafe(bytes, 6)), 1 << 20)
	var offset := 10
	if bytes[5] & 0x40:
		if version == 2 or end < 14:
			return ""
		offset += 4 + _big_endian(bytes, 10, 4) if version == 3 else _synchsafe(bytes, 10)
	var id_length := 3 if version == 2 else 4
	var header := 6 if version == 2 else 10
	while offset + header <= end:
		var id := bytes.slice(offset, offset + id_length).get_string_from_ascii()
		var size := _big_endian(bytes, offset + 3, 3) if version == 2 else _big_endian(bytes, offset + 4, 4) if version == 3 else _synchsafe(bytes, offset + 4)
		if id.length() < id_length or size < 1 or offset + header + size > end:
			break
		if id in ["TIT2", "TT2"]:
			return "" if version != 2 and bytes[offset + 9] else _decode(bytes.slice(offset + header, offset + header + size))
		offset += header + size
	return ""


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
