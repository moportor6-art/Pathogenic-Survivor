extends CanvasLayer
## Controles táctiles del port (twin-stick): mitad izquierda = joystick de movimiento, mitad derecha =
## joystick de apuntado (dispara al apuntar, como el modo "disparar con el stick derecho" del mando) y botones.
## Actúa como un mando: pulsa las mismas acciones (left/right/up/down, aim_*, dodge…) con su intensidad.
## Solo aparece en pantallas táctiles (o con --tactil) y durante la partida; en menús y en el editor de
## organelos los toques funcionan como siempre (ratón emulado).

const RADIO := 120.0          # recorrido del joystick (px del viewport 1920x1080)
const ZONA_MUERTA := 0.15
const MOVER := [&"left", &"right", &"up", &"down"]
const APUNTAR := [&"aim_left", &"aim_right", &"aim_up", &"aim_down"]
## Botones: acción, texto, posición relativa al borde inferior derecho (o superior si y < 0), radio
const BOTONES := [
	[&"dodge", "Esquivar", Vector2(-150, -400), 74],
	[&"activate", "Activar", Vector2(-330, -470), 62],
	[&"activate_secondary", "Activar 2", Vector2(-120, -580), 56],
	[&"interact", "Usar", Vector2(-480, -560), 52],
	[&"editor", "Organelos", Vector2(-110, 90), 50],
	[&"pause", "Pausa", Vector2(-250, 90), 44],
	[&"port_auto", "Auto", Vector2(-390, 90), 44],  # enciende/apaga el apuntado automático
]
const MARGEN_CAMARA := 110.0  # px del viewport: hueco mínimo para la cámara en Android

var activo := false        # hay pantalla táctil (o --tactil)
var _visible_juego := false
var _sticks := {}          # índice de toque -> {lado, centro, pos}
var _botones_toque := {}   # índice de toque -> acción
var _dibujo: Control
var auto_apuntar := true
var escala := 1.0            # tamaño de los botones
var opacidad := 1.0
var jefes_primero := false
var zurdo := false           # botones a la izquierda y joystick de movimiento a la derecha
var desplazados := {}        # acción -> cuánto se ha movido ese botón
var editando := false
var _arrastre := {}          # índice de toque -> acción que se arrastra
var _auto_activo := false   # las acciones de apuntado las está pulsando el automático


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	activo = DisplayServer.is_touchscreen_available() or "--tactil" in OS.get_cmdline_user_args()
	_dibujo = Control.new()
	_dibujo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dibujo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dibujo.draw.connect(_pintar)
	add_child(_dibujo)
	# Aquí y no como autoload propio: así llega por el actualizador sin reinstalar.
	var survivor: Node = load("res://port/survivor.gd").new()
	survivor.name = "PortSurvivor"
	add_child.call_deferred(survivor)
	if activo:
		get_tree().node_added.connect(_al_entrar)


## Hueco (izquierda, derecha) que hay que dejar libre por la cámara del teléfono, en px del viewport.
func margen_camara() -> Vector2:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--borde="):  # pruebas
			return Vector2.ONE * float(a.substr(8))
	if OS.get_name() != "Android":
		return Vector2.ZERO
	var zona := DisplayServer.get_display_safe_area()
	var ventana := DisplayServer.window_get_size()
	var escala := maxf(get_viewport().get_final_transform().get_scale().x, 0.01)
	var izq := zona.position.x / escala
	var der := maxf(ventana.x - zona.end.x, 0) / escala
	# La cámara puede quedar a cualquier lado según cómo se gire el teléfono.
	return Vector2(maxf(izq, MARGEN_CAMARA), maxf(der, MARGEN_CAMARA))


## Paneles del juego pegados a los bordes: se meten hacia dentro al aparecer.
func _al_entrar(n: Node) -> void:
	if not n is Control:
		return
	var padre := String(n.get_parent().name)
	var lado := 0
	if (n.name == &"MarginContainer" and padre == "LoadoutMenu") or n.name == &"PlayerMinimap" \
			or (n.name == &"Stats" and padre == "CanvasLayer2"):
		lado = -1
	elif n.name == &"ChallengeMargin":
		lado = 1
	if lado != 0:
		_apartar.call_deferred(n, lado)


func _apartar(c: Control, lado: int) -> void:
	if not is_instance_valid(c) or c.has_meta(&"port_apartado"):
		return
	c.set_meta(&"port_apartado", true)
	var m := margen_camara()
	if lado < 0:
		var ancho := c.offset_right - c.offset_left
		c.offset_left += m.x
		c.offset_right = c.offset_left + ancho
	else:
		c.offset_right -= m.y


