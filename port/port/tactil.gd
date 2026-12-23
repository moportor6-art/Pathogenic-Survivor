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
]

var activo := false        # hay pantalla táctil (o --tactil)
var _visible_juego := false
var _sticks := {}          # índice de toque -> {lado, centro, pos}
var _botones_toque := {}   # índice de toque -> acción
var _dibujo: Control


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	activo = DisplayServer.is_touchscreen_available() or "--tactil" in OS.get_cmdline_user_args()
	_dibujo = Control.new()
	_dibujo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dibujo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dibujo.draw.connect(_pintar)
	add_child(_dibujo)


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
	_dibujo.visible = v
	if v:
		_dibujo.queue_redraw()


func _tam() -> Vector2:
	return _dibujo.get_viewport_rect().size


func _pos_boton(b: Array) -> Vector2:
	var t := _tam()
	var p: Vector2 = b[2]
	return Vector2(t.x + p.x, (t.y + p.y) if p.y < 0 else p.y)


func _input(event: InputEvent) -> void:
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
		if p.distance_to(_pos_boton(b)) <= b[3] * 1.25:
			_botones_toque[i] = b[0]
			Input.action_press(b[0])
			if b[0] == &"pause" or b[0] == &"editor":  # estas abren menús: un toque basta
				_inyectar_accion(b[0])
			return
	var lado := "mover" if p.x < _tam().x * 0.5 else "apuntar"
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
	for a in MOVER + APUNTAR:
		Input.action_release(a)
	for a in _botones_toque.values():
		Input.action_release(a)
	_sticks.clear()
	_botones_toque.clear()


func _pintar() -> void:
	var c := Color(1, 1, 1, 0.22)
	var fuente := ThemeDB.fallback_font
	for s in _sticks.values():
		_dibujo.draw_circle(s.centro, RADIO, Color(1, 1, 1, 0.10))
		_dibujo.draw_arc(s.centro, RADIO, 0, TAU, 48, c, 3.0)
		_dibujo.draw_circle(s.pos, 46, Color(1, 1, 1, 0.35))
	for b in BOTONES:
		var p := _pos_boton(b)
		var pulsado: bool = b[0] in _botones_toque.values()
		_dibujo.draw_circle(p, b[3], Color(1, 1, 1, 0.30 if pulsado else 0.14))
		_dibujo.draw_arc(p, b[3], 0, TAU, 40, c, 3.0)
		var tam := 22
		var w := fuente.get_string_size(b[1], HORIZONTAL_ALIGNMENT_CENTER, -1, tam).x
		_dibujo.draw_string(fuente, p + Vector2(-w / 2.0, tam * 0.35), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1, 0.8))
