extends Weapon
## Rayo en cadena: rayo que salta entre enemigos (paso 3).


func _init() -> void:
	weapon_name = "Rayo en cadena"
	description = "Un rayo sagrado que salta de un enemigo a otro"
	damage = 22.0
	cooldown = 2.0
	amount = 3  # saltos
