extends Control
## Pantalla cuando el motor no encontró el pck del juego. Deja elegirlo (en Android con el selector del
## sistema) y lo copia a user://juego/pathogenic.pck, que es una de las rutas que mira el motor al arrancar.

const DESTINO := "user://juego/pathogenic.pck"
const TROZO := 8 * 1024 * 1024

var _texto: Label
var _boton: Button
var _barra: ProgressBar


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.06, 0.02, 0.05)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.add_theme_constant_override("separation", 28)
	v.custom_minimum_size = Vector2(1100, 0)
	add_child(v)
	_texto = Label.new()
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.add_theme_font_size_override("font_size", 34)
	_texto.text = "Pathogenic Survivor necesita tu copia de Pathogenic.\n\n" + (
		"Copia pathogenic.pck (de la carpeta del juego en Steam) al teléfono y elígelo aquí."
		if OS.get_name() == "Android" else
		"Copia pathogenic.pck (Steam > Pathogenic > Ver archivos locales) junto a este ejecutable, o elígelo aquí.")
	v.add_child(_texto)
	_boton = Button.new()
	_boton.text = "Elegir pathogenic.pck"
	_boton.custom_minimum_size = Vector2(520, 110)
	_boton.add_theme_font_size_override("font_size", 34)
	_boton.pressed.connect(_elegir)
	v.add_child(_boton)
	_boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(900, 40)
	_barra.visible = false
	v.add_child(_barra)
	await get_tree().process_frame
	v.position = (get_viewport_rect().size - v.size) / 2.0
	print("PORT FALTA JUEGO")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--copiar-juego="):  # pruebas: como si se eligiera ese archivo
			copiar(a.substr(15))


func _elegir() -> void:
	DisplayServer.file_dialog_show("Elige pathogenic.pck", "", "pathogenic.pck", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.pck"]), _elegido)


func _elegido(ok: bool, rutas: PackedStringArray, _filtro: int) -> void:
	if ok and rutas.size():
		copiar(rutas[0])


## Copia el pck a user://juego por trozos (son ~1.4 GB), comprueba que sea el del juego y reinicia.
func copiar(origen: String) -> void:
	var f := FileAccess.open(origen, FileAccess.READ)
	if f == null:
		_texto.text = "No se pudo abrir el archivo elegido."
		return
	if f.get_buffer(4).get_string_from_ascii() != "GDPC":
		_texto.text = "Ese archivo no es un pck de Godot. Elige pathogenic.pck."
		return
	f.seek(0)
	DirAccess.make_dir_recursive_absolute(DESTINO.get_base_dir())
	var tmp := DESTINO + ".parte"
	var w := FileAccess.open(tmp, FileAccess.WRITE)
	if w == null:
		_texto.text = "No hay permiso para guardar el juego."
		return
	_boton.disabled = true
	_barra.visible = true
	var total := f.get_length()
	var hecho := 0
	while hecho < total:
		var b := f.get_buffer(mini(TROZO, total - hecho))
		if b.is_empty():
			break
		w.store_buffer(b)
		hecho += b.size()
		_barra.value = 100.0 * hecho / total
		_texto.text = "Copiando el juego… %d / %d MB" % [hecho / 1048576, total / 1048576]
		await get_tree().process_frame
	w.close()
	if hecho < total:
		DirAccess.remove_absolute(tmp)
		_texto.text = "La copia se cortó (¿espacio libre?). Vuelve a intentarlo."
		_boton.disabled = false
		return
	DirAccess.rename_absolute(tmp, DESTINO)
	_texto.text = "Listo. Abriendo el juego…"
	print("PORT JUEGO COPIADO")
	if "--no-reiniciar" in OS.get_cmdline_user_args():
		return
	await get_tree().create_timer(1.0).timeout
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()
