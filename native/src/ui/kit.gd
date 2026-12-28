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


## Brings every control below a node up to date with the system.
static func sync(node: Node) -> void:
	if node.has_meta("sync"):
		node.get_meta("sync").call()
	for child in node.get_children():
		sync(child)
