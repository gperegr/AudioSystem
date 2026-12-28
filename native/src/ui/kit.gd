class_name Kit
extends RefCounted
## Small building blocks shared by the panels.


static func column(gap := 8) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	return result


static func row(gap := 8) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	return result


static func spacer() -> Control:
	var result := Control.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func panel(style: StyleBox) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", style)
	return result


static func icon_button(icon: String, tip: String, action: Callable, side := 34) -> Button:
	var button := Button.new()
	button.icon = Icons.get_icon(icon, 18)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(side, side)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, Look.box(Color.TRANSPARENT, 8))
	button.add_theme_stylebox_override("hover", Look.box(Look.color("hover"), 8))
	button.add_theme_stylebox_override("pressed", Look.box(Look.color("active"), 8))
	button.add_theme_stylebox_override("hover_pressed", Look.box(Look.color("active"), 8))
	button.pressed.connect(action)
	return button


static func button(text: String, action: Callable, on := false) -> Button:
	var result := Button.new()
	result.text = text
	result.toggle_mode = on
	result.button_pressed = on
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_font_override("font", Look.SEMIBOLD)
	result.add_theme_font_size_override("font_size", 12)
	result.pressed.connect(action)
	return result


## Portuguese or English, as in the settings and the start menu.
static func languages(read: Callable, write: Callable) -> GridContainer:
	var result := choices([["pt", "PT"], ["en", "EN"]], 2, read, write)
	for i in 2:
		var each: Button = result.get_child(i)
		each.tooltip_text = ["Português", "English"][i]
		each.accessibility_name = each.tooltip_text
		each.custom_minimum_size = Vector2(46, 34)
		each.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return result


## Buttons of which one is active. "read" returns the current value.
static func choices(options: Array, columns: int, read: Callable, write: Callable) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var buttons := []
	for option: Array in options: # [value, label]
		var each := button(option[1], func() -> void: write.call(option[0]))
		each.toggle_mode = true
		each.clip_text = true
		grid.add_child(each)
		buttons.append(each)
	var sync := func() -> void:
		var current: Variant = read.call()
		for i in options.size():
			buttons[i].set_pressed_no_signal(current == options[i][0])
	grid.set_meta("sync", sync)
	for each: Button in buttons:
		each.pressed.connect(sync)
	sync.call()
	return grid


## A choice with a picture for each option: [value, name, icon or colour].
static func pictures(options: Array, read: Callable, write: Callable, side := Vector2(44, 40)) -> HBoxContainer:
	var line := row(6)
	var buttons := []
	for option: Array in options:
		var each := icon_toggle(option[2] if option[2] is String else "", option[1], func(_on: bool) -> void: write.call(option[0]), side)
		if option[2] is Color:
			each.icon = Icons.disc(option[2], 21, true)
			for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				each.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
		line.add_child(each)
		buttons.append(each)
	var sync := func() -> void:
		var current: Variant = read.call()
		for i in options.size():
			buttons[i].set_pressed_no_signal(current == options[i][0])
	line.set_meta("sync", sync)
	for each: Button in buttons:
		each.pressed.connect(sync)
	sync.call()
	return line


static func icon_toggle(icon: String, tip: String, action: Callable, side := Vector2(44, 40)) -> Button:
	var result := Button.new()
	result.toggle_mode = true
	result.custom_minimum_size = side
	result.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.tooltip_text = tip
	result.accessibility_name = tip
	if icon != "":
		result.icon = Icons.get_icon(icon, 20)
	result.toggled.connect(action)
	return result


## Switch with a picture for on and off beside a slider between two pictures.
static func dial(icon: String, tip: String, ends: Array, stops: Array, read: Callable, write: Callable, read_level: Callable, write_level: Callable) -> HBoxContainer:
	var line := row(8)
	var button := icon_toggle(icon, tip, write)
	line.add_child(button)
	var bar := HSlider.new()
	bar.max_value = stops.size() - 1
	bar.step = 1
	bar.scrollable = false
	bar.accessibility_name = tip
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for side in 2:
		var picture := TextureRect.new()
		picture.texture = Icons.get_icon(ends[side], 19)
		picture.modulate = Look.color("secondary")
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		if side:
			line.add_child(bar)
		line.add_child(picture)
	var sync := func() -> void:
		var on: bool = read.call()
		button.set_pressed_no_signal(on)
		button.icon = Icons.get_icon(icon if on else icon + "_off", 20)
		var level: float = read_level.call()
		var nearest := 0
		for i in stops.size():
			if absf(stops[i][0] - level) < absf(stops[nearest][0] - level):
				nearest = i
		bar.set_value_no_signal(nearest)
		bar.tooltip_text = stops[nearest][1]
	button.toggled.connect(func(_on: bool) -> void: sync.call())
	bar.value_changed.connect(func(at: float) -> void:
		write_level.call(stops[int(at)][0])
		sync.call())
	line.set_meta("sync", sync)
	sync.call()
	return line


