extends "res://tests/combat_helpers.gd"
## Fase 4: acometida divina, doble salto y planeo con alas de luz.

const LANE := Vector3(12, 0, 20)


func _max_height(p: Node, frames: int) -> float:
	var top := -INF
	for i in frames:
		await wait_physics(1)
		top = maxf(top, p.global_position.y)
	return top


func test_dash_passes_through_and_damages_enemy() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	p.get_node("Model").rotation.y = 0.0  # mira a −Z
	var e := spawn_enemy("bruto", LANE + Vector3(0, 0, -3))
	e.set_physics_process(false)  # quieto, para que no se aparte
	await wait_physics(2)
	var hp: float = e.health.current
	await hold([KEY_CTRL], 2)
	await wait_physics(16)
	assert_true(p.global_position.z < e.global_position.z - 1.0,
		"la acometida atraviesa al demonio (jugador z=%.2f, demonio z=%.2f)" % [p.global_position.z, e.global_position.z])
	assert_true(e.health.current < hp, "el demonio atravesado recibe daño")
	assert_true(p.collision_mask & 4 != 0, "al acabar vuelve a chocar con los demonios")


func test_dash_hits_each_enemy_once() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	p.get_node("Model").rotation.y = 0.0
	var e := spawn_enemy("bruto", LANE + Vector3(0, 0, -3))
	e.set_physics_process(false)
	await wait_physics(2)
	var hp: float = e.health.current
	await hold([KEY_CTRL], 2)
	await wait_physics(16)
	var lost: float = hp - e.health.current
	assert_true(lost > 0.0 and lost <= 30.0 * 2.0 + 0.01, "un solo golpe por acometida (perdió %.1f)" % lost)


func test_dash_trail_spawns() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_CTRL], 2)
	await wait_physics(16)
	var found := false
	for n in p.get_parent().get_children():
		if n is DashTrail:
			found = true
	assert_true(found, "la acometida deja una estela de luz")


func test_double_jump_goes_higher() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_SPACE], 2)
	var single := await _max_height(p, 70)
	await wait_physics(30)
	assert_true(p.is_on_floor(), "aterriza tras el primer salto")
	await hold([KEY_SPACE], 2)
	await wait_physics(18)
	assert_true(p.air_jumps_left() == 1, "antes del doble salto queda uno")
	await hold([KEY_SPACE], 2)
	assert_true(p.air_jumps_left() == 0, "el doble salto se gasta")
	var double := await _max_height(p, 70)
	assert_true(double > single + 0.5, "el doble salto sube más (%.2f frente a %.2f)" % [double, single])


func test_only_one_air_jump() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_SPACE], 2)
	await wait_physics(15)
	await hold([KEY_SPACE], 2)
	await wait_physics(15)
	var vy_before: float = p.velocity.y
	await hold([KEY_SPACE], 2)
	assert_true(p.velocity.y <= vy_before + 0.01, "no hay un tercer salto")
	await wait_physics(120)
	assert_true(p.is_on_floor() and p.air_jumps_left() == 1, "al aterrizar se recupera el doble salto")


func test_glide_slows_fall_and_opens_wings() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_SPACE], 2)
	await wait_physics(30)  # ya cayendo
	press_key(KEY_SPACE, true)  # aquí gasta el doble salto…
	await wait_physics(2)
	press_key(KEY_SPACE, false)
	await wait_physics(1)
	press_key(KEY_SPACE, true)  # …y manteniendo planea al caer
	var min_vy := 0.0
	var glided := false
	for i in 90:
		await wait_physics(1)
		if p.gliding:
			glided = true
			min_vy = minf(min_vy, p.velocity.y)
	var wings: LightWings = p.get_node("Model/LightWings")
	var open := wings.is_open()
	press_key(KEY_SPACE, false)
	assert_true(glided, "manteniendo el salto al caer se planea")
	assert_true(min_vy >= -p.glide_fall_speed - 0.01, "planeando cae despacio (vy mínima %.2f)" % min_vy)
	assert_true(open or p.is_on_floor(), "las alas de luz se abren al planear")
	await wait_physics(2)
	assert_true(not p.gliding, "al soltar deja de planear")


func test_holding_jump_glides_longer() -> void:
	var p := await setup_player(LANE)
	var t_fall := await _airtime(p, false)
	var t_glide := await _airtime(p, true)
	assert_true(t_glide > t_fall * 1.2, "manteniendo el salto se planea y tarda más en bajar (%d frente a %d pasos)" % [t_glide, t_fall])


## Pasos de física en el aire tras un salto (manteniendo o no la tecla).
func _airtime(p: Node, hold_key: bool) -> int:
	press_key(KEY_SPACE, true)
	await wait_physics(2)
	if not hold_key:
		press_key(KEY_SPACE, false)
	var steps := 2
	while steps < 600:
		await wait_physics(1)
		steps += 1
		if p.is_on_floor():
			break
	press_key(KEY_SPACE, false)
	await wait_physics(10)
	return steps
