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
	var res = await call("_p_" + _nombre)
	if res == null:
		res = "la prueba se cortó (error de script)"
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


## Modo survivor entero: arena, oleadas, cartas, mutaciones, cofres, objetos, evoluciones, jefes, victoria,
## sin fin y lo que se guarda.
func _p_survivor() -> String:
	await _menu_listo()
	SignalBus.enemy_died.connect(func(_e): _muertes += 1)
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	G.reset()
	G.rng_seed = "PRUEBA01"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	var s = get_tree().root.get_node("PortTactil/PortSurvivor")
	for i in 40:
		if s.en_marcha:
			break
		await _esperar(0.5)
	if not s.en_marcha:
		return "el modo survivor no arrancó"
	if not s.sala.is_point_inside(G.player.center_body.global_position):
		return "el jugador no está en la arena"
	G.player.max_hp = 999  # la prueba no juega a esquivar
	G.player.hp = 999
	var nivel: int = G.player.level
	var genes: int = s.meta.genes()
	var jefes_vistos := {}
	var cartas := 0
	var tipos := ["bomba", "hielo", "botiquin", "furia"]
	var t := 0.0
	var victoria := false
	while t < 300.0 and s.en_marcha:
		await _esperar(1.0)
		t += 1.0
		for n in G.level_generator.get_children():
			if n.is_in_group("boss"):
				jefes_vistos[n.scene_file_path.get_file()] = true
		if get_tree().paused and s.ui._panel.visible and not s.mejoras.abierto:  # mercader o cofre maldito
			var botones: Array = s.ui._caja.get_children().filter(func(b): return b is Button)
			botones[-1].pressed.emit()
		if s.mejoras.abierto:
			cartas += 1
			s.mejoras.elegir(s.mejoras.opciones(1)[0])
		if G.editor.active:
			for b in G.editor.mutation_buttons:
				if b.is_visible_in_tree():
					b.pressed.emit()
					break
			await _esperar(1.0)
			G.editor.pending_level_ups = 0
			if G.editor.active:
				G.editor.animate_close(true)
		var pos: Vector2 = G.player.center_body.global_position
		if int(t) % 7 == 0 and not tipos.is_empty():
			s._soltar(tipos.pop_back(), pos)
		if int(t) == 12:
			s._soltar("cofre", pos, 3)
			s._oleada_especial(0)
		if int(t) == 20:  # fuerza una evolución
			for i in 8:
				s.mejoras.aplicar("dano")
			for i in 5:
				s.mejoras.aplicar("genes")
			s.mejoras.aplicar("necrosis")
		if int(t) == 25:
			s._aparecer_elite()
		if s._final != null and is_instance_valid(s._final) and not victoria and jefes_vistos.size() >= 4:
			s._final.die()
			await _esperar(1.0)
			victoria = get_tree().paused and s.ui._panel.visible
			for b in s.ui._caja.get_children():
				if b is Button and b.text == "Seguir sin fin":
					b.pressed.emit()
					break
			await _esperar(8.0)
			break
		if int(t) % 30 == 0:
			print("survivor: t=%d reloj=%d muertes=%d nivel=%d vivos=%d cartas=%d jefes=%d dna=%s pend=%d editor=%s gotas=%d fps=%d" % [t, s.tiempo, _muertes, G.player.level, s._vivos.size(), cartas, jefes_vistos.size(), G.player.dna, G.editor.pending_level_ups, G.editor.active, G.level_generator.get_children().filter(func(n): return n.get("attract") != null).size(), Engine.get_frames_per_second()])
	print("survivor: fin t=%d cartas=%d cofres=%d nivel=%d mejoras=%s evo=%s genes=%d" % [t, cartas, s.cofres, G.player.level, s.mejoras.niveles, s.mejoras.evoluciones, s.meta.genes()])
	if _muertes < 10:
		return "solo murieron %d enemigos" % _muertes
	if G.player.level <= nivel:
		return "no subió de nivel"
	if cartas < 1:
		return "no salieron cartas de mejora"
	if s.cofres < 1:
		return "no se abrió ningún cofre"
	if not "necrosis" in s.mejoras.evoluciones:
		return "no hubo evolución"
	if jefes_vistos.size() < 4:
		return "solo salieron %d jefes: %s" % [jefes_vistos.size(), jefes_vistos.keys()]
	if not victoria:
		return "matar al jefe final no dio la victoria"
	if not s.sin_fin or not s.en_marcha:
		return "no siguió en sin fin"
	if s.meta.genes() <= genes:
		return "no se guardaron genes"
	# morir: panel de resultados
	s._revivir = 0
	G.player.hp = 1
	G.player.armor = 0
	G.player.invulnerability = 0.0
	s.mejoras.reiniciar()
	for i in 10:
		G.editor.pending_level_ups = 0
		if G.editor.active:
			G.editor.animate_close(true)
			await _esperar(1.0)
		G.editor.active = false  # una subida de nivel encadenada no debe proteger al jugador en la prueba
		G.player.invulnerability = 0.0
		G.player.hp = 1
		G.player.armor = 0
		G.player.hit_no_signal(1, G.player.center_body.global_position)
		if G.player.dead:
			break
	print("survivor: DBG muerte dead=%s hp=%s editor=%s pausa=%s marcha=%s dna=%s nivel=%d pend=%d gotas=%d mut=%d" % [G.player.dead, G.player.hp, G.editor.active, get_tree().paused, s.en_marcha, G.player.dna, G.player.level, G.editor.pending_level_ups, G.level_generator.get_children().filter(func(n): return n.get("attract") != null).size(), G.player.mutations.size()])
	await _esperar(4.0)
	if s.en_marcha or not s.ui._panel.visible:
		return "al morir no salió el resultado"
	# menú: tienda de genes, logros y ajustes se abren
	get_tree().change_scene_to_file("res://scn/ui/start_menus/main_menu.tscn")
	await _esperar(3.0)
	s.meta.poner("genes", 500)
	s.ui.panel_genes()
	if not s.meta.comprar("g_vida") or s.meta.nivel_gen("g_vida") < 1:
		return "no se pudo comprar un gen"
	s.ui.panel_logros()
	s.ui.panel_ajustes()
	var auto = s.get_node("PortAutomatico")
	for k in ["cartas", "mover"]:
		auto.poner(k, true)
		auto.poner(k, false)
	s.ui.panel_supervivencia()
	s.ui.cerrar_panel()
	s.ui.pintar_barra()
	await _esperar(1.0)
	var menu := get_tree().current_scene
	for n in ["PortModo", "PortSupervivencia", "PortActualizar"]:
		var b = menu.find_child(n, true, false)
		if b == null or not b.is_visible_in_tree():
			return "no está en el menú del juego: " + n
	if menu.find_child("MainButtons", true, false).get_global_rect().position.y < 0:
		return "la lista del menú no cabe en la pantalla"
	if s.ui._barra.visible:
		return "la barra vieja sigue en el menú principal"
	return ""


