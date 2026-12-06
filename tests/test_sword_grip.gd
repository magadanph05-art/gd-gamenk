extends "res://tests/player_helpers.gd"
## Espada al hombro con el caballero quieto y a dos manos, en guardia, al moverse.

const LANE := Vector3(12, 0, 20)


func _grip(p: Node) -> SwordGrip:
	return p.get_node("Model").sword_grip


func test_idle_sword_rests_on_shoulder() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	await wait_physics(60)
	var g := _grip(p)
	var blade: Vector3 = g.last_sword.basis.y.normalized()
	var grip: Vector3 = g.last_sword.origin
	assert_true(g.guard < 0.1, "quieto: postura del hombro (%.2f)" % g.guard)
	assert_true(blade.z > 0.6 and blade.y > 0.15, "la hoja va hacia atrás y algo arriba, por encima del hombro (%s)" % blade)
	assert_true(grip.x > 0.08 and grip.y > 1.0, "el puño derecho está delante del hombro derecho (%s)" % grip)
	# La hoja pasa por encima del hombro derecho (a la altura de la hombrera).
	var shoulder := Vector3(0.2, grip.y + 0.07, 0.0)
	var t := (shoulder.z - grip.z) / blade.z
	var over := grip + blade * t
	assert_true(over.y > shoulder.y - 0.05 and over.y < shoulder.y + 0.25 and absf(over.x - 0.2) < 0.15,
		"la hoja se apoya en la hombrera (%s)" % over)


func test_moving_two_handed_guard() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	press_key(KEY_W, true)
	await wait_physics(60)
	var g := _grip(p)
	var blade: Vector3 = g.last_sword.basis.y.normalized()
	var gap := g.last_hand_l.distance_to(g.last_hand_r)
	press_key(KEY_W, false)
	assert_true(g.guard > 0.9, "corriendo: postura a dos manos (%.2f)" % g.guard)
	assert_true(blade.y > 0.3 and blade.z < -0.3, "la punta va arriba y adelante, en guardia (%s)" % blade)
	assert_true(gap < 0.2, "las dos manos en la empuñadura (separadas %.2f m)" % gap)


func test_returns_to_shoulder_when_stopping() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	press_key(KEY_W, true)
	await wait_physics(40)
	press_key(KEY_W, false)
	await wait_physics(4)
	var mid := _grip(p).guard
	await wait_physics(80)
	assert_true(mid > 0.5, "el cambio de postura es gradual (%.2f a los 4 pasos)" % mid)
	assert_true(_grip(p).guard < 0.1, "al pararse vuelve a apoyarla en el hombro")


func test_resting_blade_does_not_go_through_shoulder() -> void:
	var p := await setup_player(LANE)
	disarm(p)
	var g := _grip(p)
	await wait_physics(30)
	assert_true(g._col_point.size() > 50, "hay puntos de la armadura para chocar (%d)" % g._col_point.size())
	var worst := -INF
	var best := INF
	for i in 90:  # a lo largo del reposo (el torso se mueve con la respiración)
		await wait_physics(1)
		var pen := g.penetration()
		worst = maxf(worst, pen)
		best = minf(best, pen)
	assert_true(worst <= 0.0, "la hoja no atraviesa la hombrera (se mete %.3f m)" % worst)
	assert_true(best > -0.04, "y se apoya en ella, sin quedar flotando (hueco de %.3f m)" % -worst)
