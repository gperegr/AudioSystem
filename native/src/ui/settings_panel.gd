class_name SettingsPanel
extends PanelContainer
## Room, weather, light and listening settings.

signal scene_changed(key: String, value: Variant) ## Saved with the project.
signal preference_changed(key: String, value: Variant) ## Saved on this computer.


func _init(project: ProjectFile, preferences: Preferences) -> void:
	add_theme_stylebox_override("panel", Look.raised(Look.color("panel", 0.98), 16, Look.color("border", 0.45), Vector2(16, 14)))
	custom_minimum_size = Vector2(620, 0)
	var columns := Kit.row(24)
	add_child(columns)
	var left := Kit.column(13)
	var right := Kit.column(13)
	for side: Control in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.custom_minimum_size.x = 282
		columns.add_child(side)
	var ui := project.ui
	var values := preferences.values
	var scene := func(key: String) -> Callable: return func(value: Variant) -> void: scene_changed.emit(key, value)
	var store := func(key: String) -> Callable: return func(value: Variant) -> void: preference_changed.emit(key, value)
	var get_ui := func(key: String) -> Callable: return func() -> Variant: return ui[key]
	var get_value := func(key: String) -> Callable: return func() -> Variant: return values[key]
	var group := func(side: Control, title: String, content: Control) -> void:
		var box := Kit.column(6)
		if title != "":
			box.add_child(Look.text(title, 12, "muted", Look.SEMIBOLD))
		box.add_child(content)
		side.add_child(box)
	group.call(left, "Ambiente", Kit.choices([["loftIllustrated", "Loft"], ["studioIllustrated", "Estúdio"], ["listeningIllustrated", "Audição"]], 3, get_ui.call("canvasBackdrop"), scene.call("canvasBackdrop")))
	group.call(left, "Hora do dia", Kit.choices([["dawn", "Manhã"], ["dusk", "Tarde"], ["night", "Noite"]], 3, get_ui.call("canvasTime"), scene.call("canvasTime")))
	group.call(left, "Chuva", Kit.toggle("CHUVA NA JANELA", get_value.call("rain"), store.call("rain")))
	group.call(left, "", Kit.choices([[0.2, "Leve"], [0.5, "Média"], [1.0, "Forte"]], 3, get_value.call("rain_level"), store.call("rain_level")))
	group.call(left, "", Kit.toggle("SOM DA CHUVA", get_value.call("rain_sound"), store.call("rain_sound")))
	group.call(left, "Poeira na luz", Kit.choices([[0.0, "Sem"], [0.25, "Leve"], [0.5, "Média"], [1.0, "Densa"]], 4, get_value.call("dust"), store.call("dust")))
	group.call(left, "Profundidade e luz", Kit.toggle("PARALAXE", get_value.call("parallax"), store.call("parallax")))
	group.call(left, "", Kit.toggle("ILUMINAÇÃO E SOMBRAS", get_value.call("lighting"), store.call("lighting")))
	group.call(right, "Grade", Kit.choices([["dots", "Pontos"], ["lines", "Linhas"], ["hidden", "Oculta"]], 3, get_ui.call("canvasGrid"), scene.call("canvasGrid")))
	var decibels := func(value: float) -> String: return Readout.value("bass", value)
	right.add_child(Kit.slider("Nível de escuta", 0.5, 1.2, 0.01, get_value.call("output_level"), store.call("output_level"), func(value: float) -> String: return "%d%%" % roundi(value * 100.0)))
	right.add_child(Kit.slider("Graves da escuta", -6.0, 6.0, 0.5, get_value.call("bass"), store.call("bass"), decibels))
	right.add_child(Kit.slider("Agudos da escuta", -6.0, 6.0, 0.5, get_value.call("treble"), store.call("treble"), decibels))
	group.call(right, "Acústica da sala", Kit.choices([["near", "Próxima"], ["small", "Pequena"], ["large", "Ampla"]], 3, get_value.call("room"), store.call("room")))
	right.add_child(Kit.slider("Intensidade da sala", 0.0, 10.0, 1.0, get_value.call("room_intensity"), store.call("room_intensity"), func(value: float) -> String: return "%d/10" % roundi(value)))
