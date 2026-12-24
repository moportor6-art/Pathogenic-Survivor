extends Node
## Lo que se hacía a mano y puede hacerlo el juego (cada cosa se apaga en Ajustes) y la confirmación de mutaciones
## en táctil: tocar una carta enseña el detalle; solo se aprende al pulsar «Aprender».

const MOVER := [&"left", &"right", &"up", &"down"]

var s: Node                    # el modo survivor
var t: CanvasLayer             # controles táctiles
var confirmar := true
var activar := true
var esquivar := true
var cartas := false
var mover := false
var _espera_activar := 0.0
var _espera_esquivar := 0.0
var _moviendo := false


func _ready() -> void:
	confirmar = bool(s.meta.leer("confirmar_mutacion", true))
	activar = bool(s.meta.leer("auto_activar", true))
	esquivar = bool(s.meta.leer("auto_esquivar", true))
	cartas = bool(s.meta.leer("auto_cartas", false))
	mover = bool(s.meta.leer("auto_mover", false))
	s.mejoras.automatico = cartas


func poner(cual: String, v: bool) -> void:
	set(cual, v)
	s.meta.poner("confirmar_mutacion" if cual == "confirmar" else "auto_" + cual, v)
	s.mejoras.automatico = cartas


func _process(delta: float) -> void:
	_vigilar_editor()
	_espera_activar -= delta
	_espera_esquivar -= delta
	if not t.en_partida() or t.en_mapa():  # con el mapa abierto el stick lo desplaza
		_quieto()
		return
	if activar and _espera_activar <= 0.0 and t._enemigo_cercano() != null:
		_espera_activar = 0.6
		_pulsar(&"activate")
		_pulsar(&"activate_secondary")
	if esquivar and _espera_esquivar <= 0.0 and _bala_encima():
		_espera_esquivar = 0.6
		_pulsar(&"dodge")
	_mover_solo()


func _pulsar(a: StringName) -> void:
	if Input.is_action_pressed(a):  # lo está pulsando el dedo
		return
	t.pulsos += 1
	t.proteger()
	Input.action_press(a)
	get_tree().create_timer(0.12, true, false, true).timeout.connect(func():
		t.pulsos -= 1
		t.proteger()
		if not a in t._botones_toque.values():
			Input.action_release(a))


func _bala_encima() -> bool:
	var p: Vector2 = G.player.center_body.global_position
	for b in get_tree().get_nodes_in_group(&"enemy_bullets"):
		if b is Node2D and b.is_visible_in_tree() and p.distance_squared_to(b.global_position) < 130.0 * 130.0:
			return true
	return false


## Solo en Supervivencia y sin dedo en el stick: se aleja de lo cercano y, si no hay peligro, va por objetos.
func _mover_solo() -> void:
	var dedo: bool = t._sticks.values().any(func(k): return k.lado == "mover")
	if not mover or not s.en_marcha or dedo:
		_quieto()
		return
	var p: Vector2 = G.player.center_body.global_position
	var v := Vector2.ZERO
	for grupo in [&"enemy", &"enemy_bullets"]:
		for e in get_tree().get_nodes_in_group(grupo):
			if not e is Node2D or not e.is_visible_in_tree() or e.get("dead") == true:
				continue
			var d: Vector2 = p - e.global_position
			var l := d.length()
			if l < 700.0 and l > 1.0:
				v += d / l * (1.0 - l / 700.0)
	if v.length() < 0.15:
		var mejor := INF
		for o in s.objetos():
			var d: Vector2 = o.global_position - p
			if d.length() < mejor:
				mejor = d.length()
				v = d.normalized()
	if v.length() < 0.15:  # nada cerca ni que recoger: en círculo, para no quedarse parado
		v = Vector2.from_angle(Time.get_ticks_msec() / 1000.0 * 0.6)
	v = v.normalized()
	_moviendo = true
	var fuerza := [maxf(-v.x, 0), maxf(v.x, 0), maxf(-v.y, 0), maxf(v.y, 0)]
	for k in 4:
		if fuerza[k] > 0.01:
			Input.action_press(MOVER[k], fuerza[k])
		else:
			Input.action_release(MOVER[k])


func _quieto() -> void:
	if not _moviendo:
		return
	_moviendo = false
	if t._sticks.values().any(func(k): return k.lado == "mover"):
		return
	for a in MOVER:
		Input.action_release(a)


# ---------- mutaciones con confirmación ----------

## El editor se crea en cada partida: se le cambian las conexiones de las cartas, sin tocar sus archivos.
func _vigilar_editor() -> void:
	if not t.activo:
		return
	var ed = G.editor
	if not is_instance_valid(ed) or ed.has_meta(&"port_confirmar") or not ed.is_node_ready() or ed.mutation_buttons.size() < 4:
		return
	ed.set_meta(&"port_confirmar", true)
	for i in ed.mutation_buttons.size():
		_cambiar(ed.mutation_buttons[i], &"_on_mutation_pressed", _tocar_carta.bind(ed, i))
	var boton: BaseButton = ed.get_node("%ConfirmButton")
	if "text" in boton:
		ed.set_meta(&"port_texto", boton.text)
	_cambiar(boton, &"_on_confirm_pressed", _aprender.bind(ed))
	_cambiar(ed.get_node("%RerollButton"), &"_on_reroll_button_pressed", _cambiar_cartas.bind(ed))


func _cambiar(boton: BaseButton, metodo: StringName, nuevo: Callable) -> void:
	for c in boton.pressed.get_connections():
		if c.callable.get_method() == metodo:
			boton.pressed.disconnect(c.callable)
			boton.pressed.connect(nuevo)
			return


func _rotulo(ed, texto: String) -> void:
	var boton = ed.get_node("%ConfirmButton")
	if ed.has_meta(&"port_texto"):
		boton.text = texto if texto != "" else str(ed.get_meta(&"port_texto"))


func _tocar_carta(ed, i: int) -> void:
	# las evoluciones ya piden confirmar en el juego original
	if not confirmar or ed._is_evolution_slot_active() or ed.mutations[i] == null:
		_rotulo(ed, "")
		ed._on_mutation_pressed(i)
		return
	if ed.state != G.EditorState.ACTIVE or ed.pending_mutation_index == i:
		return
	if ed.pending_mutation_index >= 0:
		ed._revert_pending_selection()
	ed._set_pending_mutation(i)
	_rotulo(ed, "Aprender")


func _aprender(ed) -> void:
	var i: int = ed.pending_mutation_index
	if i < 0 or ed._is_evolution_slot_active():
		ed._on_confirm_pressed()
		return
	ed.pending_mutation_index = -1
	ed._commit_plain_mutation(i)  # lo mismo que hacía el primer toque en el original


func _cambiar_cartas(ed) -> void:
	if ed.pending_mutation_index >= 0 and not ed._is_evolution_slot_active():
		ed._revert_pending_selection()
	ed._on_reroll_button_pressed()
