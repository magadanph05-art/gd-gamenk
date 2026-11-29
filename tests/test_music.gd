extends "res://tests/game_helpers.gd"
## Música: combate en las oleadas, tema del jefe en la final, victoria/derrota al acabar.


func _tone() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(8000)
	for i in data.size():
		data[i] = int(127 + 60 * sin(i * 0.2)) & 0xFF
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = data.size()
	return w


func test_track_for_each_moment() -> void:
	assert_true(MusicManager.track_for_wave(1) == "combate", "las oleadas normales usan el tema de combate")
	assert_true(MusicManager.track_for_wave(10) == "jefe", "la oleada del Señor de las Sombras tiene su tema")


func test_plays_and_switches_tracks() -> void:
	var main = await start_game()
	var music = main.get_node("Music")
	music.streams = {"combate": _tone(), "jefe": _tone(), "victoria": _tone(), "derrota": _tone()}
	waves(main).wave_started.emit(1)
	await wait_physics(5)
	assert_true(music.current_track == "combate" and music.is_playing(), "suena el tema de combate")
	waves(main).wave_started.emit(10)
	await wait_physics(5)
	assert_true(music.current_track == "jefe", "en la oleada final cambia al tema del jefe")
	main.get_node("Player").take_damage(100000)
	await wait_physics(5)
	assert_true(music.current_track == "derrota", "al morir suena la derrota (%s)" % music.current_track)


func test_real_tracks_are_loaded_and_balanced() -> void:
	var main = await start_game()
	var music = main.get_node("Music")
	for t in ["combate", "jefe", "victoria"]:
		assert_true(music.streams.has(t), "está la pista de %s" % t)
	assert_true(music.streams.combate.loop and music.streams.jefe.loop, "combate y jefe se repiten en bucle")
	assert_true(not music.streams.victoria.loop, "la victoria suena una vez")
	assert_true(music.target_db("jefe") < music.target_db("combate"), "el tema del jefe (más fuerte) se baja para igualarlo")


func test_missing_files_are_silent() -> void:
	var main = await start_game()
	var music = main.get_node("Music")
	music.streams = {}
	music.play_track("combate")
	await wait_physics(2)
	assert_true(not music.is_playing(), "sin archivo de música el juego sigue sin sonar ni fallar")
