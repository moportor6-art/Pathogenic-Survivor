extends Control
## Pantalla cuando no está el pck del juego.

func _ready() -> void:
	var l := Label.new()
	l.text = "Pathogenic Survivor necesita tu copia de Pathogenic.\n\nCopia el archivo pathogenic.pck (de la carpeta del juego en Steam)\njunto a este ejecutable y vuelve a abrirlo."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(l)
	print("PORT FALTA JUEGO")
