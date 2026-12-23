extends CanvasLayer
## Actualizador del port (como el de Hytale Survivor): en el menú lee manifest.json de la rama builds y, si hay
## versión nueva, baja la capa (un pck con todo lo que cambió desde la app base), la guarda en user://capas y
## reinicia. El motor del port monta esa capa encima de todo al arrancar (port/capa/ruta).
## manifest.json: {latest, app_min, app_url{android,windows}, notes, layers{ver:{android|windows:{file,size,md5}}}}

const URL_BASE := "https://raw.githubusercontent.com/moportor6-art/Pathogenic-Survivor/builds/"
const CAPA := "user://capas/capa.pck"
const INFO := "user://capas/capa.json"

var _http: HTTPRequest
var _panel: PanelContainer
var _texto: Label
var _botones: HBoxContainer
var _manifiesto := {}
var _revisado := false
var _boton: Button          # «Actualizar», flotante: solo si no está la lista de enlaces del menú
var _del_menu: Button       # el mismo, dentro del menú del juego


static func version_app() -> String:
	return str(ProjectSettings.get_setting("port/version", "0.0"))


## Versión con la que corre el juego: la de la capa montada si hay, si no la de la app.
static func version_actual() -> String:
	if ProjectSettings.get_setting("port/capa/montada", "") != "" and FileAccess.file_exists(INFO):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INFO))
		if d is Dictionary and d.has("version"):
			return str(d.version)
	return version_app()


static func compara(a: String, b: String) -> int:
	var x := a.split("."); var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var u := int(x[i]) if i < x.size() else 0
		var v := int(y[i]) if i < y.size() else 0
		if u != v:
			return 1 if u > v else -1
	return 0


static func plataforma() -> String:
	return "android" if OS.get_name() == "Android" else "windows"


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 90.0  # sin esto, una red colgada deja «Buscando…» para siempre
	add_child(_http)
	get_tree().scene_changed.connect(_al_cambiar_escena)
	# Una capa más vieja que la app (tras instalar una APK o exe nuevos) taparía lo nuevo: fuera.
	if compara(version_actual(), version_app()) < 0:
		DirAccess.remove_absolute(CAPA)
		DirAccess.remove_absolute(INFO)
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
		return
	_boton = Button.new()
	_boton.text = "Buscar actualización  ·  v" + version_actual()
	_boton.add_theme_font_size_override("font_size", 30)
	_boton.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_boton.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_boton.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_boton.offset_left = -130
	_boton.offset_right = -130  # lejos de la cámara del teléfono
	_boton.offset_top = -24
	_boton.offset_bottom = -24
	_boton.custom_minimum_size = Vector2(0, 72)
	_boton.pressed.connect(revisar.bind(true))
	_boton.visible = false
	add_child(_boton)
	print("Port: versión ", version_actual(), " (app ", version_app(), ")")
	# el menú es la escena de arranque (no emite scene_changed): se mira también al empezar
	await get_tree().process_frame
	await get_tree().process_frame
	_al_cambiar_escena()


func _process(_delta: float) -> void:
	if _boton:
		var e := get_tree().current_scene
		var en_menu := e != null and e.scene_file_path.ends_with("main_menu.tscn")
		if en_menu:
			_arranque_bueno()
			_meter_en_menu(e)
		_boton.visible = en_menu and not (is_instance_valid(_del_menu) and e.is_ancestor_of(_del_menu)) \
				and (_panel == null or not _panel.visible)


## Se llegó al menú: el contador que lleva el motor para quitar capas rotas vuelve a cero.
func _arranque_bueno() -> void:
	if FileAccess.file_exists(CAPA + ".intentos"):
		DirAccess.remove_absolute(CAPA + ".intentos")


## Dentro de la esquina de enlaces del menú original, con el botón y el tema del juego.
func _meter_en_menu(e: Node) -> void:
	if is_instance_valid(_del_menu) and e.is_ancestor_of(_del_menu):
		return
	var enlaces := e.find_child("Links", true, false)
	if enlaces == null or not ResourceLoader.exists("res://scn/ui/p_button.gd"):
		return
	_del_menu = Button.new()
	_del_menu.set_script(load("res://scn/ui/p_button.gd"))
	_del_menu.name = "PortActualizar"
	_del_menu.text = "Actualizar  v" + version_actual()
	_del_menu.custom_minimum_size = Vector2(0, 70)
	_del_menu.pressed.connect(revisar.bind(true))
	enlaces.add_child(_del_menu)
	enlaces.move_child(_del_menu, 0)


func _al_cambiar_escena() -> void:
	var e := get_tree().current_scene
	if not _revisado and e != null and e.scene_file_path.ends_with("main_menu.tscn"):
		_revisado = true
		revisar()


func _url(nombre: String) -> String:
	var base := URL_BASE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actualizador="):  # pruebas: carpeta local con manifest.json y capas
			base = a.substr(15).trim_suffix("/") + "/"
	return base + nombre


