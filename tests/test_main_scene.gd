extends "res://tests/game_helpers.gd"


func test_main_runs() -> void:
	var main := spawn("res://scenes/main.tscn")
	await wait_physics(120)
	var p: CharacterBody3D = main.get_node("Player")
	assert_true(p is Player, "la escena principal usa el caballero (Player)")
	assert_true(p.is_on_floor(), "el jugador está en el suelo")
	assert_true(p.global_position.y > -0.05, "el jugador no atraviesa el suelo")


func test_arena_is_enclosed() -> void:
	var main := spawn("res://scenes/main.tscn")
	await wait_physics(2)
	var arena = main.get_node("Arena")
	assert_true(arena.find_children("Wall*", "StaticBody3D", true, false).size() >= 20, "el patio tiene muralla perimetral")
	var p: CharacterBody3D = main.get_node("Player")
	p.get_node("CameraPivot").rotation.y = -PI / 2  # hacia +X
	press_key(KEY_W, true)
	press_key(KEY_SHIFT, true)
	await wait_physics(300)
	press_key(KEY_W, false)
	press_key(KEY_SHIFT, false)
	assert_true(absf(p.global_position.x) < arena.half_size and absf(p.global_position.z) < arena.half_size, "la muralla no deja salir del patio (%s)" % p.global_position)


func test_courtyard_layout() -> void:
	var main := spawn("res://scenes/main.tscn")
	await wait_physics(2)
	var arena = main.get_node("Arena")
	assert_true(arena.half_size >= 32.0, "el patio es unas 4 veces la arena antigua (mitad %.0f m)" % arena.half_size)
	for prefix in ["Tower", "Column", "Arch", "Rubble", "Banner", "Brazier"]:
		assert_true(arena.find_children(prefix + "*", "", true, false).size() >= 3, "el patio tiene %s" % prefix)
	assert_true(arena.chest_points.size() == 8, "hay 8 sitios para cofres")
	assert_true(arena.shrine_points.size() == 3, "hay 3 sitios para santuarios")
	var chests: Array[RID] = []
	for c in tree.get_nodes_in_group("chests"):
		chests.append(c.get_rid())
	for pt in arena.chest_points + arena.shrine_points:
		assert_true(arena.is_free(pt, 1.0, chests), "cofres y santuarios no están dentro de una ruina (%s)" % pt)


func test_center_is_clear() -> void:
	var main := spawn("res://scenes/main.tscn")
	await wait_physics(2)
	var arena = main.get_node("Arena")
	for i in 16:
		var a := TAU * i / 16.0
		for r in [0.0, 3.0, 6.0, 8.5]:
			var pt := Vector3(cos(a) * r, 0, sin(a) * r)
			assert_true(arena.is_free(pt, 0.5), "el centro del patio está despejado (%s)" % pt)


func test_sword_has_glow_light() -> void:
	var v := spawn("res://scenes/player/knight_visual.tscn")
	await wait_physics(2)
	var attachments := v.find_children("*", "BoneAttachment3D", true, false)
	var light: OmniLight3D = null
	for a in attachments:
		if a.bone_name == "sword":
			for c in a.get_children():
				if c is OmniLight3D:
					light = c
	assert_true(light != null, "la espada lleva una OmniLight3D en un BoneAttachment3D del hueso 'sword'")
	if light:
		assert_true(light.light_energy <= 0.6 and light.omni_range <= 2.0, "la luz de la espada es débil")
