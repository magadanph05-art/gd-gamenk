extends "res://tests/player_helpers.gd"

const LANE := Vector3(12, 0, 20)


func _flat_speed(p: CharacterBody3D) -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()


func test_quick_start() -> void:
	var p := await setup_player(LANE)
	press_key(KEY_W, true)
	await wait_physics(9)  # 0,15 s
	var s := _flat_speed(p)
	press_key(KEY_W, false)
	assert_true(s >= 0.85 * 5.0, "arranca rápido: ≥85 %% de la velocidad en 0,15 s (%.2f m/s)" % s)


func test_quick_stop_no_slide() -> void:
	var p := await setup_player(LANE)
	press_key(KEY_W, true)
	await wait_physics(40)
	press_key(KEY_W, false)
	var a := p.global_position
	await wait_physics(12)  # 0,2 s
	assert_true(_flat_speed(p) < 0.2, "se detiene en 0,2 s (%.2f m/s)" % _flat_speed(p))
	assert_true(flat_distance(a, p.global_position) < 0.5, "sin patinar al frenar (%.2f m)" % flat_distance(a, p.global_position))


func test_quick_reverse() -> void:
	var p := await setup_player(LANE)
	press_key(KEY_W, true)
	await wait_physics(40)
	press_key(KEY_W, false)
	press_key(KEY_S, true)
	await wait_physics(12)  # 0,2 s
	assert_true(p.velocity.z > 0.6 * 5.0, "cambia de sentido en 0,2 s (vz=%.2f)" % p.velocity.z)
	var f0: Vector3 = -p.get_node("Model").global_basis.z
	assert_true(f0.z < 0.95, "la media vuelta del cuerpo no es instantánea (%s)" % f0)
	await wait_physics(18)  # 0,5 s
	press_key(KEY_S, false)
	var f: Vector3 = -p.get_node("Model").global_basis.z
	assert_true(f.z > 0.9, "en medio segundo ya mira hacia atrás (%s)" % f)


func test_lean_into_turns() -> void:
	var p := await setup_player(LANE)
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(30)
	var pivot: Node3D = p.get_node("CameraPivot")
	var max_lean := 0.0
	for i in 30:
		pivot.rotation.y += 0.05  # girar la cámara mientras corre
		await wait_physics(1)
		max_lean = maxf(max_lean, absf(p.get_node("Model").rotation.z))
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(max_lean > deg_to_rad(4), "se inclina al girar corriendo (%.1f°)" % rad_to_deg(max_lean))
	await wait_physics(40)
	assert_true(absf(p.get_node("Model").rotation.z) < deg_to_rad(1), "y se endereza al parar")


func test_camera_follows_smoothly() -> void:
	var p := await setup_player(LANE)
	var pivot: Node3D = p.get_node("CameraPivot")
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(30)
	var lag := flat_distance(pivot.global_position, p.global_position)
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(lag > 0.05 and lag < 0.8, "la cámara sigue con un ligero retardo (%.2f m)" % lag)
	await wait_physics(45)
	assert_true(flat_distance(pivot.global_position, p.global_position) < 0.05, "y se recoloca al parar")


func test_camera_fov_widens_when_sprinting() -> void:
	var p := await setup_player(LANE)
	var cam: Camera3D = p.get_node("CameraPivot/Camera3D")
	var base := cam.fov
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(45)
	var sprint_fov := cam.fov
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(sprint_fov > base + 4, "al correr la cámara se abre (%.1f → %.1f)" % [base, sprint_fov])


func test_camera_eases_back_after_obstruction() -> void:
	var p := await setup_player(Vector3(0, 0, 7.0))  # pared detrás de la cámara
	await wait_physics(20)
	var arm: SpringArm3D = p.get_node("CameraPivot/SpringArm3D")
	var cam: Camera3D = p.get_node("CameraPivot/Camera3D")
	var near := cam.position.z
	p.get_node("CameraPivot").rotation.y = PI  # la cámara pasa al lado libre
	await wait_physics(3)
	var after := cam.position.z
	await wait_physics(60)
	assert_true(after < arm.spring_length - 0.3, "vuelve a su distancia poco a poco, no de golpe (%.2f)" % after)
	assert_near(cam.position.z, arm.spring_length, 0.1, "y acaba en su distancia normal")
	assert_true(near < arm.spring_length, "(la pared la había acercado: %.2f)" % near)


