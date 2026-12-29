class_name Response
extends RefCounted
## Frequency curve of the sound signature of speakers and headphones.

const RATE := 48000.0
const POINTS := 181 ## From 20 Hz to 20 kHz, in equal steps of pitch.
const BANDS := [["Graves", 60.0, 200.0], ["Médios", 300.0, 2500.0], ["Agudos", 5000.0, 12000.0]]
const STATES := ["Recuo forte", "Recuo leve", "Neutro", "Realce leve", "Realce forte"]
const BUTTERWORTH := [0.541196100146197, 1.306562964876377]


static func frequency(point: int) -> float:
	return 20.0 * pow(1000.0, point / float(POINTS - 1))


static func filters(profile: Dictionary) -> Array:
	if profile.has("bassAlignment"):
		return _alignment(profile.bassAlignment) + profile.filterSpecs
	if profile.has("filterSpecs"):
		return profile.filterSpecs
	var bands: Array = profile.get("bands", [0.0, 0.0, 0.0])
	var result := [{"type": "lowshelf", "frequency": 120.0, "gain": bands[0]}, {"type": "peaking", "frequency": 1600.0, "Q": 0.7, "gain": bands[1]}, {"type": "highshelf", "frequency": 5500.0, "gain": bands[2]}]
	if profile.get("highpass", 0.0):
		result.push_front({"type": "highpass", "frequency": profile.highpass})
	return result


## Filters that give a cabinet its bass extension.
static func _alignment(alignment: Dictionary) -> Array:
	if alignment.get("order", 0) == 4:
		return BUTTERWORTH.map(func(q: float) -> Dictionary: return {"type": "highpass", "frequency": alignment.frequency, "Q": q})
	var warp := tan(PI * alignment.subsonic / RATE)
	var anchors := [[alignment.minus3, 3.0], [alignment.minus6, 6.0]].map(func(anchor: Array) -> Vector2:
		var t := tan(PI * anchor[0] / RATE)
		return Vector2(1.0 / (t * t), pow(10.0, anchor[1] / 10.0) / (1.0 + pow(warp / t, 4.0)) - 1.0))
	var b: float = (anchors[1].y / anchors[1].x - anchors[0].y / anchors[0].x) / (anchors[1].x - anchors[0].x)
	var g := pow(b, 0.25)
	var a: float = anchors[0].y / anchors[0].x - b * anchors[0].x
	return [{"type": "highpass", "frequency": alignment.subsonic}, {"type": "highpass", "frequency": atan(g) * RATE / PI, "Q": 1.0 / sqrt(2.0 + a / (g * g))}]


## Gain in decibels at each point of the curve.
static func curve(profile: Dictionary) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(POINTS)
	for filter: Dictionary in filters(profile):
		var parts := _coefficients(filter)
		for i in POINTS:
			var angle := TAU * frequency(i) / RATE
			result[i] += linear_to_db(maxf(1e-8, _magnitude(parts[0], angle) / _magnitude(parts[1], angle)))
	return result


static func _magnitude(terms: Array, angle: float) -> float:
	return Vector2(terms[0] + terms[1] * cos(angle) + terms[2] * cos(2.0 * angle), terms[1] * sin(angle) + terms[2] * sin(2.0 * angle)).length()


static func _coefficients(filter: Dictionary) -> Array:
	var w: float = TAU * clampf(filter.frequency, 1.0, RATE * 0.49) / RATE
	var c := cos(w)
	var alpha: float = sin(w) / (2.0 * filter.get("Q", sqrt(0.5)))
	var gain := pow(10.0, filter.get("gain", 0.0) / 40.0)
	match filter.type:
		"highpass": return [[(1.0 + c) / 2.0, -1.0 - c, (1.0 + c) / 2.0], [1.0 + alpha, -2.0 * c, 1.0 - alpha]]
		"lowpass": return [[(1.0 - c) / 2.0, 1.0 - c, (1.0 - c) / 2.0], [1.0 + alpha, -2.0 * c, 1.0 - alpha]]
		"peaking": return [[1.0 + alpha * gain, -2.0 * c, 1.0 - alpha * gain], [1.0 + alpha / gain, -2.0 * c, 1.0 - alpha / gain]]
	var side := -1.0 if filter.type == "highshelf" else 1.0 # One shelf mirrors the other.
	var slope := 2.0 * sqrt(gain) * sin(w) / sqrt(2.0)
	var up := gain + 1.0
	var down := (gain - 1.0) * side
	return [[gain * (up - down * c + slope), 2.0 * side * gain * ((gain - 1.0) - side * up * c), gain * (up - down * c - slope)],
		[up + down * c + slope, -2.0 * side * ((gain - 1.0) + side * up * c), up + down * c - slope]]


## Position from 0 (strong dip) to 4 (strong boost) of the average between two frequencies.
static func tone(curve_points: PackedFloat32Array, low: float, high: float) -> int:
	var sum := 0.0
	var count := 0
	for i in POINTS:
		if frequency(i) >= low and frequency(i) <= high:
			sum += curve_points[i]
			count += 1
	var mean := sum / maxi(1, count)
	return 0 if mean <= -4.0 else 1 if mean < -1.0 else 2 if mean <= 1.0 else 3 if mean < 4.0 else 4
