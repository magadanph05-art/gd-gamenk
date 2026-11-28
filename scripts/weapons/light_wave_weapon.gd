extends Weapon
## Onda de luz: ondas doradas hacia el enemigo más cercano (paso 3).


func _init() -> void:
	weapon_name = "Onda de luz"
	description = "Lanza ondas doradas que atraviesan a los enemigos"
	damage = 30.0
	cooldown = 2.2
