class_name DustCloud
extends Node2D
## The puff left by something discarded. It frees itself.

var _puffs := [] ## [way, size, delay, life, small]
var _time := 0.0


func _init(at: Vector2) -> void:
	position = at
	z_index = 30
	for i in 28:
		var small := i >= 16
		var way := Vector2.from_angle(i / 28.0 * TAU + randf() * 0.5) * (38.0 + randf() * 35.0 if small else 16.0 + randf() * 35.0)
		_puffs.append([way, 4.0 + randf() * 9.0 if small else 18.0 + randf() * 25.0, randf() * 0.03, 0.36 + randf() * 0.15, small])


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time > 0.56:
		queue_free()


func _draw() -> void:
	for puff: Array in _puffs:
		var share := clampf((_time - puff[2]) / puff[3], 0.0, 1.0)
		var eased := 1.0 - (1.0 - share) * (1.0 - share)
		var haze := 0.8 * (share / 0.25 if share < 0.25 else (1.0 - share) / 0.75)
		var at: Vector2 = puff[0] * eased + Vector2(0, -14.0 * eased)
		var radius: float = puff[1] * lerpf(0.25, 1.35, eased) / 2.0
		if puff[4]:
			draw_circle(at, radius, Color(Color("d8d1c2"), haze), true, -1.0, true)
			continue
		for ring in 5: # Soft at the edges.
			draw_circle(at, radius * (1.0 - ring * 0.16), Color(Color("c4bfb4"), haze * 0.24), true, -1.0, true)
