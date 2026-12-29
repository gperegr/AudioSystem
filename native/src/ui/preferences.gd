class_name Preferences
extends RefCounted
## Choices of this computer, kept apart from projects.

const DEFAULTS := {"rain": true, "rain_level": 0.5, "rain_sound": true, "dust": 0.5, "dust_level": 0.5, "parallax": true, "lighting": true,
	"output_level": 1.0, "bass": 0.0, "treble": 0.0, "room": "small", "room_intensity": 5.0, "favorites": [],
	"guided": true, "hints": true, "right_angles": false, "music": true, "music_volume": 0.22, "language": "pt", "guide": [0, 0], "signal_history": false, "quality": "high", "calibrated": false, "invited": false}

var path := "user://preferences.json"
var values := DEFAULTS.duplicate(true)


func load_saved() -> void:
	if FileAccess.file_exists(path):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if saved is Dictionary:
			for key: String in DEFAULTS:
				if typeof(saved.get(key)) == typeof(DEFAULTS[key]):
					values[key] = saved[key]


func store(key: String, value: Variant) -> void:
	values[key] = value
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(values))
