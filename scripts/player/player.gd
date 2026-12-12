class_name Player
extends CharacterBody3D
## Caballero jugador en tercera persona: movimiento con físicas, salto, doble salto, planeo con alas
## de luz, acometida divina (impulso que atraviesa y daña a los demonios) y cámara.
## Las armas atacan solas (ver Arsenal); el jugador solo se mueve.
## La parte visual (modelo, animaciones, capa) vive en el nodo `Model` (KnightVisual).

enum State { MOVE, DASH, DEAD }

## Se emite cuando una acometida termina (no si se interrumpe).
signal dash_finished

@export_group("Movimiento")
## Siempre se corre rápido (estilo "survivors" dinámico): no hay tecla de esprintar.
@export var run_speed: float = 5.0
@export var jump_velocity: float = 4.5
## Aceleración al arrancar o cambiar de dirección (m/s²).
@export var ground_acceleration: float = 32.0
## Frenada al soltar las teclas (m/s²).
@export var ground_deceleration: float = 38.0
@export var air_acceleration: float = 16.0
## Para guardia y estocadas (suavizado exponencial, 1/s).
@export var acceleration: float = 12.0
@export var turn_speed: float = 11.0
## Giro máximo del cuerpo (grados por segundo): las medias vueltas se ven, no son instantáneas.
@export var max_turn_rate_degrees: float = 540.0
## Inclinación hacia delante al acelerar y hacia atrás al frenar (grados máximos).
@export var max_pitch_lean_degrees: float = 7.0
## Caída mínima (m/s) para hacer la animación de aterrizaje (en saltos pequeños no se nota).
@export var land_anim_min_fall: float = 5.5
## Inclinación lateral máxima al girar corriendo (grados).
@export var max_lean_degrees: float = 10.0
## Tiempo tras salir de un borde durante el que aún se puede saltar (s).
@export var coyote_time: float = 0.12
## Tiempo que se recuerda un salto pulsado antes de poder hacerse (s).
@export var jump_buffer_time: float = 0.12

@export_group("Acometida divina")
## Impulso corto (Ctrl o Mayús): atraviesa a los demonios, es invulnerable y daña a los que cruza.
@export var dash_distance: float = 5.0
@export var dash_duration: float = 0.22
## Tiempo de recarga, contado desde que termina la acometida.
@export var dash_cooldown: float = 1.0
## Daño base a cada demonio atravesado (lo multiplican la reliquia Daño y el santuario).
@export var dash_damage: float = 30.0
## Distancia horizontal a la que se golpea a los demonios durante la acometida (m).
@export var dash_hit_radius: float = 1.4
## Tiempo que se guarda una acometida pulsada antes de poder hacerse (s).
@export var roll_buffer_time: float = 0.15

@export_group("Doble salto y planeo")
## Saltos extra en el aire (doble salto).
@export var air_jumps: int = 1
@export var double_jump_velocity: float = 4.3
## Manteniendo el salto mientras se cae, se planea con alas de luz a esta velocidad de caída (m/s).
@export var glide_fall_speed: float = 1.6
## Velocidad horizontal al planear respecto a la carrera.
@export var glide_speed_multiplier: float = 1.15

@export_group("Cámara")
@export var mouse_sensitivity: float = 0.002
@export var min_pitch_degrees: float = -60.0
@export var max_pitch_degrees: float = 30.0
## Rapidez con la que la cámara alcanza al caballero (1/s): menor = más retardo.
@export var camera_follow_speed: float = 20.0
## Altura del punto de giro de la cámara (m).
@export var camera_height: float = 1.6
@export var base_fov: float = 70.0
## Apertura extra de la cámara al correr (grados).
@export var sprint_fov_bonus: float = 8.0
## Velocidad a la que la cámara vuelve a su distancia tras apartarse de una pared (m/s).
@export var camera_return_speed: float = 5.0
## Sacudida de cámara: desplazamiento máximo (m) y cuánto trauma se pierde por segundo.
@export var max_shake: float = 0.22
@export var trauma_decay: float = 1.8

## Multiplicadores que aplican las mejoras.
var speed_multiplier: float = 1.0
var roll_cooldown_multiplier: float = 1.0

var state: State = State.MOVE
var mouse_captured: bool = false
## Planeando con las alas de luz.
var gliding: bool = false

