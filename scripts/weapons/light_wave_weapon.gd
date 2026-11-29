extends Weapon
## Onda de luz: cada `cooldown` lanza UNA gran onda dorada en arco hacia el enemigo más cercano,
## que avanza ensanchándose y golpea a todos los enemigos que alcanza (inspirada en la habilidad
## de la espada sagrada de Elden Ring). La Cantidad no la multiplica: siempre es una sola onda.

## Distancia a la que busca enemigos para lanzarla (m).
const TRIGGER_RANGE := 12.0
## Hasta dónde llega la onda (m), antes de la reliquia Tamaño.
const REACH := 16.0
const ARC_DEGREES := 120.0


func _init() -> void:
	weapon_name = "Onda de luz"
	description = "Una gran onda dorada en arco que arrasa a los enemigos de delante"
	damage = 60.0
	cooldown = 3.5
	stats = ["damage", "cooldown", "area"]


func fire() -> bool:
	var targets := enemies_by_distance(TRIGGER_RANGE)
	if targets.is_empty():
		return false
	var to: Vector3 = targets[0].global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.01:
		to = -player.model.global_basis.z
	var wave := GoldenWave.new()
	wave.arsenal = arsenal
	player.get_parent().add_child(wave)
	wave.setup(player.global_position, to, damage, REACH * effective_area(), ARC_DEGREES)
	return true
