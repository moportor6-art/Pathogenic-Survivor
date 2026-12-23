extends Node
## Autoload del port. El motor del port (main.cpp parcheado, ver motor/) monta tu pathogenic.pck debajo de
## port.pck al arrancar, buscándolo en port/juego/rutas. Si no lo encontró, aquí se enseña la pantalla que lo pide.
## También mantiene la marca «arrancando»: existe solo mientras la app está en primer plano. Si el proceso
## muere así (cierre inesperado), el motor la encuentra al siguiente arranque y enseña port/informe.tscn.

const MARCA := "user://arrancando"

static func juego() -> String:
	return ProjectSettings.get_setting("port/juego/montado", "")


func _ready() -> void:
	if juego() == "":
		push_error("Port: no encuentro pathogenic.pck")
		get_tree().change_scene_to_file.call_deferred("res://port/falta_juego.tscn")
	else:
		print("Port: juego montado desde ", juego())


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED or que == NOTIFICATION_EXIT_TREE:
		if FileAccess.file_exists(MARCA):
			DirAccess.remove_absolute(MARCA)
	elif que == NOTIFICATION_APPLICATION_RESUMED and "--sin-informe" not in OS.get_cmdline_user_args():
		var f := FileAccess.open(MARCA, FileAccess.WRITE)
		if f:
			f.store_string("1")