@onready var model: KnightVisual = $Model
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var combat: PlayerCombat = $Combat
@onready var arsenal: Arsenal = $Arsenal

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _state_time: float = 0.0
var _dash_direction: Vector3 = Vector3.FORWARD
var _dash_cooldown_left: float = 0.0
var _dash_start: Vector3 = Vector3.ZERO
var _dash_hit := {}
var _air_dash_used := false
var _air_jumps_left := 0
var _wings: LightWings
# Peticiones de la entrada, atendidas en el siguiente paso de física.
var _want_jump: bool = false
var _want_roll: bool = false
var _roll_buffer_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _coyote_left: float = 0.0
var _camera_distance: float = 0.0
var _trauma := 0.0
var _shake_time := 0.0
var _last_move_yaw: float = 0.0
var _prev_flat_speed: float = 0.0
var _pitch_lean: float = 0.0


func _ready() -> void:
	add_to_group("player")
	set_mouse_captured(true)
	combat.died.connect(_on_died)
	# La cámara sigue al caballero por su cuenta (con retardo), no rígidamente.
	camera_pivot.top_level = true
	camera_pivot.global_position = global_position + Vector3.UP * camera_height
	_camera_distance = spring_arm.spring_length
	camera.fov = base_fov
	_add_fill_light()
	# La espada va siempre en la mano: los ataques solo muestran el tajo, sin animación.
	model.set_sword_drawn_now(true)
	_wings = LightWings.new()
	_wings.name = "LightWings"
	model.add_child(_wings)


## Daño recibido de un enemigo situado en `from` (se ignora durante la voltereta).
## Devuelve "hit" o "ignored".
func take_damage(amount: float, from: Vector3 = Vector3.INF) -> String:
	return combat.take_damage(amount, from)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		set_mouse_captured(false)  # (en la partida lo atiende antes el menú de pausa)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not mouse_captured:
		set_mouse_captured(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("roll") or event.is_action_pressed("sprint"):
		_want_roll = true
		_roll_buffer_left = roll_buffer_time
	elif event.is_action_pressed("jump"):
		_want_jump = true
		_jump_buffer_left = jump_buffer_time
	elif event is InputEventMouseMotion and mouse_captured:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation.x = clampf(camera_pivot.rotation.x - event.relative.y * mouse_sensitivity,
				deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_dash_cooldown_left = maxf(_dash_cooldown_left - delta, 0.0)
	_state_time += delta
	_want_roll = _want_roll or _roll_buffer_left > 0.0
	_roll_buffer_left = maxf(_roll_buffer_left - delta, 0.0)
	_want_jump = _want_jump or _jump_buffer_left > 0.0
	_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)
	_coyote_left = coyote_time if is_on_floor() else maxf(_coyote_left - delta, 0.0)
	if is_on_floor():
		_air_jumps_left = air_jumps
		_air_dash_used = false

	match state:
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
			velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * delta)
		State.MOVE:
			_process_move(delta)
		State.DASH:
			_process_dash()

	_want_jump = false
	_want_roll = false

	var was_on_floor := is_on_floor()
	var fall_speed := -velocity.y
	move_and_slide()
	if is_on_floor() and not was_on_floor and state == State.MOVE:
		if fall_speed >= land_anim_min_fall:
			model.play_land()
			Sfx.play("aterrizaje")
		else:
			model.play_locomotion()  # saltito: pasa directo a andar/correr, sin frenazo
	_update_model(delta)
	_update_camera(delta)


func _on_died() -> void:
	_enter(State.DEAD)
	model.play_death()
	_set_gliding(false)
	collision_mask |= 4


func is_invulnerable() -> bool:
	return state == State.DASH


## Saltos en el aire que quedan (doble salto).
func air_jumps_left() -> int:
	return _air_jumps_left


## Segundos que faltan para poder volver a hacer la acometida.
func dash_cooldown_left() -> float:
	return _dash_cooldown_left


