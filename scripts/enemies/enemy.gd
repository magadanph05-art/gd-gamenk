class_name Enemy
extends CharacterBody3D
## Demonio: persigue al jugador, avisa antes de atacar (levanta los brazos o se agazapa y se
## enciende en rojo) y golpea. Su aspecto y animación están en DemonVisual.

signal died(enemy: Enemy)
## Un invocador pide crear esbirros a su alrededor (lo atiende WaveManager).
signal summon_requested(enemy: Enemy)

enum State { CHASE, WINDUP, RECOVER, STAGGER, DEAD }

@export var stats: EnemyStats

var state: State = State.CHASE
var health: Health
var _target: Node3D
var _state_time := 0.0
var _knockback := Vector3.ZERO
# Rodeo de obstáculos: dirección lateral a seguir y tiempo restante.
var _detour := Vector3.ZERO
var _detour_left := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _visual: DemonVisual
## Duración del aturdimiento tras una parada perfecta (s).
var stagger_time: float = 1.0
const FAR_DISTANCE := 30.0
var _tick := 0


func setup(enemy_stats: EnemyStats) -> void:
	stats = enemy_stats


func _ready() -> void:
	if stats == null:
		stats = EnemyStats.preset("esbirro")
	add_to_group("enemies")
	collision_layer = 4  # enemies
	collision_mask = 1 | 2 | 4  # mundo, jugador y otros enemigos
	platform_floor_layers = 1  # solo el mundo cuenta como plataforma (nadie viaja montado en otro)
	max_slides = 2  # menos cálculo de colisiones por demonio (con hordas grandes se nota)
	health = Health.new()
	health.name = "Health"
	health.max_health = stats.max_health
	add_child(health)
	health.died.connect(_on_died)
	_build_body()


## Multiplica la vida máxima (dificultad de la oleada).
func set_health_multiplier(multiplier: float) -> void:
	health.set_max_health(stats.max_health * multiplier)
	health.current = health.max_health


func take_damage(amount: float, knockback: Vector3, flash: bool = true) -> void:
	if state == State.DEAD:
		return
	if health.take_damage(amount):
		_knockback += knockback / maxf(stats.size, 1.0)
		if flash:
			_visual.flash()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	# Los lejanos (> 30 m) piensan y se mueven a la mitad de frecuencia (con el doble de paso).
	_tick += 1
	if _target and global_position.distance_squared_to(_target.global_position) > FAR_DISTANCE * FAR_DISTANCE:
		if (_tick + get_instance_id()) % 2 == 1:
			return
		delta *= 2.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if _target == null or not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as Node3D
	_state_time += delta

	var to_target := Vector3.ZERO
	if _target:
		to_target = _target.global_position - global_position
		to_target.y = 0.0
	var distance := to_target.length()
	var move := Vector3.ZERO

	match state:
		State.CHASE:
			if _target and distance > 0.05:
				look_at(global_position + to_target, Vector3.UP)
			if stats.behavior != "melee":
				move = _keep_distance(to_target, distance, delta)
				if _target and distance <= stats.attack_range and _state_time >= 0.4:
					_enter(State.WINDUP)
					_set_glow(true)
			elif _target and distance <= stats.attack_range:
				_enter(State.WINDUP)
				_set_glow(true)
			elif distance > 0.05:
				move = _steer(to_target / distance, delta) * stats.speed
		State.WINDUP:
			_visual.scale = Vector3.ONE * lerpf(1.0, 0.88, clampf(_state_time / stats.windup, 0.0, 1.0))
			if _state_time >= stats.windup:
				_enter(State.RECOVER)
				_strike(distance)
		State.STAGGER:
			_visual.rotation.z = sin(_state_time * 30.0) * 0.15
			if _state_time >= stagger_time:
				_visual.rotation.z = 0.0
				_enter(State.CHASE)
		State.RECOVER:
			_visual.scale = _visual.scale.lerp(Vector3.ONE, clampf(12.0 * delta, 0.0, 1.0))
			if _state_time >= stats.cooldown:
				_enter(State.CHASE)

	_visual.animate(delta, move.length() / maxf(stats.speed, 0.01), state, _state_time, stats.windup)
	velocity.x = move.x + _knockback.x
	velocity.z = move.z + _knockback.z
	_knockback = _knockback.lerp(Vector3.ZERO, clampf(8.0 * delta, 0.0, 1.0))
	move_and_slide()


