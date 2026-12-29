class_name Readout
extends RefCounted
## How control positions are written next to a knob and in the properties panel.

const AURENNE_SOURCES := ["Aux", "Phono 1", "Phono 2", "FM", "AM"]
const RECEIVER_SOURCES := {"line1": "Linha 1", "line2": "Linha 2", "line3": "Linha 3", "phono": "Phono", "fm": "FM"}
const CLASSIC_MODES := ["Canal esquerdo", "Mono", "Estéreo", "Canais invertidos", "Canal direito"]


static func of(device: Device, path: String) -> String:
	if path == "integratedSource":
		return source(device)
	if path == "aurenne220.tuning":
		return device.circuit.radio.frequency_text()
	if path == "tt.pitch":
		return percent(device.state.tt.pitch * float(device.state.tt.get("pitchRange", 8)))
	return value(path, device.setting(path))


static func value(path: String, amount: Variant) -> String:
	var key := path.get_slice(".", 0)
	if amount is bool:
		return "Ligado" if amount else "Desligado"
	match path:
		"aurenne220.volumeStep":
			return "−∞" if amount <= 0 else "%d/31" % roundi(amount)
		"aurenne220.tuning": return "%d" % roundi(amount)
		"aurenne220.source": return AURENNE_SOURCES[int(amount)]
		"aurenne220.impedance1", "aurenne220.impedance2": return ["33 kΩ", "47 kΩ", "100 kΩ"][int(amount)]
		"aurenne220.balance": return value("balance", amount)
		"aurenne220.bass", "aurenne220.mid", "aurenne220.treble": return value("bass", amount)
		"classicMode": return CLASSIC_MODES[int(amount)]
		"radioFrequency": return "%.1f MHz" % amount
		"signalLevel": return "%d/10" % roundi(amount)
		"tt.trim33", "tt.trim45": return percent(amount * 3.0)
		"tapeVolume": return "%d%%" % roundi(amount * 100.0)
	match key:
		"volume", "subLevel", "micGainL", "micGainR", "aiLineLevel", "aiPhoneLevels", "eqLevel", "channelVolumes", "channelGain":
			return "%d/10" % roundi(amount * 10.0)
		"balance":
			return "Centro" if absf(amount) < 0.01 else ("L %d" if amount < 0 else "R %d") % roundi(absf(amount) * 5.0)
		"bass", "treble", "eq", "precisionGain", "classicBassL", "classicBassR", "classicTrebleL", "classicTrebleR":
			return ("+" if amount > 0 else "") + trimmed(amount) + " dB"
		"subFrequency":
			return "%d Hz" % roundi(amount)
	return trimmed(amount) if amount is float or amount is int else str(amount)


## With the decimals that the position on a knob leaves out.
static func fine(path: String, amount: float) -> String:
	var text := value(path, amount)
	return ("%.2f/10" % (amount * 10.0)).replace(".", ",") if text.ends_with("/10") and path != "signalLevel" else text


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
	if device.circuit.radio:
		return str(RECEIVER_SOURCES.get(device.state.receiverInput, "")) if device.circuit.radio.is_receiver() else AURENNE_SOURCES[int(device.state.aurenne220.source)]
	if device.circuit.capture >= 0:
		return "Capturando" if device.state.playing else ""
	if device.type == "streamIntegrated" and device.state.streamInput == "line":
		return "Entrada de linha"
	if device.is_source() and device.circuit.test_signal == null:
		return "Arquivo local" if device.audio_buffer else "Demonstração"
	return ""


static func time(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
