class_name Icons
extends RefCounted
## Line icons drawn from SVG paths and tinted by the theme.

const PATHS := {
	"undo": '<path d="M9 7 4 12l5 5M4 12h10a6 6 0 0 1 0 12" transform="translate(0 -3)"/>',
	"redo": '<path d="m15 7 5 5-5 5m5-5H10a6 6 0 0 0 0 12" transform="translate(0 -3)"/>',
	"fit": '<path d="M4 9V4h5m6 0h5v5m0 6v5h-5m-6 0H4v-5"/>',
	"minus": '<path d="M5 12h14"/>',
	"plus": '<path d="M5 12h14M12 5v14"/>',
	"info": '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8v.2"/>',
	"eye": '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6Z"/><circle cx="12" cy="12" r="2.8"/>',
	"eye_off": '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6Z"/><path d="M4 20 20 4"/>',
	"save": '<path d="M12 3v12m-4-4 4 4 4-4M4 16v4h16v-4"/>',
	"open": '<path d="M3 19V6h6l2 2h9v3M3 19l3-8h16l-3 8Z"/>',
	"new": '<path d="M6 3h8l4 4v14H6zM14 3v4h4M12 11v6m-3-3h6"/>',
	"settings": '<path d="M4 7h9m4 0h3M4 17h3m4 0h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
	"search": '<circle cx="10.5" cy="10.5" r="6"/><path d="m15 15 5 5"/>',
	"star": '<path d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1 5.9-5.2-2.8-5.2 2.8 1-5.9-4.3-4.1 5.9-.8Z"/>',
	"star_on": '<path fill="white" d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1 5.9-5.2-2.8-5.2 2.8 1-5.9-4.3-4.1 5.9-.8Z"/>',
	"grid": '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/>',
	"close": '<path d="m6 6 12 12M18 6 6 18"/>',
	"trash": '<path d="M4 7h16M9 7V5h6v2M6.5 9l1 11h9l1-11"/>',
	"play": '<path fill="white" d="M7 4v16l13-8Z"/>',
	"pause": '<path fill="white" d="M6 4h4v16H6zm8 0h4v16h-4z"/>',
	"back": '<path d="M5 8V4m0 4h4M5.4 8a8 8 0 1 1-1 8"/>',
	"forward": '<path d="M19 8V4m0 4h-4M18.6 8a8 8 0 1 0 1 8"/>',
	"repeat": '<path d="M4 9V7a3 3 0 0 1 3-3h11l-2.5-2.5M18 4l-2.5 2.5M20 15v2a3 3 0 0 1-3 3H6l2.5 2.5M6 20l-2.5-2.5"/>',
	"mark": '<path stroke-width="2" d="M3 12v0m4-4v8m5-12v16m5-12v8m4-4v0"/>',
}

static var _cache := {}


static func get_icon(name: String, size := 20) -> Texture2D:
	return svg('<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="white" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">' + PATHS[name] + "</svg>", size, 24.0)


## Catalogue illustration, white so that it can be tinted.
static func catalog(source: String, width: int) -> Texture2D:
	var header := 'xmlns="http://www.w3.org/2000/svg" width="56" height="46" viewBox='
	return svg(source.replace("viewBox=", header).replace("currentColor", "white"), width, 56.0)


static func svg(source: String, width: int, natural: float) -> Texture2D:
	var key := "%d:%d" % [width, source.hash()]
	if key not in _cache:
		var image := Image.new()
		var density := maxf(2.0, DisplayServer.screen_get_max_scale())
		image.load_svg_from_string(source, width / natural * density)
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(Vector2i(width, roundi(float(image.get_height()) * width / image.get_width())))
		_cache[key] = texture
	return _cache[key]


static func disc(fill: Color, size: int) -> Texture2D:
	return svg('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" fill="#%s"/></svg>' % fill.to_html(false), size, 16.0)