## Dirección de avance: hacia el jugador, o rodeando el obstáculo con el que se ha chocado.
func _steer(desired: Vector3, delta: float) -> Vector3:
	_detour_left -= delta
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if absf(n.y) > 0.5 or not (col.get_collider() is StaticBody3D):
			continue  # suelo, u otros personajes (se apartan solos)
		n.y = 0.0
		n = n.normalized()
		if n.dot(desired) > -0.2:
			continue  # el obstáculo no está en el camino
		if _detour_left <= 0.0:
			var side := Vector3(n.z, 0.0, -n.x)
			if side.dot(desired) < 0.0 or (absf(side.dot(desired)) < 0.05 and get_instance_id() % 2 == 0):
				side = -side
			_detour = side
		_detour_left = 0.4
	if _detour_left > 0.0:
		return (_detour + desired * 0.25).normalized()
	return desired


## Los que atacan a distancia se mantienen a `keep_distance`: se acercan, retroceden o se mueven de
## lado (cada uno hacia un lado) para no quedarse quietos.
func _keep_distance(to_target: Vector3, distance: float, delta: float) -> Vector3:
	if distance < 0.05:
		return Vector3.ZERO
	var dir := to_target / distance
	if distance > stats.keep_distance + 2.0:
		return _steer(dir, delta) * stats.speed
	if distance < stats.keep_distance - 2.0:
		return _steer(-dir, delta) * stats.speed
	var side := Vector3(dir.z, 0, -dir.x) * (1.0 if get_instance_id() % 2 == 0 else -1.0)
	return _steer(side, delta) * stats.speed * 0.5


func _strike(distance: float) -> void:
	if stats.behavior == "ranged":
		_set_glow(false)
		if _target:
			var from := global_position + Vector3.UP * 1.3 * stats.size - basis.z * 0.5
			Fireball.launch(get_parent(), from, _target.global_position + Vector3.UP, stats.projectile_speed, stats.damage)
			Sfx.play("bola_fuego", from)
		return
	if stats.behavior == "summoner":
		_set_glow(false)
		summon_requested.emit(self)
		return
	_set_glow(false)
	if _target and distance <= stats.attack_range + 0.3 and _target.has_method("take_damage"):
		var result = _target.take_damage(stats.damage, global_position)
		if result == "parried":
			stagger()
			return


## Queda aturdido (sin atacar) y es empujado hacia atrás.
func stagger() -> void:
	if state == State.DEAD:
		return
	_set_glow(false)
	_visual.scale = Vector3.ONE
	_enter(State.STAGGER)
	_knockback += global_basis.z * 5.0


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0


func _on_died() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = 1
	died.emit(self)
	Burst.death(get_parent(), global_position, stats.size)
	Sfx.play("muerte_grande" if stats.size >= 1.3 else "muerte_demonio", global_position)
	if stats.size >= 1.3:  # los demonios grandes sacuden la cámara al caer
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("add_trauma"):
			player.add_trauma(0.25 if stats.size < 1.8 else 0.7)
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3(1.3, 0.05, 1.3), 0.3)
	tween.tween_callback(queue_free)


func _set_glow(on: bool) -> void:
	_visual.set_glow(on)


func _build_body() -> void:
	var s := stats.size
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4 * s
	shape.height = 1.7 * s
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.85 * s
	add_child(col)

	_visual = DemonVisual.new()
	_visual.name = "Visual"
	add_child(_visual)
	_visual.setup(stats.model, s)
