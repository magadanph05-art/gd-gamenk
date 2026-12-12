class_name Arsenal
extends Node
## Armas y reliquias del caballero, rareza y opciones al subir de nivel.

const MAX_WEAPONS := 4
## Reliquias que salen el doble de a menudo al subir de nivel.
const FREQUENT_RELICS := ["velocidad"]
const MAX_RELICS := 4
const WEAPONS := {
	"espada": preload("res://scripts/weapons/sword_weapon.gd"),
	"onda_luz": preload("res://scripts/weapons/light_wave_weapon.gd"),
	"lanzas": preload("res://scripts/weapons/lances_weapon.gd"),
	"rayo": preload("res://scripts/weapons/chain_weapon.gd"),
}
const WEAPON_ORDER: Array[String] = ["espada", "onda_luz", "lanzas", "rayo"]

## Valor acumulado de cada reliquia (id → valor).
var relics: Dictionary = {}

@onready var player = get_parent()
var _base_max_health: float = 100.0
## Daño extra permanente (bendición Fervor del santuario), se suma al de la reliquia Daño.
var bonus_damage: float = 0.0


func _ready() -> void:
	# (los hijos se preparan antes que el jugador: su variable `combat` aún no está lista)
	_base_max_health = _combat().health.max_health
	add_weapon("espada")


func _combat() -> PlayerCombat:
	return player.get_node("Combat") as PlayerCombat


# --- Armas ----------------------------------------------------------------

func weapon_ids() -> Array:
	var out := []
	for w in get_children():
		out.append(String(w.name))
	return out


func weapon(id: String) -> Weapon:
	return get_node_or_null(id) as Weapon


func can_add_weapon() -> bool:
	return get_child_count() < MAX_WEAPONS


func add_weapon(id: String) -> void:
	if weapon(id) != null or not can_add_weapon():
		return
	var w: Weapon = WEAPONS[id].new()
	w.name = id
	w.arsenal = self
	w.player = player
	add_child(w)


func upgrade_weapon(id: String, stat: String, rarity: int) -> void:
	var w := weapon(id)
	if w:
		w.upgrade(stat, rarity)


# --- Reliquias ------------------------------------------------------------

func relic_ids() -> Array:
	return relics.keys()


func relic_value(id: String) -> float:
	return float(relics.get(id, 0.0))


func can_add_relic() -> bool:
	return relics.size() < MAX_RELICS


func add_relic(id: String, rarity: int) -> void:
	if relics.has(id):
		upgrade_relic(id, rarity)
	elif can_add_relic():
		relics[id] = 0.0
		upgrade_relic(id, rarity)


func upgrade_relic(id: String, rarity: int) -> void:
	if not relics.has(id):
		return
	var step: float = Relics.info(id).step * Rarity.MULT[rarity]
	if id == "cantidad":
		step = maxf(1.0, floorf(step))
	relics[id] += step
	_apply_relics()


func _apply_relics() -> void:
	player.speed_multiplier = 1.0 + relic_value("velocidad")
	var hp: Health = _combat().health
	hp.set_max_health(_base_max_health + relic_value("vida"), true)


func damage_multiplier() -> float:
	return 1.0 + relic_value("dano") + bonus_damage


## Vida máxima extra permanente (bendición del santuario); cura lo que añade.
func add_base_max_health(amount: float) -> void:
	_base_max_health += amount
	_apply_relics()


func cooldown_multiplier() -> float:
	return 1.0 / (1.0 + relic_value("enfriamiento"))


func area_multiplier() -> float:
	return 1.0 + relic_value("tamano")


func extra_amount() -> int:
	return int(relic_value("cantidad"))


func armor() -> float:
	return minf(relic_value("armadura"), 0.75)


func lifesteal() -> float:
	return relic_value("robo_vida")


func luck() -> float:
	return relic_value("suerte")


## Radio (m) dentro del cual las gemas y las almas vuelan hacia el caballero.
const BASE_MAGNET_RADIUS := 3.0