static func check(title: String, text: String, read: Callable, write: Callable) -> Control:
	var line := row(12)
	var box := Button.new()
	box.toggle_mode = true
	box.custom_minimum_size = Vector2(20, 20)
	box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.accessibility_name = title
	box.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_theme_stylebox_override("normal", Look.box(Look.color("side"), 5, Look.color("border")))
	box.add_theme_stylebox_override("hover", Look.box(Look.color("hover"), 5, Look.color("accent")))
	for state in ["pressed", "hover_pressed"]:
		box.add_theme_stylebox_override(state, Look.box(Look.color("accent"), 5))
		box.add_theme_color_override("icon_%s_color" % state, Look.color("side"))
	line.add_child(box)
	var words := column(4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(Look.text(title, 13, "text", Look.SEMIBOLD, true))
	words.add_child(Look.text(text, 12, "secondary", Look.MEDIUM, true))
	line.add_child(words)
	line.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	line.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			box.button_pressed = not box.button_pressed)
	var sync := func() -> void:
		var on: bool = read.call()
		box.set_pressed_no_signal(on)
		box.icon = Icons.get_icon("check", 14) if on else null
	box.toggled.connect(func(on: bool) -> void:
		write.call(on)
		sync.call())
	line.set_meta("sync", sync)
	sync.call()
	return line


## Section with an icon that opens and closes.
static func section(title: String, icon: String, content: Control, open: bool, toggled := Callable()) -> PanelContainer:
	var result := panel(Look.box(Look.color("panel"), 12, Look.color("border", 0.3)))
	var box := column(0)
	result.add_child(box)
	var head := Button.new()
	head.custom_minimum_size.y = 50
	head.toggle_mode = true
	head.button_pressed = open
	head.accessibility_name = title
	for state in ["normal", "pressed", "hover", "hover_pressed"]:
		head.add_theme_stylebox_override(state, Look.box(Look.color("hover", 0.35) if state.begins_with("hover") else Color.TRANSPARENT, 12))
	box.add_child(head)
	var line := row(10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(line)
	var badge := panel(Look.box(Look.color("control"), 7, Color.TRANSPARENT, Vector2(6, 6)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = Icons.get_icon(icon, 18)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(picture)
	line.add_child(badge)
	line.add_child(Look.text(title, 13, "text", Look.SEMIBOLD))
	line.add_child(spacer())
	var arrow := TextureRect.new()
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.modulate = Look.color("secondary")
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(arrow)
	var body := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 14)
	body.add_theme_constant_override("margin_top", 8)
	body.add_child(content)
	box.add_child(body)
	var show := func(on: bool) -> void:
		body.visible = on
		arrow.texture = Icons.get_icon("chevron_up" if on else "chevron", 16)
		picture.modulate = Look.color("accent" if on else "secondary")
	show.call(open)
	head.toggled.connect(func(on: bool) -> void:
		show.call(on)
		if toggled.is_valid():
			toggled.call(on))
	return result


static func toggle(text: String, read: Callable, write: Callable) -> Button:
	var result := button(text, func() -> void: pass)
	result.toggle_mode = true
	var sync := func() -> void: result.set_pressed_no_signal(read.call() == true)
	result.toggled.connect(func(on: bool) -> void: write.call(on))
	result.set_meta("sync", sync)
	sync.call()
	return result


static func slider(text: String, low: float, high: float, step: float, read: Callable, write: Callable, format: Callable, done := Callable()) -> VBoxContainer:
	var box := column(5)
	var line := row()
	line.add_child(Look.text(text, 13, "secondary"))
	line.add_child(spacer())
	var value := Look.text("", 12, "accent", Look.SEMIBOLD)
	line.add_child(value)
	box.add_child(line)
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.custom_minimum_size.y = 20
	bar.scrollable = false
	box.add_child(bar)
	var sync := func() -> void:
		var current: float = read.call()
		bar.set_value_no_signal(current)
		value.text = format.call(current)
	bar.value_changed.connect(func(amount: float) -> void:
		write.call(amount)
		value.text = format.call(amount))
	if done.is_valid():
		bar.drag_ended.connect(func(_changed: bool) -> void: done.call())
	box.set_meta("sync", sync)
	sync.call()
	return box


static func sound_level(value: float) -> String:
	return "%d%%" % roundi(value * 100.0) if value > 0.0 else "desligados"


## Brings every control below a node up to date with the system.
static func sync(node: Node) -> void:
	if node.has_meta("sync"):
		node.get_meta("sync").call()
	for child in node.get_children():
		sync(child)
