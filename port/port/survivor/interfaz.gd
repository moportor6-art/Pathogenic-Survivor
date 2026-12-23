extends CanvasLayer
## Todo lo que se ve del modo survivor fuera de las cartas: barra del menú, paneles, HUD y finales.

const Meta := preload("res://port/survivor/meta.gd")
const Respaldo := preload("res://port/survivor/respaldo.gd")

var s: Node                  # el modo survivor
var _tema: Theme             # el del menú de Pathogenic: lo del port se ve como el juego
var _lista: Node             # MainButtons del menú principal, con nuestros botones dentro
var _desde_super := false    # genes, logros y ajustes abiertos desde «Supervivencia»
var _barra: HBoxContainer
var _hud: Control
var _aviso: Label
var _panel: CenterContainer
var _caja: VBoxContainer
var _serie_aviso := 0
var _ver_dano: Button       # «Daño de la partida», solo en la pausa


func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if ResourceLoader.exists("res://scn/ui/pause_theme.tres"):
		_tema = load("res://scn/ui/pause_theme.tres")
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.visible = false
	_hud.draw.connect(_pintar_hud)
	add_child(_hud)
	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 56)
	_aviso.add_theme_constant_override("outline_size", 12)
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.anchor_right = 1.0
	_aviso.offset_top = 230
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.visible = false
	add_child(_aviso)
	_barra = HBoxContainer.new()
	_barra.anchor_left = 0.5
	_barra.anchor_right = 0.5
	_barra.offset_top = 12
	_barra.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_barra.add_theme_constant_override("separation", 12)
	_barra.visible = false
	add_child(_barra)
	_panel = CenterContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var marco := PanelContainer.new()
	var estilo := StyleBoxFlat.new()  # solo si no está el tema del juego
	estilo.bg_color = Color(0.05, 0.02, 0.07, 0.95)
	estilo.border_color = Color("8a4fbf")
	estilo.set_border_width_all(4)
	estilo.set_corner_radius_all(20)
	estilo.set_content_margin_all(28)
	if _tema == null:
		marco.add_theme_stylebox_override("panel", estilo)
	_panel.add_child(marco)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 12)
	marco.add_child(_caja)
	for c in [_hud, _aviso, _barra, _panel]:
		c.theme = _tema
	_ver_dano = _boton("Daño de la partida (Y)", panel_dano)
	_ver_dano.theme = _tema
	_ver_dano.position = Vector2(140, 40)
	_ver_dano.visible = false
	add_child(_ver_dano)
	pintar_barra()


func _process(_delta: float) -> void:
	_ver_dano.visible = s.en_marcha and get_tree().paused and not _panel.visible and not s.mejoras.abierto \
			and is_instance_valid(G.editor) and not G.editor.active


func panel_dano() -> void:
	_abrir("DAÑO DE LA PARTIDA")
	var lineas: Array = s.resumen_dano(8)
	for l in lineas if lineas else ["Todavía no has hecho daño"]:
		_caja.add_child(_texto(l, 28))
	_caja.add_child(_boton("Cerrar", cerrar_panel))


func _boton(texto: String, accion: Callable, tam := 30) -> Button:
	var b := Button.new()
	if ResourceLoader.exists("res://scn/ui/p_button.gd"):  # el botón del juego: sonido y foco
		b.set_script(load("res://scn/ui/p_button.gd"))
	b.text = texto
	b.add_theme_font_size_override("font_size", tam)
	b.custom_minimum_size = Vector2(0, 70)
	b.pressed.connect(accion)
	return b


func _texto(texto: String, tam := 32) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func pintar_barra() -> void:
	for c in _barra.get_children():
		_barra.remove_child(c)
		c.queue_free()
	var m = s.meta
	_barra.add_child(_boton("Modo: SURVIVOR" if s.modo else "Modo: CLÁSICO", s.cambiar_modo))
	if s.modo:
		_barra.add_child(_boton(Meta.DIFICULTADES[s.dificultad][0], func(): _girar("dificultad", Meta.DIFICULTADES.size())))
		_barra.add_child(_boton("Arena: " + Meta.ARENAS[s.arena][0], _girar_arena))
		_barra.add_child(_boton("Genes: %d" % m.genes(), panel_genes))
		_barra.add_child(_boton("Logros", panel_logros))
	_barra.add_child(_boton("Ajustes", panel_ajustes))
	_pintar_menu()


func _girar(clave: String, total: int) -> void:
	s.set(clave, (int(s.get(clave)) + 1) % total)
	s.meta.poner(clave, s.get(clave))
	pintar_barra()


## En el menú principal los botones van dentro de la lista del juego; en las demás pantallas, la barra.
func menu_visible(v: bool) -> void:
	var dentro := v and _meter_en_menu()
	_barra.visible = v and not dentro and not _panel.visible


