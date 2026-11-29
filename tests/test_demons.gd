extends "res://tests/combat_helpers.gd"
## Los enemigos son demonios con piezas animadas por código.

const LANE := Vector3(12, 0, 20)
const PARTS := {
	"esbirro": ["Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R", "Tail"],
	"corredor": ["Head", "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR", "Tail"],
	"bruto": ["Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R"],
	"jefe": ["Head", "Arm_L", "Arm_R", "Wing_L", "Wing_R"],
}


func test_each_enemy_is_a_demon_model() -> void:
	for kind in PARTS:
		var e := spawn_enemy(kind, LANE + Vector3(0, 0, -8))
		e.set_physics_process(false)
		var v = e.get_node("Visual")
		for part in PARTS[kind]:
			assert_true(v.part(part) != null, "%s tiene la pieza %s" % [kind, part])


func test_legs_move_when_walking() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var e := spawn_enemy("esbirro", LANE + Vector3(0, 0, -10))
	var v = e.get_node("Visual")
	var seen := []
	for i in 40:
		await wait_physics(1)
		seen.append(v.part_euler("Leg_L").x)
	var lo: float = seen.min()
	var hi: float = seen.max()
	assert_true(hi - lo > 0.4, "las piernas se mueven al andar (%.2f rad)" % (hi - lo))


func test_arms_rise_before_striking() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var e := spawn_enemy("esbirro", LANE + Vector3(0, 0, -1.3))
	var v = e.get_node("Visual")
	var rest: float = v.part_euler("Arm_R").x
	for i in 30:
		await wait_physics(1)
		if e.state == e.State.WINDUP and e._state_time > 0.3:
			break
	assert_true(e.state == e.State.WINDUP, "el demonio prepara el golpe")
	var now: float = v.part_euler("Arm_R").x
	assert_true(absf(now - rest) > 1.0, "levanta los brazos para avisar (%.2f rad)" % absf(now - rest))


func test_hit_flash_uses_overlay() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var e := spawn_enemy("bruto", LANE + Vector3(0, 0, -8))
	e.set_physics_process(false)
	var mesh: MeshInstance3D = e.get_node("Visual").find_children("*", "MeshInstance3D", true, false)[0]
	e.take_damage(1.0, Vector3.ZERO)
	assert_true(mesh.material_overlay != null, "al recibir un golpe el demonio destella")
	await wait_physics(30)
	assert_true(mesh.material_overlay == null, "y el destello se apaga")


func test_demon_is_one_mesh() -> void:
	var e := spawn_enemy("bruto", LANE + Vector3(0, 0, -8))
	e.set_physics_process(false)
	var meshes = e.get_node("Visual").find_children("*", "MeshInstance3D", true, false)
	assert_true(meshes.size() == 1, "cada demonio es una sola malla (%d)" % meshes.size())
	assert_true(meshes[0].mesh.get_surface_count() <= 7, "dibujada en pocas llamadas (%d)" % meshes[0].mesh.get_surface_count())
