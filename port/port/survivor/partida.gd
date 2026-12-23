extends RefCounted
## Guardar y continuar una partida de Supervivencia. El cuerpo, las mutaciones y los organelos se guardan y
## restauran con el propio guardado del juego; lo del modo (reloj, cartas, jefes…) va aparte.

const RUTA := "user://port_partida.json"
const CAMPOS := ["tiempo", "bajas", "cofres", "sin_fin", "_jefe", "_proxima_carta", "_cartas_dadas", "_revivir",
		"duracion", "arena", "dificultad", "maldicion", "gastado", "_mercader", "_maldito", "dano", "diaria"]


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
	if s.mejoras.abierto:  # carta en pantalla sin elegir: al volver se ofrece otra vez
		modo_datos["_proxima_carta"] = s.bajas
		modo_datos["_cartas_dadas"] = s._cartas_dadas - 1
	# jefes que siguen vivos (o por reaparecer) y premios sin recoger
	var jefes: Array = s._jefes_pendientes.duplicate()
	for e in s._jefes_vivos:
		if is_instance_valid(e) and not e.dead and e.has_meta(&"port_jefe"):
			jefes.append(e.get_meta(&"port_jefe"))
	modo_datos["jefes"] = jefes
	modo_datos["suelo"] = s.objetos().filter(func(o): return o.tipo in ["cofre", "mercader", "maldito"]).map(func(o): return [o.tipo, o.premios])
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
	s._jefes_pendientes = m.get("jefes", []).map(func(i): return int(i))
	for o in m.get("suelo", []):
		s._soltar(str(o[0]), s._punto_cerca(900.0), int(o[1]))
	for id in m.get("evoluciones", []):
		s.mejoras.evoluciones.append(str(id))
