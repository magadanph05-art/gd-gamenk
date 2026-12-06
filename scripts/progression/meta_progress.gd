class_name MetaProgress
extends RefCounted
## Progreso entre partidas: las almas redimidas que sobran al terminar se guardan y se gastan en el
## santuario de inicio en bendiciones permanentes que se aplican al empezar cada partida.

## Archivo de guardado (las pruebas usan otro para no tocar el del jugador).
static var save_path := "user://progreso.cfg"

## Bendiciones: nivel máximo, coste del primer nivel y cuánto sube por nivel (almas).
const UPGRADES := {
	"vida": {"name": "Bendición de vida", "desc": "+15 de vida máxima por nivel", "max": 5, "cost": 20, "step": 15},
	"poder": {"name": "Fervor", "desc": "+6 % de daño de todas las armas por nivel", "max": 5, "cost": 25, "step": 15},
	"acometida": {"name": "Paso celestial", "desc": "−12 % de recarga de la acometida por nivel", "max": 3, "cost": 20, "step": 20},
	"reliquia": {"name": "Reliquia inicial", "desc": "empiezas con una reliquia común al azar por nivel", "max": 2, "cost": 40, "step": 40},
	"arma": {"name": "Arma inicial", "desc": "empiezas con una segunda arma al azar", "max": 1, "cost": 60, "step": 0},
}
const ORDER: Array[String] = ["vida", "poder", "acometida", "reliquia", "arma"]
const HEALTH_PER_LEVEL := 15.0
const DAMAGE_PER_LEVEL := 0.06
const DASH_COOLDOWN_PER_LEVEL := 0.12
## Almas extra al terminar: por oleada alcanzada y por vencer al Señor de las Sombras.
const SOULS_PER_WAVE := 2
const VICTORY_SOULS := 25

var souls: int = 0
var levels: Dictionary = {}
## Partidas jugadas (solo informativo).
var runs: int = 0


static func load_saved() -> MetaProgress:
	var m := MetaProgress.new()
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		m.souls = int(cfg.get_value("progreso", "almas", 0))
		m.runs = int(cfg.get_value("progreso", "partidas", 0))
		for id in ORDER:
			m.levels[id] = clampi(int(cfg.get_value("bendiciones", id, 0)), 0, UPGRADES[id].max)
	return m


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progreso", "almas", souls)
	cfg.set_value("progreso", "partidas", runs)
	for id in ORDER:
		cfg.set_value("bendiciones", id, level(id))
	cfg.save(save_path)


func level(id: String) -> int:
	return int(levels.get(id, 0))


func is_maxed(id: String) -> bool:
	return level(id) >= int(UPGRADES[id].max)


## Coste del siguiente nivel (almas).
func cost(id: String) -> int:
	var u: Dictionary = UPGRADES[id]
	return int(u.cost) + int(u.step) * level(id)


func can_buy(id: String) -> bool:
	return not is_maxed(id) and souls >= cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	souls -= cost(id)
	levels[id] = level(id) + 1
	save()
	return true


## Almas que se guardan al terminar una partida (las que sobran más la recompensa por avance).
static func run_reward(leftover: int, wave: int, victory: bool) -> int:
	return maxi(leftover, 0) + SOULS_PER_WAVE * maxi(wave, 0) + (VICTORY_SOULS if victory else 0)


## Guarda las almas de una partida terminada. Devuelve las ganadas.
func bank_run(leftover: int, wave: int, victory: bool) -> int:
	var reward := run_reward(leftover, wave, victory)
	souls += reward
	runs += 1
	save()
	return reward


## Aplica las bendiciones compradas al caballero al empezar la partida.
func apply_to(player: Player, rng: RandomNumberGenerator) -> void:
	var arsenal: Arsenal = player.arsenal
	if level("vida") > 0:
		arsenal.add_base_max_health(HEALTH_PER_LEVEL * level("vida"))
	arsenal.bonus_damage = DAMAGE_PER_LEVEL * level("poder")
	player.roll_cooldown_multiplier = 1.0 - DASH_COOLDOWN_PER_LEVEL * level("acometida")
	var relic_pool: Array = Relics.IDS.duplicate()
	for i in level("reliquia"):
		relic_pool = relic_pool.filter(func(r): return not arsenal.relics.has(r))
		if relic_pool.is_empty() or not arsenal.can_add_relic():
			break
		arsenal.add_relic(relic_pool[rng.randi() % relic_pool.size()], 0)
	if level("arma") > 0:
		var weapons := Arsenal.WEAPON_ORDER.filter(func(w): return arsenal.weapon(w) == null)
		if not weapons.is_empty():
			arsenal.add_weapon(weapons[rng.randi() % weapons.size()])
