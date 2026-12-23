extends RefCounted
## Exportar e importar el guardado (juego y port) como un .zip, para pasarlo entre el PC y el móvil.
## No incluye tu pathogenic.pck, las capas del actualizador ni los registros.

const FUERA := ["juego", "capas", "logs", "shader_cache", "vulkan", "videos"]
const TMP := "user://respaldo.zip"


static func _archivos(carpeta: String, salida: Array) -> void:
	for d in DirAccess.get_directories_at("user://" + carpeta):
		if carpeta == "" and d in FUERA:
			continue
		_archivos(carpeta.path_join(d) if carpeta else d, salida)
	for f in DirAccess.get_files_at("user://" + carpeta):
		var r := carpeta.path_join(f) if carpeta else f
		if not r.get_extension() in ["pck", "zip", "tmp", "parte"] and r != "arrancando":
			salida.append(r)


static func empaquetar(destino := TMP) -> int:
	var z := ZIPPacker.new()
	if z.open(destino) != OK:
		return 0
	var lista: Array = []
	_archivos("", lista)
	for r in lista:
		z.start_file(r)
		z.write_file(FileAccess.get_file_as_bytes("user://" + r))
		z.close_file()
	z.close()
	return lista.size()


## Solo rutas relativas y fuera de las carpetas prohibidas.
static func segura(r: String) -> bool:
	if r.is_absolute_path() or ".." in r or "\\" in r or ":" in r or r.ends_with("/"):
		return false
	return not r.get_slice("/", 0) in FUERA and not r.get_extension() in ["pck", "gd", "gdc", "so", "dll", "exe"]


static func desempaquetar(origen: String) -> int:
	var z := ZIPReader.new()
	if z.open(origen) != OK:
		return 0
	var n := 0
	if "port_survivor.cfg" in z.get_files() or Array(z.get_files()).any(func(r): return r.begins_with("profiles/") or r.ends_with(".json")):
		for r in z.get_files():
			if not segura(r):
				continue
			DirAccess.make_dir_recursive_absolute(("user://" + r).get_base_dir())
			var f := FileAccess.open("user://" + r, FileAccess.WRITE)
			if f:
				f.store_buffer(z.read_file(r))
				n += 1
	z.close()
	return n


static func exportar(avisar: Callable) -> void:
	SaveManager.flush()
	if empaquetar() == 0:
		avisar.call("No se pudo crear el respaldo")
		return
	DisplayServer.file_dialog_show("Guardar respaldo", "", "pathogenic_respaldo.zip", false,
			DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.zip"]), func(ok: bool, rutas: PackedStringArray, _f: int):
		if ok and rutas.size():
			var f := FileAccess.open(rutas[0], FileAccess.WRITE)
			if f:
				f.store_buffer(FileAccess.get_file_as_bytes(TMP))
				f.close()
			avisar.call("Respaldo guardado" if f else "No se pudo escribir ahí"))


static func importar(avisar: Callable, releer: Callable) -> void:
	DisplayServer.file_dialog_show("Elegir respaldo", "", "", false,
			DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.zip"]), func(ok: bool, rutas: PackedStringArray, _f: int):
		if not ok or rutas.is_empty():
			return
		var f := FileAccess.open(TMP, FileAccess.WRITE)
		f.store_buffer(FileAccess.get_file_as_bytes(rutas[0]))
		f.close()
		var n := desempaquetar(TMP)
		if n:
			releer.call()
		avisar.call("Guardado importado. Cierra y abre el juego." if n else "Ese archivo no es un respaldo"))
