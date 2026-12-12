class_name WaveManager
extends Node
## Hace aparecer las 10 oleadas de enemigos (hordas que llegan en grupos y van cerrando el cerco
## alrededor del caballero) y avisa cuando se superan.

signal wave_started(number: int)
signal wave_cleared(number: int)
signal all_waves_cleared
signal enemy_killed(enemy: Enemy)
## Ha aparecido un jefe (el HUD muestra su barra de vida).
signal boss_spawned(enemy: Enemy)
## Ha aparecido un grupo de `count` enemigos alrededor de `center`.
signal group_spawned(count: int, center: Vector3)

const ENEMY_SCENE := preload("res://scenes/enemies/enemy.tscn")

## Composición de cada oleada (tipo → cantidad).
const WAVES := [
	{"esbirro": 21},
	{"esbirro": 35},
	{"esbirro": 35, "corredor": 14, "lanzallamas": 4},
	{"esbirro": 49, "corredor": 17, "lanzallamas": 6},
	{"esbirro": 42, "corredor": 17, "bruto": 4, "lanzallamas": 6, "invocador": 1},
	{"esbirro": 56, "corredor": 25, "bruto": 6, "lanzallamas": 8, "invocador": 2},
	{"esbirro": 63, "corredor": 31, "bruto": 7, "lanzallamas": 10, "invocador": 2},
	{"esbirro": 70, "corredor": 35, "bruto": 8, "lanzallamas": 12, "invocador": 3},
	{"esbirro": 84, "corredor": 42, "bruto": 11, "lanzallamas": 14, "invocador": 3},
	{"esbirro": 42, "corredor": 21, "bruto": 6, "lanzallamas": 6, "invocador": 2, "jefe": 1},
]
## Ángulo entre grupos consecutivos (ángulo áureo): cada grupo llega por otro lado.
const GROUP_ANGLE_STEP := deg_to_rad(137.5)

@export var auto_start: bool = true
@export var first_wave_delay: float = 1.5
@export var break_time: float = 3.0
## Segundos entre grupos.
@export var spawn_interval: float = 0.8
@export var group_min: int = 4
@export var group_max: int = 7
## Distancia al caballero a la que aparece cada grupo (m) y dispersión dentro del grupo.
@export var group_distance_min: float = 11.0
@export var group_distance_max: float = 15.0
@export var group_spread: float = 1.6
@export var max_alive: int = 90
## Mitad del lado de la zona donde aparecen enemigos (m); si hay un patio ("Arena") se usa el suyo.
@export var arena_half_size: float = 31.0
@export var min_player_distance: float = 8.0
## Aumento de vida de los enemigos por oleada (0,12 = +12 %: en la oleada 10, ×2,08).
@export var health_growth: float = 0.12

var current_wave: int = 0
var alive: int = 0
var _pending: Array[String] = []
var _spawn_timer: float = 0.0
var _break_timer: float = -1.0
var _cleared_upto: int = 0
var _active := false
var _group_angle := randf() * TAU


func _ready() -> void:
	if auto_start:
		_break_timer = first_wave_delay


func start_wave(number: int) -> void:
	current_wave = number
	_pending.clear()
	var comp: Dictionary = WAVES[number - 1]
	for kind in comp:
		if kind == "jefe":
			continue
		for i in comp[kind]:
			_pending.append(kind)
	_pending.shuffle()
	if comp.has("jefe"):
		_pending.insert(mini(2, _pending.size()), "jefe")
	_spawn_timer = 0.0
	_break_timer = -1.0
	_active = true
	wave_started.emit(number)


func is_wave_cleared(number: int) -> bool:
	return _cleared_upto >= number


func remaining_in_wave() -> int:
	return _pending.size() + alive


func pick_spawn_point() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var limit := _half_size()
	var best := Vector3.ZERO
	for attempt in 40:
		best = Vector3(randf_range(-limit, limit), 0.0, randf_range(-limit, limit))
		var far := player == null or Vector2(best.x - player.global_position.x, best.z - player.global_position.z).length() >= min_player_distance
		if far and _is_free(best):
			return best
	if player:  # último recurso: el lado opuesto al jugador
		var away := -Vector3(player.global_position.x, 0, player.global_position.z).normalized()
		best = away * limit * 0.9
	return best


func _arena() -> Node:
	return owner.get_node_or_null("Arena") if owner else null


