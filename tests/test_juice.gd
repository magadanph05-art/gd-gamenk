extends "res://tests/combat_helpers.gd"
## Sensación de impacto: números de daño, explosión al morir, sacudida de cámara y destello al subir.

const LANE := Vector3(12, 0, 20)


func test_damage_numbers_pop_up() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var e := spawn_enemy("jefe", LANE + Vector3(0, 0, -5))
	e.set_physics_process(false)
	p.get_node("Arsenal").deal_damage(e, 25.0, Vector3.ZERO)
	await wait_physics(2)
	var nums := tree.get_nodes_in_group("damage_numbers")
	assert_true(nums.size() == 1 and nums[0].text == "25", "aparece el número de daño (%s)" % [nums.map(func(n): return n.text)])
	await wait_physics(70)
	assert_true(tree.get_nodes_in_group("damage_numbers").is_empty(), "y desaparece enseguida")


func test_death_burst() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var e := spawn_enemy("esbirro", LANE + Vector3(0, 0, -5))
	e.take_damage(10000.0, Vector3.ZERO)
	await wait_physics(2)
	assert_true(not tree.get_nodes_in_group("death_fx").is_empty(), "al morir el demonio estalla en brasas")
	await wait_physics(90)
	assert_true(tree.get_nodes_in_group("death_fx").is_empty(), "y el efecto se limpia solo")


func test_camera_shakes_when_hit() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var cam: Camera3D = p.get_node("CameraPivot/Camera3D")
	p.take_damage(10.0)
	var moved := 0.0
	for i in 10:
		await wait_physics(1)
		moved = maxf(moved, Vector2(cam.h_offset, cam.v_offset).length())
	assert_true(moved > 0.02, "la cámara se sacude al recibir un golpe (%.3f)" % moved)
	await wait_physics(90)
	assert_true(Vector2(cam.h_offset, cam.v_offset).length() < 0.005, "y vuelve a quedarse quieta")
