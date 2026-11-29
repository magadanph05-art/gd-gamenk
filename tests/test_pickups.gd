extends "res://tests/game_helpers.gd"
## Gemas de experiencia, almas redimidas e imán.


## Partida sin oleadas ni armas: solo lo que pone cada prueba.
func _quiet_game() -> Node:
	var main = await start_game()
	waves(main).set_physics_process(false)
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)
	return main


func _player_pos(main: Node) -> Vector3:
	return main.get_node("Player").global_position


func test_gem_tiers() -> void:
	assert_true(Pickup.tier_for(8) == 0 and Pickup.tier_for(10) == 0, "gema pequeña hasta 10 de exp")
	assert_true(Pickup.tier_for(30) == 1, "mediana hasta 30")
	assert_true(Pickup.tier_for(200) == 2, "grande por encima")


func test_magnet_pulls_close_gems_only() -> void:
	var main = await _quiet_game()
	var g = game(main)
	g.spawn_pickup("xp", 10, _player_pos(main) + Vector3(2.5, 0, 0))
	g.spawn_pickup("xp", 7, _player_pos(main) + Vector3(-6, 0, 0))
	await wait_physics(90)
	assert_true(g.xp == 10, "la gema cercana vuela hasta el caballero y da su exp (exp %d)" % g.xp)
	assert_true(tree.get_nodes_in_group("pickups").size() == 1, "la lejana sigue en el suelo")


func test_magnet_relic_reaches_further() -> void:
	var main = await _quiet_game()
	var g = game(main)
	main.get_node("Player/Arsenal").add_relic("iman", 3)  # legendaria: +75 % → 5,25 m
	g.spawn_pickup("xp", 10, _player_pos(main) + Vector3(5.0, 0, 0))
	await wait_physics(120)
	assert_true(g.xp == 10, "con el Imán se recogen gemas a 5 m (exp %d)" % g.xp)


func test_souls_are_counted_and_shown() -> void:
	var main = await _quiet_game()
	var g = game(main)
	g.spawn_pickup("alma", 3, _player_pos(main) + Vector3(1.0, 0, 1.0))
	await wait_physics(60)
	assert_true(g.souls == 3, "se suman las almas redimidas (%d)" % g.souls)
	assert_true(main.get_node("HUD").souls_text().contains("3"), "el HUD muestra las almas (%s)" % main.get_node("HUD").souls_text())


func test_drops_by_enemy_type() -> void:
	var main = await _quiet_game()
	var g = game(main)
	var e := preload("res://scenes/enemies/enemy.tscn").instantiate()
	e.setup(EnemyStats.preset("bruto"))
	main.get_node("Enemies").add_child(e)
	e.global_position = _player_pos(main) + Vector3(10, 0, 0)
	e.set_physics_process(false)
	e.died.connect(func(en): waves(main).enemy_killed.emit(en))
	e.take_damage(10000.0, Vector3.ZERO)
	await wait_physics(2)
	var souls := 0
	var xp := 0
	for p in tree.get_nodes_in_group("pickups"):
		if p.kind == "alma":
			souls += p.value
		else:
			xp += p.value
	assert_true(souls == 3, "el bruto libera 3 almas (%d)" % souls)
	assert_true(xp == 30, "y una gema de 30 de exp (%d)" % xp)


func test_wave_cleared_attracts_everything() -> void:
	var main = await _quiet_game()
	var g = game(main)
	g.spawn_pickup("xp", 10, _player_pos(main) + Vector3(12, 0, 0))
	g.spawn_pickup("alma", 1, _player_pos(main) + Vector3(-12, 0, 3))
	waves(main).wave_cleared.emit(1)
	await wait_physics(150)
	assert_true(g.xp == 10 and g.souls == 1, "al superar la oleada todo vuela al caballero (exp %d, almas %d)" % [g.xp, g.souls])
