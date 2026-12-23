extends RefCounted
## Arenas que se abren en cadena, estrellas por arena, misiones de cada arena y 3 diarias.

const Meta := preload("res://port/survivor/meta.gd")
const POR_ARENA := [["bajas", 150, "150 bajas en una partida"], ["minutos", 10, "Aguanta 10 minutos"], ["cofres", 3, "Abre 3 cofres en una partida"]]
const DIARIAS := [["bajas", 300, "Consigue 300 bajas"], ["cofres", 4, "Abre 4 cofres"], ["minutos", 15, "Juega 15 minutos"],
		["jefes", 2, "Mata 2 jefes"], ["mercader", 1, "Compra al mercader"], ["maldito", 1, "Acepta un cofre maldito"]]
const PREMIO_ARENA := 30
const PREMIO_DIARIA := 50

var meta: RefCounted
var _dia := {}       # clave -> acumulado de hoy (se escribe con guardar())


func _init(m: RefCounted) -> void:
	meta = m
	# quien ya jugaba antes de esta versión conserva todas las arenas abiertas
	if not meta.leer("progreso", false):
		for i in Meta.DIFICULTADES.size():
			if float(meta.leer("record_tiempo%d" % i, 0.0)) > 0.0:
				meta.poner("arenas_abiertas", true)
		meta.poner("progreso", true)
	if str(meta.leer("dia", "")) == _hoy():
		_dia = meta.leer("dia_cuenta", {}).duplicate()


static func _hoy() -> String:
	return Time.get_date_string_from_system()


func abierta(arena: int) -> bool:
	return arena == 0 or bool(meta.leer("arenas_abiertas", false)) or estrellas(arena) > 0 or estrellas(anterior(arena)) > 0


## La que hay que superar: la cadena de arenas mixtas sigue igual y la de órganos sale del Coliseo.
static func anterior(arena: int) -> int:
	return 0 if arena == 5 else arena - 1


## La que se abre al superar esta (para avisar).
func abre(arena: int) -> Array:
	var r: Array = []
	for i in Meta.ARENAS.size():
		if i > 0 and anterior(i) == arena:
			r.append(Meta.ARENAS[i][0])
	return r


func estrellas(arena: int) -> int:
	return int(meta.leer("estrellas_%d" % arena, 0))


## 1: aguantar la mitad · 2: ganar · 3: ganar en Difícil o Pesadilla. Devuelve true si mejora.
func dar_estrellas(arena: int, n: int) -> bool:
	if n <= estrellas(arena):
		return false
	meta.poner("estrellas_%d" % arena, n)
	return true


func diarias() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(_hoy())
	var pool := DIARIAS.duplicate()
	var salen: Array = []
	for i in 3:
		salen.append(pool.pop_at(r.randi() % pool.size()))
	return salen


func llevas(clave: String) -> int:
	return int(_dia.get(clave, 0))


## Suma a las diarias. Devuelve los textos de las que se acaban de cumplir.
func sumar(clave: String, n := 1) -> Array:
	if str(meta.leer("dia", "")) != _hoy():
		_dia = {}
		meta.poner("dia", _hoy())
	_dia[clave] = llevas(clave) + n
	var hechas: Array = []
	for d in diarias():
		var id := "diaria_%s_%s" % [_hoy(), d[0]]
		if d[0] == clave and llevas(clave) >= d[1] and not meta.leer(id, false):
			meta.poner(id, true)
			meta.poner("genes", meta.genes() + PREMIO_DIARIA)
			hechas.append(d[2])
	return hechas


func hecha_diaria(clave: String) -> bool:
	return bool(meta.leer("diaria_%s_%s" % [_hoy(), clave], false))


func guardar() -> void:
	meta.poner("dia_cuenta", _dia)


## Comprueba las misiones de la arena con lo que va de partida.
func revisar_arena(arena: int, datos: Dictionary) -> Array:
	var hechas: Array = []
	for m in POR_ARENA:
		var id := "mision_%d_%s" % [arena, m[0]]
		if int(datos.get(m[0], 0)) >= m[1] and not meta.leer(id, false):
			meta.poner(id, true)
			meta.poner("genes", meta.genes() + PREMIO_ARENA)
			hechas.append(m[2])
	return hechas


func hecha_arena(arena: int, clave: String) -> bool:
	return bool(meta.leer("mision_%d_%s" % [arena, clave], false))
