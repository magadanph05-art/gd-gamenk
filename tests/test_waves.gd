extends "res://tests/game_helpers.gd"


func test_wave_table() -> void:
	var table: Array = load("res://scripts/game/wave_manager.gd").WAVES
	assert_true(table.size() == 10, "hay 10 oleadas")
	assert_true(table[0] == {"esbirro": 21}, "oleada 1: 21 esbirros (es %s)" % [table[0]])
	assert_true(table[4].get("esbirro", 0) == 42 and table[4].get("bruto", 0) == 4, "oleada 5 según el diseño")
	assert_true(table[9].get("jefe", 0) == 1, "la oleada 10 tiene al jefe")


func test_wave1_spawns_its_esbirros() -> void:
	var main = await start_game()
	# que las armas no maten a ninguno antes de contarlos
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)
	await wait_physics(480)  # los grupos (de 4 a 7) salen cada 0,8 s
	var enemies := alive_enemies()
	assert_true(enemies.size() == 21, "la oleada 1 trae 21 enemigos (hay %d)" % enemies.size())
	var player: Node3D = main.get_node("Player")
	for e in enemies:
		assert_true(e.stats.display_name == "Esbirro", "todos son esbirros")
	assert_true(waves(main).current_wave == 1, "estamos en la oleada 1")


func test_spawn_points_far_from_player() -> void:
	var main = await start_game()
	var player: Node3D = main.get_node("Player")
	var wm = waves(main)
	for i in 30:
		var p: Vector3 = wm.pick_spawn_point()
		assert_true(Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() >= 8.0, "aparecen lejos del jugador")
		var arena = main.get_node("Arena")
		assert_true(absf(p.x) <= arena.half_size and absf(p.z) <= arena.half_size, "aparecen dentro del patio")
		assert_true(arena.is_free(p, 0.6), "y nunca dentro de una ruina (%s)" % p)


func test_wave_cleared_advances() -> void:
	var main = await start_game()
	var cleared := []
	waves(main).wave_cleared.connect(func(n): cleared.append(n))
	await clear_current_wave(main)
	assert_true(cleared == [1], "se emite wave_cleared(1) (obtenido %s)" % [cleared])
	await wait_playing(main, int(60 * (waves(main).break_time + 2.0)))
	assert_true(waves(main).current_wave == 2, "tras el respiro empieza la oleada 2")


func test_health_scales_per_wave() -> void:
	var main = await start_game()
	kill_all()
	waves(main).start_wave(5)
	await wait_physics(30)
	var e = alive_enemies()[0]
	var base: float = {"Esbirro": 70.0, "Corredor": 45.0, "Bruto": 300.0, "Lanzallamas": 55.0,
		"Invocador": 160.0}[e.stats.display_name]
	assert_near(e.health.max_health, base * 1.48, 0.01, "en la oleada 5 la vida sube un 48 % (12 % por oleada)")


func test_max_alive_cap() -> void:
	var main = await start_game()
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)  # que las armas no maten a los enemigos mientras aparecen
	main.get_node("Player").combat.health.set_max_health(1e9, true)  # y que el caballero no caiga
	waves(main).start_wave(9)
	var most := 0
	for i in 1200:
		await wait_physics(1)
		most = maxi(most, alive_enemies().size())
	assert_true(most <= 90, "nunca hay más de 90 enemigos vivos (máximo %d)" % most)
	assert_true(most >= 65, "pero sí llegan a ser una horda (máximo %d)" % most)


func test_enemies_arrive_in_groups_that_surround() -> void:
	var main = await start_game()
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)
	var groups := []
	waves(main).group_spawned.connect(func(count, center): groups.append([count, center]))
	waves(main).start_wave(9)
	await wait_physics(400)
	assert_true(groups.size() >= 5, "aparecen varios grupos (%d)" % groups.size())
	var player: Node3D = main.get_node("Player")
	var angles := []
	for g in groups:
		assert_true(g[0] >= 4 and g[0] <= 7, "cada grupo trae de 4 a 7 enemigos (%d)" % g[0])
		var to: Vector3 = g[1] - player.global_position
		assert_true(Vector2(to.x, to.z).length() >= 8.0, "los grupos aparecen lejos del caballero")
		angles.append(atan2(to.z, to.x))
	var spread := 0.0
	for i in range(1, angles.size()):
		spread = maxf(spread, absf(angle_difference(angles[0], angles[i])))
	assert_true(spread > PI * 0.5, "los grupos llegan desde lados distintos (%.0f°)" % rad_to_deg(spread))


func test_victory_after_wave_10() -> void:
	var main = await start_game()
	waves(main).start_wave(10)
	await clear_current_wave(main, 3000)
	await wait_physics(10)
	assert_true(game(main).state == game(main).State.VICTORY, "tras la oleada 10 se gana la partida")
	assert_true(main.get_node("EndScreen").visible, "se muestra la pantalla final")
