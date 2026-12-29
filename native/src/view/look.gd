class_name Look
extends RefCounted
## Colours, type and shared shapes. Palettes follow the room and time of day, as in the browser edition.

const MEDIUM := preload("res://assets/fonts/Inter-Medium.otf")
const SEMIBOLD := preload("res://assets/fonts/Inter-SemiBold.otf")
const BOLD := preload("res://assets/fonts/Inter-Bold.otf")
const MONO := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const ROOMS := {"studioIllustrated": "studio", "listeningIllustrated": "listening", "loftIllustrated": "loft"}
## Plain backgrounds: colour of the bench and of its grid.
const PLAIN := {"light": [Color("f5f5f7"), Color("c3cad0")], "graphite": [Color("24272b"), Color("42464d")], "midnight": [Color("141e2e"), Color("30415b")], "sepia": [Color("e4dac5"), Color("b9ac94")]}

static var palette := {}


## "theme" is "scene" or one of the plain backgrounds.
static func apply_room(backdrop: String, time: String, theme_name := "scene") -> void:
	var name: String = theme_name if PLAIN.has(theme_name) else ROOMS.get(backdrop, "loft") + "-" + (time if time in ["dawn", "dusk", "night"] else "dusk")
	var source: Dictionary = Library.catalog.palettes[name]
	for key: String in source:
		palette[key] = Color(source[key])


static func color(key: String, alpha := 1.0) -> Color:
	return Color(palette[key], alpha)


## A light colour of the meters, darkened where the interface is light.
static func signal_ink(base: String) -> Color:
	var ink := Color(base)
	return ink.darkened(0.45) if palette.panel.get_luminance() > 0.5 else ink


## How dark shadows of panels are: light interfaces need much less.
static func depth() -> float:
	return 0.35 if palette.side.get_luminance() > 0.5 else 1.0


static func box(fill: Color, radius := 8.0, border := Color.TRANSPARENT, margin := Vector2.ZERO) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(int(radius))
	style.corner_detail = 10
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(1)
	style.content_margin_left = margin.x
	style.content_margin_right = margin.x
	style.content_margin_top = margin.y
	style.content_margin_bottom = margin.y
	return style


static func raised(fill: Color, radius: float, border: Color, margin := Vector2.ZERO) -> StyleBoxFlat:
	var style := box(fill, radius, border, margin)
	style.shadow_color = Color(0, 0, 0, 0.34 * depth())
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 5)
	return style


static func text(content: String, size := 13, key := "text", font: Font = MEDIUM, wrap := false) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color(key))
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Control theme for the current palette.
static func theme() -> Theme:
	var result := Theme.new()
	result.default_font = MEDIUM
	result.default_font_size = 13
	var focus := box(Color.TRANSPARENT, 8, color("accent"))
	focus.set_border_width_all(2)
	for kind in ["Button", "OptionButton", "LineEdit", "CheckBox"]:
		result.set_stylebox("focus", kind, focus)
		for state in ["font_color", "font_focus_color"]:
			result.set_color(state, kind, color("text"))
		for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			result.set_color(state, kind, color("text"))
		result.set_color("font_disabled_color", kind, color("muted", 0.5))
	var margin := Vector2(12, 8)
	for kind in ["Button", "OptionButton"]:
		result.set_stylebox("normal", kind, box(color("control"), 8, color("border", 0.45), margin))
		result.set_stylebox("hover", kind, box(color("hover"), 8, color("border", 0.8), margin))
		result.set_stylebox("pressed", kind, box(color("active"), 8, color("accent", 0.8), margin))
		result.set_stylebox("hover_pressed", kind, box(color("active").lightened(0.06), 8, color("accent"), margin))
		result.set_stylebox("disabled", kind, box(color("control", 0.5), 8, color("border", 0.2), margin))
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			result.set_color(state, kind, color("text"))
		result.set_color("icon_disabled_color", kind, color("muted", 0.4))
	result.set_stylebox("normal", "LineEdit", box(color("side"), 8, color("border", 0.55), Vector2(10, 7)))
	result.set_color("font_placeholder_color", "LineEdit", color("muted", 0.8))
	result.set_color("caret_color", "LineEdit", color("accent"))
	result.set_stylebox("normal", "CheckBox", StyleBoxEmpty.new())
	result.set_stylebox("panel", "PopupMenu", raised(color("panel"), 8, color("border", 0.6), Vector2(6, 6)))
	result.set_stylebox("hover", "PopupMenu", box(color("hover"), 6))
	result.set_color("font_color", "PopupMenu", color("text"))
	result.set_color("font_hover_color", "PopupMenu", color("text"))
	result.set_constant("v_separation", "PopupMenu", 8)
	result.set_stylebox("panel", "TooltipPanel", raised(color("top"), 7, color("border", 0.6), Vector2(10, 7)))
	result.set_color("font_color", "TooltipLabel", color("text"))
	result.set_font_size("font_size", "TooltipLabel", 12)
	var track := box(color("border", 0.5), 2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var filled := box(color("accent"), 2)
	filled.content_margin_top = 2
	filled.content_margin_bottom = 2
	result.set_stylebox("slider", "HSlider", track)
	result.set_stylebox("grabber_area", "HSlider", filled)
	result.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var grabber := Icons.disc(color("accent"), 16)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		result.set_icon(state, "HSlider", grabber)
	for kind in ["VScrollBar", "HScrollBar"]:
		result.set_stylebox("scroll", kind, box(Color.TRANSPARENT, 3, Color.TRANSPARENT, Vector2(3, 3)))
		result.set_stylebox("grabber", kind, box(color("border", 0.5), 3))
		result.set_stylebox("grabber_highlight", kind, box(color("border", 0.8), 3))
		result.set_stylebox("grabber_pressed", kind, box(color("accent", 0.8), 3))
	return result
