extends "res://tests/game_helpers.gd"
## Fase 4: progreso entre partidas (almas guardadas, santuario y bendiciones permanentes).


func _fresh() -> MetaProgress:
	DirAccess.remove_absolute(MetaProgress.save_path)
	return MetaProgress.load_saved()


func test_new_save_is_empty() -> void:
	var m := _fresh()
	assert_true(m.souls == 0, "sin guardado se empieza sin almas")
	for id in MetaProgress.ORDER:
		assert_true(m.level(id) == 0, "sin bendición " + id)


func test_buy_costs_and_saves() -> void:
	var m := _fresh()
	m.souls = 100
	var c := m.cost("vida")
	assert_true(c == 20, "el primer nivel de vida cuesta 20 (es %d)" % c)
	assert_true(m.buy("vida"), "se puede comprar con almas suficientes")
	assert_true(m.souls == 80 and m.level("vida") == 1, "gasta las almas y sube el nivel")
	assert_true(m.cost("vida") == 35, "el siguiente nivel cuesta más (%d)" % m.cost("vida"))
	var again := MetaProgress.load_saved()
	assert_true(again.souls == 80 and again.level("vida") == 1, "la compra queda guardada en el archivo")


func test_cannot_buy_without_souls_or_past_max() -> void:
	var m := _fresh()
	m.souls = 10
	assert_true(not m.buy("poder"), "no se compra sin almas suficientes")
	m.souls = 1000
	assert_true(m.buy("arma"), "se compra el arma inicial")
	assert_true(not m.buy("arma"), "no se pasa del nivel máximo")
	assert_true(m.is_maxed("arma"), "queda completa")


func test_bank_run_rewards() -> void:
	var m := _fresh()
	var got := m.bank_run(12, 4, false)
	assert_true(got == 12 + 2 * 4, "se guardan las almas sobrantes más 2 por oleada (%d)" % got)
	var won := m.bank_run(0, 10, true)
	assert_true(won == 20 + 25, "vencer al Señor de las Sombras da 25 más (%d)" % won)
	assert_true(MetaProgress.load_saved().souls == got + won, "las almas ganadas se guardan")


func test_blessings_apply_to_player() -> void:
	var m := _fresh()
	m.levels = {"vida": 2, "poder": 3, "acometida": 1, "reliquia": 2, "arma": 1}
	var main := await start_game()
	var p: Player = main.get_node("Player")
	var hp: Health = p.combat.health
	var max_before := hp.max_health
	m.apply_to(p, RandomNumberGenerator.new())
	var relic_hp := p.arsenal.relic_value("vida")  # una reliquia inicial al azar puede ser Vida
	assert_near(hp.max_health, max_before + 30.0 + relic_hp, 0.01, "Bendición de vida: +15 por nivel")
	assert_near(hp.current, hp.max_health, 0.01, "empieza con la vida llena")
	assert_near(p.arsenal.damage_multiplier() - p.arsenal.relic_value("dano"), 1.18, 0.001, "Fervor: +6 % de daño por nivel")
	assert_near(p.roll_cooldown_multiplier, 0.88, 0.001, "Paso celestial: −12 % de recarga")
	assert_true(p.arsenal.relic_ids().size() == 2, "dos reliquias iniciales (%s)" % [p.arsenal.relic_ids()])
	assert_true(p.arsenal.weapon_ids().size() == 2, "una segunda arma inicial (%s)" % [p.arsenal.weapon_ids()])


func test_finishing_run_banks_souls() -> void:
	_fresh()
	var main := await start_game()
	var g = game(main)
	g.add_souls(7)
	g.player.take_damage(100000.0)
	await wait_physics(3)
	var end_screen = main.get_node("EndScreen")
	assert_true(g.souls_banked == 7 + 2 * waves(main).current_wave, "al caer se guardan las almas (%d)" % g.souls_banked)
	assert_true(MetaProgress.load_saved().souls == g.souls_banked, "y quedan en el archivo")
	assert_true(end_screen.visible and "almas guardadas" in end_screen._detail.text, "la pantalla final lo dice")
	tree.paused = false


func test_sanctuary_opens_first_and_starts_run() -> void:
	var m := _fresh()
	m.souls = 50
	m.save()
	Sanctuary.skip = false
	var main := spawn(MAIN)
	await wait_physics(2)
	Sanctuary.skip = true
	var g = game(main)
	var s: Sanctuary = main.get_node("Sanctuary")
	assert_true(s.visible and tree.paused, "la partida empieza en el santuario, en pausa")
	assert_true(g.state == g.State.SANCTUARY, "estado SANCTUARY")
	assert_true(s.buy("vida"), "se compra una bendición desde el santuario")
	var row_button: Button = s._rows.get_node_or_null("vida/Buy")
	assert_true(row_button != null and row_button.text.contains("35"), "el botón muestra el nuevo coste")
	var max_before: float = g.player.combat.health.max_health
	s.start_run()
	await wait_physics(2)
	assert_true(not s.visible and not tree.paused and g.state == g.State.PLAYING, "Comenzar inicia la partida")
	assert_near(g.player.combat.health.max_health, max_before + 15.0, 0.01, "la bendición comprada se aplica")
