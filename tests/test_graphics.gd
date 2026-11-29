extends "res://tests/game_helpers.gd"
## Calidad gráfica (Baja / Media / Alta, tecla F2) y contador de FPS (F3).


func _env(main: Node) -> Environment:
	return main.get_node("WorldEnvironment").environment


func test_quality_levels_change_effects() -> void:
	var main = await start_game()
	var gfx = main.get_node("Graphics")
	gfx.set_quality(gfx.HIGH, false)
	var env := _env(main)
	assert_true(main.get_viewport().msaa_3d == Viewport.MSAA_DISABLED and main.get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "Alta: FSR 2 en vez de MSAA (mucho más barato)")
	assert_true(not env.sdfgi_enabled and env.ssil_enabled and env.volumetric_fog_enabled and env.ssao_enabled, "Alta: luz rebotada en pantalla, niebla y oclusión (sin SDFGI, cara al moverse)")
	gfx.set_quality(gfx.ULTRA, false)
	assert_true(env.sdfgi_enabled and not env.ssil_enabled, "Ultra: iluminación global completa")
	gfx.set_quality(gfx.MEDIUM, false)
	assert_true(not env.sdfgi_enabled and env.volumetric_fog_enabled and env.ssao_enabled, "Media: sin iluminación global")
	gfx.set_quality(gfx.LOW, false)
	assert_true(not env.sdfgi_enabled and not env.volumetric_fog_enabled and not env.ssao_enabled, "Baja: sin efectos caros")
	assert_true(main.get_viewport().msaa_3d == Viewport.MSAA_DISABLED and not main.get_viewport().use_taa, "Baja: sin antialiasing caro")
	for l in tree.get_nodes_in_group("fire_lights"):
		assert_true(not l.shadow_enabled, "Baja: los braseros no proyectan sombras")
	gfx.set_quality(gfx.HIGH, false)


func test_f2_cycles_quality_and_f3_toggles_fps() -> void:
	var main = await start_game()
	var gfx = main.get_node("Graphics")
	gfx.set_quality(gfx.HIGH, false)
	press_key(KEY_F2, true)
	await wait_physics(1)
	press_key(KEY_F2, false)
	assert_true(gfx.quality == gfx.ULTRA, "F2 pasa de Alta a Ultra")
	assert_true(main.get_node("HUD").get("_message").text.contains("Ultra"), "y lo avisa en pantalla")
	press_key(KEY_F3, true)
	await wait_physics(2)
	press_key(KEY_F3, false)
	assert_true(gfx.fps_visible(), "F3 muestra los FPS")
	gfx.set_quality(gfx.HIGH)  # deja guardada la calidad Alta (F2 guardó la Baja)


func test_moon_shadow_cascades_by_quality() -> void:
	var main = await start_game()
	var gfx = main.get_node("Graphics")
	var sun: DirectionalLight3D = main.get_node("Sun")
	gfx.set_quality(gfx.HIGH, false)
	assert_true(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Alta: sombra de la luna en 2 cascadas (no 4)")
	gfx.set_quality(gfx.LOW, false)
	assert_true(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "Baja: una sola")
	gfx.set_quality(gfx.HIGH, false)
