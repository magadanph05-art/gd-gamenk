extends "res://tests/combat_helpers.gd"

const LANE := Vector3(12, 0, 20)


func _still(kind: String, pos: Vector3) -> CharacterBody3D:
	var e := spawn_enemy(kind, pos)
	e.set_physics_process(false)
	return e


func test_attacks_nearby_enemy_by_itself() -> void:
	var p := await setup_player(LANE)
	var e := _still("bruto", LANE + Vector3(0, 0, -1.6))  # delante, sin tocar nada
	await wait_physics(90)
	assert_true(e.health.current < e.health.max_health, "la espada golpea sola al enemigo cercano (vida %.0f)" % e.health.current)


func test_sword_always_in_hand() -> void:
	var p := await setup_player(LANE)
	assert_true(p.get_node("Model").is_sword_drawn(), "la espada empieza en la mano")
	await wait_physics(400)  # más que el antiguo tiempo de envainar
	assert_true(p.get_node("Model").is_sword_drawn(), "y no se envaina nunca")


func test_long_reach() -> void:
	await setup_player(LANE)
	var e := _still("bruto", LANE + Vector3(0, 0, -4.0))
	await wait_physics(60)
	assert_true(e.health.current < e.health.max_health, "el tajo alcanza a 4 m (vida %.0f)" % e.health.current)


func test_ignores_far_enemies() -> void:
	await setup_player(LANE)
	var e := _still("bruto", LANE + Vector3(0, 0, -7))
	await wait_physics(90)
	assert_near(e.health.current, e.health.max_health, 0.01, "no ataca a enemigos lejanos")


func test_slash_without_attack_animation() -> void:
	var p := await setup_player(LANE)
	var anim: AnimationTree = p.get_node("Model").animation_tree
	_still("jefe", LANE + Vector3(0, 0, -2.5))
	var saw_slash := false
	var animated := false
	for i in 90:
		await wait_physics(1)
		saw_slash = saw_slash or not tree.get_nodes_in_group("sword_slash").is_empty()
		animated = animated or anim.get("parameters/upper/active")
	assert_true(saw_slash, "al atacar aparece el tajo")
	assert_true(not animated, "el caballero no hace animación de ataque")


func test_attack_goes_where_knight_looks() -> void:
	var p := await setup_player(LANE)  # mira hacia −Z
	var side := _still("jefe", LANE + Vector3(3.0, 0, 0))  # a la derecha (+X), fuera del tajo
	await wait_physics(60)
	var f: Vector3 = -p.get_node("Model").global_basis.z
	assert_true(f.z < -0.95, "el caballero no se gira hacia el enemigo (mira a %s)" % f)
	assert_near(side.health.current, side.health.max_health, 0.01, "y no ataca a un enemigo que no tiene delante")
	var front := _still("jefe", LANE + Vector3(0, 0, -2.5))
	await wait_physics(60)
	assert_true(front.health.current < front.health.max_health, "ataca hacia donde mira")


func test_combo_damage_cycles() -> void:
	await setup_player(LANE)
	var e := _still("jefe", LANE + Vector3(0, 0, -1.9))
	var log := []
	var last: float = e.health.current
	for i in 150:
		await wait_physics(1)
		if e.health.current < last:
			log.append(snappedf(last - e.health.current, 0.01))
			last = e.health.current
	assert_true(log.size() >= 3, "golpea varias veces seguidas (%s)" % [log])
	if log.size() >= 3:
		assert_true(log.slice(0, 3) == [20.0, 20.0, 35.0], "el combo hace 20, 20 y 35 (%s)" % [log])


func test_does_not_slow_movement() -> void:
	var p := await setup_player(LANE)
	var pivot: Node3D = p.get_node("CameraPivot")
	pivot.rotation.y = -PI / 2  # correr hacia +X
	for i in 6:
		_still("esbirro", LANE + Vector3(1.5 + i * 1.5, 0, 0.9))  # enemigos junto al camino
	press_key(KEY_W, true)
	await wait_physics(20)
	var a := p.global_position
	await wait_physics(60)
	press_key(KEY_W, false)
	assert_true(flat_distance(a, p.global_position) > 3.8, "atacar no frena al caballero (%.2f m en 1 s)" % flat_distance(a, p.global_position))


func test_no_manual_attack_or_block() -> void:
	var p := await setup_player(LANE)
	click()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await wait_physics(10)
	assert_true(p.state == p.State.MOVE, "el clic no ataca ni bloquea: todo es automático")
	assert_true(not tree.get_nodes_in_group("sword_slash").is_empty(), "la espada ataca siempre, haya o no enemigos")


func test_damage_relic_boosts_sword() -> void:
	var p := await setup_player(LANE)
	p.get_node("Arsenal").add_relic("dano", 3)  # +30 %
	var e := _still("jefe", LANE + Vector3(0, 0, -1.9))
	var start: float = e.health.current
	for i in 40:
		await wait_physics(1)
		if e.health.current < start:
			break
	await wait_physics(1)
	assert_near(start - e.health.current, 26.0, 0.01, "con Daño legendario el primer golpe hace 26")
