class_name DeviceView
extends Node2D
## Draws one device from its exported artwork. A three-dimensional edition replaces this file, not the rules.

const LED_STEPS := [-48.0, -36.0, -24.0, -18.0, -12.0, -6.0, -3.0, 0.0]
const WATT_STEPS := [0.1, 1.0, 5.0, 10.0, 20.0]
const GLOW := preload("res://src/view/glow.gdshader")
const LIT := preload("res://src/view/device.gdshader")
const HALO := preload("res://src/view/halo.gdshader")
const ANTENNA := {"integratedCompact": Rect2(700, -44, 36, 42)} ## Folds behind the cabinet when something is on top.
const SHADOW := preload("res://src/view/shadow.gdshader")

var device: Device
var rig: Rig
var selected := false: set = set_selected
var _folded := false
var held := false ## In hand, away from what it stood on.
var blocked := false: set = set_blocked ## Held over a place where it does not fit.
var text_scale := 2.0: set = set_text_scale

var _atlas: Texture2D
var _on: Rect2
var _off: Rect2
var _corner: Vector2 ## Of the picture, on the device.
var _shadow: Sprite2D
var _glow: Sprite2D
var _body: Sprite2D
var _halo: Sprite2D ## Light of displays and lamps on their surroundings.
var _controls: ControlView
var _models: Array[Node2D] = [] ## Parts modelled in relief over or under the picture.
var _deck: DeckView ## Moving parts of turntables and tape decks.
var _top: TopView ## Valves, or a control on the top.
var _display: DisplayView
var _scene: BenchScene
var shelf: CoverflowView
var _screens := Node2D.new() ## Changing parts of lit displays.
var _front := Node2D.new() ## Needles, lamps and texts, which shine by themselves.
var _needles := {} ## index -> angle
var _levels := {0: 0.0, 1: 0.0, "peak0": 0.0, "peak1": 0.0, "watts0": 0.0, "watts1": 0.0}
var _screen := "" ## Last state of meters and displays, to draw only when it changes.


func _init(new_device: Device, new_rig: Rig) -> void:
	device = new_device
	rig = new_rig
	z_index = 0 if Library.is_furniture(device.type) or Library.is_wall_lamp(device.type) else 2 # Their sides are at 1.
	_atlas = _sheet(device)
	_on = _region(int(device.definition.body.on))
	_off = _region(int(device.definition.body.get("off", device.definition.body.on)))
	_corner = Vector2(device.definition.origin[0], device.definition.origin[1])
	if device.definition.has("top"): # What stands on the cabinet is modelled.
		var above: float = (device.definition.top - _corner.y) * device.definition.scale
		_on = _on.grow_side(SIDE_TOP, -above)
		_off = _off.grow_side(SIDE_TOP, -above)
		_corner.y = device.definition.top
	var off_shift := (_off.position - _on.position) / _atlas.get_size()
	_shadow = _layer(SHADOW)
	_glow = _layer(GLOW)
	_glow.material.set_shader_parameter("spread", 9.0)
	_glow.visible = false
	if CabinetView.models(device.type):
		_add_model(CabinetView.new(device, _atlas, _front_area(), true))
	_body = _layer(LIT)
	_body.material.set_shader_parameter("off_shift", off_shift)
	_body.material.set_shader_parameter("bulb", 1.0 if is_lamp() else 0.0)
	if device.definition.has("chassis"):
		_trim_front()
	_halo = _layer(HALO)
	_halo.show_behind_parent = false
	_halo.material.set_shader_parameter("off_shift", off_shift)
	if CabinetView.models(device.type):
		_add_model(CabinetView.new(device, _atlas, _front_area(), false))
	if BenchScene.made_for(device.type):
		_scene = BenchScene.new(device)
		add_child(_scene)
	if FurnitureView.models(device.type):
		_body.visible = false
		_add_model(FurnitureView.new(device, false))
		_add_model(FurnitureView.new(device, true))
	if device.type == Shelf.TYPE:
		shelf = CoverflowView.new(device, rig.records)
		add_child(shelf)
	if HeadphoneView.models(device.type):
		_body.visible = false
		_add_model(HeadphoneView.new(device))
	if is_lamp():
		_add_flare()
	_screens.draw.connect(_draw_layers.bind(true))
	add_child(_screens)
	_controls = ControlView.new(device)
	add_child(_controls)
	_front.draw.connect(_draw_front)
	add_child(_front)
	if device.definition.has("pieces"):
		_deck = DeckView.new(device, _atlas)
		_deck.records = rig.records
		add_child(_deck)
	if device.type in TopView.TYPES:
		_top = TopView.new(device)
		_add_model(_top)
	if DisplayView.made_for(device):
		_display = DisplayView.create(device, rig)
		add_child(_display)
	material = ShaderMaterial.new()
	material.shader = LIT
	refresh()


