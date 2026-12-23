extends Node2D
## Leucocito depurador: en sin fin persigue sin parar, no se puede matar y cada vez va más rápido.

var _t := 0.0
var _golpe := 0.0


func _ready() -> void:
	z_index = 210
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _physics_process(delta: float) -> void:
	if not is_instance_valid(G.player) or G.player.dead or G.editor.active:
		return
	_t += delta
	_golpe -= delta
	var p: Vector2 = G.player.center_body.global_position
	global_position = global_position.move_toward(p, (260.0 + _t * 6.0) * delta)
	if _golpe <= 0.0 and global_position.distance_to(p) < 190.0:
		_golpe = 1.5
		G.player.hit_no_signal(1, global_position)
	queue_redraw()


func _draw() -> void:
	var r := 170.0 + sin(_t * 5.0) * 14.0
	draw_circle(Vector2.ZERO, r * 1.35, Color(0.9, 0.95, 1.0, 0.18))
	draw_circle(Vector2.ZERO, r, Color(0.86, 0.9, 1.0, 0.9))
	for i in 3:
		draw_circle(Vector2.from_angle(_t * 0.7 + i * TAU / 3.0) * r * 0.4, r * 0.27, Color(0.45, 0.3, 0.6, 0.9))
