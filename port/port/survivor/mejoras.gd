extends CanvasLayer
## Cartas de mejora: cada tantas bajas la partida se pausa y eliges 1 de 3 pasivas. También las evoluciones.

signal elegida(id: String)

# id: [nombre, descripción, nivel máximo, color]
const CARTAS := {
	"dano": ["Toxinas", "+12 % de daño", 8, Color("e0563f")],
	"cadencia": ["Metabolismo", "+9 % de cadencia", 6, Color("e8a33a")],
	"velocidad": ["Flagelo", "+8 % de velocidad", 5, Color("46b4d8")],
	"vida": ["Citoplasma", "+1 de vida máxima y cura 1", 6, Color("5fc46a")],
	"escudo": ["Cápsula", "+1 de armadura", 6, Color("b9c4cf")],
	"iman": ["Quimiotaxis", "+30 % de alcance de recogida", 4, Color("b978e0")],
	"regen": ["Mitosis", "Recuperas 1 de vida cada tanto", 4, Color("e878a8")],
	"aguante": ["Glucógeno", "La carga vuelve 15 % antes", 5, Color("d8d24a")],
	"genes": ["Plásmido", "+15 % de ADN de los enemigos", 5, Color("5f8ee8")],
	"suerte": ["Mutágeno", "Más élites con premio y más objetos", 4, Color("4ad8a8")],
}
# al tener las dos al máximo aparece la evolución
const EVOLUCIONES := {
	"necrosis": ["Necrosis", "+40 % de daño extra", ["dano", "genes"], Color("ff2f2f")],
	"frenesi": ["Frenesí", "+35 % de cadencia extra", ["cadencia", "aguante"], Color("ff9a1f")],
	"biofilm": ["Biopelícula", "+3 de armadura cada minuto", ["escudo", "vida"], Color("e8f0ff")],
}

var niveles := {}
var evoluciones := []
var abierto := false
var cartas_por_ronda := 3
var azar := RandomNumberGenerator.new()
var _caja: VBoxContainer


func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


var automatico := false      # elegir la carta sin preguntar (Ajustes)


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.72)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	_caja = VBoxContainer.new()
	_caja.add_theme_constant_override("separation", 28)
	centro.add_child(_caja)


func reiniciar() -> void:
	niveles.clear()
	evoluciones.clear()
	if abierto:
		_cerrar()


func nivel(id: String) -> int:
	return niveles.get(id, 0)


## Hasta `n` cartas elegibles; las evoluciones disponibles van primero.
func opciones(n := 3) -> Array:
	var evo := []
	for id in EVOLUCIONES:
		var req: Array = EVOLUCIONES[id][2]
		if not id in evoluciones and nivel(req[0]) >= CARTAS[req[0]][2] and nivel(req[1]) >= CARTAS[req[1]][2]:
			evo.append(id)
	var normales := CARTAS.keys().filter(func(id): return nivel(id) < CARTAS[id][2])
	for i in range(normales.size() - 1, 0, -1):
		var k := azar.randi() % (i + 1)
		var t = normales[i]
		normales[i] = normales[k]
		normales[k] = t
	return (evo + normales).slice(0, n)


func ofrecer(titulo := "ELIGE UNA MEJORA") -> void:
	var lista := opciones(cartas_por_ronda)
	if lista.is_empty() or abierto:
		return
	abierto = true
	for c in _caja.get_children():
		c.queue_free()
	var t := Label.new()
	t.text = titulo
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 52)
	_caja.add_child(t)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 32)
	_caja.add_child(fila)
	var primera: Button = null
	for id in lista:
		var b := _carta(id)
		fila.add_child(b)
		if primera == null:
			primera = b
	visible = true
	get_tree().paused = true
	# un instante sin poder pulsar, para que el dedo que apuntaba no elija sin querer
	await get_tree().create_timer(0.35, true, false, true).timeout
	for b in fila.get_children():
		if is_instance_valid(b):
			b.disabled = false
	if is_instance_valid(primera):
		primera.grab_focus()
	if automatico and abierto:  # la primera de la lista: las evoluciones van delante
		elegir(lista[0])


func _carta(id: String) -> Button:
	var es_evo := EVOLUCIONES.has(id)
	var d: Array = EVOLUCIONES[id] if es_evo else CARTAS[id]
	var color: Color = d[3]
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(400, 440)
	b.disabled = true
	b.focus_mode = Control.FOCUS_ALL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 34)
	var pie := "¡EVOLUCIÓN!" if es_evo else "Nivel %d de %d" % [nivel(id) + 1, d[2]]
	b.text = "%s\n\n%s\n\n%s" % [d[0].to_upper(), d[1], pie]
	for estado in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = color.darkened(0.55 if estado in ["hover", "pressed"] else 0.72)
		s.border_color = Color.WHITE if estado == "focus" else color
		s.set_border_width_all(6)
		s.set_corner_radius_all(22)
		s.set_content_margin_all(20)
		if estado == "focus":
			s.draw_center = false
		b.add_theme_stylebox_override(estado, s)
	b.pressed.connect(elegir.bind(id))
	return b


func elegir(id: String) -> void:
	aplicar(id)
	_cerrar()


## Sube la mejora (sin pantalla): la usan las cartas y los cofres.
func aplicar(id: String) -> void:
	if EVOLUCIONES.has(id):
		evoluciones.append(id)
	else:
		niveles[id] = nivel(id) + 1
	elegida.emit(id)


func nombre(id: String) -> String:
	return EVOLUCIONES[id][0] if EVOLUCIONES.has(id) else CARTAS[id][0]


func _cerrar() -> void:
	abierto = false
	visible = false
	get_tree().paused = false
