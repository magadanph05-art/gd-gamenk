class_name Weapon
extends Node
## Arma que ataca sola. Cada arma concreta implementa `fire()`.
## Atributos propios (daño, enfriamiento, tamaño, cantidad) que las reliquias multiplican.

var weapon_name: String = ""
var description: String = ""
var damage: float = 10.0
## Segundos entre ataques.
var cooldown: float = 1.0
## Multiplicador de tamaño (alcance, ancho, radio).
var area: float = 1.0
var amount: int = 1
## Atributos que se pueden mejorar en esta arma.
var stats: Array[String] = ["damage", "cooldown", "area", "amount"]

var arsenal
var player
## Sonido al atacar (Sfx), si tiene.
var fire_sound := ""
var _timer: float = 0.3

const STAT_NAMES := {"damage": "daño", "cooldown": "velocidad de ataque", "area": "tamaño", "amount": "cantidad"}


func _physics_process(delta: float) -> void:
	if player == null or player.get_node("Combat").is_dead():
		return
	_timer -= delta
	if _timer <= 0.0:
		var fired := fire()
		_timer = effective_cooldown() if fired else 0.1
		if fired and fire_sound != "":
			Sfx.play(fire_sound, player.global_position)


## Ataca si puede; devuelve true si ha atacado.
func fire() -> bool:
	return false


func effective_damage() -> float:
	return damage


func effective_cooldown() -> float:
	return cooldown * arsenal.cooldown_multiplier()


func effective_area() -> float:
	return area * arsenal.area_multiplier()


func effective_amount() -> int:
	return amount + arsenal.extra_amount()


## Mejora un atributo con la rareza dada.
func upgrade(stat: String, rarity: int) -> void:
	var m: float = Rarity.MULT[rarity]
	match stat:
		"damage":
			damage *= 1.0 + 0.2 * m
		"cooldown":
			cooldown *= maxf(0.4, 1.0 - 0.1 * m)
		"area":
			area *= 1.0 + 0.15 * m
		"amount":
			amount += int(maxf(1.0, floorf(m)))


static func describe_upgrade(stat: String, rarity: int) -> String:
	var m: float = Rarity.MULT[rarity]
	match stat:
		"damage":
			return "+%d %% de daño" % int(round(20 * m))
		"cooldown":
			return "ataca un %d %% más rápido" % int(round(10 * m))
		"area":
			return "+%d %% de tamaño" % int(round(15 * m))
		"amount":
			return "+%d proyectil(es)" % int(maxf(1.0, floorf(m)))
	return ""


## Enemigos vivos ordenados por distancia (horizontal) al caballero, hasta `max_range`.
func enemies_by_distance(max_range: float) -> Array:
	var origin: Vector3 = player.global_position
	var out := []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e and e.state != Enemy.State.DEAD:
			var d := Vector2(e.global_position.x - origin.x, e.global_position.z - origin.z).length()
			if d <= max_range:
				out.append([d, e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])
