extends Node
## Modo Survivor: tras empezar una partida nueva te lleva a una arena cerrada con oleadas sin fin,
## reloj de 20 minutos, jefes en el 5/10/15 y jefe final. La subida de nivel es la del propio juego
## (ADN → mutación) y además hay cartas de mejora, cofres, objetos y genes permanentes.
## El modo clásico no cambia; se elige con el botón del menú.

const Meta := preload("res://port/survivor/meta.gd")
const Mejoras := preload("res://port/survivor/mejoras.gd")
const Interfaz := preload("res://port/survivor/interfaz.gd")
const Objeto := preload("res://port/survivor/objeto.gd")
const Partida := preload("res://port/survivor/partida.gd")
const Progreso := preload("res://port/survivor/progreso.gd")
const Perseguidor := preload("res://port/survivor/perseguidor.gd")
const Organos := preload("res://port/survivor/organos.gd")
const PARASITOS_DIARIA := [0, 1, 2, 4, 5, 7]  # sin el cooperativo ni el protozoo (no está en el juego)

const DURACIONES := [900.0, 1200.0, 1800.0]
const JEFES := [  # [momento (parte de la duración), escena, vida]
	[0.25, "segmented_worm_boss", 3.0],
	[0.5, "nest_boss", 1.0],
	[0.75, "thick_long_worm_boss", 0.8],
	[1.0, "beholder", 2.0],
]
const MERCADER := [0.2, 0.45, 0.7]  # cuándo aparece
const CADA_CURA := 60.0
const CADA_ESPECIAL := 90.0
const CADA_ELITE := 45.0
const CADA_OBJETO := 35.0
## Necesitan paredes o sala propias: fuera de las oleadas.
const EXCLUIDOS := ["wall_turret", "wall_turret_melee", "wall_spider", "nest", "segmented_worm"]

var meta := Meta.new()
var progreso: Progreso
var duracion := 1200.0
var maldicion := 0          # cofres malditos aceptados
var gastado := 0            # bajas ya gastadas con el mercader
var dano := {}              # fuente -> daño hecho en la partida
var _mercader := 0
var _jefes_pendientes: Array = []  # vivos al guardar: reaparecen al continuar
var _maldito := 0.0
var _guardar := 15.0
var _estaba_pausado := false
var _reanudar := {}
var _perseguidor: Node2D
var diaria := ""             # fecha, si es la partida diaria
var _diaria_pendiente := ""
var azar := RandomNumberGenerator.new()  # oleadas, objetos y cartas (con semilla en la diaria)
var _jefes_arena: Array = JEFES
var mejoras: CanvasLayer
var ui: CanvasLayer

var modo := true            # elegido en el menú
var dificultad := 0
var arena := 0
var en_marcha := false
var sin_fin := false
var tiempo := 0.0
var bajas := 0
var cofres := 0
var sala: Room
var ritmo := 1.0            # pruebas: acelera el reloj
var _espera := 0.0
var _cura := CADA_CURA
var _especial := CADA_ESPECIAL
var _elite := CADA_ELITE
var _objeto := CADA_OBJETO
var _regen := 0.0
var _biofilm := 60.0
var _furia := 0.0
var _congelado := 0.0
var _quietos := false     # enemigos parados mientras la pantalla de Organelos está abierta
var _jefe := 0
var _proxima_carta := 12
var _cartas_dadas := 0
var _revivir := 0
var _aguante_base := 0.0
var _reserva: Array = []    # [vida, PackedScene] de menor a mayor
var _vivos: Array = []
var _jefes_vivos: Array = []
var _pendientes := 0        # enemigos con el aviso de aparición en pantalla
var _final: Node
var _objetos: Array = []
var _tope_factor := 1.0     # baja si el teléfono va justo de FPS
var _revision_fps := 3.0
var _serie := 0             # cambia al acabar o reiniciar la partida


