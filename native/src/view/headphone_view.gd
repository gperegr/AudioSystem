class_name HeadphoneView
extends Node2D
## Headphones on their stand, modelled by headphones.gdshader.

const SOLIDS := preload("res://src/view/headphones.gdshader")
enum {LEATHER, WOOD, STEEL, CARBON, PLASTIC}
const PADDED := 0
const RODS := 1
const SUSPENDED := 2
const ARCH := 3
## Band, its skin, skin of the shells, open slots, colours of band, strap, pads and shells.
const STYLES := {
	"headphone": [PADDED, LEATHER, PLASTIC, false, Color("171c1f"), Color("262d30"), Color("2a3134"), Color("454f52")],
	"hpStudio": [RODS, STEEL, PLASTIC, false, Color("9aa6ac"), Color("2c3437"), Color("343d40"), Color("31506a")],
	"hpClassic": [PADDED, LEATHER, WOOD, false, Color("2c1c14"), Color("4a2d1e"), Color("4a3225"), Color("bd8645")],
	"hpMonitor": [PADDED, LEATHER, PLASTIC, false, Color("14181a"), Color("22282a"), Color("24292b"), Color("2b2f30")],
	"hpMax": [RODS, STEEL, STEEL, false, Color("a9b9be"), Color("92aa9f"), Color("a5b5ab"), Color("d3dadd")],
	"hpKubaDisco2": [ARCH, WOOD, PLASTIC, false, Color("cf8a4b"), Color("262d29"), Color("2d332f"), Color("3b4440")],
	"hpOpenRing": [PADDED, LEATHER, STEEL, true, Color("161d22"), Color("2a3a46"), Color("2d3b46"), Color("7f97a6")],
	"hpOpenDome": [SUSPENDED, CARBON, PLASTIC, true, Color("2b3236"), Color("272b34"), Color("383a47"), Color("545868")],
	"hpPlanar": [PADDED, LEATHER, STEEL, true, Color("14191b"), Color("22292c"), Color("2f3739"), Color("98a4aa")],
}
const REACH := 34.0


static func models(type: String) -> bool:
	return STYLES.has(type)


func _init(device: Device) -> void:
	material = ShaderMaterial.new()
	material.shader = SOLIDS
	var style: Array = STYLES[device.type]
	for i in 4:
		material.set_shader_parameter(["band_form", "band_skin", "shell_skin", "vented"][i], style[i])
		material.set_shader_parameter(["band_color", "strap_color", "pad_color", "shell_color"][i], style[4 + i])
	material.set_shader_parameter("wired", device.type != "hpMax")
	draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, device.size).grow(REACH), Color.WHITE))


func cast_shadow(direction: Vector2) -> void:
	material.set_shader_parameter("cast", direction)
