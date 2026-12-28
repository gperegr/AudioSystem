class_name Readout
extends RefCounted
## How control positions are written next to a knob and in the properties panel.


static func of(device: Device, path: String) -> String:
	if path == "tt.pitch":
		return percent(device.state.tt.pitch * float(device.state.tt.get("pitchRange", 8)))
	return value(path, device.setting(path))


static func value(path: String, amount: Variant) -> String:
	var key := path.get_slice(".", 0)
	if amount is bool:
		return "Ligado" if amount else "Desligado"
	match path:
		"tt.trim33", "tt.trim45": return percent(amount * 3.0)
		"tapeVolume": return "%d%%" % roundi(amount * 100.0)
	match key:
		"volume", "subLevel", "eqLevel", "channelVolumes", "channelGain":
			return "%d/10" % roundi(amount * 10.0)
		"balance":
			return "Centro" if absf(amount) < 0.01 else ("L %d" if amount < 0 else "R %d") % roundi(absf(amount) * 5.0)
		"bass", "treble", "eq", "precisionGain":
			return ("+" if amount > 0 else "") + trimmed(amount) + " dB"
		"subFrequency":
			return "%d Hz" % roundi(amount)
	return trimmed(amount) if amount is float or amount is int else str(amount)


static func percent(amount: float) -> String:
	return ("%+.1f%%" % amount if absf(amount) >= 0.05 else "0,0%").replace(".", ",")


static func trimmed(amount: float) -> String:
	return str(int(roundf(amount))) if absf(amount - roundf(amount)) < 0.005 else ("%.1f" % amount).replace(".", ",")


## Name of the selected source of a preamplifier or integrated amplifier.
static func source(device: Device) -> String:
	if device.type == "integratedCompact":
		return "Bluetooth" if device.state.integratedSource == 1 else "AUX"
	if not Library.control_amp(device.type).is_empty():
		return str(Library.source_names(device.type)[int(device.state.integratedSource)])
	if device.type == "preamp":
		return "Linha %d" % int(device.state.preSource) if device.state.get("preSource") else ""
	if device.is_source():
		return "Arquivo local" if device.audio_buffer else "Demonstração"
	return ""


static func time(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
