class_name Mechanism
extends RefCounted
## Motors, arms and reels of turntables and of the tape deck, with the timing of the browser edition.
## Views only read it. Positions of the arm use the units of its drawing.

signal changed

enum Kind {PIVOT, LINEAR, AUTOMATIC, TAPE}

const DEMO_SECONDS := 180.0
const RESPONSE := { ## Seconds that each motor takes to settle: starting, stopping.
	"turntable": [0.19, 0.46], "turntableVintage": [0.24, 0.55], "turntableBelt": [0.34, 0.68],
	"turntableDirect": [0.12, 0.22], "turntableAutomatic": [0.24, 0.53], "turntableLinear": [0.21, 0.49],
}
const LINEAR_REST := 595.0
const LINEAR_EMPTY := 325.0 ## How far the sensor looks for a record.
const CUE_SPEED := 90.0
const PHASES := {
	"idle": "Em repouso", "scanning": "Detectando o disco", "preparing": "Elevando a agulha", "starting": "Posicionando o braço",
	"lowering": "Descendo a agulha", "playing": "Em reprodução", "raised": "Agulha elevada", "lifting": "Elevando a agulha",
	"returning": "Retornando ao repouso", "resting": "Descendo a agulha",
}

var device: Device
var kind: Kind
var phase := "idle"
var message := ""
var arm := 0.0
var lift := 1.0 ## 1 = needle up.
var lifted := false
var hold_raised := false
var platter := 0.0 ## Degrees.
var strobe := 0.0
var reels: Array[float] = [0.0, 0.0] ## Degrees.
var tape_position := -1.0 ## Seconds shown by the reels, which follow a jump.

var _rig: Rig
var _shape: Dictionary
var _target := 0.0
var _wait := 0.0
var _cue := 0.0
var _speed := 0.0
var _reel_speeds: Array[float] = [0.0, 0.0]


static func made_for(type: String) -> bool:
	return type == "tapeDeck" or Library.in_group(type, "TURNTABLE_TYPES")


func _init(owner: Device, rig: Rig) -> void:
	device = owner
	_rig = rig
	kind = {"tapeDeck": Kind.TAPE, "turntableLinear": Kind.LINEAR, "turntableAutomatic": Kind.AUTOMATIC}.get(device.type, Kind.PIVOT)
	_shape = device.definition.get("mechanism", {})
	reset()


func reset() -> void:
	phase = "idle"
	message = ""
	_cue = 0.0
	lifted = false
	hold_raised = false
	match kind:
		Kind.PIVOT: arm = _shape.restX
		Kind.LINEAR: arm = LINEAR_REST
		Kind.AUTOMATIC:
			arm = 0.0
			lift = 0.0
	_target = arm
	changed.emit()


## Whether pressing play starts a sequence instead of the sound.
func has_sequence() -> bool:
	return kind in [Kind.LINEAR, Kind.AUTOMATIC]


func turning() -> bool:
	return device.powered and (phase != "idle" if has_sequence() else device.state.playing == true)


func has_record() -> bool:
	return device.state.tt.disc != "none" or _rig.records.on_platter(device) != null if kind == Kind.LINEAR else true


func status() -> String:
	return "Desligado" if not device.powered else message if message != "" else str(PHASES[phase])


## Speed of the sound against the one of the recording.
static func rate(of: Device) -> float:
	if not of.state.has("tt"):
		return 1.0
	var tt: Dictionary = of.state.tt
	match of.type:
		"turntableLinear": return rpm(of) / (45.0 if tt.disc == "single" else 100.0 / 3.0)
		"turntableAutomatic": return 1.35 if int(tt.speed) == 45 else 1.0
		"turntableDirect": return (1.35 if int(tt.speed) == 45 else 1.0) * (1.0 + tt.pitch * tt.pitchRange / 100.0)
	return 1.0 + tt.pitch * 0.08


## Only the linear deck shows its speed.
static func rpm(of: Device) -> float:
	return (45.0 if int(of.state.tt.speed) == 45 else 100.0 / 3.0) * (1.0 + of.state.tt.pitch * 0.03)


func duration() -> float:
	return _rig.duration_of(device) if _rig.plays_file(device) else DEMO_SECONDS


func _lead_in() -> float:
	match kind:
		Kind.LINEAR: return 440.0 if device.state.tt.disc == "single" else 556.0
		Kind.AUTOMATIC: return 1.45 if int(device.state.tt.size) == 7 else 0.58
	return _shape.leadIn


func _lead_out() -> float:
	match kind:
		Kind.LINEAR: return 390.0 if device.state.tt.disc == "single" else 400.0
		Kind.AUTOMATIC: return 1.85
	return _shape.leadOut


