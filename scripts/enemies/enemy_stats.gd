class_name EnemyStats
extends Resource
## Datos de un tipo de enemigo.

@export var display_name: String = "Esbirro"
@export var max_health: float = 70.0
@export var speed: float = 3.2
@export var damage: float = 10.0
@export var xp: int = 10
## Almas redimidas que libera al caer y probabilidad de liberarlas (0–1).
@export var souls: int = 1
@export var soul_chance: float = 0.35
## Distancia (desde el centro del enemigo al del jugador) a la que empieza a atacar.
@export var attack_range: float = 1.5
## Duración del aviso antes de golpear (s).
@export var windup: float = 0.45
@export var cooldown: float = 1.0
## Escala del cuerpo (1 = 1,7 m de alto).
@export var size: float = 1.0
@export var color: Color = Color(0.16, 0.1, 0.22)
@export var eye_color: Color = Color(1.0, 0.15, 0.1)
## Modelo de demonio (assets/models/demons/<model>.glb).
@export var model: String = "diablillo"
## Comportamiento: "melee" (persigue y golpea), "ranged" (dispara bolas de fuego desde lejos) o
## "summoner" (se queda atrás creando esbirros).
@export var behavior: String = "melee"
## Distancia a la que intentan quedarse los que no luchan cuerpo a cuerpo (m).
@export var keep_distance: float = 0.0
## Bolas de fuego: velocidad (m/s).
@export var projectile_speed: float = 11.0
## Invocación: cuántos esbirros por vez y cuántos como mucho en total.
@export var summon_count: int = 3
@export var max_summons: int = 9


static func preset(kind: String) -> EnemyStats:
	var s := EnemyStats.new()
	match kind:
		"esbirro":
			pass
		"corredor":
			s.display_name = "Corredor"
			s.model = "sabueso"
			s.max_health = 45.0
			s.speed = 5.5
			s.damage = 6.0
			s.xp = 8
			s.size = 0.8
			s.attack_range = 1.3
			s.windup = 0.45
			s.color = Color(0.22, 0.08, 0.16)
		"bruto":
			s.display_name = "Bruto"
			s.model = "bruto"
			s.max_health = 300.0
			s.speed = 2.0
			s.damage = 25.0
			s.xp = 30
			s.souls = 3
			s.soul_chance = 1.0
			s.size = 1.35
			s.attack_range = 2.0
			s.windup = 0.6
			s.cooldown = 1.6
			s.color = Color(0.1, 0.08, 0.14)
		"lanzallamas":
			s.display_name = "Lanzallamas"
			s.model = "piromante"
			s.behavior = "ranged"
			s.max_health = 55.0
			s.speed = 3.0
			s.damage = 12.0
			s.xp = 14
			s.souls = 1
			s.soul_chance = 0.5
			s.attack_range = 15.0
			s.keep_distance = 10.0
			s.windup = 0.6
			s.cooldown = 2.2
		"invocador":
			s.display_name = "Invocador"
			s.model = "brujo"
			s.behavior = "summoner"
			s.max_health = 160.0
			s.speed = 2.4
			s.damage = 0.0
			s.xp = 40
			s.souls = 3
			s.soul_chance = 1.0
			s.size = 1.15
			s.attack_range = 20.0
			s.keep_distance = 14.0
			s.windup = 1.0
			s.cooldown = 6.0
		"jefe":
			s.display_name = "Señor de las Sombras"
			s.model = "senor"
			s.max_health = 2500.0
			s.speed = 2.6
			s.damage = 30.0
			s.xp = 200
			s.souls = 30
			s.soul_chance = 1.0
			s.size = 2.0
			s.attack_range = 2.8
			s.windup = 0.7
			s.cooldown = 1.4
			s.color = Color(0.06, 0.03, 0.08)
			s.eye_color = Color(1.0, 0.55, 0.05)
		_:
			push_error("EnemyStats: tipo desconocido " + kind)
			return null
	return s