func magnet_radius() -> float:
	return BASE_MAGNET_RADIUS * (1.0 + relic_value("iman"))


func crit_chance() -> float:
	return minf(relic_value("critico"), 1.0)


## Daña a un enemigo aplicando Daño, Crítico y Robo de vida. Devuelve el daño hecho.
func deal_damage(enemy: Enemy, base: float, knockback: Vector3, flash: bool = true) -> float:
	if enemy == null or enemy.state == Enemy.State.DEAD:
		return 0.0
	var dmg := base * damage_multiplier()
	var crit := randf() < crit_chance()
	if crit:
		dmg *= 2.0
	enemy.take_damage(dmg, knockback, flash)
	Sfx.play("critico" if crit else "golpe", enemy.global_position)
	DamageNumber.spawn(enemy.get_parent(), enemy.global_position + Vector3.UP * (1.8 * enemy.stats.size), dmg, crit)
	if lifesteal() > 0.0:
		_combat().health.heal(dmg * lifesteal())
	return dmg


# --- Subir de nivel ---------------------------------------------------------

## Hasta `count` opciones distintas al azar, cada una con su rareza.
## `extra_luck`: suerte añadida (los cofres dan +0,5).
func roll_options(rng: RandomNumberGenerator, count: int, extra_luck: float = 0.0) -> Array:
	var pool := []
	if can_add_weapon():
		for id in WEAPON_ORDER:
			if weapon(id) == null:
				pool.append({"kind": "new_weapon", "id": id})
	for id in weapon_ids():
		var w := weapon(id)
		pool.append({"kind": "weapon_up", "id": id, "stat": w.stats[rng.randi() % w.stats.size()]})
		if id == "espada":
			pool.append({"kind": "weapon_up", "id": id, "stat": "cooldown"})
	if can_add_relic():
		for id in Relics.IDS:
			if not relics.has(id):
				pool.append({"kind": "new_relic", "id": id})
				if id in FREQUENT_RELICS:  # sale más a menudo (doble oportunidad)
					pool.append({"kind": "new_relic", "id": id})
	for id in relic_ids():
		pool.append({"kind": "relic_up", "id": id})
		if id in FREQUENT_RELICS:
			pool.append({"kind": "relic_up", "id": id})
	# barajar con el generador dado (para pruebas reproducibles)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out := []
	var seen := {}
	for o in pool:
		if out.size() >= count:
			break
		var key := "%s/%s/%s" % [o.kind, o.id, o.get("stat", "")]
		if seen.has(key):
			continue  # sin cartas repetidas en la misma elección
		seen[key] = true
		o["rarity"] = Rarity.roll(rng, luck() + extra_luck)
		o["text"] = describe_option(o)
		out.append(o)
	return out


func describe_option(o: Dictionary) -> String:
	match o.kind:
		"new_weapon":
			var w: Weapon = WEAPONS[o.id].new()
			var t := "Nueva arma: %s\n%s" % [w.weapon_name, w.description]
			w.free()
			return t
		"weapon_up":
			if o.id == "espada" and o.stat == "cooldown":
				return "%s\nVelocidad de ataque: %s" % [weapon(o.id).weapon_name, Weapon.describe_upgrade(o.stat, o.rarity)]
			return "%s\n%s" % [weapon(o.id).weapon_name, Weapon.describe_upgrade(o.stat, o.rarity)]
		"new_relic":
			return "Nueva reliquia: %s\n%s" % [Relics.info(o.id).name, Relics.describe(o.id, o.rarity)]
		"relic_up":
			return "Reliquia: %s\n%s" % [Relics.info(o.id).name, Relics.describe(o.id, o.rarity)]
	return ""


func apply_option(o: Dictionary) -> void:
	match o.kind:
		"new_weapon":
			add_weapon(o.id)
		"weapon_up":
			upgrade_weapon(o.id, o.stat, o.rarity)
		"new_relic", "relic_up":
			add_relic(o.id, o.rarity)