func _ready() -> void:
	var prueba := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prueba="):
			prueba = true
		if a.begins_with("--survivor-ritmo="):
			ritmo = float(a.substr(17))
			prueba = false
	modo = bool(meta.leer("modo", true))
	dificultad = clampi(int(meta.leer("dificultad", 0)), 0, Meta.DIFICULTADES.size() - 1)
	arena = clampi(int(meta.leer("arena", 0)), 0, Meta.ARENAS.size() - 1)
	if prueba:
		modo = false  # las demás pruebas son del modo clásico
	var tactil = get_parent()
	tactil.escala = float(meta.leer("escala_botones", 1.0))
	tactil.opacidad = float(meta.leer("opacidad", 1.0))
	tactil.jefes_primero = bool(meta.leer("jefes_primero", false))
	progreso = Progreso.new(meta)
	duracion = float(meta.leer("duracion", 1200.0))
	if not progreso.abierta(arena):
		arena = 0
	tactil.zurdo = bool(meta.leer("zurdo", false))
	tactil.desplazados = meta.leer("desplazados", {}).duplicate()
	tactil.tamanos = meta.leer("tamanos", {}).duplicate()
	tactil.ocultos = meta.leer("ocultos", []).duplicate()
	tactil.radio = float(meta.leer("radio_stick", 1.0))
	tactil.fijo = bool(meta.leer("stick_fijo", false))
	mejoras = Mejoras.new()
	add_child(mejoras)
	mejoras.elegida.connect(_al_mejorar)
	ui = Interfaz.new()
	ui.s = self
	var auto: Node = load("res://port/automatico.gd").new()
	auto.name = "PortAutomatico"
	auto.s = self
	auto.t = tactil
	add_child(ui)
	add_child(auto)
	SignalBus.fresh_run_started.connect(_al_empezar)
	mejoras.azar = azar
	SignalBus.run_started.connect(func():
		if not _reanudar.is_empty():
			_al_empezar())
	SignalBus.enemy_hit.connect(_al_golpear)
	SignalBus.enemy_died.connect(_al_morir_enemigo)
	SignalBus.player_modify_tick.connect(_al_tick_jugador)
	SignalBus.gun_modify_tick.connect(_al_tick_arma)


func cambiar_modo() -> void:
	modo = not modo
	meta.poner("modo", modo)
	ui.pintar_barra()


# ---------- inicio y fin ----------

func _al_empezar() -> void:
	_terminar()
	ui.cerrar_panel()
	var vuelta := _reanudar
	_reanudar = {}
	var hoy := _diaria_pendiente
	_diaria_pendiente = ""
	if vuelta.is_empty():
		if hoy == "" and (not modo or G.daily_run or G.selected_challenge or get_tree().get_node_count_in_group(&"tutorial")):
			return
		Partida.borrar()
		RunSaveManager.delete_run_save()
		_preferencias()
		diaria = hoy
		if diaria != "":
			var d := datos_diaria(diaria)
			arena = d.arena
			dificultad = 0
			duracion = DURACIONES[0]
	else:  # la arena y la duración de la partida guardada, antes de montar nada
		arena = clampi(int(vuelta.get("arena", 0)), 0, Meta.ARENAS.size() - 1)
		diaria = str(vuelta.get("diaria", ""))
	if diaria != "":
		azar.seed = hash("survivor" + diaria)
	else:
		azar.randomize()
	_serie += 1
	var serie := _serie
	G.level_generator.skip_generation = true  # a partir de aquí no se guarda la partida
	var organo: int = Meta.ARENAS[arena][2]
	G.level_number = maxi(organo, 1)  # fondo, paredes y ambiente de ese órgano
	if organo:
		G.main.update_environment()
		G.main.update_base_zoom()
		_reserva = Organos.reserva(organo)
		_jefes_arena = Organos.jefes(organo)
	else:
		_reserva = _cargar_reserva()
		_jefes_arena = JEFES

	sala = load(_ruta_arena()).instantiate()
	var spawns := sala.get_node("Spawns")
	for c in spawns.get_children():
		spawns.remove_child(c)
		c.free()
	for c in sala.find_children("*", "", true, false):
		if c is Spawner:  # los que vengan dentro de variaciones: tampoco
			c.spawned = true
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
	cofres = 0
	sin_fin = false
	_jefe = 0
	_espera = 2.0
	_cura = CADA_CURA
	_especial = CADA_ESPECIAL
	_elite = CADA_ELITE
	_objeto = CADA_OBJETO
	_regen = 0.0
	_biofilm = 60.0
	_furia = 0.0
	_congelado = 0.0
	_quietos = false
	_proxima_carta = 12
	_cartas_dadas = 0
	_revivir = gen("g_revivir")
	_aguante_base = G.player.stamina_recharge_rate
	maldicion = 0
	gastado = 0
	dano = {}
	_mercader = 0
	_jefes_pendientes = []
	_maldito = duracion * 0.17
	_guardar = 15.0
	_perseguidor = null
	_pendientes = 0
	_vivos.clear()
	_jefes_vivos.clear()
	_final = null
	_tope_factor = 1.0
	mejoras.reiniciar()
	mejoras.cartas_por_ronda = 3 + gen("g_cartas")
	if vuelta.is_empty():
		G.player.max_hp += gen("g_vida")
		G.player.heal(gen("g_vida"))
	else:  # la vida y el escudo ya vienen en el guardado
		Partida.aplicar(self, vuelta)
		mejoras.cartas_por_ronda = 3 + gen("g_cartas")
		G.player.stamina_recharge_rate = _aguante_base * (1.0 + 0.15 * mejoras.nivel("aguante"))
		G.player.invulnerability = 3.0
	en_marcha = true
	ui.avisar("SOBREVIVE %d MINUTOS" % int(duracion / 60.0) if vuelta.is_empty() else "PARTIDA RECUPERADA")


