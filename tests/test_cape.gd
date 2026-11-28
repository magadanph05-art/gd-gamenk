extends "res://tests/player_helpers.gd"

const FREE_LANE := Vector3(12, 0, 20)


func _cape(p: Node):
	var c = p.get_node("Model").cape
	assert_true(c != null, "el modelo debe exponer su CapeSimulator en 'cape'")
	return c


func _tip_local(p: Node3D, cape) -> Vector3:
	var pts: PackedVector3Array = cape.get_points()
	return p.global_transform.affine_inverse() * pts[pts.size() - 1]


func test_cape_hangs_at_rest() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	await wait_physics(60)
	var tip := _tip_local(p, cape)
	assert_true(tip.y < 1.0, "la punta de la capa cuelga por debajo del pecho (y=%.2f)" % tip.y)
	assert_true(tip.y > 0.3, "la capa no cae hasta el suelo (y=%.2f)" % tip.y)
	assert_true(tip.z > 0.12, "la capa queda detrás del cuerpo (+Z local, z=%.2f)" % tip.z)


func test_cape_trails_when_running() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	await wait_physics(60)
	var rest := _tip_local(p, cape)
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(60)
	var running := _tip_local(p, cape)
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(running.z > rest.z + 0.1, "al correr la capa ondea hacia atrás (reposo z=%.2f, corriendo z=%.2f)" % [rest.z, running.z])


func test_cape_outside_body() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	var worst := 0.0
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	for i in 120:
		if i == 40 or i == 90:
			await hold([KEY_CTRL], 1)
		await wait_physics(1)
		for pt in cape.get_points():
			for s in cape.get_collider_spheres():
				worst = maxf(worst, s.radius - pt.distance_to(s.center))
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(worst <= 0.03, "la capa no se mete en el cuerpo más de 3 cm (máx %.3f m)" % worst)


func test_cape_bones_follow_points() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	press_key(KEY_W, true)
	await wait_physics(40)
	press_key(KEY_W, false)
	var sk: Skeleton3D = cape.get_skeleton()
	# La pose final (con la simulación) solo es legible cuando el esqueleto termina de calcularla.
	var probe := {"d": INF}
	var measure := func():
		var pts: PackedVector3Array = cape.get_points()
		var chains: Array = cape.get_chain_points()
		var worst := 0.0
		# la cabeza de cape_4 coincide con la punta de cape_3; lo mismo en las cadenas laterales
		for pair in [["cape_4", pts[2]], ["cape_L4", chains[0][2]], ["cape_R4", chains[2][2]]]:
			var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(pair[0])).origin
			worst = maxf(worst, head.distance_to(pair[1]))
		probe.d = worst
	sk.skeleton_updated.connect(measure)
	await wait_physics(2)
	sk.skeleton_updated.disconnect(measure)
	assert_true(probe.d < 0.08, "los huesos de la capa siguen a la simulación (%.3f m)" % probe.d)


func test_cape_has_three_chains() -> void:
	var k: Node3D = spawn("res://assets/models/knight/knight.glb")
	var sk: Skeleton3D = k.find_children("*", "Skeleton3D", true, false)[0]
	for side in ["L", "R"]:
		for i in range(1, 5):
			assert_true(sk.find_bone("cape_%s%d" % [side, i]) != -1, "la capa tiene la cadena %s (cape_%s%d)" % [side, side, i])


func _side_tips(p: Node3D, cape) -> Array:
	var inv: Transform3D = p.get_node("Model").global_transform.affine_inverse()
	var chains: Array = cape.get_chain_points()
	return [inv * chains[0][chains[0].size() - 1], inv * chains[2][chains[2].size() - 1]]


func test_cape_ripples_like_cloth_when_running() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(30)
	var diffs := []
	var centers := []
	for i in 60:
		await wait_physics(1)
		var t := _side_tips(p, cape)
		diffs.append((t[0] - t[1]).y)  # un lado sube mientras el otro baja: la tela ondula
		centers.append(_tip_local(p, cape))
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(_spread(diffs) > 0.06, "los lados de la capa ondulan por separado (variación %.3f m)" % _spread(diffs))
	var ys := centers.map(func(v): return v.y)
	assert_true(_spread(ys) > 0.05, "la capa ondea mientras corre, no se queda fija (variación %.3f m)" % _spread(ys))


func test_cape_settles_when_still() -> void:
	var p := await setup_player(FREE_LANE)
	var cape = _cape(p)
	if cape == null:
		return
	press_key(KEY_W, true)
	await wait_physics(40)
	press_key(KEY_W, false)
	await wait_physics(150)
	var a := _tip_local(p, cape)
	await wait_physics(10)
	var speed := _tip_local(p, cape).distance_to(a) / (10.0 / 60.0)
	assert_true(speed < 0.4, "quieto, la capa se calma (solo un vaivén suave: %.2f m/s)" % speed)


func _spread(values: Array) -> float:
	var lo := INF
	var hi := -INF
	for v in values:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return hi - lo