func en_partida() -> bool:
	if not activo or not is_instance_valid(G.main) or not is_instance_valid(G.player):
		return false
	if get_tree().paused:
		return false
	if is_instance_valid(G.editor) and G.editor.active:
		return false
	return not G.player.dead


func _process(_delta: float) -> void:
	var v := en_partida()
	if v != _visible_juego:
		_visible_juego = v
		if not v:
			_soltar_todo()
	_dibujo.visible = v or editando
	_dibujo.modulate.a = opacidad
	if v:
		_apuntado_automatico()
		_dibujo.queue_redraw()


## Sin dedo en el stick derecho: apunta (y por tanto dispara) al enemigo vivo más cercano en pantalla.
func _apuntado_automatico() -> void:
	for s in _sticks.values():
		if s.lado == "apuntar":
			_auto_activo = false  # manda el dedo
			return
	var objetivo = _enemigo_cercano() if auto_apuntar else null
	if objetivo == null:
		_dejar_de_apuntar()
		return
	_modo_mando()
	_auto_activo = true
	var v: Vector2 = (objetivo - G.player.center_body.global_position).normalized()
	var fuerza := [maxf(-v.x, 0), maxf(v.x, 0), maxf(-v.y, 0), maxf(v.y, 0)]
	for k in 4:
		if fuerza[k] > 0.01:
			Input.action_press(APUNTAR[k], fuerza[k])
		else:
			Input.action_release(APUNTAR[k])


func _dejar_de_apuntar() -> void:
	if _auto_activo:
		_auto_activo = false
		for a in APUNTAR:
			Input.action_release(a)


## Posición del enemigo vivo y visible más cercano, o null.
func _enemigo_cercano() -> Variant:
	var desde: Vector2 = G.player.center_body.global_position
	var mejor = null
	var d := INF
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e is Node2D or not e.is_visible_in_tree() or e.get("dead") == true:
			continue
		var cuerpo = e.get_aim_body() if e.has_method(&"get_aim_body") else e
		if not is_instance_valid(cuerpo):
			continue
		var p: Vector2 = cuerpo.global_position
		var en_pantalla: Vector2 = cuerpo.get_viewport().get_canvas_transform() * p
		if not cuerpo.get_viewport_rect().has_point(en_pantalla):
			continue
		var dd := desde.distance_squared_to(p)
		if jefes_primero and e.is_in_group(&"boss"):
			dd *= 0.001
		if dd < d:
			d = dd
			mejor = p
	return mejor


func _tam() -> Vector2:
	return _dibujo.get_viewport_rect().size


func _pos_boton(b: Array) -> Vector2:
	var t := _tam()
	var p: Vector2 = b[2]
	var r := Vector2(t.x + p.x - margen_camara().y, (t.y + p.y) if p.y < 0 else p.y)
	if zurdo:
		r.x = t.x - r.x
	r += desplazados.get(String(b[0]), Vector2.ZERO)
	return r.clamp(Vector2.ONE * 40.0, t - Vector2.ONE * 40.0)


## Editor de controles: arrastra cada botón; «Listo» guarda y «Restaurar» vuelve al original.
func editar(si: bool) -> void:
	editando = si
	_arrastre.clear()
	_soltar_todo()
	layer = 130 if si else 90
	if not si:
		var s = get_node("PortSurvivor")
		s.meta.poner("desplazados", desplazados)
	_dibujo.visible = si
	_dibujo.queue_redraw()


func _zona_edicion(cual: int) -> Rect2:
	return Rect2(_tam().x * 0.5 + (-330.0 if cual == 0 else 30.0), 140, 300, 90)


