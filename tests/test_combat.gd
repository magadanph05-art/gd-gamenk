extends "res://tests/combat_helpers.gd"

const LANE := Vector3(12, 0, 20)


func test_player_takes_damage_and_dies() -> void:
	var p := await setup_player(LANE)
	var combat = p.get_node("Combat")
	var died := [false]
	combat.died.connect(func(): died[0] = true)
	p.take_damage(30)
	assert_near(player_health(p), 70, 0.01, "el jugador recibe daño")
	await wait_physics(40)
	p.take_damage(500)
	assert_true(died[0] and combat.is_dead(), "el jugador muere al llegar a 0")


func test_no_damage_while_rolling() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_CTRL], 2)
	p.take_damage(30)
	assert_near(player_health(p), 100, 0.01, "rodando no recibe daño")


func test_hit_reaction_and_death_animation() -> void:
	var p := await setup_player(LANE)
	var v = p.get_node("Model")
	p.take_damage(10)
	await wait_physics(2)
	assert_true(v.animation_tree.get("parameters/upper/active"), "al recibir un golpe el caballero reacciona")
	await wait_physics(40)
	p.take_damage(500)
	await wait_physics(10)
	assert_true(p.state == p.State.DEAD and v.get_current_state() == &"death", "al morir cae (estado %s)" % v.get_current_state())
	var a := p.global_position
	await hold([KEY_W], 30)
	assert_true(flat_distance(a, p.global_position) < 0.1, "muerto no se mueve")
