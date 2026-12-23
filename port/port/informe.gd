extends Control
## Pantalla tras un cierre inesperado: junta el registro de la sesión anterior y deja copiarlo.

const MARCA := "user://arrancando"

var informe := ""


func _ready() -> void:
	informe = _armar()
	var fondo := ColorRect.new()
	fondo.color = Color(0.06, 0.02, 0.05)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 60)
	add_child(margen)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	margen.add_child(v)
	var titulo := Label.new()
	titulo.text = "El juego se cerró solo. Toca «Copiar informe» y pégalo en el chat."
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.add_theme_font_size_override("font_size", 34)
	v.add_child(titulo)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 30)
	v.add_child(botones)
	var copiar := _boton(botones, "Copiar informe")
	copiar.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(informe)
		copiar.text = "Copiado ✓")
	_boton(botones, "Abrir el juego otra vez").pressed.connect(_reintentar)
	var caja := TextEdit.new()
	caja.text = informe
	caja.editable = false
	caja.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	caja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.add_theme_font_size_override("font_size", 18)
	v.add_child(caja)
	print("PORT INFORME")
	print(informe)


func _boton(padre: Control, texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(460, 100)
	b.add_theme_font_size_override("font_size", 32)
	padre.add_child(b)
	return b


func _reintentar() -> void:
	DirAccess.remove_absolute(MARCA)
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func _armar() -> String:
	var m := OS.get_memory_info()
	var t := PackedStringArray([
		"Pathogenic Survivor %s · %s %s · %s" % [ProjectSettings.get_setting("port/version", "?"), OS.get_name(), OS.get_version(), OS.get_model_name()],
		"Video: %s · RAM total %d MB, libre %d MB" % [RenderingServer.get_video_adapter_name(), m.physical / 1048576, m.available / 1048576],
	])
	for r in str(ProjectSettings.get_setting("port/juego/rutas", "")).split(";"):
		var ruta := r.replace("{user}", OS.get_user_data_dir())
		if FileAccess.file_exists(ruta):
			var f := FileAccess.open(ruta, FileAccess.READ)
			if f:
				t.append("pck: %d bytes (%s)" % [f.get_length(), ruta.get_file()])
				break
	t.append_array(_salida_android())
	t.append("--- registro de la sesión anterior ---")
	t.append_array(_registro())
	return "\n".join(t)


## Android guarda por qué murió el proceso (memoria, fallo nativo, etc.).
func _salida_android() -> PackedStringArray:
	var t := PackedStringArray()
	if not Engine.has_singleton("AndroidRuntime"):
		return t
	var actividad = Engine.get_singleton("AndroidRuntime").getActivity()
	var am = actividad.getSystemService("activity")
	var lista = am.getHistoricalProcessExitReasons(actividad.getPackageName(), 0, 3)
	if lista == null:
		return t
	for i in lista.size():
		var s = lista.get(i)
		t.append("Salida %d: motivo %d, estado %d, memoria %d MB, %s" % [i, s.getReason(), s.getStatus(), s.getPss() / 1024, str(s.getDescription())])
	return t


func _registro() -> PackedStringArray:
	var previos := Array(DirAccess.get_files_at("user://logs")).filter(
		func(n: String) -> bool: return n.begins_with("godot") and n != "godot.log")
	if previos.is_empty():
		return PackedStringArray(["(no hay registro)"])
	previos.sort()
	var lineas := Array(FileAccess.get_file_as_string("user://logs/" + previos[-1]).split("\n", false))
	lineas = lineas.filter(func(l: String) -> bool: return not "translation" in l.to_lower())
	var fin := PackedStringArray(lineas.slice(-90))
	var errores := lineas.filter(func(l: String) -> bool: return l.begins_with("ERROR") or l.begins_with("SCRIPT ERROR"))
	if errores.size():
		fin.append("--- últimos errores ---")
		fin.append_array(PackedStringArray(errores.slice(-15)))
	return fin
