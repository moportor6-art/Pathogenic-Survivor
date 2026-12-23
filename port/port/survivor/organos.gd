extends RefCounted
## Las arenas de órgano: qué enemigos y jefes salen en cada una (los mismos que el juego pone en ese órgano).
## Solo nombres de escenas; los archivos son los de tu pathogenic.pck.

const VIDA_JEFES := [2250.0, 4500.0, 7200.0, 14000.0]  # a cuánta vida se lleva cada jefe, sea cual sea
const MOMENTOS := [0.25, 0.5, 0.75, 1.0]

# nivel: [ajuste de vida de los enemigos comunes, [jefes], [enemigos]]
const ORGANOS := {
	1: [1.0, ["segmented_worm_boss", "nest_boss", "thick_long_worm_boss", "beholder"],
		["exploding_fly_enemy", "fly_enemy", "bullet_fly_enemy", "x_bullet_fly_enemy", "fly_shooter", "bomb_enemy", "macrophage", "macrophage_cyan",
		"macrophage_fast", "macrophage_fast_melee", "macrophage_wave", "charger_macrophage", "rotator", "rotator_2_shot", "rotator_3_shot",
		"toxin_spreader", "living_bomb", "worm", "macrophage_cyan_laser"]],
	2: [0.85, ["segmented_worm_boss", "nest_boss", "scolex", "thick_long_worm_boss"],
		["tiny_worm1", "thin_worm", "worm-thin", "worm", "thick_worm", "heavy_worm", "worm_explosive", "worm_egg", "bomb_pouch_enemy",
		"bullet_fly_enemy", "fly_enemy", "spiked_fly", "fly_shooter", "fly_shooter_2shot", "macrophage", "macrophage_cyan", "macrophage_fast",
		"macrophage_fast_melee", "macrophage_wave", "charger_macrophage"]],
	3: [0.85, ["nest_boss", "beholder", "scolex", "rock_boss"],
		["fly_enemy", "bomb_enemy", "bomb_pouch_enemy", "spiked_bomb", "spiked_fly", "living_bomb", "living_bomb_small", "toxin_spreader",
		"toxin_spreader_melee", "charger_macrophage", "macrophage_wave", "macrophage_fast_melee", "macrophage_cyan", "macrophage_cyan_laser",
		"worm_dark_yellow", "worm_explosive", "worm-thin", "fly_shooter", "nest_shoot_fly", "macrophage_fast_melee_shooter"]],
	4: [0.7, ["missile_spawner", "beholder", "nest_boss", "trypanosoma"],
		["bcell1", "tcell1", "tcell2", "dendritic_cell", "macrophage_fast", "macrophage_fast_melee", "macrophage_cyan", "macrophage_cyan_10shot",
		"macrophage_cyan_circle", "macrophage_cyan_melee_shooter", "macrophage_fast_melee_shooter", "charger_macrophage", "fly_shooter",
		"fly_shooter_2shot", "spiked_fly", "living_bomb_small", "rotator", "rotator_2_shot"]],
	5: [0.65, ["lungworm_small", "pneumonia", "nest_boss", "lungworm_large"],
		["alveolar_macrophage1", "alveolar_macrophage2", "bacteria_enemy1", "bacteria_enemy2", "bacteria_enemy3", "fungal_spore_enemy1",
		"fungal_spore_enemy2", "dendritic_cell", "tcell1", "tcell2", "bcell1", "macrophage_fast_melee", "macrophage_cyan_melee_shooter",
		"macrophage_fast_melee_shooter", "h_macrophage_shield", "macrophage_cyan_10shot_strong"]],
	6: [0.6, ["beholder", "rock_boss", "h_atrioventricular_node_2", "trypanosoma"],
		["h_macrophage_4in1_small", "h_macrophage_4in1", "h_macrophage_double", "h_macrophage_double2", "h_macrophage_double_melee",
		"h_macrophage_double_ranged", "h_macrophage_shield", "h_macrophage_sniper", "macrophage_cyan_melee_shooter",
		"macrophage_fast_melee_shooter", "macrophage_cyan_laser", "fly_shooter"]],
	7: [0.5, ["scolex", "lungworm_small", "trypanosoma", "brain_boss"],
		["microglia", "tcell1", "tcell2", "dendritic_cell", "h_macrophage_sniper", "h_macrophage_shield", "alveolar_macrophage1",
		"macrophage_cyan_laser", "macrophage_cyan_10shot_strong", "macrophage_fast_melee_shooter", "worm_explosive", "thin_worm", "worm",
		"thick_worm"]],
}


static func escena(nombre: String) -> PackedScene:
	var ruta := "res://scn/enemies/%s.tscn" % nombre
	return load(ruta) if ResourceLoader.exists(ruta) else null


## [vida, escena] de menor a mayor.
static func reserva(nivel: int) -> Array:
	var r: Array = []
	for nombre in ORGANOS[nivel][2]:
		var p := escena(nombre)
		if p == null:
			continue
		var e = p.instantiate()
		r.append([float(e.hp), p])
		e.free()
	r.sort_custom(func(a, b): return a[0] < b[0])
	return r


## [momento, escena, multiplicador de vida] como los jefes de la arena mixta.
static func jefes(nivel: int) -> Array:
	var r: Array = []
	for i in 4:
		var nombre: String = ORGANOS[nivel][1][i]
		var p := escena(nombre)
		var e = p.instantiate()
		r.append([MOMENTOS[i], nombre, VIDA_JEFES[i] / maxf(float(e.hp), 1.0)])
		e.free()
	return r
