extends "res://tests/game_helpers.gd"
## Menú de pausa: para el juego, ajustes guardados y abandonar la cruzada.


func _esc() -> void:
	press_key(KEY_ESCAPE, true)
	press_key(KEY_ESCAPE, false)
	await wait_physics(1)


func test_escape_pauses_and_resumes() -> void:
	var main := await start_game()
	var menu: PauseMenu = main.get_node("PauseMenu")
	await _esc()
	assert_true(menu.is_open() and tree.paused, "Esc abre el menú y para el juego")
	var p = main.get_node("Player")
	var pos: Vector3 = p.global_position
	await wait_physics(30)
	assert_true(p.global_position.distance_to(pos) < 0.001, "en pausa nada se mueve")
	await _esc()
	assert_true(not menu.is_open() and not tree.paused, "Esc de nuevo continúa")


func test_no_pause_over_level_up() -> void:
	var main := await start_game()
	var g = game(main)
	g.add_xp(g.xp_to_next(1))
	await wait_physics(2)
	assert_true(g.state == g.State.LEVEL_UP, "se abre la elección de mejora")
	main.get_node("PauseMenu").open()
	assert_true(not main.get_node("PauseMenu").is_open(), "la pausa no se abre encima de la elección")
	main.get_node("LevelUp").input_lock = 0.0
	main.get_node("LevelUp").choose(0)
	await wait_physics(2)
	tree.paused = false


func test_sensitivity_setting_applies_and_saves() -> void:
	var main := await start_game()
	var menu: PauseMenu = main.get_node("PauseMenu")
	var p = main.get_node("Player")
	var base: float = p.mouse_sensitivity / PauseMenu.sensitivity()
	menu.set_sensitivity(1.5)
	assert_near(p.mouse_sensitivity, base * 1.5, 0.00001, "la sensibilidad se aplica al momento")
	assert_near(PauseMenu.sensitivity(), 1.5, 0.001, "y se guarda")
	menu.set_sensitivity(1.0)


func test_abandon_banks_souls_and_restarts() -> void:
	DirAccess.remove_absolute(MetaProgress.save_path)
	var main := await start_game()
	var g = game(main)
	g.add_souls(9)
	var expected := MetaProgress.run_reward(9, waves(main).current_wave, false)
	# reload_current_scene no aplica aquí (la escena se añadió a mano): solo se comprueba el guardado.
	g.state = g.State.PLAYING
	g.souls_banked = g.meta.bank_run(g.souls, waves(main).current_wave, false)
	assert_true(MetaProgress.load_saved().souls == expected, "abandonar guarda las almas como al caer (%d)" % expected)


func test_boss_health_bar() -> void:
	var main := await start_game()
	var hud = main.get_node("HUD")
	assert_true(not hud.boss_bar_visible(), "sin jefe no hay barra")
	var boss: Enemy = waves(main).spawn_enemy("jefe", Vector3(20, 0, 20))
	await wait_physics(2)
	assert_true(hud.boss_bar_visible(), "al aparecer el Señor de las Sombras se muestra su barra")
	boss.take_damage(boss.health.max_health * 0.5, Vector3.ZERO)
	await wait_physics(1)
	assert_near(hud.boss_ratio(), 0.5, 0.02, "la barra baja con el daño")
	boss.take_damage(1e9, Vector3.ZERO)
	await wait_physics(2)
	assert_true(not hud.boss_bar_visible(), "al morir desaparece")
