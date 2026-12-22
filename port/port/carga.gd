extends Node
## Autoload del port. El motor del port (main.cpp parcheado, ver motor/) monta tu pathogenic.pck debajo de
## port.pck al arrancar, buscándolo en port/juego/rutas. Si no lo encontró, aquí se enseña la pantalla que lo pide.

static func juego() -> String:
	return ProjectSettings.get_setting("port/juego/montado", "")


func _ready() -> void:
	if juego() == "":
		push_error("Port: no encuentro pathogenic.pck")
		get_tree().change_scene_to_file.call_deferred("res://port/falta_juego.tscn")
	else:
		print("Port: juego montado desde ", juego())