func gen(id: String) -> int:
	return 0 if diaria != "" else meta.nivel_gen(id)  # la diaria es igual para todos


## Lo elegido en el menú (una diaria o una partida continuada no lo cambian).
func _preferencias() -> void:
	dificultad = clampi(int(meta.leer("dificultad", 0)), 0, Meta.DIFICULTADES.size() - 1)
	duracion = float(meta.leer("duracion", 1200.0))
	arena = clampi(int(meta.leer("arena", 0)), 0, Meta.ARENAS.size() - 1)
	if not progreso.abierta(arena):
		arena = 0


static func datos_diaria(fecha: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("diaria" + fecha)
	return {"arena": r.randi() % Meta.ARENAS.size(), "parasito": PARASITOS_DIARIA[r.randi() % PARASITOS_DIARIA.size()]}


func jugar_diaria() -> void:
	var fecha := Time.get_date_string_from_system()
	_terminar()
	ui.cerrar_panel()
	G.reset()
	G.rng_seed = "SV" + fecha
	G.selected_parasite = datos_diaria(fecha).parasito
	G.selected_challenge = null
	G.skip_bodymap_anim = true
	RunSaveManager.is_loading_run = false
	_diaria_pendiente = fecha
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scn/main.tscn")


func hay_partida() -> bool:
	return Partida.hay()


func continuar() -> void:
	var d := Partida.leer()
	if d.is_empty():
		Partida.borrar()
		return
	modo = true
	_terminar()
	ui.cerrar_panel()
	Partida.preparar(d)
	_reanudar = d.modo
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scn/main.tscn")


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED and en_marcha:
		Partida.guardar(self)
		if not get_tree().paused:  # al volver te espera la pausa, no los enemigos
			get_parent()._inyectar_accion(&"pause")


## Tras importar un respaldo hay que releer todo, o lo que está en memoria lo pisaría.
func releer() -> void:
	SaveManager.reload()
	RunSaveManager.reload()
	meta.cfg = ConfigFile.new()
	meta.cfg.load(Meta.RUTA)
	progreso = Progreso.new(meta)
	ui.pintar_barra()


func _al_golpear(e, cuanto: float, fuente) -> void:
	if not en_marcha or not is_instance_valid(e):
		return
	var nombre := "Otros"
	if fuente is Object and is_instance_valid(fuente) and fuente.get_script():
		var base: String = fuente.get_script().resource_path.get_file().get_basename()
		nombre = {"bullet": "Balas", "explosion": "Explosiones", "burn_effect": "Quemadura"}.get(base, base.capitalize())
	dano[nombre] = float(dano.get(nombre, 0.0)) + minf(cuanto, float(e.max_hp))


## Líneas «fuente: daño (%)», de más a menos.
func resumen_dano(n := 6) -> Array:
	var total := 0.0
	for k in dano:
		total += float(dano[k])
	var claves := dano.keys()
	claves.sort_custom(func(a, b): return float(dano[a]) > float(dano[b]))
	return claves.slice(0, n).map(func(k): return "%s: %d (%d %%)" % [k, int(dano[k]), roundi(100.0 * float(dano[k]) / maxf(total, 1.0))])


func puntos() -> int:
	return maxi(bajas - gastado, 0)


func _diaria(clave: String, n := 1) -> void:
	for t in progreso.sumar(clave, n):
		ui.avisar("DIARIA: %s (+%d genes)" % [t, Progreso.PREMIO_DIARIA], 2.5)


func _revisar_progreso() -> void:
	for t in progreso.revisar_arena(arena, {"bajas": bajas, "minutos": int(tiempo / 60.0), "cofres": cofres}):
		ui.avisar("MISIÓN: %s (+%d genes)" % [t, Progreso.PREMIO_ARENA], 2.5)
	if diaria == "" and tiempo >= duracion * 0.5 and progreso.dar_estrellas(arena, 1) and progreso.abre(arena):
		ui.avisar("NUEVA ARENA: %s" % ", ".join(progreso.abre(arena)), 3.0)


func _ruta_arena() -> String:
	var nombre: String = Meta.ARENAS[arena][1]
	if "/" in nombre:
		return "res://scn/environ/rooms/%s.tscn" % nombre
	for carpeta in ["hard", "medium", "easy"]:
		var ruta := "res://scn/environ/rooms/skin/%s/%s.tscn" % [carpeta, nombre]
		if ResourceLoader.exists(ruta):
			return ruta
	return "res://scn/environ/rooms/skin/hard/arena.tscn"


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
	if ui:
		ui.hud_visible(false)
		ui.ocultar_aviso()
	if mejoras and mejoras.abierto:
		mejoras.reiniciar()
	for o in objetos():
		o.queue_free()
	_objetos.clear()
	_vivos.clear()
	_jefes_vivos.clear()
	if is_instance_valid(_perseguidor):
		_perseguidor.queue_free()
	if progreso:
		progreso.guardar()


func _apuntar_final(gano: bool) -> Array:
	var r: Dictionary
	if diaria != "":
		r = meta.apuntar_diaria(diaria, tiempo, bajas, gano)
	else:
		r = meta.apuntar(tiempo, bajas, dificultad, gano)
	if gano:
		_logro("victoria")
	var lineas := [
		"Tiempo %02d:%02d · %d bajas · %s" % [int(tiempo) / 60, int(tiempo) % 60, bajas, Meta.DIFICULTADES[dificultad][0]],
		"+%d genes (tienes %d)" % [r.genes, meta.genes()],
	]
	if r.record:
		lineas.append("¡NUEVO RÉCORD!")
	if gano and diaria == "":
		progreso.dar_estrellas(arena, 3 if dificultad > 0 else 2)
	Partida.borrar()
	lineas.append_array(resumen_dano(4))
	return lineas


func _al_menu() -> void:
	get_tree().paused = false
	ui.pintar_barra()
	get_tree().change_scene_to_file("res://scn/ui/start_menus/main_menu.tscn")


func _morir() -> void:
	var lineas := _apuntar_final(false)
	_terminar()
	await get_tree().create_timer(2.0).timeout
	ui.panel_final("HAS CAÍDO", lineas, [["Seguir", func(): pass]])


func _ganar() -> void:
	var lineas := _apuntar_final(true)
	ui.hud_visible(false)
	get_tree().call_group("enemy_bullets", "explode")
	get_tree().paused = true
	ui.panel_final("¡SOBREVIVISTE!", lineas, [
		["Seguir sin fin", func():
			get_tree().paused = false
			sin_fin = true
			ui.avisar("MODO SIN FIN")],
		["Menú principal", func():
			_terminar()
			_al_menu()],
	])


# ---------- bucle ----------

func _physics_process(delta: float) -> void:
	var escena := get_tree().current_scene
	var ruta := escena.scene_file_path if escena else ""
	ui.menu_visible(ruta.ends_with("main_menu.tscn") or ruta.ends_with("player_selection_menu.tscn"))
	var pausado := get_tree().paused
	if pausado and not _estaba_pausado:
		Partida.guardar(self)
	_estaba_pausado = pausado
	if not en_marcha:
		return
	if ruta != "res://scn/main.tscn" or not is_instance_valid(sala) or not is_instance_valid(G.player):
		_terminar()
		return
	if G.player.dead:
		_morir()
		return
	ui.hud_visible(not G.editor.active)
	if G.editor.active != _quietos:  # el juego no se pausa en Organelos: aquí los enemigos se quedan quietos
		_quietos = G.editor.active
		_congelar(_quietos or _congelado > 0.0)
	if _quietos:
		_congelar(true)  # cada cuadro: las crías y los que entran después también
	if _revivir > 0 and G.player.hp <= 1 and G.player.armor <= 0:
		_revivir -= 1
		G.player.heal(G.player.max_hp)
		G.player.invulnerability = 3.0
		get_tree().call_group("enemy_bullets", "explode")
		ui.avisar("¡ESPORA! Segunda vida")
	if G.editor.active or pausado:  # en pausa o eligiendo, el reloj no corre
		return
	var paso := delta * ritmo
	if int((tiempo + paso) / 60.0) > int(tiempo / 60.0):
		_diaria("minutos")
	tiempo += paso
	_guardar -= delta
	if _guardar <= 0.0:
		_guardar = 15.0
		Partida.guardar(self)
		progreso.guardar()
	_revisar_progreso()

	_jefes(paso)
	_efectos(delta, paso)
	_eventos(delta, paso)
	_oleadas(delta)
	_ajustar_rendimiento(delta)
	_retirar_rotos()

	if tiempo >= 300.0:
		_logro("min5")
	if tiempo >= 600.0:
		_logro("min10")
		if dificultad == 2:
			_logro("pesadilla")
	if bajas >= _proxima_carta and not mejoras.abierto and not get_tree().paused:
		_cartas_dadas += 1
		_proxima_carta = bajas + 10 + _cartas_dadas * 4
		mejoras.ofrecer()


func siguiente_jefe() -> float:
	return _jefes_arena[_jefe][0] * duracion - tiempo if _jefe < _jefes_arena.size() else -1.0


func es_ultimo() -> bool:
	return _jefe == _jefes_arena.size() - 1


func jefe_vivo() -> Node:
	for e in _jefes_vivos:
		if is_instance_valid(e) and not e.dead:
			return e
	return null


func objetos() -> Array:
	_objetos = _objetos.filter(func(o): return is_instance_valid(o))
	return _objetos


func _jefes(_paso: float) -> void:
	if _jefe < _jefes_arena.size() and tiempo >= _jefes_arena[_jefe][0] * duracion:
		var j: Array = _jefes_arena[_jefe]
		_jefe += 1
		_aparecer_jefe(j[1], j[2], _jefe == _jefes_arena.size(), _jefe - 1)
	elif not _jefes_pendientes.is_empty():
		var i: int = _jefes_pendientes.pop_front()
		_aparecer_jefe(_jefes_arena[i][1], _jefes_arena[i][2], i == _jefes_arena.size() - 1, i)
	elif sin_fin and tiempo >= duracion + 180.0 * (_jefe - _jefes_arena.size() + 1):
		var j: Array = _jefes_arena[_jefe % _jefes_arena.size()]
		_jefe += 1
		_aparecer_jefe(j[1], j[2] * (1.0 + (tiempo - duracion) / 300.0), false)


func _efectos(delta: float, paso: float) -> void:
	_cura -= paso
	if _cura <= 0.0:
		_cura = CADA_CURA
		Utils.spawn_pickup(load("res://scn/environ/pickups/health_pickup.tscn"), G.player.center_body.global_position, 500.0)
	var n: int = mejoras.nivel("regen")
	if n > 0:
		_regen += delta
		if _regen >= 40.0 - 7.0 * n:
			_regen = 0.0
			G.player.heal(1)
	if "biofilm" in mejoras.evoluciones:
		_biofilm -= delta
		if _biofilm <= 0.0:
			_biofilm = 60.0
			G.player.add_armor(3)
	_furia = maxf(_furia - delta, 0.0)
	if _congelado > 0.0:
		_congelado -= delta
		if _congelado <= 0.0:
			_congelar(_quietos)


func _eventos(_delta: float, paso: float) -> void:
	if _mercader < MERCADER.size() and tiempo >= MERCADER[_mercader] * duracion:
		_mercader += 1
		_soltar("mercader", _punto_cerca(900.0))
		ui.avisar("EL MERCADER está en la arena", 2.5)
	_maldito -= paso
	if _maldito <= 0.0:
		_maldito = duracion * 0.22
		_soltar("maldito", _punto_cerca(1400.0))
	if sin_fin and tiempo >= duracion + 120.0 and not is_instance_valid(_perseguidor):
		_perseguidor = Perseguidor.new()
		_perseguidor.position = _punto_lejos(1800.0)
		G.world.add_child(_perseguidor)
		ui.avisar("¡EL DEPURADOR TE PERSIGUE!", 3.0)
	_especial -= paso
	if _especial <= 0.0:
		_especial = CADA_ESPECIAL
		_oleada_especial(azar.randi() % 3)
	_elite -= paso * (1.0 + 0.15 * mejoras.nivel("suerte"))
	if _elite <= 0.0:
		_elite = CADA_ELITE
		_aparecer_elite()
	_objeto -= paso * (1.0 + 0.2 * mejoras.nivel("suerte"))
	if _objeto <= 0.0:
		_objeto = CADA_OBJETO
		var tipos := ["bomba", "hielo", "botiquin", "furia"]
		_soltar(tipos[azar.randi() % tipos.size()], _punto_cerca(1400.0))


func _oleadas(delta: float) -> void:
	_espera -= delta * minf(ritmo, 4.0)
	if _espera > 0.0:
		return
	var minuto := tiempo / 60.0
	var d: Array = Meta.DIFICULTADES[dificultad]
	var avance := minf(tiempo / (duracion * 0.9), 1.0)
	_espera = lerpf(2.4, 1.0, avance) * d[3] * pow(0.93, maldicion)
	_vivos = _vivos.filter(func(e): return is_instance_valid(e) and not e.dead)
	var maximo := _maximo()
	var tope := int((lerpf(14.0, maximo, avance) + d[2]) * _tope_factor)
	var hay := _vivos.size() + _pendientes
	# Con la sala medio vacía se rellena de golpe hasta la mitad del tope, para que no haya ratos sin nadie.
	var cuantos := mini(maxi(2 + int(tiempo / (duracion * 0.2)), tope / 2 - hay), tope - hay)
	if hay < tope / 2:
		_espera = minf(_espera, 1.0)
	for i in cuantos:
		_aparecer_enemigo(_elegir(), _punto_lejos(1200.0))


func _maximo() -> float:
	return 28.0 if OS.get_name() == "Android" else 36.0


## Las oleadas especiales y élites no pasan de este tope (crías de otros enemigos incluidas).
func _lleno() -> bool:
	_vivos = _vivos.filter(func(e): return is_instance_valid(e) and not e.dead)
	return _vivos.size() + _pendientes >= int((_maximo() + 8.0 + Meta.DIFICULTADES[dificultad][2]) * _tope_factor)


## Red de seguridad: si la física de algo revienta (posición no numérica) se quita antes de que
## contagie al resto y hunda los FPS.
func _retirar_rotos() -> void:
	for e in _vivos:
		if is_instance_valid(e) and not e.dead and is_instance_valid(e.center_body) and not e.center_body.global_position.is_finite():
			push_warning("survivor: roto enemigo %s" % e.scene_file_path.get_file())
			e.queue_free()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.global_position.is_finite():
			push_warning("survivor: roto recogible %s" % p.scene_file_path.get_file())
			p.queue_free()


## Puntos para una formación: se descartan los que la pared juntaría (dos enemigos encima revientan la física).
func _separados(puntos: Array) -> Array:
	var r: Array = []
	for p in puntos:
		var q := _en_sala(p)
		if r.all(func(o): return o.distance_to(q) > 320.0):
			r.append(q)
	return r


## Si el aparato no llega, menos enemigos a la vez; si sobra, vuelven.
func _ajustar_rendimiento(delta: float) -> void:
	_revision_fps -= delta
	if _revision_fps > 0.0 or DisplayServer.get_name() == "headless":
		return
	_revision_fps = 3.0
	var fps := Engine.get_frames_per_second()
	if fps < 45.0:
		_tope_factor = maxf(_tope_factor - 0.15, 0.4)
	elif fps > 55.0:
		_tope_factor = minf(_tope_factor + 0.05, 1.0)


# ---------- enemigos ----------

## Elige entre los enemigos que ya "tocan" por vida; los últimos desbloqueados salen más.
func _elegir() -> PackedScene:
	if Meta.ARENAS[arena][2]:  # órgano: se van sumando de los más débiles a los más duros
		var parte := lerpf(0.25, 1.0, minf(tiempo / (duracion * 0.85), 1.0))
		var hasta := clampi(ceili(_reserva.size() * parte), mini(3, _reserva.size()), _reserva.size())
		return _reserva[maxi(azar.randi() % hasta, azar.randi() % hasta)][1]
	var tope_vida := lerpf(130.0, 2200.0, minf(tiempo / (duracion * 0.85), 1.0))
	var n := 0
	while n < _reserva.size() and _reserva[n][0] <= tope_vida:
		n += 1
	n = maxi(n, 1)
	return _reserva[maxi(azar.randi() % n, azar.randi() % n)][1]


func _en_sala(p: Vector2) -> Vector2:
	return NavigationServer2D.map_get_closest_point(sala.get_world_2d().navigation_map, p)


func _punto_lejos(distancia: float) -> Vector2:
	return sala.get_random_point_away_from(G.player.center_body.global_position, distancia)


func _punto_cerca(distancia: float) -> Vector2:
	return _en_sala(G.player.center_body.global_position + Vector2.from_angle(azar.randf() * TAU) * distancia)


func _aparecer_enemigo(escena: PackedScene, punto: Vector2, elite := false) -> void:
	if _lleno():
		return
	var serie := _serie
	var circulo = load("res://scn/environ/room_base/spawn_circle.tscn").instantiate()
	circulo.global_position = punto
	G.world.add_child(circulo)
	_pendientes += 1
	await circulo.finished
	if serie != _serie or not is_instance_valid(sala):
		return
	_pendientes -= 1
	var organo: int = Meta.ARENAS[arena][2]
	var e := _meter(escena, punto, (0.5 + tiempo / duracion) * (Organos.ORGANOS[organo][0] if organo else 1.0), elite)
	_vivos.append(e)
	if _congelado > 0.0 or _quietos:
		e.ai.active = false


func _dano_total() -> float:
	return 1.0 + 0.12 * mejoras.nivel("dano") + 0.06 * gen("g_dano") + (0.4 if "necrosis" in mejoras.evoluciones else 0.0)


func _adn_total() -> float:
	return 1.0 + 0.15 * mejoras.nivel("genes") + 0.1 * gen("g_adn")


func _meter(escena: PackedScene, punto: Vector2, vida: float, elite := false) -> Node:
	var e = escena.instantiate()
	# más daño del jugador = enemigos con menos vida: así vale para cualquier arma del juego
	e.hp *= vida * float(Meta.DIFICULTADES[dificultad][1]) / _dano_total() * (4.0 if elite else 1.0) * (1.0 + 0.15 * maldicion)
	e.hp *= _por_organo()
	e.dna_reward = e.dna_reward * 1.3 * _adn_total() * (3.0 if elite else 1.0)
	e.room = sala
	e.check_for_free_spawn_space = true
	e.global_position = punto
	e.enemy_spawned.connect(func(hijo): _vivos.append(hijo))
	if elite:
		e.modulate = Color(2.0, 1.5, 0.4)
		e.set_meta(&"port_cofre", 1)
	G.level_generator.add_child(e)
	return e


## El juego ya multiplica la vida según el órgano (hasta x5,5 en el cerebro), pensando en un cuerpo que ha
## ido creciendo nivel tras nivel. Aquí se empieza de cero en cada arena: queda una subida suave (+12 % por órgano).
func _por_organo() -> float:
	var extra := float(G.level_number - 1)
	var del_juego := 1.0 + extra * (G.enemy_hp_level_scaling_mult - (0.0 if G.daily_run else float(G.game_difficulty)) * 0.1)
	return (1.0 + 0.12 * extra) / maxf(del_juego, 0.1)


func _aparecer_elite() -> void:
	if tiempo < 50.0:
		return
	_aparecer_enemigo(_elegir(), _punto_lejos(1200.0), true)
	ui.avisar("ÉLITE: suelta un cofre", 2.0)


func _aparecer_jefe(nombre: String, vida: float, ultimo: bool, indice := -1) -> void:
	ui.avisar("JEFE FINAL" if ultimo else "¡JEFE!")
	var e := _meter(load("res://scn/enemies/%s.tscn" % nombre), _punto_lejos(1800.0), vida)
	e.set_meta(&"port_cofre", 3)
	if indice >= 0:
		e.set_meta(&"port_jefe", indice)
	_vivos.append(e)
	_jefes_vivos.append(e)
	if ultimo:
		_final = e


func _oleada_especial(cual: int) -> void:
	if tiempo < 80.0 or _reserva.is_empty():
		return
	var centro: Vector2 = G.player.center_body.global_position
	match cual:
		0:
			ui.avisar("¡ENJAMBRE!", 2.0)
			var chicos := _reserva.filter(func(r): return r[0] <= 55.0)
			for i in 14:
				var r: Array = chicos[azar.randi() % chicos.size()] if chicos else _reserva[0]
				_aparecer_enemigo(r[1], _punto_lejos(1100.0))
		1:
			ui.avisar("¡CERCO!", 2.0)
			var escena := _elegir()
			for q in _separados(range(8).map(func(i): return centro + Vector2.from_angle(TAU * i / 8.0) * 1500.0)):
				_aparecer_enemigo(escena, q)
		2:
			ui.avisar("¡ESTAMPIDA!", 2.0)
			var lado := Vector2.from_angle(azar.randf() * TAU)
			var escena := _elegir()
			for q in _separados(range(7).map(func(i): return centro + lado * 1700.0 + lado.orthogonal() * (i - 3) * 360.0)):
				_aparecer_enemigo(escena, q)


func _al_morir_enemigo(e) -> void:
	if not en_marcha:
		return
	bajas += 1
	_diaria("bajas")
	if e in _jefes_vivos:
		_diaria("jefes")
	if bajas >= 200:
		_logro("bajas200")
	if bajas >= 1000:
		_logro("bajas1000")
	if e.has_meta(&"port_cofre"):
		_soltar("cofre", _en_sala(e.center_body.global_position), int(e.get_meta(&"port_cofre")))
	if e == _final and not sin_fin:
		_final = null
		_ganar.call_deferred()


# ---------- cofres y objetos ----------

func _soltar(tipo: String, punto: Vector2, premios := 1) -> void:
	var o := Objeto.new()
	o.tipo = tipo
	o.premios = premios
	o.position = punto
	o.cogido.connect(func(t): _coger(t, o.premios))
	G.world.add_child.call_deferred(o)
	_objetos.append(o)


func _coger(tipo: String, premios: int) -> void:
	if not en_marcha:
		return
	match tipo:
		"mercader":
			panel_mercader()
		"maldito":
			panel_maldito()
		"cofre":
			_abrir_cofre(premios)
		"bomba":
			ui.avisar("¡BOMBA!", 1.5)
			get_tree().call_group("enemy_bullets", "explode")
			for e in _vivos.duplicate():
				if is_instance_valid(e) and not e.dead and e.is_node_ready():  # los que aún no entran, no
					if e in _jefes_vivos:
						e.hp *= 0.85
					else:
						e.die()
		"hielo":
			ui.avisar("¡CONGELADOS!", 1.5)
			_congelado = 5.0
			_congelar(true)
		"botiquin":
			G.player.heal(2)
		"furia":
			ui.avisar("¡FURIA!", 1.5)
			_furia = 10.0


func _congelar(si: bool) -> void:
	for e in _vivos:
		if is_instance_valid(e) and not e.dead and e.is_node_ready() and not e in _jefes_vivos:
			e.ai.active = not si


## Un cofre da una o varias mejoras al azar (más si es de jefe).
func _abrir_cofre(premios: int) -> void:
	cofres += 1
	_diaria("cofres")
	if cofres >= 5:
		_logro("cofres5")
	var cuantos := premios
	if premios == 1 and azar.randf() < 0.1 + 0.05 * mejoras.nivel("suerte"):
		cuantos = 3
	var dados: Array = []
	for i in cuantos:
		var op: Array = mejoras.opciones(1)
		if op.is_empty():
			G.player.heal(2)
			break
		mejoras.aplicar(op[0])
		dados.append(mejoras.nombre(op[0]))
	ui.avisar("COFRE: " + ", ".join(dados))


# ---------- mercader y cofre maldito ----------

const VENTA := [["cura", "Curar 3 de vida", 30], ["escudo", "2 de armadura", 40], ["mejora", "Una mejora al azar", 60], ["bomba", "Bomba ya", 35]]

func panel_mercader() -> void:
	get_tree().paused = true
	var botones: Array = []
	for v in VENTA:
		botones.append(["%s  ·  %d bajas" % [v[1], v[2]], func(): comprar(v[0], v[2])])
	botones.append(["Salir", func(): get_tree().paused = false])
	ui.panel_final("MERCADER", ["Pagas con bajas. Tienes %d." % puntos()], botones)


func comprar(que: String, precio: int) -> void:
	if puntos() >= precio:
		gastado += precio
		_diaria("mercader")
		match que:
			"cura":
				G.player.heal(3)
			"escudo":
				G.player.add_armor(2)
			"mejora":
				var op: Array = mejoras.opciones(1)
				if op:
					mejoras.aplicar(op[0])
					ui.avisar("COMPRADO: " + mejoras.nombre(op[0]), 2.0)
			"bomba":
				_coger("bomba", 1)
	else:
		ui.avisar("Te faltan bajas", 1.5)
	panel_mercader()


func panel_maldito() -> void:
	get_tree().paused = true
	ui.panel_final("COFRE MALDITO", ["3 mejoras, pero los enemigos tienen +15 % de vida y salen antes."], [
		["Aceptar la maldición", func():
			get_tree().paused = false
			maldicion += 1
			_diaria("maldito")
			_abrir_cofre(3)],
		["Dejarlo", func(): get_tree().paused = false],
	])


# ---------- mejoras ----------

func _al_mejorar(id: String) -> void:
	if not en_marcha or not is_instance_valid(G.player):
		return
	match id:
		"vida":
			G.player.max_hp += 1
			G.player.heal(1)
		"escudo":
			G.player.add_armor(1)
		"aguante":
			G.player.stamina_recharge_rate = _aguante_base * (1.0 + 0.15 * mejoras.nivel("aguante"))
		"dano", "necrosis":
			# los que ya están en la arena también notan la mejora
			var ahora := _dano_total()
			var antes := ahora - (0.12 if id == "dano" else 0.4)
			for e in _vivos:
				if is_instance_valid(e) and not e.dead:
					e.hp *= antes / ahora
	if mejoras.EVOLUCIONES.has(id):
		_logro("evolucion")


func _al_tick_jugador(p) -> void:
	if not en_marcha:
		return
	p.speed *= 1.0 + 0.08 * mejoras.nivel("velocidad") + 0.04 * gen("g_velocidad")
	p.pickup_range_mult *= 1.0 + 0.3 * mejoras.nivel("iman")


func _al_tick_arma(arma) -> void:
	if not en_marcha:
		return
	var mas: float = 1.0 + 0.09 * mejoras.nivel("cadencia") + (0.35 if "frenesi" in mejoras.evoluciones else 0.0)
	arma.attack_speed_bonus_mult /= mas * (2.0 if _furia > 0.0 else 1.0)


func _logro(id: String) -> void:
	if meta.lograr(id):
		ui.avisar("LOGRO: %s" % Meta.LOGROS[id][0], 2.5)
