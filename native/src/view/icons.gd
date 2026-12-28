class_name Icons
extends RefCounted
## Line icons drawn from SVG paths and tinted by the theme.

const PATHS := {
	"undo": '<path d="M9 14 4 9l5-5M4 9h9a7 7 0 0 1 0 14h-2" transform="translate(0 -1.5)"/>',
	"redo": '<path d="m15 14 5-5-5-5m5 5h-9a7 7 0 0 0 0 14h2" transform="translate(0 -1.5)"/>',
	"fit": '<path d="M8 3H3v5m13-5h5v5M3 16v5h5m13-5v5h-5M8 8h8v8H8z"/>',
	"minus": '<path d="M5 12h14"/>',
	"plus": '<path d="M5 12h14M12 5v14"/>',
	"info": '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8v.2"/>',
	"eye": '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6Z"/><circle cx="12" cy="12" r="2.8"/>',
	"eye_off": '<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6Z"/><path d="M4 20 20 4"/>',
	"save": '<path d="M12 3v12m-4-4 4 4 4-4M4 17v3h16v-3"/>',
	"open": '<path d="M3 6h7l2 2h9v11H3zM12 16V10m-3 3 3-3 3 3"/>',
	"new": '<path d="M6 3h8l4 4v14H6zM14 3v4h4M12 11v6m-3-3h6"/>',
	"settings": '<path d="M9 4.9 10 2.5h4l1 2.4 1.3.8 2.6-.4 2 3.4-1.6 2.1v2.4l1.6 2.1-2 3.4-2.6-.4-1.3.8-1 2.4h-4l-1-2.4-1.3-.8-2.6.4-2-3.4 1.6-2.1v-2.4L3.1 8.7l2-3.4 2.6.4Z"/><circle cx="12" cy="12" r="3.2"/>',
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
	"power": '<path fill="white" d="M14 2 5 14h6l-1 8 9-12h-6Z"/>',
	"shuffle": '<path d="M3 6h3c5 0 7 12 12 12h3m-4-4 4 4-4 4M3 18h3c2.5 0 4-2.5 5.4-5m3-2C16 8.5 17.5 6 20 6h1m-4-4 4 4-4 4"/>',
	"repeat": '<path d="M4 9V7a3 3 0 0 1 3-3h11l-2.5-2.5M18 4l-2.5 2.5M20 15v2a3 3 0 0 1-3 3H6l2.5 2.5M6 20l-2.5-2.5"/>',
	"mark": '<g transform="scale(.5)"><path d="M7 39 20.55 9.65c1.35-2.93 5.51-2.93 6.87 0L41 39" stroke-width="5.5"/><path d="M12 29h5.25c3.15 0 3.15-7.5 6.3-7.5s3.15 11 6.3 11H38" stroke-width="4.2"/></g>',
	"zoom_out": '<circle cx="10.8" cy="10.8" r="6.8"/><path d="m16 16 5 5M7.5 10.8h6.6"/>',
	"zoom_in": '<circle cx="10.8" cy="10.8" r="6.8"/><path d="m16 16 5 5M7.5 10.8h6.6m-3.3-3.3v6.6"/>',
	"folder": '<path d="M3 7h6l2 3h10l-2 10H3ZM3 7V4h7l2 3h7v3"/>',
	"arrow": '<path d="M4 12h16m-6-6 6 6-6 6"/>',
	"arrow_back": '<path d="M20 12H4m6-6-6 6 6 6"/>',
	"chevron": '<path d="m6 9 6 6 6-6"/>',
	"chevron_up": '<path d="m6 15 6-6 6 6"/>',
	"check": '<path d="m5 12 5 5L20 6"/>',
	"scene": '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="M2 15h20M7 15V9h4v6m3 0v-4h4v4"/>',
	"dots": '<circle cx="5" cy="5" r="1"/><circle cx="12" cy="5" r="1"/><circle cx="19" cy="5" r="1"/><circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/><circle cx="5" cy="19" r="1"/><circle cx="12" cy="19" r="1"/><circle cx="19" cy="19" r="1"/>',
	"lines": '<path d="M3 8h18M3 16h18M8 3v18m8-18v18"/>',
	"hidden": '<rect x="3" y="3" width="18" height="18" rx="3"/><path d="M5 19 19 5"/>',
	"studioIllustrated": '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M6 10h12M8 15h8m-4-5v5"/>',
	"listeningIllustrated": '<path d="M3 4h18v16H3zM9 4v16M3 16h18"/><path d="M5 10h2"/>',
	"loftIllustrated": '<path d="M2 20V5h20v15H2ZM8 5v15m8-15v15M2 11h20"/>',
	"dawn": '<path d="M3 18h18M6 14a6 6 0 0 1 12 0M12 2v3M4 7l2 2m14-2-2 2"/>',
	"dusk": '<path d="M3 18h18M7 16a5 5 0 0 1 10 0M12 4v3M5 10l2 2m12-2-2 2"/>',
	"night": '<path d="M20 15.5A8 8 0 0 1 8.5 4a8 8 0 1 0 11.5 11.5ZM17 3v3m-1.5-1.5h3"/>',
	"visual": '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8" cy="9" r="1.5"/><path d="m4 17 5-5 3 3 3-4 5 6"/>',
	"globe": '<circle cx="12" cy="12" r="8.5"/><ellipse cx="12" cy="12" rx="3.8" ry="8.5"/><path d="M4 9h16M4 15h16"/>',
	"volume": '<path d="M4 10h4l5-4v12l-5-4H4zM16 8c2 2 2 6 0 8m3-11c4 4 4 10 0 14"/>',
	"volume_low": '<path d="M4 10h4l5-4v12l-5-4H4zM16 10c1 1 1 3 0 4"/>',
	"detail": '<path d="M3 12h4m3-4v8m4-11v14m4-8v2m3-1h1"/>',
	"stereo": '<path d="M4 7h6v10H4zM14 7h6v10h-6zM7 4v3m10-3v3M7 17v3m10-3v3"/>',
	"bass_wave": '<path d="M3 14c2-7 4-7 6 0s4 7 6 0 4-7 6 0"/>',
	"treble_wave": '<path d="M3 14c2-3 4-3 6 0s4 3 6 0 4-3 6 0"/>',
	"stop": '<path d="M7 7h10v10H7z"/>',
	"touch": '<path d="M8 12V5a2 2 0 0 1 4 0v5m0-3a2 2 0 0 1 4 0v4m0-2a2 2 0 0 1 4 0v6c0 4-3 6-7 6h-2c-3 0-5-2-6-5l-2-4a2 2 0 0 1 3-2l2 2"/>',
	"sound": '<path d="M4 13v-2a8 8 0 0 1 16 0v2M4 13h3v7H5a2 2 0 0 1-2-2v-3a2 2 0 0 1 1-2Zm16 0h-3v7h2a2 2 0 0 0 2-2v-3a2 2 0 0 0-1-2Z"/>',
	"near": '<path d="M4 13V11a8 8 0 0 1 16 0v2"/><rect x="3" y="12" width="4" height="7" rx="1.5"/><rect x="17" y="12" width="4" height="7" rx="1.5"/><path d="M7 19c1 2 3 2 5 2h2"/>',
	"small": '<path d="M4 20V5h16v15M4 20h16M8 9v7m8-7v7M10 12h4"/><circle cx="12" cy="12" r="1"/>',
	"large": '<path d="M2 20V4h20v16H2ZM7 8v9m10-9v9M10 11h4m-4 4h4M5 4l2 4m12-4-2 4"/>',
	"dust": '<path d="M12 2l1.4 4.6L18 8l-4.6 1.4L12 14l-1.4-4.6L6 8l4.6-1.4L12 2ZM5 15l.7 2.3L8 18l-2.3.7L5 21l-.7-2.3L2 18l2.3-.7L5 15Zm13-4 .8 2.2L21 14l-2.2.8L18 17l-.8-2.2L15 14l2.2-.8L18 11Z"/>',
	"dust_off": '<path d="M12 2l1.4 4.6L18 8l-4.6 1.4L12 14l-1.4-4.6L6 8l4.6-1.4L12 2ZM5 15l.7 2.3L8 18l-2.3.7L5 21l-.7-2.3L2 18l2.3-.7L5 15Zm13-4 .8 2.2L21 14l-2.2.8L18 17l-.8-2.2L15 14l2.2-.8L18 11Z"/><path d="M4 21 21 3"/>',
	"few": '<path d="M12 7v10M7 12h10"/>',
	"rain": '<path d="M5 16a4 4 0 0 1-.5-8 6 6 0 0 1 11.5-2 4.5 4.5 0 0 1 1 9h-1"/><path d="m8 16-2 4m7-4-2 4m7-4-2 4"/>',
	"rain_off": '<path d="M5 16a4 4 0 0 1-.5-8 6 6 0 0 1 11.5-2 4.5 4.5 0 0 1 1 9h-1"/><path d="m8 16-2 4m7-4-2 4m7-4-2 4M4 21 21 3"/>',
	"drizzle": '<path d="M5 16a4 4 0 0 1-.5-8 6 6 0 0 1 11.5-2 4.5 4.5 0 0 1 1 9h-1"/><path d="m12 17-1 3"/>',
	"storm": '<path d="M5 16a4 4 0 0 1-.5-8 6 6 0 0 1 11.5-2 4.5 4.5 0 0 1 1 9h-1"/><path d="m6 16-2 5m7-5-2 5m7-5-2 5m7-5-2 5"/>',
	"speaker": '<path d="M4 9h4l5-4v14l-5-4H4Z M17 8a6 6 0 0 1 0 8"/>',
	"speaker_off": '<path d="M4 9h4l5-4v14l-5-4H4Z M17 8a6 6 0 0 1 0 8M3 3l18 18"/>',
	"history": '<path d="M3 5v14h18M6 14l3-5 3 4 3-7 3 5 2-2"/>',
	"layers": '<path d="m12 3 9 5-9 5-9-5ZM4 12.5l8 4.5 8-4.5M4 16.5l8 4.5 8-4.5"/>',
	"lamp": '<path d="M8 3h8l4 9H4ZM12 12v8m-4 0h8M7 15l-1 2m11-2 1 2"/>',
	"equipment": '<rect x="3" y="5" width="18" height="14" rx="2"/><circle cx="8" cy="12" r="2"/><path d="M13 10h5m-5 4h5"/>',
	"cable": '<path d="M6 3v5M3 8h6v3a3 3 0 0 1-6 0V8m3 6v3a4 4 0 0 0 8 0v-4m-2-3h4v3h-4z"/>',
	"record": '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="3"/>',
	"usb": '<path d="M12 3v17m-3-14 3-3 3 3m-3 9 6-5V6m-6 11-6-5V9"/><circle cx="6" cy="8" r="1"/>',
	"file": '<path d="M14 2H5v20h14V7ZM14 2v5h5M9 17v-6l5-1v6"/>',
	"cabinet": '<rect x="5" y="2" width="14" height="20" rx="2"/><circle cx="12" cy="15" r="4"/><circle cx="12" cy="6" r="1"/>',
	"phones": '<path d="M4 14v-3a8 8 0 0 1 16 0v3M4 12h4v8H6a2 2 0 0 1-2-2Zm16 0h-4v8h2a2 2 0 0 0 2-2Z"/>',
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


static func disc(fill: Color, size: int, ringed := false) -> Texture2D:
	return svg('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><circle cx="8" cy="8" r="%s" fill="#%s" stroke="white" stroke-opacity="0.35" stroke-width="%s"/></svg>' % [6.6 if ringed else 7.0, fill.to_html(false), 0.8 if ringed else 0.0], size, 16.0)
