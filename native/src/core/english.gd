class_name English
extends Translation
## English texts of the interface. Portuguese is the language of the source: every text shown is translated from it
## when it appears, by the dictionary and the patterns that tools/native/export-english.cjs takes from the browser edition.

const REMEMBERED := 3000

static var _shared: English

var _texts := {}
var _patterns: Array = [] ## [RegEx, English text with $1 for a value and {1} for a value to translate]
var _known := {} ## Portuguese -> English, or the same text when there is no rule.
var _sentence := RegEx.create_from_string("(?<=[.!?]) (?=\\S)")
var _label := RegEx.create_from_string("(?s)^([^:]{1,40}): (.+)$")
var _place := RegEx.create_from_string("\\{(\\d)\\}|\\$(\\d)")
var _spaces := RegEx.create_from_string("\\s+")


## Changes the language of everything on screen: "pt" or "en".
static func use(language: String) -> void:
	if language == "en":
		if _shared == null:
			_shared = English.new()
		TranslationServer.add_translation(_shared)
		TranslationServer.set_locale("en")
	else:
		if _shared:
			TranslationServer.remove_translation(_shared)
		TranslationServer.set_locale("pt_BR")


## For texts that are drawn instead of put in a control.
static func of(text: String) -> String:
	return str(TranslationServer.translate(text)) if text != "" else ""


func _init() -> void:
	locale = "en"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/english.json"))
	for text: String in data.texts:
		_texts[_normal(text)] = data.texts[text]
	for pattern: Array in data.patterns:
		_patterns.append([RegEx.create_from_string(pattern[0]), pattern[1]])


func _get_message(source: StringName, _context: StringName) -> StringName:
	var text := str(source)
	if not _known.has(text):
		if _known.size() > REMEMBERED:
			_known.clear()
		_known[text] = _translate(text)
	return _known[text]


func _normal(text: String) -> String:
	return _spaces.sub(text.strip_edges(), " ", true).to_lower()


func _translate(text: String) -> String:
	var core := text.strip_edges()
	var found := resolve(core) if core != "" else ""
	return text if found == "" else text.replace(core, found)


## English for a trimmed text, or an empty one when no rule covers it.
func resolve(core: String) -> String:
	var found: Variant = _texts.get(_normal(core))
	if found is String:
		return found
	for pattern: Array in _patterns:
		var match_of: RegExMatch = pattern[0].search(core)
		if match_of:
			return _fill(pattern[1], match_of)
	if "\n" in core:
		return "\n".join(Array(core.split("\n")).map(_translate))
	return _in_pieces(core)


func _fill(template: String, values: RegExMatch) -> String:
	var result := ""
	var from := 0
	for place in _place.search_all(template):
		result += template.substr(from, place.get_start() - from)
		result += _translate(values.get_string(int(place.get_string(1)))) if place.get_string(1) else values.get_string(int(place.get_string(2)))
		from = place.get_end()
	return result + template.substr(from)


## "Entrada · RCA · livre" and texts of several sentences are translated piece by piece.
func _in_pieces(core: String) -> String:
	if " · " in core:
		var result := _join(core.split(" · "), " · ")
		if result:
			return result
	if ", " in core and core.length() < 60:
		var listed := _join(core.split(", "), ", ")
		if listed:
			return listed
	var cuts := _sentence.search_all(core)
	if cuts:
		var parts := PackedStringArray()
		var from := 0
		for cut in cuts:
			parts.append(core.substr(from, cut.get_start() - from))
			from = cut.get_end()
		parts.append(core.substr(from))
		var result := _join(parts, " ")
		if result:
			return result
	var label := _label.search(core)
	return _join([label.get_string(1), label.get_string(2)], ": ") if label else ""


func _join(parts: Array, with: String) -> String:
	var known := true
	var changed := false
	var result := PackedStringArray()
	for part: String in parts:
		var text := resolve(part)
		if text == "" and part and part[-1] in ".:":
			text = resolve(part.left(-1))
			text += part[-1] if text else ""
		known = known and text != ""
		changed = changed or (text != "" and text != part)
		result.append(text if text else part)
	return with.join(result) if known or changed else ""