func _enter(new_phase: String, seconds := 0.0) -> void:
	phase = new_phase
	_wait = seconds
	changed.emit()


# Keys

func start() -> void:
	if not device.powered or device.damaged():
		return
	if kind == Kind.LINEAR:
		if phase in ["scanning", "lowering", "playing"]:
			return
		message = ""
		_cue = 0.0
		if phase == "raised" and has_record():
			_target = minf(_lead_in(), arm)
			_enter("lowering", 0.43)
		else: # The sensor crosses the rim before a diameter is accepted.
			_target = _lead_in() if has_record() else LINEAR_EMPTY
			_rig.change_speed(device, func() -> void: _match_record())
			device.offset = 0.0
			_enter("scanning", 1.25)
	elif kind == Kind.AUTOMATIC and phase in ["idle", "raised"]:
		hold_raised = false
		if phase == "raised":
			lifted = false
			_enter("lowering", 0.42)
		else:
			lifted = true
			_target = 0.0
			device.offset = 0.0
			_enter("preparing", 0.34)


func stop() -> void:
	if kind == Kind.LINEAR:
		_cue = 0.0
		_rig.start_sound(device, false)
		device.offset = 0.0
		_target = LINEAR_REST
		_enter("idle" if absf(arm - LINEAR_REST) < 0.1 else "returning", 0.75)
	elif kind == Kind.AUTOMATIC and phase not in ["lifting", "returning", "resting"]:
		hold_raised = false
		_rig.start_sound(device, false)
		device.offset = 0.0
		lifted = phase != "idle"
		_target = arm if lifted else 0.0
		_enter("lifting" if lifted else "idle", 0.34)


func raise_or_lower() -> void:
	if not device.powered:
		return
	if phase == "raised":
		start()
	elif kind == Kind.LINEAR:
		if phase == "playing":
			_rig.start_sound(device, false)
			_target = arm
			_enter("raised")
	elif phase in ["preparing", "starting"]:
		hold_raised = not hold_raised
		changed.emit()
	elif phase in ["playing", "lowering"]:
		_rig.start_sound(device, false)
		lifted = true
		_enter("raised")
	elif phase == "idle":
		lifted = not lifted
		changed.emit()


## Moves the carriage while a key is held: -1 towards the centre, 1 towards the edge, 0 stops it.
func cue(direction: float) -> void:
	if direction != 0.0:
		if not device.powered or not has_record():
			return
		_rig.start_sound(device, false)
		message = ""
		_target = arm
		_enter("raised")
	elif _cue != 0.0:
		device.offset = _cue_progress() * duration()
	_cue = direction


func _cue_progress() -> float:
	return clampf((_lead_in() - _target) / (_lead_in() - _lead_out()), 0.0, 1.0)


## Takes the raised needle to a share of the record.
func cue_to(share: float) -> void:
	if kind != Kind.AUTOMATIC or not device.powered or phase not in ["idle", "raised", "playing"]:
		return
	_rig.start_sound(device, false)
	lifted = true
	device.offset = clampf(share, 0.0, 0.995) * duration()
	_target = lerpf(_lead_in(), _lead_out(), clampf(share, 0.0, 0.995))
	_enter("raised")


## The linear deck chooses the speed of the record it finds.
func _match_record() -> void:
	var tt: Dictionary = device.state.tt
	tt.speed = 45.0 if tt.disc == "single" else 33.0
	tt.pitch = tt["trim%d" % int(tt.speed)]


func change_record() -> void:
	stop()
	message = ""
	_match_record()
	changed.emit()


# Motion

func advance(delta: float) -> void:
	if kind == Kind.TAPE:
		_wind(delta)
		return
	_turn(delta)
	_wait = maxf(0.0, _wait - delta)
	match kind:
		Kind.PIVOT: _move_pivot(delta)
		Kind.LINEAR: _move_carriage(delta)
		Kind.AUTOMATIC: _move_automatic(delta)


func _turn(delta: float) -> void:
	var on := turning()
	var goal := 0.0 if not on else rpm(device) * 6.0 if kind == Kind.LINEAR else 200.0 * rate(device)
	var response: float = RESPONSE[device.type][0 if on else 1]
	var before := _speed
	_speed = goal + (before - goal) * exp(-delta / response)
	if not on and _speed < 0.1:
		_speed = 0.0
	var travel := goal * delta + (before - goal) * response * (1.0 - exp(-delta / response))
	platter = fposmod(platter + travel, 360.0)
	if device.type == "turntableDirect" and on: # Near its nominal speed the strobe only shows the drift.
		var nominal := 270.0 if int(device.state.tt.speed) == 45 else 200.0
		travel -= nominal * delta * clampf(((before + _speed) / (2.0 * nominal) - 0.78) / 0.17, 0.0, 1.0)
	strobe = fposmod(strobe + travel, 360.0)