## Baja (o lee, si es una carpeta local) un archivo. Devuelve los bytes o vacío.
func _bajar(nombre: String, destino := "") -> PackedByteArray:
	var u := _url(nombre)
	if not u.begins_with("http"):
		var b := FileAccess.get_file_as_bytes(u)
		if destino != "" and b.size():
			FileAccess.open(destino, FileAccess.WRITE).store_buffer(b)
		return b
	_http.download_file = destino
	if _http.request(u + "?t=%d" % Time.get_unix_time_from_system()) != OK:
		return PackedByteArray()
	var r: Array = await _http.request_completed
	_http.download_file = ""
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		print("Port: fallo de red, resultado ", r[0], " código ", r[1])
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(destino) if destino != "" else r[3]


func revisar(a_mano := false) -> void:
	if a_mano:
		_mostrar("Buscando actualización…", [])
	print("Port: buscando actualización en ", _url("manifest.json"))
	var b := await _bajar("manifest.json")
	var m = JSON.parse_string(b.get_string_from_utf8()) if b.size() else null
	if not (m is Dictionary) or not m.has("latest"):
		print("Port: sin conexión con el actualizador")
		if a_mano:
			_mostrar("No se pudo conectar. Revisa tu internet.", [["Cerrar", _cerrar]])
		return
	_manifiesto = m
	var ultima := str(m.latest)
	if compara(ultima, version_actual()) <= 0:
		print("Port: al día (", version_actual(), ")")
		if a_mano:
			_mostrar("Ya tienes la última versión (%s)." % version_actual(), [["Cerrar", _cerrar]])
		return
	if compara(str(m.get("app_min", "0")), version_app()) > 0:
		var url := str(m.get("app_url", {}).get(plataforma(), ""))
		_mostrar("Hay una versión nueva (%s) que necesita la app completa nueva.\n%s" % [ultima, url], [["Cerrar", _cerrar]])
		return
	var capa = m.get("layers", {}).get(ultima, {}).get(plataforma(), {})
	if not (capa is Dictionary) or not capa.has("file"):
		_cerrar()
		return
	_mostrar("Pathogenic Survivor %s\n%s\n\nDescarga: %.1f MB" % [ultima, str(m.get("notes", "")), float(capa.get("size", 0)) / 1048576.0],
		[["Actualizar", actualizar], ["Luego", _cerrar]])


## Baja la capa de la última versión, comprueba su md5, la guarda y reinicia el juego.
func actualizar() -> bool:
	var ultima := str(_manifiesto.latest)
	var capa: Dictionary = _manifiesto.layers[ultima][plataforma()]
	_mostrar("Descargando %s…" % ultima, [])
	DirAccess.make_dir_recursive_absolute("user://capas")
	var tmp := CAPA + ".parte"
	var b := await _bajar(str(capa.file), tmp)
	if b.is_empty() or (capa.has("md5") and FileAccess.get_md5(tmp) != str(capa.md5)):
		DirAccess.remove_absolute(tmp)
		_mostrar("No se pudo descargar la actualización. Prueba más tarde.", [["Cerrar", _cerrar]])
		return false
	DirAccess.rename_absolute(tmp, CAPA)
	var f := FileAccess.open(INFO, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": ultima, "app": version_app()}))
	f.close()
	print("Port: capa ", ultima, " instalada")
	if not "--no-reiniciar" in OS.get_cmdline_user_args():
		_mostrar("Actualizado a %s. Reiniciando…" % ultima, [])
		await get_tree().create_timer(1.0).timeout
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().quit()
	return true


func _mostrar(texto: String, botones: Array) -> void:
	if _panel == null:
		_panel = PanelContainer.new()
		if ResourceLoader.exists("res://scn/ui/pause_theme.tres"):
			_panel.theme = load("res://scn/ui/pause_theme.tres")
		_panel.set_anchors_preset(Control.PRESET_CENTER)
		_panel.custom_minimum_size = Vector2(620, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 18)
		_texto = Label.new()
		_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_texto.custom_minimum_size = Vector2(760, 0)  # sin esto se mide a 0 px y el panel sale de la pantalla
		_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_botones = HBoxContainer.new()
		_botones.alignment = BoxContainer.ALIGNMENT_CENTER
		_botones.add_theme_constant_override("separation", 24)
		v.add_child(_texto); v.add_child(_botones)
		var m := MarginContainer.new()
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 28)
		m.add_child(v); _panel.add_child(m); add_child(_panel)
	_panel.show()
	_texto.text = texto
	for c in _botones.get_children():
		c.queue_free()
	for par in botones:
		var bt := Button.new()
		if ResourceLoader.exists("res://scn/ui/p_button.gd"):
			bt.set_script(load("res://scn/ui/p_button.gd"))
		bt.text = par[0]
		bt.custom_minimum_size = Vector2(200, 64)  # cómodo con el dedo
		bt.pressed.connect(par[1])
		_botones.add_child(bt)
	_centrar()
	_centrar.call_deferred()  # otra vez cuando el texto ya está medido


func _centrar() -> void:
	_panel.reset_size()
	_panel.position = (_panel.get_viewport_rect().size - _panel.size) / 2.0


func _cerrar() -> void:
	if _panel:
		_panel.hide()
