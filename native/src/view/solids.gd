class_name Solids
extends RefCounted
## Equipment as plain boxes [x, y, width, height, front, back], from which shadows are made.

const MAX := 24


static func of(device: Device) -> Array:
	if FurnitureView.models(device.type):
		return FurnitureView.boxes_of(device)
	if Library.is_lamp(device.type):
		return []
	if CabinetView.models(device.type):
		return CabinetView.boxes(device).map(func(box: Array) -> Array: return [box[1], box[2], box[3], box[4], 0.0, box[6]])
	var size := device.size
	if HeadphoneView.models(device.type): # Foot, post and the two cups.
		return [[size.x * 0.12, size.y - 12.0, size.x * 0.76, 12.0, 0.0, 90.0], [size.x * 0.44, size.y * 0.15, size.x * 0.12, size.y * 0.8, 35.0, 55.0],
				[size.x * 0.04, size.y * 0.42, size.x * 0.2, size.y * 0.36, 20.0, 70.0], [size.x * 0.76, size.y * 0.42, size.x * 0.2, size.y * 0.36, 20.0, 70.0]]
	return [[size.x * 0.06, size.y * 0.06, size.x * 0.88, size.y * 0.94, 0.0, minf(60.0, size.x * 0.6)]]


static func send(material: ShaderMaterial, boxes: Array) -> void:
	var fronts: Array[Vector4] = []
	var depths: Array[Vector2] = []
	for box: Array in boxes.slice(0, MAX):
		fronts.append(Vector4(box[0], box[1], box[2], box[3]))
		depths.append(Vector2(box[4], box[5]))
	material.set_shader_parameter("solid_count", fronts.size())
	fronts.resize(MAX)
	depths.resize(MAX)
	material.set_shader_parameter("solids", fronts)
	material.set_shader_parameter("solid_depths", depths)