func _input_edicion(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed:
			_arrastre.erase(event.index)
		elif _zona_edicion(0).has_point(event.position):
			editar(false)
		elif _zona_edicion(1).has_point(event.position):
			desplazados = {}
		else:
			for b in BOTONES:
				if event.position.distance_to(_pos_boton(b)) <= b[3] * escala * 1.25:
					_arrastre[event.index] = b
					break
	elif event is InputEventScreenDrag and _arrastre.has(event.index):
		var k := String(_arrastre[event.index][0])
		desplazados[k] = desplazados.get(k, Vector2.ZERO) + event.relative
	_dibujo.queue_redraw()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if editando:
		_input_edicion(event)
		return
	if not _visible_juego:
		return
	# El ratón emulado de los toques no debe mover la mira ni cambiar a modo ratón.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_tocar(event.index, event.position)
		else:
			_levantar(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if _sticks.has(event.index):
			_sticks[event.index].pos = event.position
			_aplicar_stick(_sticks[event.index])
		get_viewport().set_input_as_handled()


func _tocar(i: int, p: Vector2) -> void:
	_modo_mando()
	for b in BOTONES:
		if p.distance_to(_pos_boton(b)) <= b[3] * escala * 1.25:
			if b[0] == &"port_auto":
				auto_apuntar = not auto_apuntar
				return
			_botones_toque[i] = b[0]
			Input.action_press(b[0])
			if b[0] == &"pause" or b[0] == &"editor":  # estas abren menús: un toque basta
				_inyectar_accion(b[0])
			return
	var lado := "mover" if (p.x < _tam().x * 0.5) != zurdo else "apuntar"
	for s in _sticks.values():
		if s.lado == lado:
			return
	_sticks[i] = {"lado": lado, "centro": p, "pos": p}


func _levantar(i: int) -> void:
	if _botones_toque.has(i):
		Input.action_release(_botones_toque[i])
		_botones_toque.erase(i)
	if _sticks.has(i):
		var s = _sticks[i]
		_sticks.erase(i)
		for a in (MOVER if s.lado == "mover" else APUNTAR):
			Input.action_release(a)


func _aplicar_stick(s: Dictionary) -> void:
	var d: Vector2 = s.pos - s.centro
	if d.length() > RADIO:  # el centro sigue al dedo si se pasa del recorrido
		s.centro = s.pos - d.normalized() * RADIO
		d = s.pos - s.centro
	var v := d / RADIO
	var acciones: Array = MOVER if s.lado == "mover" else APUNTAR
	var fuerza := [maxf(-v.x, 0), maxf(v.x, 0), maxf(-v.y, 0), maxf(v.y, 0)]
	for k in 4:
		if fuerza[k] > ZONA_MUERTA:
			Input.action_press(acciones[k], fuerza[k])
		else:
			Input.action_release(acciones[k])


## Pantalla táctil = como un mando: mira con el stick derecho y dispara al apuntar.
func _modo_mando() -> void:
	if not G.gamepad or G.uses_mouse:
		G.gamepad = true
		G.uses_mouse = false
		SignalBus.input_mode_changed.emit()
	G.right_stick_mode = G.RightStickMode.SHOOT
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _inyectar_accion(a: StringName) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	Input.parse_input_event(e)
	var e2 := InputEventAction.new()
	e2.action = a
	Input.parse_input_event.call_deferred(e2)


func _soltar_todo() -> void:
	_auto_activo = false
	for a in MOVER + APUNTAR:
		Input.action_release(a)
	for a in _botones_toque.values():
		Input.action_release(a)
	_sticks.clear()
	_botones_toque.clear()


func _pintar() -> void:
	var c := Color(1, 1, 1, 0.22)
	var fuente := ThemeDB.fallback_font
	if editando:
		_dibujo.draw_rect(Rect2(Vector2.ZERO, _tam()), Color(0, 0, 0, 0.75))
		for i in 2:
			var z := _zona_edicion(i)
			_dibujo.draw_rect(z, Color(1, 1, 1, 0.2))
			_dibujo.draw_string(fuente, z.position + Vector2(0, 56), ["Listo", "Restaurar"][i], HORIZONTAL_ALIGNMENT_CENTER, z.size.x, 34)
		_dibujo.draw_string(fuente, Vector2(0, 110), "Arrastra cada botón donde quieras", HORIZONTAL_ALIGNMENT_CENTER, _tam().x, 30)
	for s in _sticks.values():
		_dibujo.draw_circle(s.centro, RADIO, Color(1, 1, 1, 0.10))
		_dibujo.draw_arc(s.centro, RADIO, 0, TAU, 48, c, 3.0)
		_dibujo.draw_circle(s.pos, 46, Color(1, 1, 1, 0.35))
	for b in BOTONES:
		var p := _pos_boton(b)
		var pulsado: bool = b[0] in _botones_toque.values() or (b[0] == &"port_auto" and auto_apuntar)
		_dibujo.draw_circle(p, b[3] * escala, Color(1, 1, 1, 0.30 if pulsado else 0.14))
		_dibujo.draw_arc(p, b[3] * escala, 0, TAU, 40, c, 3.0)
		var tam := 22
		var w := fuente.get_string_size(b[1], HORIZONTAL_ALIGNMENT_CENTER, -1, tam).x
		_dibujo.draw_string(fuente, p + Vector2(-w / 2.0, tam * 0.35), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1, 0.8))
