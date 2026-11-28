extends Weapon
## Onda de luz: lanza `cantidad` ondas doradas en abanico hacia el enemigo más cercano.
## Atraviesan a todos los enemigos que encuentran.

const RANGE := 14.0
const SPREAD_DEG := 18.0


func _init() -> void:
	weapon_name = "Onda de luz"
	description = "Lanza ondas doradas que atraviesan a los enemigos"
	damage = 30.0
	cooldown = 2.2


func fire() -> bool:
	var targets := enemies_by_distance(RANGE)
	if targets.is_empty():
		return false
	var to: Vector3 = targets[0].global_position - player.global_position
	to.y = 0.0
	var n := effective_amount()
	for i in n:
		var offset := (i - (n - 1) / 2.0) * deg_to_rad(SPREAD_DEG)
		var dir := to.normalized().rotated(Vector3.UP, offset)
		var wave := LightWave.new()
		wave.width = 1.6 * effective_area()
		wave.arsenal = arsenal
		player.get_parent().add_child(wave)
		wave.setup(player.global_position + dir * 0.5, dir, damage, wave.width)
	player.notify_combat()
	return true
