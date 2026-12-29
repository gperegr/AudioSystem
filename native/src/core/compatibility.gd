class_name Compatibility
extends RefCounted
## Decides whether two connectors may be joined and explains why, in the words of the browser edition.

const SIGNAL_NAMES := {
	"line": "sinal de linha", "phono": "sinal phono (cápsula MM)", "amplified": "sinal de potência para caixas passivas",
	"headphone": "sinal amplificado para fones", "interconnect": "linha, phono ou fones (sem conversão)",
	"unknown": "sinal ainda não definido", "mixed": "sinais diferentes nos canais L/R",
}
const SIGNAL_LABELS := {
	"line": "LINHA", "phono": "PHONO", "amplified": "POTÊNCIA · CAIXAS", "headphone": "FONES",
	"interconnect": "PASSAGEM ANALÓGICA", "unknown": "A DEFINIR", "mixed": "SINAIS DIFERENTES",
}
const PLUG_NAMES := {"rca-r": "RCA direito", "rca-l": "RCA esquerdo", "rca": "RCA", "p10": "P10", "p2": "P2", "wire": "fio de caixa"}
const LOW_LEVEL := ["line", "phono", "headphone"]


static var guided := true ## Off: any plug that fits may be joined, without advice.


class Verdict:
	var compatible := false
	var reason := ""
	var warnings: Array[String] = []
	var damage: Device = null ## Device that would be damaged by the connection.

	func _init(is_compatible: bool, why: String, victim: Device = null) -> void:
		compatible = is_compatible
		reason = why
		damage = victim


static func matches(actual: String, expected: String) -> bool:
	if actual == "unknown":
		return true
	if actual == "mixed":
		return false
	if expected == "interconnect":
		return actual in LOW_LEVEL
	return actual == expected or (actual in LOW_LEVEL and expected in LOW_LEVEL)


static func damages(supplied: String, expected: String) -> bool:
	return supplied == "amplified" and expected in LOW_LEVEL


static func _damage_reason(expected: String) -> String:
	return "Uma saída SPEAKER fornece sinal de potência. Esta entrada recebe %s. Aplicar essa potência pode danificar seu estágio de entrada. Adaptadores de conector não reduzem a tensão; use um conversor de nível alto para linha." % SIGNAL_NAMES[expected]


static func _level_warnings(actual: String, expected: String) -> Array[String]:
	if actual == "phono" and expected in ["line", "headphone"]:
		return ["PHONO tem nível muito baixo e precisa de pré com correção RIAA. Esta ligação produzirá áudio fraco e resposta tonal incorreta."]
	if actual in ["line", "headphone"] and expected == "phono":
		return ["Esta entrada PHONO amplifica muito mais que LINE e aplica RIAA: este nível provoca sobrecarga e distorção. Prefira uma entrada LINE. Isso não equivale ao dano por sinal SPEAKER."]
	if actual == "line" and expected == "headphone":
		return ["Uma saída LINE não é um amplificador de fones: a carga pode reduzir o volume e provocar limitação de corrente. Use um amp de fones."]
	if actual == "headphone" and expected == "line":
		return ["Saída de fones em entrada LINE: comece com volume baixo. O adaptador não atenua nem converte o nível."]
	return []


## Power reaching a low-level input further along a chain of passive adapters.
static func _find_damage(network: Network, prospective: Cable) -> Verdict:
	var expected := network.signal_of(prospective.to)
	if damages(network.signal_of(prospective.from, prospective), expected):
		return Verdict.new(false, _damage_reason(expected), prospective.to.device)
	for cable in network.with(prospective):
		var after := network.signal_of(cable.from, prospective)
		var powered := after == "amplified"
		if after == "mixed":
			powered = ["L", "R"].any(func(side: String) -> bool: return network.signal_of(cable.from, prospective, side) == "amplified")
		if powered and (network.signal_of(cable.from) != "amplified" or cable.to == prospective.to):
			expected = network.signal_of(cable.to)
			if damages("amplified", expected):
				return Verdict.new(false, _damage_reason(expected), cable.to.device)
	return null


