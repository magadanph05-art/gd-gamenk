extends "res://tests/combat_helpers.gd"
## Efectos de sonido: archivos, límite de voces y que los sucesos del juego suenen.

const LANE := Vector3(12, 0, 20)


func _sfx() -> Sfx:
	return Sfx.instance()


func _count(name: String) -> int:
	return int(_sfx().played.get(name, 0))


func test_every_sound_file_loads() -> void:
	for name in _sfx().SOUNDS:
		var path: String = "res://assets/audio/sfx/%s.wav" % name
		assert_true(ResourceLoader.exists(path), "existe el sonido " + name)
		var s = load(path)
		assert_true(s is AudioStreamWAV and s.get_length() > 0.03, "se carga el sonido " + name)


func test_buses_exist() -> void:
	await wait_physics(2)
	Sfx.instance()
	assert_true(AudioServer.get_bus_index("Musica") != -1 and AudioServer.get_bus_index("Efectos") != -1,
		"hay buses de música y de efectos para los volúmenes")


func test_voice_limit_and_interval() -> void:
	var sfx := _sfx()
	await wait_physics(2)  # ya en el árbol
	var ok := 0
	for i in 20:
		if sfx.play_sound("golpe"):
			ok += 1
	assert_true(ok == 1, "golpes seguidos en el mismo instante: solo suena uno (%d)" % ok)
	assert_true(not sfx.play_sound("no_existe"), "un sonido desconocido no suena")


func test_far_sounds_are_skipped() -> void:
	await setup_player(LANE)
	await wait_physics(2)
	assert_true(not Sfx.play("explosion", Vector3(500, 0, 500)), "a 500 m no se oye")


func test_game_events_play_sounds() -> void:
	var p := await setup_player(LANE)
	var before_slash := _count("tajo") + _count("remate")
	var before_dash := _count("acometida")
	var before_death := _count("muerte_demonio")
	var e := spawn_enemy("esbirro", LANE + Vector3(0, 0, -2))
	e.set_physics_process(false)
	p.get_node("Model").rotation.y = 0.0
	await wait_physics(70)  # la espada ataca
	assert_true(_count("tajo") + _count("remate") > before_slash, "el tajo de la espada suena")
	e.take_damage(1e6, Vector3.ZERO)
	await wait_physics(2)
	assert_true(_count("muerte_demonio") > before_death, "la muerte del demonio suena")
	await hold([KEY_CTRL], 2)
	assert_true(_count("acometida") > before_dash, "la acometida suena")


func test_volume_settings_apply() -> void:
	var sfx := _sfx()
	await wait_physics(1)
	var old: float = sfx.effects_volume
	sfx.set_effects_volume(0.5)
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Efectos"))
	assert_near(db, linear_to_db(0.5), 0.01, "el volumen de efectos se aplica al bus")
	sfx.set_effects_volume(old)
