extends RefCounted
## Lo que se guarda entre partidas (user://port_survivor.cfg): opciones, genes, récords y logros.

const RUTA := "user://port_survivor.cfg"
const DIFICULTADES := [
	# nombre, vida enemiga, enemigos extra, ritmo de aparición, genes
	["Normal", 1.0, 0, 1.0, 1.0],
	["Difícil", 1.4, 6, 0.85, 1.5],
	["Pesadilla", 2.0, 10, 0.7, 2.0],
]
# [nombre, sala, órgano]. Órgano 0 = mezcla de enemigos de todo el juego (las cinco primeras).
const ARENAS := [["Coliseo", "arena", 0], ["Cripta", "newrooms_56", 0], ["Llanura", "newrooms_68", 0], ["Laberinto", "newrooms_80", 0], ["Cauce", "newrooms_83", 0],
	["Piel", "skin/hard/mp_arena", 1], ["Intestino", "intestine/medium/newrooms_142", 2], ["Estómago", "stomach/hard/newrooms_25", 3],
	["Hígado", "liver/medium/newrooms_8", 4], ["Pulmones", "lungs/medium/newrooms_282", 5], ["Corazón", "heart/medium/newrooms_195", 6],
	["Cerebro", "brain/medium/newrooms_249", 7]]
# id: [nombre, descripción, nivel máximo, coste base]
const GENES := {
	"g_dano": ["Virulencia", "+6 % de daño", 5, 40],
	"g_vida": ["Membrana", "+1 de vida máxima", 3, 80],
	"g_velocidad": ["Motilidad", "+4 % de velocidad", 5, 40],
	"g_adn": ["Replicación", "+10 % de ADN", 5, 50],
	"g_cartas": ["Variación", "Una cuarta carta para elegir", 1, 300],
	"g_revivir": ["Espora", "Una vez por partida, al quedar al límite te recuperas entero", 1, 400],
}
# id: [nombre, descripción, premio en genes]
const LOGROS := {
	"min5": ["Incubación", "Aguanta 5 minutos", 25],
	"min10": ["Infección", "Aguanta 10 minutos", 50],
	"victoria": ["Pandemia", "Mata al jefe final", 150],
	"bajas200": ["Contagio", "200 bajas en una partida", 40],
	"bajas1000": ["Plaga", "1000 bajas en una partida", 120],
	"evolucion": ["Mutante", "Consigue una evolución", 60],
	"cofres5": ["Saqueador", "Abre 5 cofres en una partida", 40],
	"pesadilla": ["Cepa resistente", "Aguanta 10 minutos en Pesadilla", 100],
}

var cfg := ConfigFile.new()


func _init() -> void:
	cfg.load(RUTA)


func leer(clave: String, def: Variant) -> Variant:
	return cfg.get_value("survivor", clave, def)


func poner(clave: String, valor: Variant) -> void:
	cfg.set_value("survivor", clave, valor)
	cfg.save(RUTA)


func genes() -> int:
	return int(leer("genes", 0))


func nivel_gen(id: String) -> int:
	return int(leer(id, 0))


func coste(id: String) -> int:
	return int(GENES[id][3]) * (nivel_gen(id) + 1)


func comprar(id: String) -> bool:
	if nivel_gen(id) >= GENES[id][2] or genes() < coste(id):
		return false
	var c := coste(id)
	poner("genes", genes() - c)
	poner(id, nivel_gen(id) + 1)
	return true


func logrado(id: String) -> bool:
	return bool(leer("logro_" + id, false))


## Devuelve true solo la primera vez.
func lograr(id: String) -> bool:
	if logrado(id):
		return false
	poner("logro_" + id, true)
	poner("genes", genes() + int(LOGROS[id][2]))
	return true


## Apunta el final de una partida; devuelve los genes ganados y si hay récord.
func apuntar(tiempo: float, bajas: int, dificultad: int, gano: bool) -> Dictionary:
	var ganados := int((bajas / 10.0 + tiempo / 60.0 * 2.0 + (50.0 if gano else 0.0)) * float(DIFICULTADES[dificultad][4]))
	poner("genes", genes() + ganados)
	var record := false
	if tiempo > float(leer("record_tiempo%d" % dificultad, 0.0)):
		poner("record_tiempo%d" % dificultad, tiempo)
		record = true
	if bajas > int(leer("record_bajas%d" % dificultad, 0)):
		poner("record_bajas%d" % dificultad, bajas)
		record = true
	return {"genes": ganados, "record": record}


## La diaria no cuenta para los récords normales: guarda la mejor marca de ese día.
func apuntar_diaria(fecha: String, tiempo: float, bajas: int, gano: bool) -> Dictionary:
	var ganados := int(bajas / 10.0 + tiempo / 60.0 * 2.0 + (50.0 if gano else 0.0))
	poner("genes", genes() + ganados)
	var record: bool = str(leer("diaria_fecha", "")) != fecha or bajas > int(leer("diaria_bajas", 0))
	if record:
		poner("diaria_fecha", fecha)
		poner("diaria_bajas", bajas)
		poner("diaria_tiempo", tiempo)
	return {"genes": ganados, "record": record}
