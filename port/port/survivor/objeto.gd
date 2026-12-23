extends Node2D
## Cofre u objeto en el suelo de la arena. Se coge pasando por encima.

signal cogido(tipo: String)

const TIPOS := {
	"cofre": ["COFRE", Color("f2c14e")],
	"bomba": ["BOMBA", Color("ff6a3d")],
	"hielo": ["FRÍO", Color("7fd8ff")],
	"botiquin": ["CURA", Color("6fe07a")],
	"furia": ["FURIA", Color("ff4fd0")],
	"mercader": ["MERCADER", Color("58e0c0")],
	"maldito": ["MALDITO", Color("8b2fd0")],
}
var tipo := "cofre"
var color := Color.WHITE
var premios := 1
var _t := 0.0


func _ready() -> void:
	color = TIPOS[tipo][1]
	z_index = 200
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > 0.6 and is_instance_valid(G.player) and G.player.center_body.global_position.distance_to(global_position) < 260.0:
		set_physics_process(false)
		cogido.emit(tipo)
		queue_free()


func _draw() -> void:
	var r := 90.0 + sin(_t * 4.0) * 10.0
	draw_circle(Vector2.ZERO, r * 1.5, Color(color, 0.22))
	if tipo == "cofre" or tipo == "maldito":
		draw_rect(Rect2(-r, -r * 0.7, r * 2, r * 1.4), color)
		draw_rect(Rect2(-r, -r * 0.15, r * 2, r * 0.25), color.darkened(0.5))
	else:
		draw_circle(Vector2.ZERO, r, color)
	draw_string_outline(ThemeDB.fallback_font, Vector2(-200, r + 90), TIPOS[tipo][0], HORIZONTAL_ALIGNMENT_CENTER, 400, 70, 16, Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2(-200, r + 90), TIPOS[tipo][0], HORIZONTAL_ALIGNMENT_CENTER, 400, 70, color)
