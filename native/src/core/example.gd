class_name Example
extends RefCounted
## Ready-made systems on furniture, as in src/modules/guided-access.js of the browser edition.

const SHOWCASE := "showcase"
const ALL := [
	{"id": "cd", "name": "MP3 / CD · caixas ativas", "icon": "cabinet", "diagram": "CD → caixas ativas", "needs": "Arquivo local ou demonstração",
		"hint": "Selecione o CD Player. Carregue um arquivo ou use Play para ouvir a demonstração.", "furniture": "furnitureTable",
		"types": ["cdPlayer", "spkActiveCompact"], "links": [[0, "outL", 1, "inL"], [0, "outR", 1, "inR"]]},
	{"id": "capture", "name": "Entrada externa · caixas passivas", "icon": "usb", "diagram": "USB → potência → caixas L/R", "needs": "Entrada de áudio e permissão do microfone",
		"hint": "Selecione a Interface USB, autorize a entrada, escolha o dispositivo e inicie a captura.", "furniture": "furnitureTable",
		"types": ["audioInterface1", "powerStereo", "spkPassiveWood", "spkPassiveWood"], "floor": [2, 3],
		"links": [[0, "outL", 1, "inL"], [0, "outR", 1, "inR"], [1, "outL", 2, "in"], [1, "outR", 3, "in"]]},
	{"id": "lab", "name": "Laboratório · equalização", "icon": "equipment", "diagram": "Gerador → EQ → amp → fones", "needs": "Sem arquivo ou conta externa",
		"hint": "Selecione o gerador e use Play. Ajuste uma faixa do equalizador e compare o som.", "furniture": "furnitureRackTall",
		"types": ["signalGenerator", "eqStudio", "headphoneAmp", "headphone"], "shelves": [1, 2, 3, 0],
		"links": [[0, "outL", 1, "inL"], [0, "outR", 1, "inR"], [1, "outL", 2, "inL"], [1, "outR", 2, "inR"], [2, "outPhone", 3, "in"]]},
	{"id": "tape", "name": "Fita · escuta compartilhada", "icon": "phones", "diagram": "Tape → amp de 4 saídas → 2 fones", "needs": "Arquivo local ou demonstração",
		"hint": "Use Play no Tape Deck. Cada saída do amplificador tem seu próprio volume.", "furniture": "furnitureTable",
		"types": ["tapeDeck", "headphoneAmp4", "headphone", "headphone"], "links": [[0, "outL", 1, "inL"], [0, "outR", 1, "inR"], [1, "outPhone1", 2, "in"], [1, "outPhone2", 3, "in"]]},
	{"id": "spotify", "name": "Spotify · coleção de vinil", "icon": "record", "diagram": "Coleção + toca-discos → amp → fones", "needs": "Conta Spotify Premium e internet",
		"hint": "Conecte o Spotify na coleção, abra uma capa, coloque o vinil no prato e use Play do toca-discos.", "furniture": "furnitureCoverflow",
		"types": ["turntable", "headphoneAmp", "headphone"], "links": [[0, "outL", 1, "inL"], [0, "outR", 1, "inR"], [1, "outPhone", 2, "in"]]},
	{"id": SHOWCASE, "name": "Vitrine · valvulado à noite", "icon": "record", "diagram": "CD → valvulado → caixas de chão", "needs": "Sem arquivo ou conta externa",
		"hint": "A vitrine já começa tocando. Ajuste o volume, troque o horário ou explore cada aparelho.", "furniture": "furnitureRackTall",
		"types": ["turntable", "powerValve", "cdPlayer", "floorCoax", "floorCoax"], "shelves": [1, 0, 2], "floor": [3, 4], "time": "night", "autoplay": 2,
		"links": [[2, "outL", 1, "inL"], [2, "outR", 1, "inR"], [1, "outL", 3, "in"], [1, "outR", 4, "in"]]},
]


static func named(id: String) -> Dictionary:
	for each: Dictionary in ALL:
		if each.id == id:
			return each
	return {}


static func _is_wired(spec: Dictionary, index: int) -> bool:
	return spec.links.any(func(link: Array) -> bool: return index in [link[0], link[2]])


## Examples whose wired equipment exists here. Decoration that is missing does not matter.
static func available() -> Array:
	return ALL.filter(func(spec: Dictionary) -> bool:
		return range(spec.types.size()).all(func(i: int) -> bool: return Library.is_ported(spec.types[i]) or not _is_wired(spec, i)))


## Builds an example on an empty bench and returns its equipment, in the order of "types".
static func build(rig: Rig, spec: Dictionary) -> Array:
	var bounds := Placement.bounds()
	var stand := rig.add_device(spec.furniture, Vector2.ZERO)
	var gear := []
	for type: String in spec.types:
		gear.append(rig.add_device(type, Vector2.ZERO) if Library.is_ported(type) else null)
	var on_floor: Array = spec.get("floor", [])
	var left: float = bounds.position.x + 48.0 + (gear[on_floor[0]].size.x + 64.0 if not on_floor.is_empty() else 0.0)
	var place := func(device: Device, at: Vector2) -> void:
		device.position = Placement.snap_to_grid(device, at)
		rig.device_changed.emit(device)
	place.call(stand, Vector2(left, bounds.end.y - stand.size.y))
	var last := stand
	var cursor := stand.position.x + 32.0
	for i in gear.size():
		var device: Device = gear[i]
		if device == null or i in on_floor:
			continue
		var gap := Library.FOOT_HEIGHT if Placement.has_feet(device) else 0.0
		if spec.has("shelves"):
			var surface: float = Library.catalog.furniture[spec.furniture].surfaces[spec.shelves[i]]
			device.position = Vector2(stand.position.x + (stand.size.x - device.size.x) / 2.0, stand.position.y + surface - gap - device.size.y)
			rig.device_changed.emit(device)
			continue
		if cursor + device.size.x > last.position.x + last.size.x - 32.0: # The table is full: put another beside it.
			var beside := last.position.x + last.size.x + 64.0
			last = rig.add_device("furnitureTable", Vector2.ZERO)
			place.call(last, Vector2(beside, bounds.end.y - last.size.y))
			cursor = last.position.x + 32.0
		device.position = Vector2(cursor, last.position.y - device.size.y - gap)
		rig.device_changed.emit(device)
		cursor += device.size.x + 40.0
	if not on_floor.is_empty():
		place.call(gear[on_floor[0]], Vector2(stand.position.x - gear[on_floor[0]].size.x - 48.0, bounds.end.y - gear[on_floor[0]].size.y))
		place.call(gear[on_floor[1]], Vector2(last.position.x + last.size.x + 48.0, bounds.end.y - gear[on_floor[1]].size.y))
	for link: Array in spec.links:
		rig.connect_ports(gear[link[0]].port(link[1]), gear[link[2]].port(link[3]))
	return gear
