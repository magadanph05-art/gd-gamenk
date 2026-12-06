extends "res://tests/game_helpers.gd"
## Lanzallamas (dispara bolas de fuego a distancia) e Invocador (crea esbirros).


func _quiet_game() -> Node:
	var main = await start_game()
	waves(main).set_physics_process(false)
	for w in main.get_node("Player/Arsenal").get_children():
		w.set_physics_process(false)
	return main


func _spawn(main: Node, kind: String, pos: Vector3) -> Enemy:
	var e: Enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
	e.setup(EnemyStats.preset(kind))
	e.position = pos
	main.get_node("Enemies").add_child(e)
	return e


func test_new_presets_and_models() -> void:
	for kind in ["lanzallamas", "invocador"]:
		var s := EnemyStats.preset(kind)
		assert_true(s != null and s.behavior != "melee", "existe el enemigo %s y no es cuerpo a cuerpo" % kind)
		assert_true(ResourceLoader.exists("res://assets/models/demons/%s.glb" % s.model), "%s tiene su modelo" % kind)


func test_fire_caster_keeps_distance_and_shoots() -> void:
	var main = await _quiet_game()
	var p: CharacterBody3D = main.get_node("Player")
	var hp: Health = p.combat.health
	var e := _spawn(main, "lanzallamas", p.global_position + Vector3(0, 0, -22))
	var saw_fireball := false
	var closest := INF
	for i in 420:
		await wait_physics(1)
		saw_fireball = saw_fireball or not tree.get_nodes_in_group("fireballs").is_empty()
		if i > 150:
			closest = minf(closest, Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length())
	assert_true(closest > 6.0, "el lanzallamas no se acerca a cuerpo a cuerpo (mín. %.1f m)" % closest)
	assert_true(saw_fireball, "lanza bolas de fuego")
	assert_true(hp.current < hp.max_health, "y si no te apartas, te dan")


func test_fireball_can_be_dodged() -> void:
	var main = await _quiet_game()
	var p: CharacterBody3D = main.get_node("Player")
	var fb := Fireball.launch(main, p.global_position + Vector3(0, 1, -12), p.global_position + Vector3(0, 1, 0), 12.0, 10.0)
	p.global_position += Vector3(4, 0, 0)  # el caballero se aparta
	await wait_physics(200)  # vuela hasta chocar o 3 s como mucho
	assert_near(p.combat.health.current, p.combat.health.max_health, 0.01, "apartándose, la bola de fuego no da")
	assert_true(not is_instance_valid(fb), "y la bola desaparece")


func test_summoner_creates_minions() -> void:
	var main = await _quiet_game()
	var p: CharacterBody3D = main.get_node("Player")
	var wm = waves(main)
	wm.set_physics_process(true)
	wm.start_wave(1)
	wm._pending.clear()  # solo nos interesa el invocador
	var e: Enemy = wm.spawn_enemy("invocador", p.global_position + Vector3(0, 0, -15))
	var before := alive_enemies().size()
	await wait_physics(60 * 3)
	var after := alive_enemies().size()
	assert_true(after >= before + 3, "el invocador crea esbirros (%d → %d)" % [before, after])
	var esbirros := alive_enemies().filter(func(x): return x.stats.display_name == "Esbirro")
	assert_true(esbirros.size() >= 3, "y son esbirros")


func test_waves_include_new_enemies() -> void:
	var table: Array = WaveManager.WAVES
	assert_true(table[2].has("lanzallamas"), "los lanzallamas llegan en la oleada 3")
	assert_true(table[4].has("invocador"), "los invocadores, en la 5")