func _meter_en_menu() -> bool:
	var e := get_tree().current_scene
	if e == null or not e.scene_file_path.ends_with("main_menu.tscn"):
		return false
	if is_instance_valid(_lista) and e.is_ancestor_of(_lista):
		return true
	_lista = e.find_child("MainButtons", true, false)
	if _lista == null:
		return false
	var jugar := _lista.get_node_or_null("PlayButton")
	var pos: int = jugar.get_index() + 1 if jugar else 0
	for par in [["PortContinuar", s.continuar], ["PortModo", s.cambiar_modo], ["PortSupervivencia", _abrir_segun_modo]]:
		var b := _boton("", par[1])
		b.remove_theme_font_size_override("font_size")  # el mismo tamaño que los del juego
		b.custom_minimum_size = Vector2.ZERO
		b.name = par[0]
		_lista.add_child(b)
		_lista.move_child(b, pos)
		pos += 1
	_pintar_menu()
	return true


func _pintar_menu() -> void:
	if not is_instance_valid(_lista):
		return
	var modo := _lista.get_node_or_null("PortModo")
	if modo:
		var c := _lista.get_node("PortContinuar")
		c.text = "Seguir Survivor"
		c.visible = s.hay_partida()
		modo.text = "Modo: Survivor" if s.modo else "Modo: Clásico"
		_lista.get_node("PortSupervivencia").text = "Survivor" if s.modo else "Ajustes táctiles"


func _abrir_segun_modo() -> void:
	if s.modo:
		panel_supervivencia()
	else:
		_desde_super = false
		panel_ajustes()


func panel_supervivencia() -> void:
	_abrir("SURVIVOR")
	_desde_super = true
	_caja.add_child(_boton(Meta.DIFICULTADES[s.dificultad][0], func():
		_girar("dificultad", Meta.DIFICULTADES.size())
		panel_supervivencia()))
	_caja.add_child(_boton("Arena: %s  %s" % [Meta.ARENAS[s.arena][0], "★".repeat(s.progreso.estrellas(s.arena))], func():
		_girar_arena()
		panel_supervivencia()))
	_caja.add_child(_boton("Duración: %d min" % int(s.duracion / 60.0), func():
		s.duracion = s.DURACIONES[(s.DURACIONES.find(s.duracion) + 1) % s.DURACIONES.size()]
		s.meta.poner("duracion", s.duracion)
		panel_supervivencia()))
	var hoy := Time.get_date_string_from_system()
	var d: Dictionary = s.datos_diaria(hoy)
	var marca := "  (%d bajas)" % int(s.meta.leer("diaria_bajas", 0)) if str(s.meta.leer("diaria_fecha", "")) == hoy else ""
	_caja.add_child(_boton("Diaria: %s%s" % [Meta.ARENAS[d.arena][0], marca], s.jugar_diaria))
	_caja.add_child(_boton("Misiones", panel_misiones))
	_caja.add_child(_boton("Genes: %d" % s.meta.genes(), panel_genes))
	_caja.add_child(_boton("Logros", panel_logros))
	_caja.add_child(_boton("Ajustes", panel_ajustes))
	_caja.add_child(_boton("Volver", func():
		_desde_super = false
		_volver()))


func cerrar_panel() -> void:
	_panel.visible = false


func _en_dos_columnas() -> void:
	var rejilla := GridContainer.new()
	rejilla.columns = 2
	rejilla.add_theme_constant_override("h_separation", 12)
	rejilla.add_theme_constant_override("v_separation", 12)
	var botones := _caja.get_children().filter(func(c): return c is Button)
	for b in botones:
		_caja.remove_child(b)
		rejilla.add_child(b)
	_caja.add_child(rejilla)


func _abrir(titulo: String) -> void:
	for c in _caja.get_children():
		_caja.remove_child(c)
		c.queue_free()
	_caja.add_child(_texto(titulo, 56))
	_caja.add_child(HSeparator.new())
	_panel.visible = true
	_barra.visible = false
	_enfocar.call_deferred()


## Con mando o teclado: el primer botón queda marcado.
func _enfocar() -> void:
	if not _panel.visible or (Input.get_connected_joypads().is_empty() and OS.get_name() == "Android"):
		return
	for b in _caja.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion():
			b.grab_focus()
			return


## B o Esc cierran el panel; Y o Tab abren el daño en la pausa.
func _input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed(&"ui_cancel"):
		for b in _caja.find_children("*", "Button", true, false):
			if b.text in ["Volver", "Salir", "Dejarlo", "Cerrar"]:
				get_viewport().set_input_as_handled()
				b.pressed.emit()
				return
	if _ver_dano.visible and ((event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y) \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB)):
		get_viewport().set_input_as_handled()
		panel_dano()