## Apuntado automático: sin tocar nada, apunta y mata; y los paneles se apartan de la cámara.
func _p_auto() -> String:
	await _menu_listo()
	SignalBus.enemy_died.connect(func(_e): _muertes += 1)
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	G.reset()
	G.god_mode = true
	G.rng_seed = "PRUEBA01"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	await _esperar(2.0)
	var panel = get_tree().current_scene.find_child("PlayerMinimap", true, false)
	if panel == null or panel.offset_left < 99.0:
		return "el minimapa no se apartó del borde"
	var lg = G.level_generator
	var hechas := 0
	for sala in lg.rooms:
		if hechas >= 3 or not is_instance_valid(sala) or sala == lg.start_room or sala == lg.boss_room:
			continue
		G.player.teleport(Transform2D(0.0, sala.get_random_point()))
		G.main.reset_camera_pos()
		await _esperar(0.3)
		if sala.has_method("enter"):
			sala.enter()
		await _esperar(20.0)
		hechas += 1
	print("auto: enemigos muertos: %d" % _muertes)
	if _muertes < 5:
		return "sin tocar nada solo mató %d enemigos" % _muertes
	return ""


## Controles táctiles: con toques simulados el parásito se mueve y apunta como con un mando.
func _p_tactil() -> String:
	await _menu_listo()
	var sv: Node = get_tree().root.get_node("PortTactil/PortSurvivor")
	var modo_antes: bool = sv.modo
	sv.modo = false  # el mapa solo existe en clásico
	if not PortTactil.activo:
		return "los controles táctiles no se activaron con --tactil"
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	G.reset()
	G.god_mode = true
	G.rng_seed = "PRUEBA02"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	await _esperar(2.0)
	if not PortTactil.en_partida():
		return "no se ven en la partida"
	var t: Vector2 = PortTactil._tam()
	var inicio: Vector2 = G.player.center_body.global_position
	_toque(0, Vector2(t.x * 0.2, t.y * 0.7), true)
	_arrastre(0, Vector2(t.x * 0.2 + 110, t.y * 0.7))
	_toque(1, Vector2(t.x * 0.7, t.y * 0.6), true)
	_arrastre(1, Vector2(t.x * 0.7, t.y * 0.6 - 110))
	await _esperar(0.2)
	var mover := Input.get_vector(&"left", &"right", &"up", &"down")
	var apuntar := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	await _esperar(1.5)
	var avance: float = G.player.center_body.global_position.x - inicio.x
	_toque(0, Vector2.ZERO, false)
	_toque(1, Vector2.ZERO, false)
	await _esperar(0.1)
	print("tactil: mover %s apuntar %s avance %.0f" % [mover, apuntar, avance])
	if mover.x < 0.7:
		return "el joystick izquierdo no mueve a la derecha (%s)" % mover
	if apuntar.y > -0.7:
		return "el joystick derecho no apunta arriba (%s)" % apuntar
	if not G.gamepad or G.uses_mouse:
		return "no pasó a modo mando"
	if avance < 50:
		return "el parásito no avanzó (%.0f px)" % avance
	if Input.get_vector(&"left", &"right", &"up", &"down").length() > 0.01:
		return "al soltar no se suelta el movimiento"
	var ta = PortTactil
	var guardado := [ta.tamanos.duplicate(), ta.ocultos.duplicate(), ta.radio, ta.fijo, ta.escala, ta.opacidad, ta.desplazados.duplicate()]
	# mapa: se abre con su botón, sale «Ir» y el viaje rápido funciona
	var boton := func(a: StringName): return ta.BOTONES.filter(func(b): return b[0] == a)[0]
	if ta._se_ve(&"accept") or ta._se_ve(&"secondary_shoot"):
		return "se ven botones que no tocan"
	if not G.current_room:
		var pm: Vector2 = ta._pos_boton(boton.call(&"toggle_minimap"))
		_toque(2, pm, true); await _esperar(0.1); _toque(2, pm, false); await _esperar(1.0)
		if not G.minimap.expanded:
			return "el botón Mapa no abrió el mapa"
		if not ta._se_ve(&"accept"):
			return "con el mapa abierto no sale Ir"
		_toque(2, pm, true); await _esperar(0.1); _toque(2, pm, false); await _esperar(1.0)
		if G.minimap.expanded:
			return "el botón Mapa no lo cerró"
		print("tactil: mapa abre y cierra")
	# disparo 2 cuando un organelo lo usa
	for p in get_tree().get_nodes_in_group(&"bodypart"):
		if G.player.is_ancestor_of(p) and p.get("attack_button") != null:
			p.attack_button = 1
			await _esperar(0.7)
			if not ta._se_ve(&"secondary_shoot"):
				return "no sale Disparo 2"
			var p2: Vector2 = ta._pos_boton(boton.call(&"secondary_shoot"))
			_toque(3, p2, true); await _esperar(0.1)
			if not Input.is_action_pressed(&"secondary_shoot"):
				return "Disparo 2 no dispara"
			_toque(3, p2, false); p.attack_button = 0
			print("tactil: disparo 2 ok")
			break
	# Activar se mantiene pulsado aunque el juego limpie pulsaciones sin botón físico
	var pa: Vector2 = ta._pos_boton(boton.call(&"activate"))
	_toque(4, pa, true); await _esperar(0.3)
	if not Input.is_action_pressed(&"activate"):
		return "Activar se suelta solo"
	_toque(4, pa, false); await _esperar(0.1)
	if Input.is_action_pressed(&"activate") or not G.is_processing():
		return "al soltar Activar no vuelve a la normalidad"
	print("tactil: activar ok")
	var pp: Vector2 = ta._pos_boton(boton.call(&"pause"))
	_toque(5, pp, true); await _esperar(0.1); _toque(5, pp, false); await _esperar(1.0)
	print("tactil: pausa %s menu %s" % [get_tree().paused, G.pause_menu.active])
	if not get_tree().paused:
		return "el botón Pausa no pausa"
	var botones: Array = G.pause_menu.find_children("*", "BaseButton", true, false).filter(func(x): return x.is_visible_in_tree())
	for x in botones:
		print("tactil: boton %s %s %s" % [x.name, x.get_global_transform_with_canvas().origin, x.size])
	var seguir = botones.filter(func(x): return "Resume" in x.name or "Continue" in x.name)
	if seguir.is_empty():
		return "no encuentro Reanudar"
	var cs: Vector2 = seguir[0].get_global_transform_with_canvas() * (seguir[0].size / 2.0)
	_toque(5, cs, true); await _esperar(0.15); _toque(5, cs, false); await _esperar(1.0)
	if get_tree().paused:
		return "tocar Reanudar no quita la pausa"
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST); await _esperar(1.0)
	if not get_tree().paused:
		return "el gesto de atrás no pausa"
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST); await _esperar(1.0)
	if get_tree().paused:
		return "el gesto de atrás no reanuda"
	print("tactil: pausa ok")
	G.editor.pending_level_ups = 0
	var po: Vector2 = ta._pos_boton(boton.call(&"editor"))
	_toque(6, po, true); await _esperar(0.1); _toque(6, po, false); await _esperar(3.0)
	print("tactil: organelos estado %s eligiendo %s volver %s" % [G.editor.state, G.editor.is_choosing_mutation(), ta._volver.visible])
	if not G.editor.active or not ta._volver.visible:
		return "en Organelos no sale Volver"
	var cv: Vector2 = ta._volver.get_global_transform_with_canvas() * (ta._volver.size / 2.0)
	_toque(6, cv, true); await _esperar(0.15); _toque(6, cv, false); await _esperar(3.0)
	if G.editor.active:
		return "Volver no cierra Organelos"
	print("tactil: volver ok")
	# editor: tamaño, ocultar, pausa no se quita, stick fijo
	ta.editar(true)
	var tocar := func(pos: Vector2):
		var e := InputEventScreenTouch.new()
		e.pressed = true; e.position = pos
		ta._input_edicion(e)
	var z := func(id: String): return ta._zona_edicion(ta.EDITOR.find(id)).get_center()
	var esq: Array = boton.call(&"dodge")
	var antes: float = ta._radio(esq)
	tocar.call(ta._pos_boton(esq)); tocar.call(z.call("mas")); tocar.call(z.call("ocultar"))
	tocar.call(ta._pos_boton(boton.call(&"pause"))); tocar.call(z.call("ocultar"))
	tocar.call(z.call("fijo"))
	ta.editar(false)
	if ta._radio(esq) <= antes or ta.ocultos != ["dodge"] or not ta.fijo:
		return "el editor no aplicó los cambios (%s %s %s)" % [ta._radio(esq), ta.ocultos, ta.fijo]
	await _esperar(0.2)
	var base: Vector2 = ta._base_stick("stick_mover")
	_toque(0, base + Vector2(100, 0), true); await _esperar(0.2)
	var v2 := Input.get_vector(&"left", &"right", &"up", &"down")
	_toque(0, Vector2.ZERO, false)
	if v2.x < 0.6:
		return "el stick fijo no responde (%s)" % v2
	ta.tamanos = guardado[0]; ta.ocultos = guardado[1]; ta.radio = guardado[2]; ta.fijo = guardado[3]
	ta.escala = guardado[4]; ta.opacidad = guardado[5]; ta.desplazados = guardado[6]
	ta.editar(true); ta.editar(false)
	print("tactil: editor ok")
	sv.modo = modo_antes
	return ""


