extends Weapon
## Onda de luz: cada `cooldown` lanza UNA gran onda dorada en arco hacia donde mira el caballero
## (si tiene algún enemigo delante), que avanza ensanchándose y golpea a todos los enemigos que alcanza (inspirada en la habilidad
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
	var to: Vector3 = player.facing()
	var half := deg_to_rad(ARC_DEGREES) * 0.5
	var ahead := false
	for e in enemies_by_distance(TRIGGER_RANGE):
		var d: Vector3 = e.global_position - player.global_position
		d.y = 0.0
		if d.length() < 0.01 or to.angle_to(d) <= half:
			ahead = true
			break
	if not ahead:
		return false
	var wave := GoldenWave.new()
	wave.arsenal = arsenal
	player.get_parent().add_child(wave)
	wave.setup(player.global_position, to, damage, REACH * effective_area(), ARC_DEGREES)
	return true
