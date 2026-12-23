extends Node
## Modo Survivor: tras empezar una partida nueva te lleva a una arena cerrada con oleadas sin fin,
## reloj de 20 minutos, jefes en el 5/10/15 y jefe final. La subida de nivel es la del propio juego:
## los enemigos sueltan ADN, llega solo hasta ti y al llenar la barra eliges mutación.
## El modo clásico no cambia; se elige con el botón del menú.

const ARENA := "res://scn/environ/rooms/skin/hard/arena.tscn"
const DURACION := 1200.0
const JEFES := [
	[300.0, "segmented_worm_boss", 3.0],
	[600.0, "nest_boss", 1.0],
	[900.0, "thick_long_worm_boss", 0.8],
	[DURACION, "beholder", 2.0],
]
const CADA_CURA := 60.0
## Necesitan paredes o sala propias: fuera de las oleadas.
const EXCLUIDOS := ["wall_turret", "wall_turret_melee", "wall_spider", "nest", "segmented_worm"]
const RUTA_CFG := "user://port_survivor.cfg"

var modo := true            # elegido en el menú
var en_marcha := false
var tiempo := 0.0
var bajas := 0
var sala: Room
var ritmo := 1.0            # pruebas: acelera el reloj
var _espera := 0.0
var _cura := CADA_CURA
var _jefe := 0
var _reserva: Array = []    # [vida, PackedScene] de menor a mayor
var _vivos: Array = []
var _pendientes := 0        # enemigos con el aviso de aparición en pantalla
var _final: Node
var _capa: CanvasLayer
var _reloj: Label
var _boton: Button
var _aviso: Label
var _serie := 0             # cambia al acabar o reiniciar la partida


func _ready() -> void:
	var prueba := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prueba="):
			prueba = true
		if a.begins_with("--survivor-ritmo="):
			ritmo = float(a.substr(17))
			prueba = false
	var cfg := ConfigFile.new()
	if cfg.load(RUTA_CFG) == OK:
		modo = bool(cfg.get_value("survivor", "modo", true))
	if prueba:
		modo = false  # las demás pruebas son del modo clásico
	_montar_interfaz()
	SignalBus.fresh_run_started.connect(_al_empezar)
	SignalBus.enemy_died.connect(_al_morir_enemigo)


func _montar_interfaz() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 80
	add_child(_capa)
	_reloj = _etiqueta(44, 20.0)
	_aviso = _etiqueta(56, 230.0)
	_boton = Button.new()
	_boton.focus_mode = Control.FOCUS_ALL
	_boton.add_theme_font_size_override("font_size", 34)
	_boton.anchor_left = 0.5
	_boton.anchor_right = 0.5
	_boton.offset_left = -240
	_boton.offset_right = 240
	_boton.offset_top = 16
	_boton.offset_bottom = 90
	_boton.pressed.connect(_cambiar_modo)
	_boton.visible = false
	_capa.add_child(_boton)
	_pintar_boton()