static func _approach(value: float, goal: float, delta: float, time: float) -> float:
	return goal if absf(value - goal) < 0.035 else goal + (value - goal) * exp(-delta / time)


func _move_pivot(delta: float) -> void:
	var playing := turning()
	var progress := clampf(_rig.position_of(device) / duration(), 0.0, 1.0)
	_target = lerpf(_lead_in(), _lead_out(), progress) if playing else float(_shape.restX)
	if playing or lift > 0.82: # Lifts before going back, and lowers only over the record.
		arm = _approach(arm, _target, delta, 0.105 if playing else 0.13)
	lift = _approach(lift, 0.0 if playing and absf(arm - _target) < 4.0 else 1.0, delta, 0.064)


func _follow_groove() -> void:
	var seconds := _rig.position_of(device)
	if seconds >= duration() - 0.0001 and not device.state.get("repeat", false) and _rig.records.on_platter(device) == null:
		stop()
	else:
		_target = lerpf(_lead_in(), _lead_out(), fmod(seconds, duration()) / duration())


func _move_carriage(delta: float) -> void:
	if not device.powered and phase not in ["idle", "returning"]:
		stop()
	if _wait <= 0.0:
		if phase == "scanning":
			if has_record():
				_enter("lowering", 0.43)
			else:
				message = "Sem disco · retorno automático"
				stop()
		elif phase == "lowering" and absf(arm - _target) < 0.8:
			_rig.start_sound(device, true)
			_enter("playing" if device.state.playing else "raised")
		elif phase == "returning":
			arm = LINEAR_REST
			_enter("idle")
	if phase == "playing":
		_follow_groove()
	if _cue != 0.0:
		_target = clampf(_target + _cue * CUE_SPEED * delta, _lead_out(), LINEAR_REST)
		device.offset = _cue_progress() * duration()
	arm += (_target - arm) * (1.0 - exp(-delta / (0.06 if _cue != 0.0 else 0.15)))
	lift = move_toward(lift, 0.0 if phase in ["lowering", "playing"] else 1.0, delta / 0.38)


func _move_automatic(delta: float) -> void:
	if _wait <= 0.0:
		match phase:
			"preparing":
				_target = _lead_in()
				_enter("starting", 0.72)
			"starting":
				lifted = hold_raised
				_enter("raised" if hold_raised else "lowering", 0.42)
			"lowering":
				_rig.start_sound(device, true)
				lifted = not device.state.playing
				_enter("raised" if lifted else "playing")
			"lifting":
				_target = 0.0
				_enter("returning", 0.82)
			"returning":
				arm = 0.0
				lifted = false
				_enter("resting", 0.42)
			"resting":
				arm = 0.0
				lift = 0.0
				_enter("idle")
	if phase == "playing":
		_follow_groove()
	arm += (_target - arm) * (1.0 - exp(-delta / 0.15))
	lift += (float(lifted) - lift) * (1.0 - exp(-delta / 0.085))


## Radii of the tape on both reels.
func radii() -> Array[float]:
	var share := clampf(tape_position / duration(), 0.0, 1.0)
	var full := 79.0 * 79.0 - 28.0 * 28.0
	return [sqrt(28.0 * 28.0 + full * (1.0 - share)), sqrt(28.0 * 28.0 + full * share)]


func _wind(delta: float) -> void:
	var goal := clampf(_rig.position_of(device), 0.0, duration())
	var before := tape_position if tape_position >= 0.0 else goal
	tape_position = goal if absf(goal - before) < 0.03 else before + (goal - before) * (1.0 - exp(-delta / 0.22))
	var running := device.is_running()
	var seeking := absf(tape_position - before - (delta if running else 0.0)) > 0.07
	var pace := clampf((tape_position - before) / maxf(0.001, delta), -55.0, 55.0) if seeking else 1.0 if running else 0.0
	var sizes := radii()
	for i in 2:
		var turn := pace * 130.0 * 60.0 / sizes[i]
		var response := 0.18 if running or seeking else 0.38
		var decay := exp(-delta / response)
		var travel := turn * delta + (_reel_speeds[i] - turn) * response * (1.0 - decay)
		_reel_speeds[i] = turn + (_reel_speeds[i] - turn) * decay
		if absf(_reel_speeds[i]) < 0.08:
			_reel_speeds[i] = 0.0
		reels[i] = fposmod(reels[i] + travel, 360.0)
