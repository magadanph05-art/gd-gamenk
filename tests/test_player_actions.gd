extends "res://tests/player_helpers.gd"

const FREE_LANE := Vector3(12, 0, 20)


func _forward(p: Node) -> Vector3:
	return -p.get_node("Model").global_basis.z


func _roll() -> void:
	await hold([KEY_CTRL], 2)


func test_roll_distance() -> void:
	var p := await setup_player(FREE_LANE)
	var a := p.global_position
	await _roll()
	await wait_physics(20)
	assert_near(flat_distance(a, p.global_position), 5.8, 0.5, "distancia de la acometida (con el frenado)")


func test_roll_sets_state_and_invulnerability() -> void:
	var p := await setup_player(FREE_LANE)
	await _roll()
	assert_true(p.state == p.State.DASH, "Ctrl debe iniciar la acometida")
	assert_true(p.is_invulnerable(), "invulnerable durante la acometida")
	await wait_physics(16)
	assert_true(p.state == p.State.MOVE and not p.is_invulnerable(), "tras 0,22 s vuelve a MOVE y deja de ser invulnerable")


func test_roll_cooldown() -> void:
	var p := await setup_player(FREE_LANE)
	await _roll()
	await wait_physics(40)  # ≈0,7 s desde el inicio (0,5 s de recarga)
	await _roll()
	assert_true(p.state == p.State.MOVE, "a los 0,7 s la acometida sigue en recarga")
	await wait_physics(70)  # ≈1,9 s desde el inicio
	await _roll()
	assert_true(p.state == p.State.DASH, "pasada la recarga se puede volver a hacer")


func test_roll_no_input_uses_facing() -> void:
	var p := await setup_player(FREE_LANE)
	p.get_node("Model").rotation.y = -PI / 2  # mira a +X
	var a := p.global_position
	await _roll()
	await wait_physics(16)
	var d := p.global_position - a
	assert_true(d.x > 4.5 and absf(d.z) < 0.3, "sin teclas va hacia donde mira (d=%s)" % d)


func test_roll_uses_input_direction() -> void:
	var p := await setup_player(FREE_LANE)
	var a := p.global_position
	press_key(KEY_D, true)
	await _roll()
	press_key(KEY_D, false)
	await wait_physics(30)
	var d := p.global_position - a
	assert_true(d.x > 4.0, "con D pulsada va hacia la derecha de la cámara (d=%s)" % d)


func test_roll_into_crate_stops() -> void:
	var p := await setup_player(Vector3(0, 0, -2))  # la caja ocupa z ∈ [−4,5, −3,5]
	var min_z := INF
	await _roll()
	for i in 40:
		await wait_physics(1)
		min_z = minf(min_z, p.global_position.z)
	assert_true(min_z > -3.5 + 0.35 - 0.02, "la acometida no atraviesa la caja (z mínima %.3f)" % min_z)


func test_roll_into_wall_stops() -> void:
	var p := await setup_player(Vector3(0, 0, 6))  # la pared ocupa z ∈ [7,75, 8,25]
	p.get_node("Model").rotation.y = PI  # mira a +Z
	var max_z := -INF
	await _roll()
	for i in 40:
		await wait_physics(1)
		max_z = maxf(max_z, p.global_position.z)
	assert_true(max_z < 7.75 - 0.35 + 0.02, "la acometida no atraviesa la pared (z máxima %.3f)" % max_z)


func test_roll_off_ledge_falls() -> void:
	var p := await setup_player(Vector3(-5, 1, 0))  # plataforma: x ∈ [−8, −4], techo en y=1
	p.get_node("Model").rotation.y = -PI / 2  # mira a +X, hacia el borde
	await _roll()
	await wait_physics(120)
	assert_true(p.is_on_floor(), "tras caer debe estar en el suelo")
	assert_near(p.global_position.y, 0.0, 0.05, "aterriza en el suelo de la arena")
	assert_true(p.state == p.State.MOVE, "vuelve al estado normal")


func test_one_dash_in_air() -> void:
	var p := await setup_player(FREE_LANE)
	await hold([KEY_SPACE], 2)
	await wait_physics(8)
	await _roll()
	assert_true(p.state == p.State.DASH, "se puede hacer una acometida en el aire")
	var y := p.global_position.y
	await wait_physics(8)
	assert_near(p.global_position.y, y, 0.05, "la acometida en el aire va recta, sin caer")
	p._dash_cooldown_left = 0.0
	await wait_physics(10)
	if not p.is_on_floor():
		await _roll()
		assert_true(p.state != p.State.DASH, "solo una acometida por salto")


func test_jump_and_land() -> void:
	var p := await setup_player(FREE_LANE)
	await hold([KEY_SPACE], 2)
	var max_y := 0.0
	for i in 90:
		await wait_physics(1)
		max_y = maxf(max_y, p.global_position.y)
	assert_true(max_y > 0.7, "el salto sube más de 0,7 m (%.2f)" % max_y)
	assert_true(p.is_on_floor(), "vuelve al suelo")


