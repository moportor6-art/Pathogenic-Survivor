extends RefCounted
## Guardar y continuar una partida de Supervivencia. El cuerpo, las mutaciones y los organelos se guardan y
## restauran con el propio guardado del juego; lo del modo (reloj, cartas, jefes…) va aparte.

const RUTA := "user://port_partida.json"
const CAMPOS := ["tiempo", "bajas", "cofres", "sin_fin", "_jefe", "_proxima_carta", "_cartas_dadas", "_revivir",
		"duracion", "arena", "dificultad", "maldicion", "gastado", "_mercader", "_maldito", "dano"]


static func hay() -> bool:
	return FileAccess.file_exists(RUTA)


static func borrar() -> void:
	if hay():
		DirAccess.remove_absolute(RUTA)


static func guardar(s: Node) -> void:
	if not s.en_marcha or not is_instance_valid(G.player) or G.player.dead:
		return
	var modo_datos := {"niveles": s.mejoras.niveles, "evoluciones": s.mejoras.evoluciones}
	for k in CAMPOS:
		modo_datos[k] = s.get(k)
	var d := {"seed": G.rng_seed, "selected_parasite": G.selected_parasite, "modo": modo_datos,
			"player": RunSaveManager._save_player(), "plasmids": RunSaveManager._save_plasmids(),
			"antibiotics": RunSaveManager._save_antibiotics(), "stash": RunSaveManager._save_stash()}
	if is_instance_valid(G.editor):
		d["rerolls_available"] = G.editor.rerolls_available
	var f := FileAccess.open(RUTA + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(RUTA + ".tmp", RUTA)


static func leer() -> Dictionary:
	if not hay():
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
	return d if d is Dictionary and d.has("player") and d.has("modo") else {}


## Deja el juego preparado para cargar esa partida al entrar en la escena principal.
static func preparar(d: Dictionary) -> void:
	G.reset()
	G.rng_seed = str(d.seed)
	G.selected_parasite = int(d.selected_parasite)
	G.selected_challenge = null
	G.skip_bodymap_anim = true
	RunSaveManager._cached_run_data = d.duplicate(true)
	RunSaveManager.is_loading_run = true


static func aplicar(s: Node, m: Dictionary) -> void:
	for k in CAMPOS:
		if not m.has(k):
			continue
		var v = m[k]
		if typeof(s.get(k)) == TYPE_INT:
			v = int(v)
		s.set(k, v)
	for id in m.get("niveles", {}):
		s.mejoras.niveles[id] = int(m.niveles[id])
	for id in m.get("evoluciones", []):
		s.mejoras.evoluciones.append(str(id))
