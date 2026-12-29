class_name Momentum
extends Node
## Lets a list glide after the wheel or the trackpad, and stretch a little at its ends.

const NOTCH := 100.0 ## Travel of one step of a wheel.
const PRECISE := 1.0 / 0.03 ## Godot reports trackpad movement on macOS scaled by 0.03.
const LONGEST := 180.0
const STRETCH := 240.0
const KEPT := 0.78 ## Of the distance to the goal, after each sixtieth of a second.

var _scroll: ScrollContainer
var _content: Control ## Inside the child of the scroll container; moves with the stretch at the ends.
var _across: bool
var _at := 0.0
var _goal := 0.0
var _running := false
var _rest := 0.0


func _init(scroll: ScrollContainer, content: Control, across: bool) -> void:
	_scroll = scroll
	_content = content
	_across = across
	scroll.gui_input.connect(_on_input)
	_bar().gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			stop())
	scroll.add_child(self, false, Node.INTERNAL_MODE_BACK)


func _ready() -> void:
	set_process(false)


func _bar() -> ScrollBar:
	return _scroll.get_h_scroll_bar() if _across else _scroll.get_v_scroll_bar()


func _limit() -> float:
	return maxf(0.0, _bar().max_value - _bar().page)


func stop() -> void:
	if _running:
		_running = false
		set_process(false)
		_stretch(0.0)


func push(travel: float) -> void:
	if not _running:
		_at = _bar().value
		_goal = _at
		_rest = _content.position.x if _across else _content.position.y
		_running = true
		set_process(true)
	_goal = clampf(_goal + clampf(travel, -LONGEST, LONGEST), -STRETCH, _limit() + STRETCH)


func _on_input(event: InputEvent) -> void:
	var travel := Vector2.ZERO
	if event is InputEventPanGesture:
		travel = event.delta * PRECISE
	elif event is InputEventMouseButton and event.pressed and not event.ctrl_pressed and not event.meta_pressed:
		var amount: float = NOTCH * (event.factor if event.factor > 0.0 else 1.0)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: travel.y = -amount
			MOUSE_BUTTON_WHEEL_DOWN: travel.y = amount
			MOUSE_BUTTON_WHEEL_LEFT: travel.x = -amount
			MOUSE_BUTTON_WHEEL_RIGHT: travel.x = amount
	if travel == Vector2.ZERO:
		return
	_scroll.accept_event()
	push(travel.x if _across and absf(travel.x) > absf(travel.y) else travel.y)


func _process(delta: float) -> void:
	var limit := _limit()
	var amount := 1.0 - pow(KEPT, minf(delta, 0.032) * 60.0)
	_at += (_goal - _at) * amount
	if _goal < 0.0 or _goal > limit:
		_goal += (clampf(_goal, 0.0, limit) - _goal) * amount * 0.72
	var inside := clampf(_at, 0.0, limit)
	_bar().value = inside
	_stretch(clampf((inside - _at) * 0.32, -32.0, 32.0))
	if absf(_goal - inside) < 0.25 and absf(_at - inside) < 0.5:
		stop()


func _stretch(by: float) -> void:
	if _across:
		_content.position.x = _rest + by
	else:
		_content.position.y = _rest + by