func _process_move(delta: float) -> void:
	if _want_roll and _dash_cooldown_left == 0.0 and (is_on_floor() or not _air_dash_used):
		_start_dash()
		return
	var jumped := false
	if _want_jump and (is_on_floor() or _coyote_left > 0.0) and velocity.y <= 0.5:
		velocity.y = jump_velocity
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		jumped = true
		model.play_jump()
		Sfx.play("salto")
	elif _want_jump and not is_on_floor() and _air_jumps_left > 0:
		# Doble salto: un aleteo de las alas de luz.
		velocity.y = double_jump_velocity
		_air_jumps_left -= 1
		_jump_buffer_left = 0.0
		jumped = true
		model.play_jump()
		_wings.flap()
		Sfx.play("aleteo")
	# Planeo: mantener el salto mientras se cae.
	var glide := not jumped and not is_on_floor() and velocity.y < 0.0 and Input.is_action_pressed("jump")
	_set_gliding(glide)
	if gliding:
		velocity.y = maxf(velocity.y, -glide_fall_speed)

	var direction := _input_direction()
	var speed := run_speed * speed_multiplier * (glide_speed_multiplier if gliding else 1.0)
	_accelerate(direction * speed, delta)


func _set_gliding(on: bool) -> void:
	if on == gliding:
		return
	gliding = on
	_wings.set_open(on)


## Lleva la velocidad horizontal hacia `target` con aceleración y frenada separadas.
func _accelerate(target: Vector3, delta: float) -> void:
	var current := Vector3(velocity.x, 0.0, velocity.z)
	var rate: float
	if not is_on_floor():
		rate = air_acceleration
	elif target.length() < 0.01:
		rate = ground_deceleration
	elif current.dot(target) < 0.0:
		rate = ground_acceleration + ground_deceleration  # media vuelta: frena y arranca a la vez
	else:
		rate = ground_acceleration
	current = current.move_toward(target, rate * delta)
	velocity.x = current.x
	velocity.z = current.z


func _process_dash() -> void:
	var speed := dash_distance / dash_duration
	velocity.x = _dash_direction.x * speed
	velocity.z = _dash_direction.z * speed
	velocity.y = 0.0  # recto, también en el aire
	_hit_dashed_enemies()
	if _state_time >= dash_duration:
		_end_dash()


## Daña una vez a cada demonio que la acometida atraviesa.
func _hit_dashed_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e == null or e.state == Enemy.State.DEAD or _dash_hit.has(e.get_instance_id()):
			continue
		var d := e.global_position - global_position
		if Vector2(d.x, d.z).length() <= dash_hit_radius + 0.4 * e.stats.size and absf(d.y) < 2.5:
			_dash_hit[e.get_instance_id()] = true
			# Lo aparta hacia un lado (si se empujara hacia delante, acabaría pegado al caballero).
			var side := _dash_direction.cross(Vector3.UP)
			if side.dot(d) < 0.0:
				side = -side
			arsenal.deal_damage(e, dash_damage, side * 5.0)


func _end_dash() -> void:
	state = State.MOVE
	collision_mask |= 4  # vuelve a chocar con los demonios
	_dash_cooldown_left = dash_cooldown * roll_cooldown_multiplier
	velocity.x *= 0.4
	velocity.z *= 0.4
	DashTrail.spawn(get_parent(), _dash_start, global_position)
	dash_finished.emit()


func _start_dash() -> void:
	_roll_buffer_left = 0.0
	_set_gliding(false)
	if not is_on_floor():
		_air_dash_used = true
	var direction := _input_direction()
	_dash_direction = direction.normalized() if direction.length() > 0.1 else _model_forward()
	model.rotation.y = atan2(-_dash_direction.x, -_dash_direction.z)
	_dash_start = global_position
	_dash_hit.clear()
	collision_mask &= ~4  # atraviesa a los demonios (sigue chocando con muros y cajas)
	_enter(State.DASH)
	_wings.flap()
	Sfx.play("acometida")


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0


func _input_direction() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return get_camera_basis() * Vector3(input_dir.x, 0.0, input_dir.y)


## Luz de relleno suave y fría que acompaña a la cámara: el caballero se lee bien aunque esté a
## contraluz de la luna (técnica habitual de iluminación de personajes en juegos).
func _add_fill_light() -> void:
	var fill := OmniLight3D.new()
	fill.name = "FillLight"
	fill.light_color = Color(0.78, 0.84, 1.0)
	fill.light_energy = 0.9
	fill.light_specular = 0.35
	fill.omni_range = 9.0
	fill.omni_attenuation = 1.4
	fill.shadow_enabled = false
	fill.light_volumetric_fog_energy = 0.0  # no ilumina la niebla (no se ve el foco)
	fill.position = Vector3(0, 0.6, 0)
	camera.add_child(fill)


