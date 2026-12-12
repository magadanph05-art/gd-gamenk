extends Weapon
## Lanzas divinas: lanza `cantidad` lanzas de luz; cada una persigue a un enemigo distinto
## (los más cercanos), y si hay menos enemigos que lanzas, repiten objetivo.

const RANGE := 16.0


func _init() -> void:
	weapon_name = "Lanzas divinas"
	description = "Lanzas de luz que persiguen a los enemigos"
	damage = 15.0
	cooldown = 1.4
	amount = 2


func _ready() -> void:
	fire_sound = "lanza"


func fire() -> bool:
	var targets := enemies_by_distance(RANGE)
	if targets.is_empty():
		return false
	var n := effective_amount()
	for i in n:
		var t: Enemy = targets[i % targets.size()]
		var lance := DivineLance.new()
		lance.arsenal = arsenal
		player.get_parent().add_child(lance)
		var up := Vector3.UP.rotated(Vector3.FORWARD, (i - (n - 1) / 2.0) * 0.5)
		lance.setup(player.global_position + Vector3.UP * 1.6, t, damage, up + (t.global_position - player.global_position).normalized() * 0.3)
	return true
