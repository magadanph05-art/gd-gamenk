extends Weapon
## Espada divina: ataca sola al enemigo más cercano (paso 2).


func _init() -> void:
	weapon_name = "Espada divina"
	description = "Ataca sola con la espada al enemigo más cercano"
	damage = 20.0
	cooldown = 0.55
	stats = ["damage", "cooldown", "area"]