static var _turned := {} ## Pictures of adapters lying in other directions.


static func _sheet(of: Device) -> Texture2D:
	var sheet: Texture2D = load("res://assets/equipment/%s.webp" % of.type)
	var angle := int(of.state.get("adapterRotation", 0))
	if angle == 0:
		return sheet
	var key := "%s %d" % [of.type, angle]
	if not _turned.has(key):
		var area: Array = Library.definition(of.type).atlas[0]
		var image := sheet.get_image()
		if image.is_compressed():
			image.decompress()
		image = image.get_region(Rect2i(area[0], area[1], area[2], area[3]))
		image.clear_mipmaps()
		for i in angle / 90:
			image.rotate_90(CLOCKWISE)
		_turned[key] = ImageTexture.create_from_image(image)
	return _turned[key]


func is_lamp() -> bool:
	return Library.is_lamp(device.type)


func _layer(shader: Shader) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _atlas
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = _on
	sprite.scale = Vector2.ONE / device.definition.scale
	sprite.position = _corner
	sprite.show_behind_parent = true
	sprite.material = ShaderMaterial.new()
	sprite.material.shader = shader
	sprite.material.set_shader_parameter("region", _in_atlas(_on))
	add_child(sprite)
	return sprite


func _add_model(model: Node2D) -> void:
	_models.append(model)
	add_child(model)


## The front of the device in the atlas, without the margin of its picture.
func _front_area() -> Vector4:
	return _in_atlas(Rect2(_on.position - _corner * device.definition.scale, device.size * device.definition.scale))


## Leaves out of the picture the edges and shadows that the modelled cabinet replaces.
func _trim_front() -> void:
	var fronts: Array[Vector4] = []
	var corners: Array[Vector4] = []
	for box: Array in device.definition.chassis.boxes:
		fronts.append(Vector4(box[0], box[1], box[2], box[3]))
		corners.append(Vector4(box[4][0], box[4][1], box[4][2], box[4][3]))
	var pixel := 1.0 / float(device.definition.scale)
	_body.material.set_shader_parameter("front_count", fronts.size())
	fronts.resize(3)
	corners.resize(3)
	_body.material.set_shader_parameter("fronts", fronts)
	_body.material.set_shader_parameter("corners", corners)
	_body.material.set_shader_parameter("to_device", Vector3(_body.position.x, _body.position.y, pixel))


func _in_atlas(area: Rect2) -> Vector4:
	var size := _atlas.get_size()
	return Vector4(area.position.x / size.x, area.position.y / size.y, area.size.x / size.x, area.size.y / size.y)


