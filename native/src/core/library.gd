class_name Library
## Read-only equipment data exported from the browser edition by tools/native/export-equipment.cjs.

const GRID := 20.0
const FOOT_HEIGHT := 20.0
const DEFAULT_POWER_GAIN := 0.5
const LINE_VOLTS := 2.0 * sqrt(2.0) ## Volts represented by one line-level sample unit.
const SPEAKER_VOLTS := 100.0
const LINE_OHMS := 47000.0

static var catalog: Dictionary = {}
static var _devices: Dictionary = {}


static func _static_init() -> void:
	catalog = _read("res://assets/catalog.json")


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Geometry, ports, audio graph and artwork of a type; empty when it has not been ported.
static func definition(type: String) -> Dictionary:
	if not _devices.has(type):
		var path := "res://assets/equipment/%s.json" % type
		_devices[type] = _read(path) if FileAccess.file_exists(path) else {}
	return _devices[type]


static func is_ported(type: String) -> bool:
	return FileAccess.file_exists("res://assets/equipment/%s.json" % type)


static func exists(type: String) -> bool:
	return catalog.names.has(type)


static func in_group(type: String, group: String) -> bool:
	return type in catalog.groups[group]


static func display_name(type: String) -> String:
	return catalog.names.get(type, type)


static func is_lamp(type: String) -> bool:
	return type in ["pendantLamp", "wallLampCage", "wallLampDome"]


static func is_wall_lamp(type: String) -> bool:
	return type in ["wallLampCage", "wallLampDome"]


static func is_furniture(type: String) -> bool:
	return catalog.furniture.has(type)


## Settings shared by integrated amplifiers and the preamplifiers built on the same circuit.
static func control_amp(type: String) -> Dictionary:
	return catalog.integrated.get(type, catalog.preamps.get(type, {}))


static func is_passive_load(type: String) -> bool:
	return in_group(type, "PASSIVE_SPK") or in_group(type, "PASSIVE_SUB_TYPES")


static func is_listening(type: String) -> bool:
	return is_passive_load(type) or in_group(type, "ACTIVE_SPK") or in_group(type, "HP_TYPES") or in_group(type, "SUB_TYPES")


## Interfaces that bring the sound of the computer to the bench.
static func is_capture(type: String) -> bool:
	return type.begins_with("audioInterface")


static func is_switch(type: String) -> bool:
	return in_group(type, "RCA_SWITCH_TYPES") or in_group(type, "SPEAKER_SWITCH_TYPES")


## Adapters, selectors and matrices carry a signal without changing its level.
static func is_passthrough(type: String) -> bool:
	return catalog.interfaces.get(type, {}).get("passive", false) or is_switch(type) or in_group(type, "MATRIX_TYPES")


static func source_names(type: String) -> Array:
	var config := control_amp(type)
	if config.has("sources"):
		return config.sources
	return ["Linha 1", "Linha 2", "Linha 3", "Phono" if config.get("phono", true) else "Linha 4"]


static func recommended_power(type: String) -> bool:
	return catalog.passive.get(type, {}).get("recommended", false)


## Power available into a load, interpolated between the model's rated points.
static func amp_power(type: String, load_ohms: float) -> float:
	var spec: Dictionary = catalog.amps.get(type, {})
	if spec.is_empty() or not is_finite(load_ohms) or load_ohms <= 0.0:
		return 0.0
	var points: Array = []
	for ohms: String in spec.powerByOhms:
		points.append([float(ohms), float(spec.powerByOhms[ohms])])
	points.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if load_ohms < points[0][0]:
		return points[0][1] * points[0][0] / load_ohms
	for i in range(1, points.size()):
		if load_ohms <= points[i][0]:
			var t: float = log(load_ohms / points[i - 1][0]) / log(points[i][0] / points[i - 1][0])
			return points[i - 1][1] * pow(points[i][1] / points[i - 1][1], t)
	return points[-1][1] * points[-1][0] / load_ohms


static func watts(rms: float, ohms: float) -> float:
	return pow(rms * SPEAKER_VOLTS, 2.0) / ohms if is_finite(ohms) and ohms > 0.0 else 0.0


static func peak_limit(rated_watts: float, ohms: float) -> float:
	return sqrt(2.0 * rated_watts * ohms) / SPEAKER_VOLTS


static func parallel(values: Array) -> float:
	var conductance := 0.0
	for ohms: float in values:
		if is_finite(ohms) and ohms > 0.0:
			conductance += 1.0 / ohms
	return 1.0 / conductance if conductance > 0.0 else INF


static func snap(value: float) -> float:
	return roundf(value / GRID) * GRID