static func _load_warnings(network: Network, prospective: Cable, devices: Array) -> Array[String]:
	var result: Array[String] = []
	for amp: Device in devices:
		if not Library.catalog.amps.has(amp.type):
			continue
		for channel: String in ["L", "R"]:
			var outputs := network.amplified_outputs(amp, channel)
			var ohms := Network.total_ohms(network.unique_loads(outputs, prospective))
			var before := Network.total_ohms(network.unique_loads(outputs))
			var minimum: float = Library.catalog.amps[amp.type].minOhms
			if ohms < minimum - 0.01 and absf(ohms - before) > 0.01:
				result.append("%s · %s: a carga resultará em %.1f Ω, abaixo do mínimo de %d Ω. A proteção silenciará este canal; não é uma combinação válida para uso." % [amp.name(), channel, ohms, minimum])
	return result


## check_network also examines equipment beyond the two connectors; revalidation skips it.
static func check(network: Network, devices: Array, a: Port, b: Port, check_network := true) -> Verdict:
	if a == null or b == null:
		return Verdict.new(false, "Selecione duas portas.")
	if a == b:
		return Verdict.new(false, "Escolha uma porta diferente.")
	if a.device == b.device:
		return Verdict.new(false, "Conecte equipamentos diferentes.")
	if a.type != b.type and not (a.is_rca() and b.is_rca()):
		return Verdict.new(false, "Barreira física: %s não encaixa em %s." % [PLUG_NAMES[a.type], PLUG_NAMES[b.type]])
	if a.is_output == b.is_output:
		return Verdict.new(false, "É preciso ligar uma saída a uma entrada.")
	if a.device.damaged() or b.device.damaged():
		return Verdict.new(false, "Equipamento danificado: substitua-o por outro do catálogo antes de ligar novos cabos.")
	var output := a if a.is_output else b
	var input := b if a.is_output else a
	if network.closes_loop(output, input):
		return Verdict.new(false, "Esta ligação fecha um ciclo de realimentação. Mantenha o percurso da fonte até a saída de escuta.")
	if not guided:
		return Verdict.new(true, "Conector compatível.")
	var prospective := Cable.new(output, input)
	var danger := _find_damage(network, prospective)
	if danger:
		return danger
	var supplied := network.signal_of(output, prospective)
	var expected := network.signal_of(input)
	if not matches(supplied, expected):
		return Verdict.new(false, "Sinal incompatível: a saída fornece %s, mas a entrada espera %s. O conector não converte o sinal." % [SIGNAL_NAMES[supplied], SIGNAL_NAMES[expected]])
	var warnings := _level_warnings(supplied, expected)
	if check_network:
		for cable in network.cables:
			if cable.to == input or cable.from == output:
				continue
			var actual := network.signal_of(cable.from, prospective)
			var required := network.signal_of(cable.to)
			if actual != network.signal_of(cable.from):
				warnings.append_array(_level_warnings(actual, required))
			if not matches(actual, required):
				return Verdict.new(false, "A cadeia passiva preserva %s, mas um equipamento conectado depois dele espera %s. Use um conversor de sinal." % [SIGNAL_NAMES[actual], SIGNAL_NAMES[required]], cable.to.device if damages(actual, required) else null)
	if a.channel != "" and b.channel != "" and a.channel != b.channel:
		warnings.append("Canais cruzados: a saída %s alimentará a entrada %s. As cores RCA indicam canal, mas não impedem o encaixe." % [output.channel, input.channel])
	if check_network:
		warnings.append_array(_load_warnings(network, prospective, devices))
	var verdict := Verdict.new(true, "")
	for warning in warnings:
		if warning not in verdict.warnings:
			verdict.warnings.append(warning)
	verdict.reason = " ".join(verdict.warnings) if verdict.warnings else "Conector compatível · %s." % SIGNAL_NAMES[supplied]
	return verdict


static func signal_label(network: Network, port: Port) -> String:
	return "LINHA · SUB/LFE" if port.role.begins_with("lfe-") else SIGNAL_LABELS[network.signal_of(port)]


static func port_label(network: Network, port: Port) -> String:
	var format: String = {"p10": "P10", "p2": "P2", "wire": "FIO PARA CAIXAS"}.get(port.type, "RCA")
	var parts := ["Saída" if port.is_output else "Entrada", format]
	if port.lane() != "":
		parts.append("canal esquerdo (L)" if port.lane() == "L" else "canal direito (R)")
	parts.append(SIGNAL_NAMES[network.signal_of(port)])
	return " · ".join(parts)
