class_name Port
extends RefCounted
## One physical connector of a device.

var device: Device
var node: String ## Name of the audio node, also used by project files.
var type: String ## rca-l, rca-r, rca, p2, p10 or wire.
var is_output: bool
var channel: String ## "L", "R" or empty for stereo and mono connectors.
var role: String
var signal_kind: String ## Fixed level printed on the connector, when there is one.
var title: String
var rect: Rect2
var audio_id: int


func _init(owner: Device, data: Dictionary, audio_base: Callable) -> void:
	device = owner
	node = data.node
	type = data.type
	is_output = data.io == "out"
	channel = data.channel
	role = data.role
	signal_kind = data.signal
	title = data.title
	rect = Rect2(data.rect[0], data.rect[1], data.rect[2], data.rect[3])
	audio_id = audio_base.call(int(data.audio))


## Where the cable meets the connector, relative to the device.
func anchor() -> Vector2:
	return rect.position + rect.size * Vector2(0.5, 0.69 if type == "wire" else 0.5)


func position() -> Vector2:
	return device.position + anchor()


func is_rca() -> bool:
	return type.begins_with("rca")


## "L", "R" or empty, also deduced from node names such as "outR".
func lane() -> String:
	return channel if channel != "" else node.right(1) if node.right(1) in ["L", "R"] else ""


func is_stereo_jack() -> bool:
	return type in ["p2", "p10"] and lane() == ""
