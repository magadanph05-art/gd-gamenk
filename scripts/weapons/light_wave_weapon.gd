extends Weapon
## Onda de luz: cada `cooldown` lanza UNA gran onda dorada en arco hacia donde mira el caballero
## (siempre, haya o no enemigos), que avanza ensanchándose y golpea a todos los enemigos que alcanza (inspirada en la habilidad
## de la espada sagrada de Elden Ring). La Cantidad no la multiplica: siempre es una sola onda.

## Hasta dónde llega la onda (m), antes de la reliquia Tamaño.
const REACH := 16.0
const ARC_DEGREES := 120.0


func _init() -> void:
	weapon_name = "Onda de luz"
	description = "Una gran onda dorada en arco que arrasa a los enemigos de delante"
	damage = 60.0
	cooldown = 3.5
	stats = ["damage", "cooldown", "area"]


func _ready() -> void:
	fire_sound = "onda_luz"


func fire() -> bool:
	var to: Vector3 = player.facing()  # se lanza siempre, a su ritmo, hacia donde mira
	var wave := GoldenWave.new()
	wave.arsenal = arsenal
	player.get_parent().add_child(wave)
	wave.setup(player.global_position, to, damage, REACH * effective_area(), ARC_DEGREES)
	return true