func _volver() -> void:
	_panel.visible = false
	pintar_barra()
	if _desde_super:
		panel_supervivencia()


## Solo pasa por las arenas abiertas; cada una se abre aguantando media partida en la anterior.
func _girar_arena() -> void:
	var i: int = s.arena
	for n in Meta.ARENAS.size():
		i = (i + 1) % Meta.ARENAS.size()
		if s.progreso.abierta(i):
			break
	if i == s.arena:
		avisar("Aguanta media partida para abrir la siguiente arena", 2.5)
	s.arena = i
	s.meta.poner("arena", i)
	pintar_barra()


func panel_misiones() -> void:
	var p = s.progreso
	_abrir("MISIONES")
	_caja.add_child(_texto("Hoy (+%d genes cada una)" % p.PREMIO_DIARIA, 30))
	for d in p.diarias():
		_caja.add_child(_texto("%s %s  %d/%d" % ["[X]" if p.hecha_diaria(d[0]) else "[  ]", d[2], mini(p.llevas(d[0]), d[1]), d[1]], 26))
	_caja.add_child(_texto("%s  %s (+%d genes)" % [Meta.ARENAS[s.arena][0], "★".repeat(p.estrellas(s.arena)), p.PREMIO_ARENA], 30))
	for m in p.POR_ARENA:
		_caja.add_child(_texto("%s %s" % ["[X]" if p.hecha_arena(s.arena, m[0]) else "[  ]", m[2]], 26))
	_caja.add_child(_boton("Volver", _volver))


func panel_genes() -> void:
	var m = s.meta
	_abrir("GENES PERMANENTES · tienes %d" % m.genes())
	for id in Meta.GENES:
		var d: Array = Meta.GENES[id]
		var n: int = m.nivel_gen(id)
		var precio: String = "COMPLETO" if n >= d[2] else "%d genes" % m.coste(id)
		var b := _boton("%s  %d/%d  ·  %s  ·  %s" % [d[0], n, d[2], d[1], precio], func():
			if m.comprar(id):
				panel_genes(), 28)
		b.disabled = n >= d[2] or m.genes() < m.coste(id)
		_caja.add_child(b)
	_caja.add_child(_boton("Volver", _volver))


func panel_logros() -> void:
	var m = s.meta
	_abrir("LOGROS")
	for id in Meta.LOGROS:
		var d: Array = Meta.LOGROS[id]
		var l := _texto("%s  %s — %s  (+%d genes)" % ["[X]" if m.logrado(id) else "[  ]", d[0], d[1], d[2]], 28)
		l.modulate = Color("7fe08a") if m.logrado(id) else Color(0.75, 0.75, 0.75)
		_caja.add_child(l)
	var dif: int = s.dificultad
	var t := int(m.leer("record_tiempo%d" % dif, 0.0))
	_caja.add_child(_texto("Récord en %s: %02d:%02d · %d bajas" % [Meta.DIFICULTADES[dif][0], t / 60, t % 60, m.leer("record_bajas%d" % dif, 0)], 28))
	_caja.add_child(_boton("Volver", _volver))


func panel_ajustes() -> void:
	var m = s.meta
	var t = get_parent().get_parent()  # controles táctiles
	_abrir("AJUSTES")
	_caja.add_child(_boton("Tamaño de botones: %d %%" % roundi(t.escala * 100), func():
		t.escala = 0.8 if t.escala >= 1.39 else t.escala + 0.2
		m.poner("escala_botones", t.escala)
		panel_ajustes()))
	_caja.add_child(_boton("Opacidad de controles: %d %%" % roundi(t.opacidad * 100), func():
		t.opacidad = 0.4 if t.opacidad >= 0.99 else t.opacidad + 0.2
		m.poner("opacidad", t.opacidad)
		panel_ajustes()))
	_caja.add_child(_boton("Auto apuntado: " + ("jefes primero" if t.jefes_primero else "el más cercano"), func():
		t.jefes_primero = not t.jefes_primero
		m.poner("jefes_primero", t.jefes_primero)
		panel_ajustes()))
	var a: Node = s.get_node("PortAutomatico")
	for par in [["confirmar", "Confirmar mutaciones"], ["activar", "Activar habilidades solo"], ["esquivar", "Esquivar balas solo"],
			["cartas", "Elegir cartas solo"], ["mover", "Moverse solo (Survivor)"]]:
		var clave: String = par[0]
		var puesto: bool = a.get(clave)
		_caja.add_child(_boton("%s: %s" % [par[1], "SÍ" if puesto else "NO"], func():
			a.poner(clave, not puesto)
			panel_ajustes(), 28))
	_caja.add_child(_boton("Controles: mover botones", func():
		cerrar_panel()
		t.editar(true), 28))
	_caja.add_child(_boton("Diestro / zurdo: " + ("ZURDO" if t.zurdo else "DIESTRO"), func():
		t.zurdo = not t.zurdo
		m.poner("zurdo", t.zurdo)
		panel_ajustes(), 28))
	_caja.add_child(_boton("Exportar guardado", func(): Respaldo.exportar(avisar), 28))
	_caja.add_child(_boton("Importar guardado", func(): Respaldo.importar(avisar, s.releer), 28))
	_caja.add_child(_boton("Volver", _volver))
	_en_dos_columnas()