func _add_flare() -> void:
	var flare := Sprite2D.new()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 0.86, 0.6, 0.75), Color(1, 0.74, 0.4, 0.34), Color(1, 0.62, 0.28, 0.1), Color(1, 0.55, 0.2, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	flare.texture = texture
	flare.scale = Vector2(2.6, 2.6)
	flare.position = Atmosphere.LAMPS[device.type][0]
	flare.material = CanvasItemMaterial.new()
	flare.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(flare)


func _region(index: int) -> Rect2:
	var box: Array = device.definition.atlas[index]
	return Rect2(box[0], box[1], box[2], box[3])


## Applies the lights of the room; "origin" is the corner of the world in the window.
func light(air: Atmosphere, origin: Vector2, zoom: float) -> void:
	air.light_material(_body.material, origin, zoom)
	air.light_material(material, origin, zoom)
	for each: ShaderMaterial in _controls.materials():
		air.light_material(each, origin, zoom)
	var center := position + device.size / 2.0
	var cast := air.shadow_at(center)
	_controls.cast_shadow(cast)
	for model in _models:
		air.light_material(model.material, origin, zoom)
		model.cast_shadow(cast)
	if _deck or _scene or shelf:
		var lean := air.lean()
		if _deck:
			_deck.look_from(lean)
			if _deck.material:
				air.light_material(_deck.material, origin, zoom)
				_deck.cast_shadow(cast)
		elif shelf:
			shelf.look_from(lean)
			for each: ShaderMaterial in shelf.materials():
				air.light_material(each, origin, zoom)
		else:
			_scene.look_from(lean)
			for each: ShaderMaterial in _scene.materials():
				air.light_material(each, origin, zoom)
	_shadow.position = _corner + Vector2(cast.x * 26.0 - air.eye.x * 7.0, 5.0 + cast.y * 13.0)
	# The walls are far behind; only wall lamps darken them. The rest stands on something, unless it is in hand.
	var flat := air.plain or not air.lighting
	_shadow.material.set_shader_parameter("strength", 0.35 if flat or held else 0.62)
	_shadow.visible = device.type != "pendantLamp" and (flat or held or Library.is_wall_lamp(device.type))
	_halo.visible = device.powered and air.lighting and _on != _off
	_halo.material.set_shader_parameter("amount", lerpf(0.55, 1.5, air.now.night))


## Boxes of the equipment around, whose shadows fall on this one.
func shade(boxes: Array) -> void:
	for model in _models:
		if model is CabinetView or model is FurnitureView:
			Solids.send(model.material, boxes)


## Free height over the device, for covers that open.
func leave_headroom(height: float) -> void:
	if _deck and _deck.headroom != height:
		_deck.headroom = height
		_deck.look_from(_deck.lean + Vector2(0, 0.0001))


func fold_antenna(boxes: Array) -> void:
	if not ANTENNA.has(device.type):
		return
	var folded := boxes.any(func(box: Array) -> bool: return ANTENNA[device.type].intersects(Rect2(box[0], box[1], box[2], box[3])))
	if folded != _folded:
		_folded = folded
		_show_body()


func _show_body() -> void:
	var hidden := Vector2(0, ANTENNA[device.type].size.y) if _folded else Vector2.ZERO
	var region := _on if device.powered else _off
	for sprite: Sprite2D in [_body, _halo, _glow]:
		var area := region if sprite == _body else _on
		sprite.region_rect = Rect2(area.position + hidden * device.definition.scale, area.size - hidden * device.definition.scale)
		sprite.position = _corner + hidden


func set_text_scale(value: float) -> void:
	text_scale = value
	_controls.text_scale = value
	if _display:
		_display.text_scale = value
	if has_instruments():
		_front.queue_redraw()


func set_selected(value: bool) -> void:
	selected = value
	_update_glow()


func set_blocked(value: bool) -> void:
	blocked = value
	_update_glow()


func _update_glow() -> void:
	_glow.visible = selected or blocked
	_glow.material.set_shader_parameter("tint", Color("ef4444") if blocked else Look.color("accent"))


func refresh() -> void:
	var silent: bool = Library.is_listening(device.type) and device.base_gain == 0.0
	modulate = Color(0.55, 0.5, 0.5) if device.damaged() else Color(1, 1, 1, 0.65 if silent else 1.0)
	_show_body()
	_body.material.set_shader_parameter("glowing", 1.0 if device.powered and _on != _off else 0.0)
	_halo.visible = _halo.visible and device.powered
	_update_glow()
	_controls.refresh()
	for model in _models:
		model.queue_redraw()
	queue_redraw()
	_screens.queue_redraw()
	_front.queue_redraw()
	if _display:
		_display.queue_redraw()
	if _scene:
		_scene.refresh()
	if shelf:
		shelf.refresh()


## Pictures of the parts that a setting changes. Displays shine by themselves; the rest follows the room.
func _draw_layers(shining: bool) -> void:
	var power := "on" if device.powered else "off"
	for layer: Dictionary in device.definition.layers:
		var lit: bool = device.powered and layer.path not in ["material", "trayOpen", "grilleOff"] and device.type != "prePrecision"
		if layer.power != power or lit != shining or not _body.visible:
			continue
		var frame := _frame(layer.frames, device.setting(layer.path))
		if frame >= 0: # Otherwise the front already shows it.
			var region := _region(frame)
			(_screens if shining else self).draw_texture_rect_region(_atlas, Rect2(Vector2(layer.rect[0], layer.rect[1]), region.size / device.definition.scale), region)


func _draw() -> void:
	_draw_layers(false)
	if device.type == "pendantLamp": # The cord reaches the ceiling wherever the lamp hangs.
		draw_line(Vector2(Atmosphere.LAMPS.pendantLamp[0].x, -position.y - 400.0), Vector2(Atmosphere.LAMPS.pendantLamp[0].x, -44.0), Color("20272a"), 4.0)
	if device.state.get("solo", false):
		draw_rect(Rect2(Vector2(-3, -3), device.size + Vector2(6, 6)), Color("38bdf8"), false, 2.0)


func _draw_front() -> void:
	if device.powered:
		_draw_lights()
	_draw_needles()
	for item: Dictionary in device.definition.texts:
		_draw_text(item)


## Artwork of the nearest exported control position.
static func _frame(frames: Array, value: Variant) -> int:
	var best: int = int(frames[0][1])
	var nearest := INF
	for frame: Array in frames:
		if value is float or value is int:
			if frame[0] is float:
				var distance := absf(frame[0] - value)
				if distance < nearest:
					nearest = distance
					best = int(frame[1])
		elif typeof(frame[0]) == typeof(value) and frame[0] == value:
			return int(frame[1])
	return best


# Meters, lamps and displays

func has_instruments() -> bool:
	return not (device.definition.needles.is_empty() and device.definition.leds.is_empty() and device.definition.texts.is_empty())


## Reads the meters; needles move with the inertia of the browser edition.
func animate(delta: float) -> void:
	_controls.animate(delta)
	if _deck:
		_deck.animate(delta)
	if _top:
		_top.animate(delta)
	if _display:
		_display.animate(delta)
	if shelf:
		shelf.animate(delta)
	if not has_instruments():
		return
	for side in 2:
		var level := rig.level(device, side)
		_levels[side] = level.x
		_levels["peak%d" % side] = level.y
		if Library.catalog.amps.has(device.type):
			_levels["watts%d" % side] = rig.channel_watts(device, "LR"[side])
	var state := ""
	for i in device.definition.needles.size():
		var index := int(device.definition.needles[i].index)
		var goal := _needle_goal(index)
		var previous: float = _needles.get(i, goal[1])
		var inertia: float = goal[2] if goal[0] > previous else goal[3]
		var angle: float = previous + (goal[0] - previous) * (1.0 - exp(-delta / inertia))
		_needles[i] = angle
		state += "%.1f " % angle
	if not device.definition.leds.is_empty():
		state += str(device.definition.leds.map(func(led: Dictionary) -> int: return int(_led_level(led) * 60.0)))
	for item: Dictionary in device.definition.texts:
		state += _text_of(item.key)
	if state != _screen:
		_screen = state
		_front.queue_redraw()


## Angle, resting angle, attack and release.
func _needle_goal(index: int) -> Array:
	match device.type:
		"powerBias":
			var share: float = maxf(_levels.watts0, _levels.watts1) / Library.catalog.amps.powerBias.watts
			return [-100.0 + (log(minf(1.0, share)) / log(10.0) + 4.0) * 46.0 if share > 0.0001 else -100.0, -100.0, 0.22, 0.65]
		"tapeDeck", "benchMeterVintage": # 0 VU is a sine at -18 dBFS.
			return [-48.0 + 94.0 * clampf(_levels[index] * sqrt(2.0) * db_to_linear(18.0) / db_to_linear(3.0), 0.0, 1.0), -48.0, 0.09, 0.6]
		"prePrecision":
			var db := linear_to_db(maxf(_levels[index], 1e-6))
			return [-55.0 + clampf((db + 40.0) / 43.0, 0.0, 1.0) * 110.0, -55.0, 0.09, 0.6]
	var share: float = clampf(_levels["watts%d" % index] / Library.catalog.amps[device.type].watts, 0.0001, 1.0)
	return [-48.0 + (log(share) / log(10.0) + 4.0) * 24.0, -48.0, 0.13, 0.13]


func _draw_needles() -> void:
	for i in device.definition.needles.size():
		var needle: Dictionary = device.definition.needles[i]
		var pivot := Vector2(needle.pivot[0], needle.pivot[1])
		var length := pivot.distance_to(Vector2(needle.tip[0], needle.tip[1]))
		var direction := Vector2.UP.rotated(deg_to_rad(_needles.get(i, _needle_goal(int(needle.index))[1])))
		var window := Rect2(needle.clip[0], needle.clip[1], needle.clip[2], needle.clip[3])
		# The pivot sits below the glass on some meters: start where the needle enters the window.
		var from := pivot
		if from.y > window.end.y and direction.y < 0.0:
			from += direction * ((from.y - window.end.y) / -direction.y)
		_front.draw_line(from, pivot + direction * length, _css(needle.color), needle.width, true)


func _led_level(led: Dictionary) -> float:
	var channel := int(led.channel)
	var peak: float = _levels["peak%d" % channel]
	match led.key:
		"meter":
			var db := linear_to_db(maxf(peak, 1e-6))
			var lit := LED_STEPS.filter(func(step: float) -> bool: return db >= step).size()
			return 1.0 if int(led.index) >= 8 - lit else 0.0
		"dual": return 2.0 if peak >= 0.99 else 1.0 if peak > 0.0001 else 0.0
		"watts": return 1.0 if maxf(_levels.watts0, _levels.watts1) >= WATT_STEPS[int(led.index)] else 0.0
	return clampf((linear_to_db(maxf(_levels[channel], 1e-6)) + 60.0) / 60.0, 0.0, 1.0)


func _draw_lights() -> void:
	for led: Dictionary in device.definition.leds:
		var level := _led_level(led)
		var area := Rect2(led.rect[0], led.rect[1], led.rect[2], led.rect[3])
		if level <= 0.0:
			continue
		if led.key == "level":
			_front.draw_rect(Rect2(area.position, Vector2(area.size.x * level, area.size.y)), _css(led.color))
			continue
		var tint := Color("ff5d56") if level > 1.0 else Color("70e58e") if led.key == "dual" else Color("ffb65c") if led.key == "watts" else _css(led.color).lightened(0.12)
		var center := area.get_center()
		_front.draw_circle(center, area.size.x * 1.3, Color(tint, 0.16))
		_front.draw_circle(center, area.size.x * 0.85, Color(tint, 0.3))
		_front.draw_circle(center, area.size.x * 0.5, tint)


func _text_of(key: String) -> String:
	if not device.powered:
		return {"cdStatus": "OFF", "linearStatus": "Desligado", "linearRpm": "0.00", "tapeCounter": Readout.time(rig.position_of(device))}.get(key, "")
	match key:
		"cdStatus": return "▶ PLAY" if device.state.playing else "Ⅱ PAUSE"
		"linearStatus": return device.mechanism.status() if device.mechanism else Mechanism.PHASES.idle
		"linearRpm": return "%.2f" % Mechanism.rpm(device)
		"tapeCounter": return Readout.time(rig.position_of(device))
		"cdTitle": return device.track_title.to_upper() if device.audio_buffer else "DEMONSTRAÇÃO"
		"cdTime": return Readout.time(rig.position_of(device))
		"cdDuration": return "/ " + Readout.time(rig.duration_of(device)) if device.audio_buffer else "/ DEMO"
		"cdRepeat": return "↻ REPEAT" if device.state.get("repeat", false) else ""
	return ""


func _draw_text(item: Dictionary) -> void:
	var content := English.of(_text_of(item.key))
	if content == "":
		return
	var line := TextLine.new()
	var size := roundi(item.size * (0.88 if item.key == "linearRpm" else 1.0) * text_scale)
	line.add_string(content, Look.MONO, size)
	var area := Rect2(item.rect[0], item.rect[1], item.rect[2], item.rect[3])
	var width := line.get_line_width() / text_scale
	if item.key == "cdTitle" and width > area.size.x:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.width = area.size.x * text_scale
	var x := area.end.x - width if item.key in ["cdStatus", "cdRepeat", "linearRpm"] else area.get_center().x - width / 2.0 if item.get("align") == "center" else area.position.x
	_front.draw_set_transform(Vector2(x, area.get_center().y - line.get_size().y / text_scale * 0.5), 0.0, Vector2.ONE / text_scale)
	line.draw(_front.get_canvas_item(), Vector2.ZERO, _css(item.color))
	_front.draw_set_transform(Vector2.ZERO)


## Reads "#rrggbb", "rgb(…)" and "rgba(…)".
static func _css(value: String) -> Color:
	if not value.begins_with("rgb"):
		return Color(value)
	var parts := value.get_slice("(", 1).trim_suffix(")").split_floats(",")
	return Color(parts[0] / 255.0, parts[1] / 255.0, parts[2] / 255.0, parts[3] if parts.size() > 3 else 1.0)


# Interaction areas

## The control under a point given relative to the device.
func control_at(at: Vector2) -> Dictionary:
	if _display is StreamView:
		var touched: Dictionary = _display.button_at(at)
		if not touched.is_empty():
			return touched
	var window := _display.place("dial" if device.type == "receiver" else "screen") if _display and device.state.get("receiverInput") == "fm" else Rect2()
	if window.has_point(at):
		return {"kind": "dial", "path": "radioFrequency", "min": 87.5, "max": 108.0, "step": 0.1, "label": "Sintonia FM ", "rect": [window.position.x, window.position.y, window.size.x, window.size.y]}
	var best := {}
	var smallest := INF
	for control: Dictionary in device.definition.controls:
		if control.rect == null:
			continue
		var area := Rect2(control.rect[0], control.rect[1], control.rect[2], control.rect[3])
		if area.has_point(at) and area.get_area() < smallest:
			smallest = area.get_area()
			best = control
	return best


## Moves the music to the point of the timeline under the pointer.
func seek_at(at: Vector2) -> void:
	rig.seek(device, _display.moment_at(at))
	refresh()


func on_pair_button(at: Vector2) -> bool:
	var area: Variant = device.definition.pair
	return area != null and Rect2(area[0], area[1], area[2], area[3]).has_point(at)


func port_at(at: Vector2, reach := 4.0) -> Port:
	for port in device.ports:
		if port.rect.grow(reach).has_point(at):
			return port
	return null


## Whether a point is on the solid part of the device.
func covers(at: Vector2) -> bool:
	return device.shapes(Vector2.ZERO).any(func(shape: Rect2) -> bool: return shape.has_point(at))