func _half_size() -> float:
	var arena := _arena()
	return arena.half_size - 3.0 if arena else arena_half_size


func _is_free(point: Vector3, radius: float = 0.6) -> bool:
	var arena := _arena()
	return arena.is_free(point, radius) if arena else true


func _clamp_inside(p: Vector3) -> Vector3:
	var limit := _half_size()
	return Vector3(clampf(p.x, -limit, limit), 0.0, clampf(p.z, -limit, limit))


func _physics_process(delta: float) -> void:
	if _break_timer >= 0.0:
		_break_timer -= delta
		if _break_timer < 0.0 and current_wave < WAVES.size():
			start_wave(current_wave + 1)
		return
	if not _active:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and not _pending.is_empty():
		var room := max_alive - alive
		var size := mini(randi_range(group_min, group_max), _pending.size())
		if room >= mini(group_min, _pending.size()):
			_spawn_group(mini(size, room))
			_spawn_timer = spawn_interval
	if _pending.is_empty() and alive == 0:
		_active = false
		_cleared_upto = current_wave
		wave_cleared.emit(current_wave)
		if current_wave >= WAVES.size():
			all_waves_cleared.emit()
		else:
			_break_timer = break_time


## Centro del siguiente grupo: alrededor del caballero, cada vez desde otro ángulo, dentro de la
## arena y lejos de él.
func pick_group_center() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return pick_spawn_point()
	var origin := Vector3(player.global_position.x, 0.0, player.global_position.z)
	for attempt in 12:
		_group_angle = fmod(_group_angle + GROUP_ANGLE_STEP + randf_range(-0.3, 0.3), TAU)
		var c := _clamp_inside(origin + Vector3(cos(_group_angle), 0.0, sin(_group_angle)) * randf_range(group_distance_min, group_distance_max))
		if Vector2(c.x - origin.x, c.z - origin.z).length() >= min_player_distance and _is_free(c, 1.0):
			return c
	return pick_spawn_point()


func _spawn_group(count: int) -> void:
	var center := pick_group_center()
	for i in count:
		var pos := center
		for attempt in 6:
			var off := Vector2.from_angle(randf() * TAU) * randf_range(0.3, group_spread)
			var candidate := _clamp_inside(center + Vector3(off.x, 0.0, off.y))
			if _is_free(candidate):
				pos = candidate
				break
		_spawn(_pending.pop_front(), pos)
	group_spawned.emit(count, center)


func _spawn(kind: String, at: Vector3 = Vector3.INF) -> void:
	spawn_enemy(kind, at)


## Crea un demonio de la oleada actual en `at` (o en un sitio libre lejos del caballero).
func spawn_enemy(kind: String, at: Vector3 = Vector3.INF) -> Enemy:
	var e: Enemy = ENEMY_SCENE.instantiate()
	e.setup(EnemyStats.preset(kind))
	var parent: Node = owner.get_node_or_null("Enemies") if owner else null
	# colocarlo antes de entrar en la escena: si no, aparece un instante en el centro del patio
	e.position = at if at != Vector3.INF else pick_spawn_point()
	(parent if parent else get_parent()).add_child(e)
	e.set_health_multiplier(1.0 + health_growth * (current_wave - 1))
	alive += 1
	e.died.connect(_on_enemy_died)
	e.summon_requested.connect(_on_summon)
	if kind == "jefe":
		boss_spawned.emit(e)
	return e


## Un invocador crea esbirros a su alrededor (si hay hueco y no ha llegado a su máximo).
func _on_summon(summoner: Enemy) -> void:
	var made: int = summoner.get_meta("summoned", 0)
	var count := mini(summoner.stats.summon_count, summoner.stats.max_summons - made)
	count = mini(count, max_alive - alive)
	for i in count:
		var a := TAU * i / maxf(count, 1) + randf() * 0.5
		var pos := _clamp_inside(summoner.global_position + Vector3(cos(a), 0, sin(a)) * 1.6)
		if not _is_free(pos):
			pos = summoner.global_position
		spawn_enemy("esbirro", pos)
		Burst.death(get_parent(), pos, 0.8)  # aparecen entre brasas
	summoner.set_meta("summoned", made + count)
	if count > 0:
		Sfx.play("invocar", summoner.global_position)


func _on_enemy_died(e: Enemy) -> void:
	alive -= 1
	enemy_killed.emit(e)