## Panel de final: botones = [[texto, Callable], …]
func panel_final(titulo: String, lineas: Array, botones: Array) -> void:
	_desde_super = false
	_abrir(titulo)
	for l in lineas:
		_caja.add_child(_texto(l))
	for b in botones:
		var accion: Callable = b[1]
		_caja.add_child(_boton(b[0], func():
			_panel.visible = false
			accion.call()))


func avisar(texto: String, segundos := 3.0) -> void:
	_serie_aviso += 1
	var serie := _serie_aviso
	_aviso.text = texto
	_aviso.visible = true
	await get_tree().create_timer(segundos, false).timeout
	if serie == _serie_aviso:
		_aviso.visible = false


func ocultar_aviso() -> void:
	_serie_aviso += 1
	_aviso.visible = false


func hud_visible(v: bool) -> void:
	_hud.visible = v
	if v:
		_hud.queue_redraw()


func _escribir(p: Vector2, texto: String, tam: int, color := Color.WHITE, ancho := -1.0) -> void:
	var f: Font = _tema.default_font if _tema else ThemeDB.fallback_font
	var alin := HORIZONTAL_ALIGNMENT_CENTER if ancho > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	_hud.draw_string_outline(f, p, texto, alin, ancho, tam, 8, Color.BLACK)
	_hud.draw_string(f, p, texto, alin, ancho, tam, color)


func _pintar_hud() -> void:
	var tam := _hud.size
	var cx := tam.x * 0.5
	var t := int(s.tiempo)
	# progreso hasta el minuto 20, con las marcas de los jefes
	var w := 620.0
	var barra := Rect2(cx - w / 2, 12, w, 16)
	_hud.draw_rect(barra, Color(0, 0, 0, 0.6))
	_hud.draw_rect(Rect2(barra.position, Vector2(w * clampf(s.tiempo / s.duracion, 0, 1), 16)), Color("b04adf"))
	for j in s.JEFES:
		var x: float = barra.position.x + w * j[0]
		_hud.draw_rect(Rect2(x - 3, 8, 6, 24), Color("ff5a5a"))
	_escribir(Vector2(cx - 400, 74), "%02d:%02d   Bajas %d" % [t / 60, t % 60, s.bajas], 44, Color.WHITE, 800)
	var falta: float = s.siguiente_jefe()
	if falta >= 0.0:
		_escribir(Vector2(cx - 300, 108), "%s en %d:%02d" % ["Jefe final" if s.es_ultimo() else "Jefe", int(falta) / 60, int(falta) % 60], 26, Color("ffb0b0"), 600)
	var jefe = s.jefe_vivo()
	if jefe != null:
		var frac := clampf(float(jefe.hp) / maxf(float(jefe.max_hp), 1.0), 0, 1)
		_hud.draw_rect(Rect2(cx - 450, 122, 900, 18), Color(0, 0, 0, 0.6))
		_hud.draw_rect(Rect2(cx - 450, 122, 900 * frac, 18), Color("e03c3c"))
	# mejoras que llevas
	var y := 620.0
	var izq: float = get_parent().get_parent().margen_camara().x + 20.0
	for id in s.mejoras.niveles:
		_escribir(Vector2(izq, y), "%s %d" % [s.mejoras.nombre(id), s.mejoras.niveles[id]], 22, s.mejoras.CARTAS[id][3])
		y -= 26
	for id in s.mejoras.evoluciones:
		_escribir(Vector2(izq, y), s.mejoras.nombre(id).to_upper(), 24, s.mejoras.EVOLUCIONES[id][3])
		y -= 28
	# flechas hacia cofres y objetos que no se ven
	var vista: Transform2D = G.player.get_viewport().get_canvas_transform()
	var zona := Rect2(Vector2.ZERO, tam).grow(-60)
	for o in s.objetos():
		var p: Vector2 = vista * o.global_position
		if zona.has_point(p):
			continue
		var dir := (p - tam / 2).normalized()
		var q := p.clamp(zona.position, zona.end)
		_hud.draw_colored_polygon(PackedVector2Array([q + dir * 28, q + dir.rotated(2.4) * 26, q + dir.rotated(-2.4) * 26]), o.color)
