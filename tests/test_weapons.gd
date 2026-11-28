extends "res://tests/combat_helpers.gd"

const LANE := Vector3(12, 0, 20)


func _still(kind: String, pos: Vector3) -> CharacterBody3D:
	var e := spawn_enemy(kind, pos)
	e.set_physics_process(false)
	return e


## Jugador solo con el arma indicada (sin espada, para medir cada arma por separado).
func _with_only(id: String) -> CharacterBody3D:
	var p := await setup_player(LANE)
	var a = p.get_node("Arsenal")
	a.get_node("espada").set_physics_process(false)
	a.add_weapon(id)
	return p


func test_light_wave_hits_distant_enemy() -> void:
	await _with_only("onda_luz")
	var e := _still("jefe", LANE + Vector3(0, 0, -7))
	await wait_physics(90)
	assert_near(1200 - e.health.current, 30, 0.01, "la Onda de luz alcanza a 7 m y hace 30")


func test_light_wave_amount() -> void:
	var p := await _with_only("onda_luz")
	p.get_node("Arsenal").weapon("onda_luz").amount = 3
	_still("jefe", LANE + Vector3(0, 0, -7))
	await wait_physics(25)
	var waves := 0
	for n in tree.root.find_children("*", "", true, false):
		if n is LightWave:
			waves += 1
	assert_true(waves == 3, "con cantidad 3 lanza 3 ondas (%d)" % waves)


func test_lances_seek_enemies() -> void:
	await _with_only("lanzas")
	var e := _still("jefe", LANE + Vector3(6, 0, 3))  # a un lado y detrás: las lanzas lo buscan
	await wait_physics(80)
	assert_near(1200 - e.health.current, 30, 0.01, "dos lanzas de 15 encuentran al enemigo")


func test_lances_split_between_targets() -> void:
	await _with_only("lanzas")
	var a := _still("bruto", LANE + Vector3(4, 0, 0))
	var b := _still("bruto", LANE + Vector3(-5, 0, 0))
	await wait_physics(80)
	assert_true(a.health.current < 150 and b.health.current < 150, "cada lanza busca un enemigo distinto")


func test_chain_lightning_jumps() -> void:
	await _with_only("rayo")
	var chain := []
	for i in 4:
		chain.append(_still("bruto", LANE + Vector3(0, 0, -3 - i * 3)))  # 3 m entre ellos
	var far := _still("bruto", LANE + Vector3(0, 0, -3 - 3 * 3 - 6))  # demasiado lejos del último
	await wait_physics(40)
	for e in chain:
		assert_near(150 - e.health.current, 22, 0.01, "el rayo salta por toda la cadena (22 de daño)")
	assert_near(far.health.current, 150, 0.01, "no salta a enemigos demasiado lejos")


func test_chain_respects_range() -> void:
	await _with_only("rayo")
	var e := _still("bruto", LANE + Vector3(0, 0, -12))
	await wait_physics(60)
	assert_near(e.health.current, 150, 0.01, "el rayo no alcanza enemigos a más de 9 m")


func test_quantity_relic_adds_projectiles() -> void:
	var p := await _with_only("lanzas")
	p.get_node("Arsenal").add_relic("cantidad", 0)
	var e := _still("jefe", LANE + Vector3(5, 0, 0))
	await wait_physics(80)
	assert_near(1200 - e.health.current, 45, 0.01, "con Cantidad lanza 3 lanzas (45)")