## Dirección horizontal hacia la que mira el caballero (hacia donde salen sus ataques).
func facing() -> Vector3:
	return _model_forward()


func _model_forward() -> Vector3:
	return Vector3(-sin(model.rotation.y), 0.0, -cos(model.rotation.y))


## Dirección horizontal hacia la que mira la cámara (normalizada).
func get_camera_forward() -> Vector3:
	return -get_camera_basis().z


## Base de la cámara solo con el giro horizontal (sin inclinación).
func get_camera_basis() -> Basis:
	return Basis(Vector3.UP, camera_pivot.rotation.y)


func _update_model(delta: float) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var lean_target := 0.0
	if state == State.MOVE and flat.length() > 0.2:
		var target := atan2(-flat.x, -flat.z)
		# Giro suave (exponencial) con tope de velocidad angular.
		var diff := wrapf(target - model.rotation.y, -PI, PI)
		var step := diff * (1.0 - exp(-turn_speed * delta))
		var max_step := deg_to_rad(max_turn_rate_degrees) * delta
		model.rotation.y = wrapf(model.rotation.y + clampf(step, -max_step, max_step), -PI, PI)
		# Inclinarse hacia el interior de la curva, más cuanto más rápido.
		var yaw_rate := wrapf(target - _last_move_yaw, -PI, PI) / delta
		_last_move_yaw = target
		var amount := clampf(yaw_rate * flat.length() / run_speed * 0.15, -1.0, 1.0)
		lean_target = amount * deg_to_rad(max_lean_degrees)
	model.rotation.z = lerpf(model.rotation.z, lean_target, clampf(10.0 * delta, 0.0, 1.0))
	# Cabeceo: hacia delante al acelerar (y en la acometida), hacia atrás al frenar.
	var accel := (flat.length() - _prev_flat_speed) / maxf(delta, 0.0001)
	_prev_flat_speed = flat.length()
	var max_pitch := deg_to_rad(max_pitch_lean_degrees)
	var pitch_target := 0.0
	if state == State.DASH:
		pitch_target = -deg_to_rad(18.0)
	elif state == State.MOVE and is_on_floor():
		pitch_target = clampf(-accel * 0.006, -max_pitch, max_pitch * 0.7)
	_pitch_lean = lerpf(_pitch_lean, pitch_target, clampf(8.0 * delta, 0.0, 1.0))
	model.rotation.x = _pitch_lean
	model.set_locomotion(flat.length(), is_on_floor())


func _update_camera(delta: float) -> void:
	var target := global_position + Vector3.UP * camera_height
	if camera_pivot.global_position.distance_to(target) > 3.0:
		camera_pivot.global_position = target  # teletransporte: sin retardo
	else:
		camera_pivot.global_position = camera_pivot.global_position.lerp(target, 1.0 - exp(-camera_follow_speed * delta))
	# Distancia: se acerca de golpe ante una pared (para no atravesarla) y vuelve poco a poco.
	var allowed := spring_arm.get_hit_length()
	if allowed < _camera_distance:
		_camera_distance = allowed
	else:
		_camera_distance = move_toward(_camera_distance, allowed, camera_return_speed * delta)
	camera.position = Vector3(0.0, 0.0, _camera_distance)
	# Sacudida (trauma): desplazamiento con ruido, proporcional al cuadrado del trauma.
	_trauma = maxf(_trauma - trauma_decay * delta, 0.0)
	_shake_time += delta
	var k := _trauma * _trauma * max_shake
	camera.h_offset = k * (sin(_shake_time * 47.0) + 0.5 * sin(_shake_time * 83.0 + 1.7))
	camera.v_offset = k * (sin(_shake_time * 53.0 + 0.9) + 0.5 * sin(_shake_time * 91.0 + 2.3))
	# Apertura al correr.
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var fov_target := base_fov + sprint_fov_bonus * clampf(flat_speed / (run_speed * speed_multiplier), 0.0, 1.0)
	camera.fov = lerpf(camera.fov, fov_target, clampf(6.0 * delta, 0.0, 1.0))


## Sacude la cámara: `amount` 0–1 (golpe recibido ~0,45; remate ~0,15; jefe muerto ~0,7).
func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func set_mouse_captured(captured: bool) -> void:
	mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
