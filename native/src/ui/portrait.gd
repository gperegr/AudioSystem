class_name Portrait
extends RefCounted
## How a model sounds and what it asks for, in pictures: used by the properties and by the cards of the catalogue.

const TRAITS := [["Graves", "bass", -0.8, 0.8, "Enxutos", "Encorpados"], ["Agudos", "treble", -1.5, 1.5, "Suaves", "Brilhantes"],
	["Saturação", "drive", 0.0, 1.05, "Sutil", "Marcante"], ["Harmônicos pares", "asymmetry", 0.0, 0.11, "Discretos", "Presentes"]]
const PHONES_OHMS := 32.0


static func traits(voice: Dictionary) -> Control:
	var box := Kit.column(10)
	for item: Array in TRAITS:
		var line := Kit.column(3)
		line.add_child(Look.text(item[0], 12, "text", Look.SEMIBOLD))
		line.add_child(_dots(7, roundi(clampf((voice.get(item[1], 0.0) - item[2]) / (item[3] - item[2]), 0.0, 1.0) * 6.0)))
		var ends := Kit.row()
		ends.add_child(Look.text(item[4], 11, "muted"))
		ends.add_child(Kit.spacer())
		ends.add_child(Look.text(item[5], 11, "muted"))
		line.add_child(ends)
		box.add_child(line)
	return box


static func signature(profile: Dictionary, height: float) -> Control:
	var box := Kit.column(10)
	box.add_child(Look.text(profile.label, 12, "text", Look.MEDIUM, true))
	var curve := Response.curve(profile)
	for band: Array in Response.BANDS:
		var line := Kit.row(8)
		var name_text := Look.text(band[0], 12, "secondary")
		name_text.custom_minimum_size.x = 56
		line.add_child(name_text)
		var tone := Response.tone(curve, band[1], band[2])
		var dots := _dots(5, tone)
		dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dots)
		var state := Look.text(Response.STATES[tone], 12, "text", Look.SEMIBOLD)
		state.custom_minimum_size.x = 84
		line.add_child(state)
		box.add_child(line)
	var deep: bool = profile.has("highpass") or profile.has("bassAlignment")
	var low: float = profile.get("curveMinDb", -24.0 if deep else -6.0)
	var chart := Chart.new(low, profile.get("curveMaxDb", 6.0), 6.0 if low <= -12.0 else 3.0, height)
	chart.draw_curves([[curve, Look.color("accent"), 2.2]])
	box.add_child(chart)
	return box


## Row of dots with one of them marked.
static func _dots(count: int, place: int) -> Control:
	var dots := Control.new()
	dots.custom_minimum_size.y = 12
	dots.draw.connect(func() -> void:
		for i in count:
			var at := Vector2(6.0 + (dots.size.x - 12.0) * i / (count - 1), 6.0)
			dots.draw_circle(at, 5.0 if i == place else 2.5, Look.color("accent") if i == place else Look.color("border", 0.8), true, -1.0, true))
	return dots


## [power, unit, ohms, whether the power is exact], or empty for what has none.
static func ratings_of(type: String) -> Array:
	var catalog := Library.catalog
	if catalog.amps.has(type):
		return [catalog.amps[type].powerByOhms.get("8", catalog.amps[type].watts), "W", 8.0, true]
	if catalog.headphoneOutputs.has(type):
		var output: Dictionary = catalog.headphoneOutputs[type]
		var volts := minf(output.voltsRms * PHONES_OHMS / (PHONES_OHMS + output.outputOhms), output.currentRms * PHONES_OHMS)
		return [roundf(volts * volts / PHONES_OHMS * 1000.0), "mW", output.outputOhms, false]
	if catalog.headphones.has(type):
		return [catalog.headphones[type].powerMw, "mW", catalog.headphones[type].ohms, false]
	if catalog.passive.has(type):
		return [catalog.passive[type].watts, "W", catalog.passive[type].ohms, false]
	if catalog.active.has(type):
		return [catalog.active[type].watts, "W", catalog.active[type].inputOhms, false]
	return []


## Power and impedance on logarithmic bars.
static func ratings(type: String) -> Control:
	var values := ratings_of(type)
	var line := Kit.row(8)
	var milliwatts: bool = values[1] == "mW"
	_add_rating(line, "power", "%s%d" % ["" if values[3] else "≈ ", values[0]], values[1], _share(values[0], 20.0 if milliwatts else 5.0, 1000.0 if milliwatts else 500.0))
	_add_rating(line, "", "%dk" % roundi(values[2] / 1000.0) if values[2] >= 1000.0 else Readout.trimmed(values[2]), "Ω", _share(values[2], 8.0, 10000.0))
	return line


static func _share(value: float, low: float, high: float) -> float:
	return clampf(log(maxf(low, value) / low) / log(high / low), 0.08, 1.0)


static func _add_rating(line: Control, icon: String, value: String, unit: String, share: float) -> void:
	var card := Kit.panel(Look.box(Look.color("side"), 8, Look.color("border", 0.5), Vector2(10, 7)))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := Kit.column(6)
	var words := Kit.row(5)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon:
		var picture := TextureRect.new()
		picture.texture = Icons.get_icon(icon, 14)
		picture.modulate = Color("f2c46f").lerp(Look.color("text"), 0.0 if Look.color("side").get_luminance() < 0.5 else 0.5)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		words.add_child(picture)
	words.add_child(Look.text(value, 14, "text", Look.BOLD))
	words.add_child(Look.text(unit, 11, "secondary", Look.SEMIBOLD))
	box.add_child(words)
	var bar := Control.new()
	bar.custom_minimum_size.y = 3
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(0, 0, bar.size.x, 3), Look.color("border", 0.5))
		bar.draw_rect(Rect2(0, 0, bar.size.x * share, 3), Look.color("accent")))
	box.add_child(bar)
	card.add_child(box)
	line.add_child(card)


static func has_preview(type: String) -> bool:
	return Library.catalog.voicings.has(type) or Library.catalog.profiles.get(type, {}).has("label") or not ratings_of(type).is_empty()


## Shown while the pointer rests on a card of the catalogue.
static func preview(type: String) -> Control:
	var box := Kit.column(12)
	box.custom_minimum_size.x = 270
	box.add_child(Look.text(Library.display_name(type), 13, "text", Look.BOLD, true))
	var profile: Dictionary = Library.catalog.profiles.get(type, {})
	if profile.has("label"):
		box.add_child(signature(profile, 120.0))
	elif Library.catalog.voicings.has(type):
		box.add_child(traits(Library.catalog.voicings[type]))
	if not ratings_of(type).is_empty():
		box.add_child(ratings(type))
	return box
