class_name RecordFace
extends Node2D
## A record seen from above, with the cover of the album on its label.

const DISC := preload("res://src/view/record.gdshader")

static var _white := _make_white()

var side := 0.0: ## Width of the record; its centre is the origin.
	set(value):
		side = value
		queue_redraw()
var turn := 0.0:
	set(value):
		turn = value
		material.set_shader_parameter("turn", value)


static func _make_white() -> Texture2D:
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _init(new_side: float) -> void:
	material = ShaderMaterial.new()
	material.shader = DISC
	side = new_side


func set_art(texture: Texture2D) -> void:
	material.set_shader_parameter("has_art", texture != null)
	material.set_shader_parameter("art", texture)


func _draw() -> void:
	draw_texture_rect(_white, Rect2(-side / 2.0, -side / 2.0, side, side), false)
