class_name TopView
extends ModelView
## Valves and transformers of the valve amplifier, the wide volume control over the streaming amplifier and the pods
## of the tweeters that stand on loudspeakers.

const TYPES := ["powerValve", "streamIntegrated", "floorDiamond", "shelfTop"]
const REAL_DEPTH := 300.0
const POWER_VALVES := [160.0, 306.0, 454.0, 600.0]
const SMALL_VALVES := [60.0, 166.0, 272.0, 380.0, 488.0, 594.0, 700.0]
const PODS := { ## Middle, radius and colours of the shell and the dome.
	"floorDiamond": [Vector2(150, 44), 34.0, Color("2f5c4b"), Color("e6ecea")],
	"shelfTop": [Vector2(134.5, 32), 32.0, Color("52646f"), Color("b9c6cd")],
}
const KNOB := Vector2(259.5, 71.0) ## Middle and radius.

var device: Device

var _heat := 0.0
var _volume := -1.0


func _init(new_device: Device) -> void:
	device = new_device
	make_material()
	_heat = 1.0 if device.powered else 0.0
	_build()


## Height of the cabinet under them.
func _ground() -> float:
	return device.definition.top


func animate(delta: float) -> void:
	if device.type == "powerValve":
		var goal := 1.0 if device.powered else 0.0
		if _heat != goal: # Valves warm up slowly and cool down faster.
			_heat = move_toward(_heat, goal, delta / (3.0 if goal else 1.2))
			_build()
	elif device.type == "streamIntegrated" and _volume != device.state.volume:
		_build()


func _build() -> void:
	_solids.clear()
	var ground := _ground()
	if device.type == "powerValve":
		for each: Array in [[120.0, 136.0], [380.0, 150.0], [640.0, 136.0]]:
			var tall: float = each[1]
			_block(Vector3(each[0], ground - 5.0, 222), Vector3(202, 10, 142), PAINT, Color("2b332f"), Vector3.RIGHT, 2.0)
			_block(Vector3(each[0], ground - 10.0 - tall / 2.0, 222), Vector3(186, tall, 126), PAINT, Color("26302c"), Vector3.RIGHT, 7.0)
			for side: float in [-96.0, 96.0]:
				_stand(each[0] + side, ground - 10.0, 158.0, 2.5, 3.2, METAL, Color("b9c0bc"))
		for x: float in POWER_VALVES:
			_valve(Vector3(x, ground, 104), 34.0, 10.0, 28.0, 122.0)
		for x: float in SMALL_VALVES:
			_valve(Vector3(x, ground, 36), 19.0, 9.0, 15.5, 72.0)
		material.set_shader_parameter("heat", _heat)
	elif PODS.has(device.type):
		var pod: Array = PODS[device.type]
		var at := Vector3(pod[0].x, pod[0].y, 40.0)
		var radius: float = pod[1]
		_block(Vector3(at.x, (at.y + radius + ground) / 2.0, 90.0), Vector3(20, ground - at.y - radius + 12.0, 70), METAL, pod[2].lightened(0.15), Vector3.RIGHT, 3.0)
		_rod(at, at + Vector3(0, 0, 40), radius, PAINT, pod[2])
		_rod(at + Vector3(0, -2, 40), at + Vector3(0, 6, 170), radius * 0.62, PAINT, pod[2])
		_cylinder(at - Vector3(0, 0, 40), at, radius * 0.72, METAL, Color("9aa5a3"))
		_cylinder(at - Vector3(0, 0, 41), at - Vector3(0, 0, 39), radius * 0.6, PAINT, Color("1b1f20"))
		_rod(at - Vector3(0, 0, 32), at - Vector3(0, 0, 30), radius * 0.46, METAL, pod[3])
	else:
		_volume = device.state.volume
		_stand(KNOB.x, ground, 150.0, 3.0, KNOB.y + 6.0, PAINT, Color("20282b"))
		_stand(KNOB.x, ground - 3.0, 150.0, 14.0, KNOB.y, KNURLED, Color("54656c"))
		_stand(KNOB.x, ground - 17.0, 150.0, 1.5, KNOB.y - 5.0, BRUSHED, Color("7d9098"))
		var angle := deg_to_rad(-135.0 + _volume * 270.0)
		var mark := Vector3(sin(angle), 0, -cos(angle))
		_rod(Vector3(KNOB.x, ground - 18.6, 150.0) + mark * 40.0, Vector3(KNOB.x, ground - 18.6, 150.0) + mark * 62.0, 2.0, LAMP, Color("eefaff"))
	send_solids(CabinetView.boxes(device)[0][6] / REAL_DEPTH, Vector4(0, device.size.x, ground, REAL_DEPTH))


## Socket, glass, plates and filament.
func _valve(at: Vector3, socket: float, low: float, radius: float, tall: float) -> void:
	_stand(at.x, at.y, at.z, low, socket, PAINT, Color("27322c"))
	_rod(at - Vector3(0, low + radius * 0.9, 0), at - Vector3(0, tall - radius, 0), radius, GLASS, Color("cfe0da"))
	_block(at - Vector3(0, low + (tall - low) * 0.47, 0), Vector3(radius * 0.95, (tall - low) * 0.5, radius * 0.7), METAL, Color("7d857f"), Vector3.RIGHT, 2.0)
	if radius > 20.0:
		_stand(at.x, at.y - low - (tall - low) * 0.74, at.z, 2.0, radius * 0.7, METAL, Color("8d948e"))
	_rod(at - Vector3(0, low + 3.0, 0), at - Vector3(0, low + (tall - low) * 0.22, 0), radius * 0.13, LAMP, Color("2a211c").lerp(Color("ffb45e"), _heat))


func _draw() -> void:
	draw_rect(Rect2(-50.0, _ground() - 200.0, device.size.x + 100.0, 201.0), Color.WHITE)
