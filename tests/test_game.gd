extends "res://tests/game_helpers.gd"


func test_xp_curve() -> void:
	var main = await start_game()
	assert_true(game(main).xp_to_next(1) == 70 and game(main).xp_to_next(2) == 120, "70 exp para el nivel 2, 120 para el 3")


func test_kill_drops_xp_gem() -> void:
	var main = await start_game()
	await wait_physics(120)
	var e = alive_enemies()[0]
	e.take_damage(1000.0, Vector3.ZERO)
	await wait_physics(2)
	assert_true(game(main).xp == 0, "matar no da la exp directamente (hay %d)" % game(main).xp)
	var gems := tree.get_nodes_in_group("pickups").filter(func(p): return p.kind == "xp")
	assert_true(gems.size() == 1 and gems[0].value == 10, "el esbirro suelta una gema de 10 de exp")


func test_level_up_pauses_and_offers_three() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(2)
	assert_true(game(main).level == 2, "sube a nivel 2")
	assert_true(tree.paused, "el juego se pausa para elegir mejora")
	var ui = main.get_node("LevelUp")
	assert_true(ui.visible, "se muestra la elección de mejora")
	var opts: Array = ui.options
	assert_true(opts.size() == 3, "se ofrecen 3 opciones")


func test_level_up_ignores_immediate_clicks() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(2)
	var ui = main.get_node("LevelUp")
	ui.choose(1)  # un clic que venía del combo
	await wait_physics(2)
	assert_true(tree.paused and ui.visible, "un clic justo al abrir no elige ninguna mejora")
	await wait_physics(30)
	ui.choose(1)
	await wait_physics(2)
	assert_true(not tree.paused, "pasado un momento ya se puede elegir")


func test_multiple_level_ups_chain() -> void:
	var main = await start_game()
	game(main).add_xp(190)
	await wait_physics(2)
	assert_true(game(main).level == 3, "190 exp sube dos niveles")
	var ui = main.get_node("LevelUp")
	await wait_physics(30)
	ui.choose(0)
	await wait_physics(2)
	assert_true(tree.paused and ui.visible, "queda una segunda elección pendiente")
	await wait_physics(30)
	ui.choose(0)
	await wait_physics(2)
	assert_true(not tree.paused, "tras elegir las dos se reanuda")


func test_player_death_shows_defeat() -> void:
	var main = await start_game()
	main.get_node("Player").take_damage(1000)
	await wait_physics(5)
	assert_true(game(main).state == game(main).State.DEFEAT, "al morir se pierde la partida")
	assert_true(tree.paused and main.get_node("EndScreen").visible, "se pausa y se muestra la derrota")


func test_hud_shows_wave_health_and_level() -> void:
	var main = await start_game()
	await wait_physics(120)
	var hud = main.get_node("HUD")
	assert_true(hud.wave_text().contains("1/10"), "el HUD muestra la oleada 1/10 (%s)" % hud.wave_text())
	main.get_node("Player").take_damage(25)
	await wait_physics(2)
	assert_near(hud.health_ratio(), 0.75, 0.01, "la barra de vida refleja el daño")
	game(main).add_xp(10)
	await wait_physics(2)
	assert_near(hud.xp_ratio(), 10.0 / 70.0, 0.01, "la barra de experiencia refleja la exp")


func test_choose_option_applies_and_unpauses() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(30)
	var ui = main.get_node("LevelUp")
	var opt: Dictionary = ui.options[0]
	ui.choose(0)
	await wait_physics(2)
	var arsenal = main.get_node("Player/Arsenal")
	var applied: bool = (opt.kind == "new_weapon" and arsenal.weapon(opt.id) != null) \
		or (opt.kind in ["new_relic", "relic_up"] and arsenal.relic_value(opt.id) > 0.0) \
		or opt.kind == "weapon_up"
	assert_true(applied, "la opción elegida se aplica (%s)" % [opt])
	assert_true(not tree.paused and not ui.visible, "se reanuda el juego")


func test_keys_choose_option() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(30)
	press_key(KEY_2, true)
	press_key(KEY_2, false)
	await wait_physics(2)
	assert_true(not tree.paused, "la tecla 2 elige la segunda opción")


func test_option_cards_show_rarity() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(5)
	var ui = main.get_node("LevelUp")
	for o in ui.options:
		assert_true(o.has("rarity") and o.has("text"), "cada carta tiene rareza y texto")


func test_hud_lists_weapons_and_relics() -> void:
	var main = await start_game()
	var arsenal = main.get_node("Player/Arsenal")
	arsenal.add_weapon("rayo")
	arsenal.add_relic("dano", 1)
	await wait_physics(3)
	var text: String = main.get_node("HUD").arsenal_text()
	assert_true(text.contains("Espada divina") and text.contains("Rayo en cadena"), "el HUD muestra las armas (%s)" % text)
	assert_true(text.contains("Daño"), "y las reliquias (%s)" % text)


## Nivel al que se llega con toda la experiencia de las oleadas 1..`upto`.
func _level_after_waves(g: Node, upto: int) -> int:
	var total := 0
	for i in upto:
		var comp: Dictionary = WaveManager.WAVES[i]
		for kind in comp:
			total += EnemyStats.preset(kind).xp * comp[kind]
	var level := 1
	while total >= g.xp_to_next(level):
		total -= g.xp_to_next(level)
		level += 1
	return level


func test_level_pace() -> void:
	var main = await start_game()
	var g = game(main)
	var at_wave4 := _level_after_waves(g, 3)
	var at_end := _level_after_waves(g, 10)
	assert_true(at_wave4 >= 5 and at_wave4 <= 7, "al llegar a la oleada 4 se va por el nivel 5–7 (nivel %d)" % at_wave4)
	assert_true(at_end >= 15 and at_end <= 20, "al acabar la partida, nivel 15–20 (nivel %d)" % at_end)


func test_level_up_flash() -> void:
	var main = await start_game()
	game(main).add_xp(70)
	await wait_physics(2)
	assert_true(main.get_node("HUD").flash_alpha() > 0.1, "al subir de nivel hay un destello dorado")
	assert_true(not tree.get_nodes_in_group("levelup_fx").is_empty(), "y un estallido de luz alrededor del caballero")
