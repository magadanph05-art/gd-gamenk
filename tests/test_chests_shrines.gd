extends "res://tests/game_helpers.gd"
## Cofres (se abren con almas: elegir 1 de 3) y santuarios (curan toda la vida).


func _quiet_game() -> Node:
	var main = await start_game()
	waves(main).set_physics_process(false)
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)
	return main


func _press_interact() -> void:
	press_key(KEY_E, true)
	await wait_physics(2)
	press_key(KEY_E, false)
	await wait_physics(1)


func _place_player_near(main: Node, node: Node3D, offset: Vector3) -> CharacterBody3D:
	var p: CharacterBody3D = main.get_node("Player")
	p.global_position = node.global_position + offset
	p.velocity = Vector3.ZERO
	await wait_physics(3)
	return p


func test_chests_are_placed() -> void:
	var main = await _quiet_game()
	var chests := tree.get_nodes_in_group("chests")
	assert_true(chests.size() == 8, "hay 8 cofres en el patio (%d)" % chests.size())
	assert_true(tree.get_nodes_in_group("shrines").size() == 3, "y 3 santuarios")
	assert_true(game(main).chest_cost() == 5, "el primer cofre cuesta 5 almas")


func test_chest_needs_souls() -> void:
	var main = await _quiet_game()
	var chest: Node3D = tree.get_nodes_in_group("chests")[0]
	await _place_player_near(main, chest, Vector3(1.6, 0, 0))
	await _press_interact()
	assert_true(not chest.opened and not tree.paused, "sin almas suficientes el cofre no se abre")


func test_chest_opens_choice_of_three() -> void:
	var main = await _quiet_game()
	var g = game(main)
	g.add_souls(7)
	var chest: Node3D = tree.get_nodes_in_group("chests")[0]
	await _place_player_near(main, chest, Vector3(1.6, 0, 0))
	await _press_interact()
	var ui = main.get_node("LevelUp")
	assert_true(chest.opened, "con 5 almas el cofre se abre")
	assert_true(g.souls == 2, "y cuesta 5 almas (quedan %d)" % g.souls)
	assert_true(tree.paused and ui.visible and ui.options.size() == 3, "se elige 1 de 3 mejoras")
	await wait_physics(30)
	ui.choose(0)
	await wait_physics(2)
	assert_true(not tree.paused and not ui.visible, "tras elegir sigue la partida")
	assert_true(g.chest_cost() == 10, "el siguiente cofre cuesta 10")
	await _press_interact()
	assert_true(not tree.paused, "un cofre abierto no se vuelve a abrir")


func test_chest_luck_bonus() -> void:
	var main = await _quiet_game()
	var a = main.get_node("Player/Arsenal")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var normal := 0
	var chest := 0
	for i in 400:
		for o in a.roll_options(rng, 3):
			normal += o.rarity
		for o in a.roll_options(rng, 3, 0.5):
			chest += o.rarity
	assert_true(chest > normal * 1.15, "los cofres dan rarezas más altas (%d frente a %d)" % [chest, normal])


func test_shrine_heals_when_standing_inside() -> void:
	var main = await _quiet_game()
	var shrine: Node3D = tree.get_nodes_in_group("shrines")[0]
	var p := await _place_player_near(main, shrine, Vector3(0.5, 0, 0))
	var hp: Health = p.combat.health
	p.take_damage(60)
	await wait_physics(int(60 * 1.0))
	assert_true(hp.current < hp.max_health, "no cura al instante: hay que quedarse dentro")
	await wait_physics(int(60 * 2.5))
	assert_near(hp.current, hp.max_health, 0.01, "tras 3 s dentro, vida completa")
	assert_true(not shrine.active, "el santuario se apaga tras usarlo")
	p.take_damage(30)
	await wait_physics(240)
	assert_true(hp.current < hp.max_health, "apagado no vuelve a curar")
	waves(main).wave_started.emit(2)
	await wait_physics(2)
	assert_true(shrine.active, "se recarga al empezar la siguiente oleada")