func test_locomotion_anim_speed_matches_movement() -> void:
	var p := await setup_player(LANE)
	var v = p.get_node("Model")
	press_key(KEY_W, true)
	await wait_physics(40)
	var walk_scale: float = v.get_locomotion_time_scale()
	await wait_physics(40)
	var run_scale: float = v.get_locomotion_time_scale()
	press_key(KEY_W, false)
	# se corre a 5 m/s: el ciclo de carrera (3,98 m/s natural) va a ×1,26
	assert_true(walk_scale > 1.15 and walk_scale < 1.4, "la animación sigue a la velocidad (%.2f)" % walk_scale)
	assert_true(absf(run_scale - walk_scale) < 0.05, "a velocidad constante, el ritmo es estable (%.2f)" % run_scale)


func test_coyote_jump() -> void:
	var p := await setup_player(Vector3(-4.5, 1, 0))  # borde de la plataforma
	p.get_node("CameraPivot").rotation.y = -PI / 2  # hacia +X
	press_key(KEY_W, true)
	for i in 60:
		await wait_physics(1)
		if not p.is_on_floor():
			break
	await wait_physics(4)  # ≈0,07 s en el aire
	press_key(KEY_W, false)
	var y := p.global_position.y
	await hold([KEY_SPACE], 2)
	await wait_physics(10)
	assert_true(p.global_position.y > y + 0.2, "se puede saltar justo después de salir del borde (y %.2f → %.2f)" % [y, p.global_position.y])


func test_jump_buffer_before_landing() -> void:
	var p := await setup_player(LANE)
	await hold([KEY_SPACE], 2)
	for i in 120:
		await wait_physics(1)
		if p.velocity.y < 0 and p.global_position.y < 0.25:
			break
	await hold([KEY_SPACE], 1)  # pulsado justo antes de tocar el suelo
	var max_y := 0.0
	for i in 40:
		await wait_physics(1)
		max_y = maxf(max_y, p.global_position.y)
	assert_true(max_y > 0.6, "el salto pulsado justo antes de aterrizar se ejecuta al tocar suelo (%.2f)" % max_y)


func test_walk_is_its_own_clip_in_phase_with_run() -> void:
	var p := await setup_player(LANE)
	var player: AnimationPlayer = p.get_node("Model").find_children("*", "AnimationPlayer", true, false)[0]
	var walk := player.get_animation(&"walk")
	var run := player.get_animation(&"run")
	assert_near(walk.length, run.length, 0.01, "andar y correr duran lo mismo (mezcla en fase)")
	var sk: Skeleton3D = p.get_node("Model").find_children("*", "Skeleton3D", true, false)[0]
	var track := walk.find_track(NodePath("%s:thigh_L" % player.get_node(player.root_node).get_path_to(sk)), Animation.TYPE_ROTATION_3D)
	var track_r := run.find_track(NodePath("%s:thigh_L" % player.get_node(player.root_node).get_path_to(sk)), Animation.TYPE_ROTATION_3D)
	assert_true(track >= 0 and track_r >= 0, "las dos animan el muslo")
	if track >= 0 and track_r >= 0:
		var qa: Quaternion = walk.rotation_track_interpolate(track, 0.17)
		var qb: Quaternion = run.rotation_track_interpolate(track_r, 0.17)
		assert_true(qa.angle_to(qb) > 0.05, "andar no es la carrera ralentizada")


func test_animation_speed_eases_in() -> void:
	var p := await setup_player(LANE)
	var tree: AnimationTree = p.get_node("Model").animation_tree
	press_key(KEY_W, true)
	await wait_physics(3)
	var early: float = tree.get("parameters/sm/locomotion/blend/blend_position")
	await wait_physics(40)
	var late: float = tree.get("parameters/sm/locomotion/blend/blend_position")
	press_key(KEY_W, false)
	assert_true(early < late * 0.5, "la animación pasa por andar al arrancar (%.2f → %.2f)" % [early, late])
	assert_near(late, 5.0, 0.3, "y acaba a la velocidad de carrera")
