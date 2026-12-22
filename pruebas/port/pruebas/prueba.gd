extends Node
## Pruebas del port. Va como último autoload solo en el pck de pruebas (tools/probar.py).
## Uso: godot --headless --main-pack pathogenic_pruebas.pck -- --prueba=<nombre>
## Imprime "PRUEBA OK <nombre>" o "PRUEBA FALLA <nombre>: motivo" y sale con 0/1.

var _nombre := ""
var _muertes := 0
var _salas := 0
var _shaders := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SignalBus.shaders_loaded.connect(func(): _shaders = true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prueba="):
			_nombre = a.substr(9)
	if _nombre == "":
		return
	get_tree().create_timer(600.0, true, false, true).timeout.connect(func():
		print("PRUEBA FALLA ", _nombre, ": tiempo agotado")
		get_tree().quit(1))
	_correr.call_deferred()


func _correr() -> void:
	var res: String = await call("_p_" + _nombre)
	if res == "":
		print("PRUEBA OK ", _nombre)
		get_tree().quit(0)
	else:
		print("PRUEBA FALLA ", _nombre, ": ", res)
		get_tree().quit(1)


func _esperar(seg: float) -> void:
	await get_tree().create_timer(seg, true, false, true).timeout


## Espera a que el menú termine la carga de shaders y la terminal de la intro (cambiar de escena antes rompe
## su secuencia, igual que en el original).
func _menu_listo() -> void:
	var t := 0.0
	while not _shaders and t < 120.0:
		await _esperar(0.25); t += 0.25
	# y a que la terminal de la intro termine de escribir (tiene la propiedad done)
	while t < 180.0:
		var abierta := false
		for n in get_tree().root.find_children("*", "Control", true, false):
			if n.get_script() and n.get_script().resource_path.ends_with("hacker_terminal_overlay.gd") and not n.done:
				abierta = true
		if not abierta:
			break
		await _esperar(0.5); t += 0.5
	await _esperar(1.0)


## Arranca al menú principal: plataforma local, sustitutos cargados y video del menú en Theora.
func _p_arranque() -> String:
	await _menu_listo()
	if Platform.get_type() != BasePlatform.Type.LOCAL:
		return "la plataforma no es la local"
	var escena := get_tree().current_scene
	if escena == null or not escena.scene_file_path.ends_with("main_menu.tscn"):
		return "no llegó al menú (escena %s)" % (escena.scene_file_path if escena else "nula")
	var vp := escena.get_node_or_null("%VideoPlayback")
	if vp != null and not vp.is_open():
		return "el video del menú no abrió"
	SentrySDK.add_breadcrumb(SentryBreadcrumb.create("prueba"))
	return ""


## Una partida de verdad (Piel) con apuntado automático: entra a las salas, mata y las termina.
func _p_partida() -> String:
	await _menu_listo()
	SignalBus.enemy_died.connect(func(_e): _muertes += 1)
	SignalBus.room_finished_first_time.connect(func(_r): _salas += 1)
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	G.reset()
	G.god_mode = true  # se prueba que el juego corre, no la habilidad del bot
	G.rng_seed = "PRUEBA01"
	G.auto_shoot_enabled = true
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	await _esperar(2.0)
	var lg = G.level_generator
	var hechas := 0
	for sala in lg.rooms:
		if hechas >= 4 or not is_instance_valid(sala) or sala == lg.start_room or sala == lg.boss_room:
			continue
		G.player.teleport(Transform2D(0.0, sala.get_random_point()))
		G.main.reset_camera_pos()
		await _esperar(0.3)
		if sala.has_method("enter"):
			sala.enter()
		Input.action_press(&"shoot")
		var t := 0.0
		var antes := _salas
		while _salas == antes and t < 45.0:
			_apuntar()
			await _esperar(0.25)
			t += 0.25
		hechas += 1
	Input.action_release(&"shoot")
	print("salas terminadas: %d, enemigos muertos: %d" % [_salas, _muertes])
	if _salas < 3:
		return "solo terminó %d salas" % _salas
	if _muertes < 10:
		return "solo mató %d enemigos" % _muertes
	return ""


## Apunta al enemigo vivo más cercano con las acciones de apuntado del juego.
func _apuntar() -> void:
	var p = G.player
	if not is_instance_valid(p):
		return
	var mejor = null
	var d := INF
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Node2D and is_instance_valid(e):
			var dd: float = e.global_position.distance_squared_to(p.global_position)
			if dd < d:
				d = dd; mejor = e
	for a in [&"aim_right", &"aim_left", &"aim_up", &"aim_down"]:
		Input.action_release(a)
	if mejor == null:
		return
	var v: Vector2 = (mejor.global_position - p.global_position).normalized()
	if v.x > 0.3: Input.action_press(&"aim_right", v.x)
	if v.x < -0.3: Input.action_press(&"aim_left", -v.x)
	if v.y > 0.3: Input.action_press(&"aim_down", v.y)
	if v.y < -0.3: Input.action_press(&"aim_up", -v.y)


## Actualizador 1/2: lee el manifiesto de prueba, baja la capa 9.9 y la deja en user://capas (sin reiniciar).
func _p_actualizador_1() -> String:
	DirAccess.remove_absolute(PortActualizador.CAPA)
	DirAccess.remove_absolute(PortActualizador.INFO)
	await _menu_listo()
	var t := 0.0
	while PortActualizador._manifiesto.is_empty() and t < 20.0:
		await _esperar(0.25); t += 0.25
	if str(PortActualizador._manifiesto.get("latest", "")) != "9.9":
		return "no leyó el manifiesto de prueba"
	if not PortActualizador._panel or not PortActualizador._panel.visible:
		return "no ofreció la actualización"
	if not await PortActualizador.actualizar():
		return "falló la descarga de la capa"
	if not FileAccess.file_exists(PortActualizador.CAPA):
		return "no guardó la capa"
	return ""


## Actualizador 2/2: al arrancar de nuevo, el motor monta la capa encima de todo.
func _p_actualizador_2() -> String:
	await _menu_listo()
	var res := ""
	if ProjectSettings.get_setting("port/capa/montada", "") == "":
		res = "el motor no montó la capa"
	elif FileAccess.get_file_as_string("res://port/prueba_capa.txt").strip_edges() != "capa 9.9":
		res = "el archivo de la capa no reemplazó al del port"
	elif PortActualizador.version_actual() != "9.9":
		res = "la versión no es la de la capa (%s)" % PortActualizador.version_actual()
	DirAccess.remove_absolute(PortActualizador.CAPA)
	DirAccess.remove_absolute(PortActualizador.INFO)
	return res
