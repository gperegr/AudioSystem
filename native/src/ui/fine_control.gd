class_name FineControl
extends PanelContainer
## Small slider that opens over a knob held still, for steps finer than the knob gives.

const WIDTH := 220.0

var _device: Device
var _path: String
var _rig: Rig
var _bar: HSlider


func _init(rig: Rig, device: Device, control: Dictionary) -> void:
	_rig = rig
	_device = device
	_path = control.path
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", Look.raised(Look.color("top"), 14, Look.color("border"), Vector2(14, 12)))
	var box := Kit.column(8)
	add_child(box)
	var value := Look.text("", 20, "text", Look.BOLD)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value)
	_bar = HSlider.new()
	_bar.min_value = control.min
	_bar.max_value = control.max
	_bar.step = step_of(control)
	_bar.custom_minimum_size.y = 32
	_bar.accessibility_name = "Ajuste fino do knob"
	box.add_child(_bar)
	var sync := func() -> void:
		var current: float = device.setting(_path)
		_bar.set_value_no_signal(current)
		value.text = Readout.fine(_path, current)
	_bar.value_changed.connect(func(amount: float) -> void:
		rig.set_value(device, _path, amount, true)
		sync.call())
	rig.device_changed.connect(func(changed: Device) -> void:
		if changed == device:
			sync.call())
	sync.call()


func focus() -> void:
	_bar.grab_focus()


## Knobs without steps of their own have ten; here those get a thousand.
static func step_of(control: Dictionary) -> float:
	var span: float = control.max - control.min
	return span / 1000.0 if is_equal_approx(control.step, span / 10.0) and control.step != 1.0 else control.step