func _etiqueta(tam: int, y: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.anchor_right = 1.0
	l.offset_top = y
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	_capa.add_child(l)
	return l


func _cambiar_modo() -> void:
	modo = not modo
	var cfg := ConfigFile.new()
	cfg.set_value("survivor", "modo", modo)
	cfg.save(RUTA_CFG)
	_pintar_boton()


func _pintar_boton() -> void:
	_boton.text = "Modo: SURVIVOR" if modo else "Modo: CLÁSICO"


func _al_empezar() -> void:
	_terminar()
	if not modo or G.daily_run or G.selected_challenge or get_tree().get_node_count_in_group(&"tutorial"):
		return
	_serie += 1
	var serie := _serie
	RunSaveManager.delete_run_save()
	G.level_generator.skip_generation = true  # a partir de aquí no se guarda la partida
	_reserva = _cargar_reserva()

	sala = load(ARENA).instantiate()
	var spawns := sala.get_node("Spawns")
	for c in spawns.get_children():
		spawns.remove_child(c)
		c.free()
	sala.entered = true  # así no arranca el combate propio de la sala
	sala.global_position = Vector2(99666, -99666)
	G.level_generator.add_child(sala)
	for i in 6:
		await get_tree().physics_frame
	if serie != _serie or not is_instance_valid(sala):
		return
	for puerta in sala.doors:
		puerta.close()
	sala.get_node("NavigationPoly").enabled = true
	for i in 3:
		await get_tree().physics_frame
	G.player.teleport(Transform2D(0.0, sala.get_random_point()))
	G.main.reset_camera_pos()

	tiempo = 0.0
	bajas = 0
	_jefe = 0
	_espera = 2.0
	_cura = CADA_CURA
	_pendientes = 0
	_vivos.clear()
	_final = null
	en_marcha = true
	_mostrar_aviso("SOBREVIVE 20 MINUTOS")


func _cargar_reserva() -> Array:
	var todos: Array[PackedScene] = []
	load("res://scn/environ/room_base/all_enemies.tres").load_all_into(todos)
	var r: Array = []
	for escena in todos:
		var nombre := escena.resource_path.get_file().get_basename()
		if nombre in EXCLUIDOS:
			continue
		var e = escena.instantiate()
		if not e.is_in_group(&"boss"):
			r.append([float(e.hp), escena])
		e.free()
	r.sort_custom(func(a, b): return a[0] < b[0])
	return r


func _terminar() -> void:
	_serie += 1
	en_marcha = false
	_reloj.visible = false
	_aviso.visible = false
	_vivos.clear()


func _physics_process(delta: float) -> void:
	var escena := get_tree().current_scene
	var ruta := escena.scene_file_path if escena else ""
	_boton.visible = ruta.ends_with("main_menu.tscn") or ruta.ends_with("player_selection_menu.tscn")
	if not en_marcha:
		return
	if ruta != "res://scn/main.tscn" or not is_instance_valid(sala) or not is_instance_valid(G.player):
		_terminar()
		return
	_reloj.visible = not G.editor.active
	if G.player.dead:
		_terminar()
		return
	if G.editor.active:
		return
	var paso := delta * ritmo
	tiempo += paso
	_reloj.text = "%02d:%02d   Bajas %d" % [int(tiempo) / 60, int(tiempo) % 60, bajas]

	if _jefe < JEFES.size() and tiempo >= JEFES[_jefe][0]:
		var j: Array = JEFES[_jefe]
		_jefe += 1
		_aparecer_jefe(j[1], j[2], _jefe == JEFES.size())

	_cura -= paso
	if _cura <= 0.0:
		_cura = CADA_CURA
		Utils.spawn_pickup(load("res://scn/environ/pickups/health_pickup.tscn"), G.player.center_body.global_position, 500.0)

	_espera -= delta * minf(ritmo, 4.0)
	if _espera > 0.0:
		return
	var minuto := tiempo / 60.0
	_espera = lerpf(3.0, 1.2, minf(minuto / 18.0, 1.0))
	_vivos = _vivos.filter(func(e): return is_instance_valid(e) and not e.dead)
	var tope := int(lerpf(8.0, 24.0 if OS.get_name() == "Android" else 32.0, minf(minuto / 18.0, 1.0)))
	var cuantos := mini(1 + int(minuto / 4.0), tope - _vivos.size() - _pendientes)
	for i in cuantos:
		_aparecer_enemigo(minuto)


## Elige entre los enemigos que ya "tocan" por vida; los últimos desbloqueados salen más.
func _aparecer_enemigo(minuto: float) -> void:
	var tope_vida := lerpf(130.0, 2200.0, minf(minuto / 17.0, 1.0))
	var n := 0
	while n < _reserva.size() and _reserva[n][0] <= tope_vida:
		n += 1
	if n == 0:
		return
	var i := maxi(randi() % n, randi() % n)
	var serie := _serie
	var punto: Vector2 = sala.get_random_point_away_from(G.player.center_body.global_position, 1200.0)
	var circulo = load("res://scn/environ/room_base/spawn_circle.tscn").instantiate()
	circulo.global_position = punto
	G.world.add_child(circulo)
	_pendientes += 1
	await circulo.finished
	if serie != _serie or not is_instance_valid(sala):
		return
	_pendientes -= 1
	_vivos.append(_meter(_reserva[i][1], punto, 0.5 + minuto / 20.0))


func _meter(escena: PackedScene, punto: Vector2, vida: float) -> Node:
	var e = escena.instantiate()
	e.hp *= vida
	e.dna_reward = e.dna_reward * 2.0 + 0.5  # niveles más seguidos que en el clásico
	e.room = sala
	e.check_for_free_spawn_space = true
	e.global_position = punto
	e.enemy_spawned.connect(func(hijo): _vivos.append(hijo))
	G.level_generator.add_child(e)
	return e


func _aparecer_jefe(nombre: String, vida: float, ultimo: bool) -> void:
	_mostrar_aviso("JEFE FINAL" if ultimo else "¡JEFE!")
	var punto: Vector2 = sala.get_random_point_away_from(G.player.center_body.global_position, 1800.0)
	var e := _meter(load("res://scn/enemies/%s.tscn" % nombre), punto, vida)
	_vivos.append(e)
	if ultimo:
		_final = e


func _al_morir_enemigo(e) -> void:
	if not en_marcha:
		return
	bajas += 1
	if e == _final:
		_ganar()


func _ganar() -> void:
	_terminar()
	G.god_mode = true
	get_tree().call_group("enemy_bullets", "explode")
	_mostrar_aviso("¡SOBREVIVISTE!\nBajas: %d" % bajas)
	await get_tree().create_timer(6.0).timeout
	G.god_mode = false
	_aviso.visible = false
	get_tree().change_scene_to_file("res://scn/ui/start_menus/main_menu.tscn")


func _mostrar_aviso(texto: String) -> void:
	_aviso.text = texto
	_aviso.visible = true
	var serie := _serie
	await get_tree().create_timer(3.0).timeout
	if serie == _serie and en_marcha:
		_aviso.visible = false
