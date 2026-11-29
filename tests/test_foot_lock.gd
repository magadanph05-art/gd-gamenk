extends "res://tests/player_helpers.gd"
## Los pies no patinan: mientras un pie está apoyado, no se mueve respecto al suelo.

const LANE := Vector3(12, 0, 20)


## Velocidad horizontal media (m/s) de los pies mientras están apoyados, durante `frames` fotogramas.
func _stance_slip(p: Node, frames: int) -> float:
	var sk: Skeleton3D = p.get_node("Model").find_children("*", "Skeleton3D", true, false)[0]
	var bones := [sk.find_bone("foot_L"), sk.find_bone("foot_R")]
	var hist := [[], []]
	var probe := {"on": true}
	var sample := func():
		if not probe.on:
			return
		for k in 2:
			hist[k].append(sk.global_transform * (sk.get_bone_global_pose(bones[k]) * Vector3(0, 0.08, 0)))
	sk.skeleton_updated.connect(sample)
	await wait_physics(frames)
	probe.on = false
	sk.skeleton_updated.disconnect(sample)
	var total := 0.0
	var n := 0
	for k in 2:
		var h: Array = hist[k]
		var lo := INF
		for v in h:
			lo = minf(lo, v.y)
		for i in range(1, h.size()):
			if h[i].y < lo + 0.025 and h[i - 1].y < lo + 0.025:
				var d: Vector3 = h[i] - h[i - 1]
				total += Vector2(d.x, d.z).length() * 60.0
				n += 1
	return total / maxf(n, 1)


func _run(speed_mult: float, sprint: bool) -> float:
	var p := await setup_player(LANE)
	disarm(p)
	p.speed_multiplier = speed_mult
	press_key(KEY_W, true)
	if sprint:
		press_key(KEY_SHIFT, true)
	await wait_physics(40)
	var slip := await _stance_slip(p, 90)
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	return slip


func test_no_foot_slide_walking() -> void:
	var slip := await _run(1.0, false)
	assert_true(slip < 0.05, "andando, el pie apoyado no patina (%.2f m/s)" % slip)


func test_no_foot_slide_sprinting() -> void:
	var slip := await _run(1.0, true)
	assert_true(slip < 0.05, "corriendo, el pie apoyado no patina (%.2f m/s)" % slip)


func test_no_foot_slide_with_speed_relic() -> void:
	var slip := await _run(1.4, true)
	assert_true(slip < 0.05, "con la reliquia Velocidad tampoco patina (%.2f m/s)" % slip)


func test_no_foot_slide_while_attacking_around() -> void:
	var p := await setup_player(LANE)  # con la espada activa
	for i in 8:  # demonios a los lados y delante del camino (hacia −Z)
		var e = load("res://scenes/enemies/enemy.tscn").instantiate()
		e.setup(EnemyStats.preset("jefe"))
		tree.root.add_child(e)
		_spawned.append(e)
		e.global_position = LANE + Vector3(2.5 if i % 2 == 0 else -2.5, 0, -2.0 - i * 1.5)
		e.set_physics_process(false)
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(30)
	var yaw0: float = p.get_node("Model").rotation.y
	var slip := await _stance_slip(p, 90)
	var yaw1: float = p.get_node("Model").rotation.y
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(absf(angle_difference(yaw0, yaw1)) < 0.05, "atacando no se gira hacia los demonios")
	assert_true(slip < 0.05, "corriendo entre demonios y atacando, los pies no patinan (%.2f m/s)" % slip)
