class_name PanelSounds
extends Node
## Clicks of the buttons, sliders and lists of the panels.

const SCROLL_KEPT := 0.22 ## Seconds without movement before a list is silent again.
const TOOTH := 16.0

var _sounds: InterfaceSounds
var _slider: Slider ## Being dragged.
var _value := 0.0
var _list: ScrollContainer ## Last moved by the wheel or the trackpad.
var _at := 0.0
var _travel := 0.0
var _speed := 0.0
var _still := 0.0


func _init(sounds: InterfaceSounds) -> void:
	_sounds = sounds


func _input(event: InputEvent) -> void:
	if event is InputEventPanGesture or event is InputEventMouseButton and event.button_index >= MOUSE_BUTTON_WHEEL_UP and event.button_index <= MOUSE_BUTTON_WHEEL_RIGHT:
		_follow_list()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_slider = null
		if event.pressed:
			_press(get_viewport().gui_get_hovered_control())
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		_press(get_viewport().gui_get_focus_owner())


func _press(control: Control) -> void:
	if control is Catalog.Card:
		_sounds.play("pickup")
	elif control is BaseButton and not control.disabled:
		_sounds.play("click")
	elif control is Slider and control.editable and not control.has_meta("silent"):
		_slider = control
		_value = control.value


func _follow_list() -> void:
	var control := get_viewport().gui_get_hovered_control()
	while control and not (control is ScrollContainer and control.has_meta("geared")):
		control = control.get_parent_control()
	if control == null:
		return
	if control != _list or _still > SCROLL_KEPT:
		_list = control
		_at = _list.scroll_horizontal
		_travel = 0.0
		_speed = 0.0
	_still = 0.0


func _process(delta: float) -> void:
	if is_instance_valid(_slider) and _slider.value != _value:
		_value = _slider.value
		_sounds.play("moveSlider")
	_still += delta
	if _still > SCROLL_KEPT or not is_instance_valid(_list):
		return
	var travel := absf(_list.scroll_horizontal - _at)
	_at = _list.scroll_horizontal
	if travel > 0.0:
		_still = 0.0
	_speed += (travel / maxf(0.008, delta) - _speed) * 0.4
	_travel += travel
	if _travel >= TOOTH: # One tooth of a gear for each step of the list.
		_travel = fmod(_travel, TOOTH)
		var strength := minf(1.0, _speed / 1400.0)
		_sounds.play("catalogGear", 0.4 + strength * 0.55, 0.85 + strength * 0.35)