func _toque(i: int, p: Vector2, pulsado: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = get_viewport().get_final_transform() * p; e.pressed = pulsado
	Input.parse_input_event(e)


func _arrastre(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i; e.position = get_viewport().get_final_transform() * p
	Input.parse_input_event(e)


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
	# los botones tienen que quedar dentro de una pantalla de teléfono (1080 de alto)
	await _esperar(0.5)
	var caja: Control = PortActualizador._panel
	print("PRUEBA panel ", caja.size)
	if caja.size.y > 900.0 or caja.size.x > 1200.0:
		return "el panel de actualizar no cabe en pantalla: %s" % caja.size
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


## Táctil: tocar una mutación solo la enseña; se aprende con el botón.
func _p_mutacion() -> String:
	await _menu_listo()
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	G.reset()
	G.god_mode = true
	G.rng_seed = "PRUEBA01"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	await _esperar(2.0)
	G.editor.level_up()
	await _esperar(5.0)
	if not G.editor.has_meta(&"port_confirmar"):
		return "no se conectó la confirmación"
	var antes: int = G.player.mutations.size()
	G.editor.mutation_buttons[0].pressed.emit()
	await _esperar(1.0)
	var boton = G.editor.get_node("%ConfirmButton")
	if G.player.mutations.size() != antes or G.editor.pending_mutation_index != 0 or not boton.visible:
		return "un toque ya aprendió la mutación o no salió el botón (%d %d)" % [G.editor.pending_mutation_index, G.player.mutations.size()]
	print("PRUEBA botón: ", boton.get_class(), " ", boton.get("text"))
	G.editor.mutation_buttons[1].pressed.emit()
	await _esperar(1.0)
	if G.editor.pending_mutation_index != 1:
		return "no se pudo cambiar de carta"
	boton.pressed.emit()
	await _esperar(3.0)
	if G.player.mutations.size() <= antes:
		return "«Aprender» no aplicó la mutación"
	return ""


## 0.20–0.24: pausa, guardar y continuar, duración, mercader, perseguidor, editor de HUD y respaldo.
func _p_guardado() -> String:
	await _menu_listo()
	G.selected_parasite = G.ParasiteType.GREEN
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	var s = get_tree().root.get_node("PortTactil/PortSurvivor")
	s.Partida.borrar()
	s.meta.poner("duracion", 900.0)
	s.duracion = 900.0
	G.reset()
	G.rng_seed = "PRUEBA01"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	for i in 40:
		if s.en_marcha:
			break
		await _esperar(0.5)
	if not s.en_marcha or absf(s.siguiente_jefe() - 225.0) > 30.0:
		return "duración de 15 min no aplicada (%s)" % s.siguiente_jefe()
	G.god_mode = true
	await _esperar(2.0)
	G.editor.level_up()
	await _esperar(5.0)
	G.editor.mutation_buttons[0].pressed.emit()
	await _esperar(1.0)
	G.editor.get_node("%ConfirmButton").pressed.emit()
	await _esperar(3.0)
	G.editor.pending_level_ups = 0
	if G.editor.active:
		G.editor.animate_close(true)
		await _esperar(3.0)
	get_tree().paused = false
	var antes: float = s.tiempo
	get_tree().paused = true
	await _esperar(2.0)
	if s.tiempo - antes > 0.5 * s.ritmo:
		return "el reloj corre en pausa"
	if not s.hay_partida():
		return "la pausa no guardó la partida"
	get_tree().paused = false
	s.mejoras.aplicar("dano")
	s._aparecer_enemigo(s._elegir(), s._punto_lejos(1200.0))
	await _esperar(2.5)
	G.editor.animate_open(true)
	await _esperar(3.0)
	var vivos: Array = s._vivos.filter(func(e): return is_instance_valid(e) and not e.dead and e.is_node_ready())
	if vivos.is_empty() or vivos.any(func(e): return e.ai.active):
		return "con Organelos abierto los enemigos siguen activos (%d)" % vivos.size()
	G.editor.animate_close(true)
	await _esperar(3.0)
	if vivos.any(func(e): return is_instance_valid(e) and not e.dead and not e.ai.active):
		return "al cerrar Organelos los enemigos no despiertan"
	print("guardado: organelos congela ok")
	s._espera = 9999.0  # sin oleadas: las bajas no deben cambiar solas
	s._proxima_carta = 100000  # que matarlos no abra cartas (cerrarlas borra las mejoras)
	for e in s._vivos.duplicate():
		if is_instance_valid(e) and not e.dead and e.is_node_ready():
			e.die()
	await _esperar(1.0)
	s.bajas = 100
	s._proxima_carta = 500
	s.maldicion = 1
	s.tiempo = 250.0
	await _despejar(s)
	await _esperar(1.0)
	if s.jefe_vivo() == null:
		return "no salió el primer jefe"
	s._soltar("cofre", G.player.center_body.global_position + Vector2(3000, 0), 3)
	await _despejar(s)
	s._proxima_carta = 500
	s.panel_mercader()
	s.comprar("escudo", 40)
	if s.gastado != 40 or s.puntos() != s.bajas - 40:  # las bajas pueden subir mientras tanto
		return "el mercader no cobró (%d)" % s.gastado
	s.ui.cerrar_panel()
	get_tree().paused = false
	await _esperar(1.0)
	var nivel: int = G.player.level
	var mutaciones: int = G.player.mutations.size()
	var armadura: int = G.player.armor
	var vida: int = G.player.max_hp
	s.Partida.guardar(s)
	if s.resumen_dano().is_empty():
		print("guardado: sin daño registrado todavía")
	s._al_menu()
	await _esperar(3.0)
	var lista = get_tree().current_scene.get_node("%MainButtons")
	if lista.get_node_or_null("PortContinuar") == null or not lista.get_node("PortContinuar").visible:
		return "no salió «Seguir Survivor»"
	s.continuar()
	await SignalBus.run_started
	for i in 60:
		if s.en_marcha:
			break
		await _esperar(0.5)
	await _esperar(1.0)
	if not s.en_marcha:
		return "no continuó"
	print("guardado: nivel %d/%d mut %d/%d armadura %d/%d vida %d/%d bajas %d t %d" % [G.player.level, nivel, G.player.mutations.size(), mutaciones, G.player.armor, armadura, G.player.max_hp, vida, s.bajas, s.tiempo])
	if G.player.mutations.size() != mutaciones or G.player.level < nivel or G.player.max_hp != vida or G.player.armor != armadura:
		return "el cuerpo no se recuperó igual"
	if s.bajas < 100 or s.mejoras.nivel("dano") != 1 or s.tiempo < 250.0 or s.gastado != 40 or s.maldicion != 1 or s.duracion != 900.0:
		return "el modo no se recuperó igual (%d %d %d %d %d %d)" % [s.bajas, s.mejoras.nivel("dano"), s.tiempo, s.gastado, s.maldicion, s.duracion]
	await _despejar(s)
	await _esperar(2.0)
	if s.jefe_vivo() == null:
		return "el jefe vivo se perdió al continuar"
	if s.objetos().filter(func(o): return o.tipo == "cofre" and o.premios == 3).is_empty():
		return "el cofre del suelo se perdió al continuar"
	# daño, perseguidor y final
	G.god_mode = true
	await _esperar(6.0)
	print("guardado: daño ", s.resumen_dano())
	await _despejar(s)
	s.sin_fin = true
	s.tiempo = 1030.0
	await _esperar(1.0)
	if not is_instance_valid(s._perseguidor):
		return "no apareció el perseguidor"
	var d0: float = s._perseguidor.global_position.distance_to(G.player.center_body.global_position)
	await _despejar(s)
	await _esperar(2.0)
	if s._perseguidor.global_position.distance_to(G.player.center_body.global_position) >= d0:
		return "el perseguidor no se acerca %s -> %s pausa=%s editor=%s t=%s" % [d0, s._perseguidor.global_position.distance_to(G.player.center_body.global_position), get_tree().paused, G.editor.active, s._perseguidor._t]
	# arenas en cadena
	s.meta.poner("estrellas_0", 0)
	s.meta.poner("arenas_abiertas", false)
	if s.progreso.abierta(1):
		return "la arena 2 debía estar cerrada"
	s.sin_fin = false
	s.arena = 0
	await _despejar(s)
	s.tiempo = 460.0
	await _esperar(1.0)
	if not s.progreso.abierta(1):
		return "media partida no abrió la siguiente arena (arena %d pausa %s editor %s t %d marcha %s)" % [s.arena, get_tree().paused, G.editor.active, s.tiempo, s.en_marcha]
	# editor de controles
	var t = get_tree().root.get_node("PortTactil")
	var b: Array = t.BOTONES[0]
	var p0: Vector2 = t._pos_boton(b)
	t.editar(true)
	var toque := InputEventScreenTouch.new()
	toque.pressed = true
	toque.position = p0
	t._input_edicion(toque)
	var arrastre := InputEventScreenDrag.new()
	arrastre.relative = Vector2(-200, -100)
	t._input_edicion(arrastre)
	t.editar(false)
	if t._pos_boton(b).distance_to(p0 + Vector2(-200, -100)) > 5.0:
		return "el botón no se movió"
	t.zurdo = true
	if absf(t._pos_boton(b).x - t._tam().x) < absf(t._pos_boton(b).x):
		return "zurdo no llevó los botones a la izquierda"
	t.zurdo = false
	t.desplazados = {}
	s.meta.poner("desplazados", {})
	# paneles caben en pantalla
	for panel in [s.ui.panel_ajustes, s.ui.panel_supervivencia, s.ui.panel_misiones, s.ui.panel_dano, s.panel_mercader, s.panel_maldito]:
		panel.call()
		await _esperar(0.3)
		var medida: Vector2 = s.ui._caja.get_parent().size
		print("guardado: panel ", medida)
		if medida.y > 1080.0 or medida.x > 1900.0:
			return "un panel no cabe: %s" % medida
	s.ui.cerrar_panel()
	get_tree().paused = false
	# respaldo
	s.meta.poner("genes", 1234)
	var n: int = s.ui.Respaldo.empaquetar()
	s.meta.poner("genes", 1)
	var m: int = s.ui.Respaldo.desempaquetar(s.ui.Respaldo.TMP)
	s.releer()
	if n < 1 or m != n or s.meta.genes() != 1234:
		return "respaldo: %d/%d genes %d" % [n, m, s.meta.genes()]
	if s.ui.Respaldo.segura("../x") or s.ui.Respaldo.segura("capas/capa.json") or s.ui.Respaldo.segura("a/b.gd"):
		return "respaldo: acepta rutas peligrosas"
	s.Partida.borrar()
	return ""


## Cierra cartas y editor de mutaciones: con ellos abiertos el reloj no corre.
func _despejar(s) -> void:
	s._proxima_carta = 100000
	if s.mejoras.abierto:
		s.mejoras.reiniciar()
	G.editor.pending_level_ups = 0
	G.player.dna = 0
	if G.editor.active:
		G.editor.animate_close(true)
		await _esperar(3.0)
	get_tree().paused = false


## Entra a una partida Survivor nueva y espera a que la arena esté lista.
func _empezar_survivor(s, parasito: int, arena: int) -> bool:
	s.Partida.borrar()
	s.meta.poner("arenas_abiertas", true)
	s.meta.poner("arena", arena)
	s.modo = true
	get_tree().paused = false
	RunSaveManager.is_loading_run = false
	G.reset()
	G.selected_parasite = parasito
	G.skip_bodymap_anim = true
	G.rng_seed = "PRUEBA01"
	get_tree().change_scene_to_file("res://scn/main.tscn")
	await SignalBus.run_started
	for i in 80:
		if s.en_marcha:
			return true
		await _esperar(0.25)
	return false


## Cada arena de órgano: todos sus enemigos aparecen, los 4 jefes mueren y el último da la victoria.
func _p_organos() -> String:
	await _menu_listo()
	var s = get_tree().root.get_node("PortTactil/PortSurvivor")
	var fallos: Array = []
	for arena in range(5, 12):
		var nombre: String = s.Meta.ARENAS[arena][0]
		if not await _empezar_survivor(s, G.ParasiteType.GREEN, arena):
			return nombre + ": no arrancó"
		G.god_mode = true
		await _esperar(1.0)
		var organo: int = s.Meta.ARENAS[arena][2]
		var dentro: bool = s.sala.is_point_inside(G.player.center_body.global_position)
		var esperados: int = s.Organos.ORGANOS[organo][2].size()
		if G.level_number != organo or not dentro or s._reserva.size() != esperados:
			fallos.append("%s: nivel %d dentro %s reserva %d/%d" % [nombre, G.level_number, dentro, s._reserva.size(), esperados])
		s._espera = 9999.0
		s._especial = 9999.0
		s._elite = 9999.0
		s._objeto = 9999.0
		s._maldito = 9999.0
		s._mercader = 3
		s._proxima_carta = 100000
		# enemigos en tandas
		var i := 0
		while i < s._reserva.size():
			for r in s._reserva.slice(i, i + 6):
				s._aparecer_enemigo(r[1], s._punto_lejos(1200.0))
			i += 6
			await _esperar(2.5)
			for e in s._vivos:
				if is_instance_valid(e) and not e.dead:
					if not e.is_node_ready():
						continue
					e.die()
			await _esperar(0.3)
			await _despejar(s)
		# jefes
		for k in 4:
			await _despejar(s)
			s.tiempo = s._jefes_arena[k][0] * s.duracion + 0.1
			await _esperar(2.5)
			var j = s.jefe_vivo()
			if j == null:
				fallos.append("%s: jefe %s no salió (pausa %s panel %s marcha %s t %d editor %s muerto %s jefes %d)" % [nombre, s._jefes_arena[k][1], get_tree().paused, s.ui._panel.visible, s.en_marcha, s.tiempo, G.editor.active, G.player.dead, s._jefes_vivos.size()])
				continue
			print("organos: %s jefe %s vida %d en_sala %s" % [nombre, s._jefes_arena[k][1], j.hp, s.sala.is_point_inside(j.center_body.global_position)])
			j.die()
			await _esperar(1.5)
			if k == 3:
				if not (get_tree().paused and s.ui._panel.visible):
					fallos.append("%s: el jefe final no dio la victoria" % nombre)
				get_tree().paused = false
				s.ui.cerrar_panel()
		var trampas: int = s.sala.find_children("*", "", true, false).filter(func(n): return "trap" in n.scene_file_path or "barrel" in n.scene_file_path or "volcano" in n.scene_file_path or "stream" in n.scene_file_path).size()
		if trampas == 0:
			fallos.append(nombre + ": sala sin trampas")
		print("organos: %s listo (trampas %d)" % [nombre, trampas])
		G.god_mode = false
	return "" if fallos.is_empty() else "; ".join(fallos)


## Los 8 parásitos: pelean, se guardan y se continúan igual.
func _p_parasitos() -> String:
	await _menu_listo()
	var s = get_tree().root.get_node("PortTactil/PortSurvivor")
	var fallos: Array = []
	var cuales: Array = [0, 1, 2, 3, 4, 5, 7]  # el 6 (protozoo) no está en el juego publicado
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--parasito="):
			cuales = [int(a.substr(11))]
	for parasito in cuales:
		var nombre: String = G.ParasiteType.find_key(parasito)
		if not await _empezar_survivor(s, parasito, 0):
			fallos.append(nombre + ": no arrancó")
			continue
		G.god_mode = true
		s._proxima_carta = 100000
		await _esperar(12.0)
		s.mejoras.aplicar("vida")
		s.mejoras.aplicar("velocidad")
		await _despejar(s)
		await _esperar(0.5)
		if parasito == G.ParasiteType.AMOEBA and DisplayServer.get_name() == "headless":
			# continuarla redibuja su cuerpo y sin pantalla no hay dibujo: eso se prueba en el aparato
			print("parasitos: AMOEBA pelea; continuar no se puede probar sin pantalla")
			G.god_mode = false
			continue
		var escena: String = G.player.scene_file_path
		var organelos: int = G.player.serialize_loadout().size()
		var vida: int = G.player.max_hp
		var bajas: int = s.bajas
		s.Partida.guardar(s)
		s._al_menu()
		await _esperar(2.0)
		s.continuar()
		await SignalBus.run_started
		for i in 80:
			if s.en_marcha:
				break
			await _esperar(0.25)
		await _esperar(3.0)
		print("parasitos: %s organelos %d/%d vida %d/%d bajas %d->%d en_sala %s" % [nombre, G.player.serialize_loadout().size(), organelos, G.player.max_hp, vida, bajas, s.bajas, s.sala.is_point_inside(G.player.center_body.global_position)])
		if not s.en_marcha or G.player.scene_file_path != escena or G.player.serialize_loadout().size() != organelos \
				or G.player.max_hp != vida or s.bajas < bajas or not s.sala.is_point_inside(G.player.center_body.global_position):
			fallos.append(nombre + ": no se recuperó igual")
		G.god_mode = false
		s.Partida.borrar()
	return "" if fallos.is_empty() else "; ".join(fallos)


## La diaria repite arena, parásito, objetos y cartas; no toca tus preferencias ni usa tus genes.
func _p_diaria() -> String:
	await _menu_listo()
	var s = get_tree().root.get_node("PortTactil/PortSurvivor")
	s.meta.poner("arena", 0)
	s.meta.poner("dificultad", 1)
	s.meta.poner("g_vida", 3)
	var huellas: Array = []
	for vuelta in 2:
		s.jugar_diaria()
		await SignalBus.run_started
		for i in 80:
			if s.en_marcha:
				break
			await _esperar(0.25)
		if not s.en_marcha or s.diaria == "":
			return "la diaria no arrancó"
		var d: Dictionary = s.datos_diaria(s.diaria)
		if s.arena != d.arena or G.selected_parasite != d.parasito or s.dificultad != 0 or s.gen("g_vida") != 0:
			return "la diaria no usa sus propios datos"
		huellas.append([s.arena, G.selected_parasite, s.mejoras.opciones(3), s.azar.randi()])
		s._al_menu()
		await _esperar(2.0)
	if huellas[0] != huellas[1]:
		return "la diaria no se repite: %s" % [huellas]
	if int(s.meta.leer("arena", 0)) != 0 or int(s.meta.leer("dificultad", 0)) != 1:
		return "la diaria cambió tus preferencias"
	# panel: foco para mando y B/Esc vuelve
	s.ui.panel_supervivencia()
	s.ui.panel_misiones()
	await _esperar(0.5)
	if get_viewport().gui_get_focus_owner() == null:
		return "el panel no marca un botón para el mando"
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _esperar(0.5)
	if not s.ui._caja.get_child(0).text == "SURVIVOR":
		return "Esc no volvió"
	s.ui.cerrar_panel()
	s.meta.poner("g_vida", 0)
	s.meta.poner("dificultad", 0)
	# continuar en un órgano vuelve a ese órgano aunque en el menú hayas elegido otra arena
	if not await _empezar_survivor(s, G.ParasiteType.GREEN, 8):
		return "no arrancó el hígado"
	G.god_mode = true
	await _esperar(1.0)
	s.Partida.guardar(s)
	s._al_menu()
	await _esperar(2.0)
	s.meta.poner("arena", 0)
	s.continuar()
	await SignalBus.run_started
	for i in 80:
		if s.en_marcha:
			break
		await _esperar(0.25)
	await _esperar(1.0)
	if s.arena != 8 or G.level_number != 4 or not s.sala.is_point_inside(G.player.center_body.global_position) or s._reserva.size() != s.Organos.ORGANOS[4][2].size():
		return "continuar no volvió al hígado (arena %d nivel %d)" % [s.arena, G.level_number]
	s.Partida.borrar()
	G.god_mode = false
	return ""
