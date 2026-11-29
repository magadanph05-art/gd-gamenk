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
	var e := _still("jefe", LANE + Vector3(0, 0, -10))
	await wait_physics(90)
	assert_near(e.health.max_health - e.health.current, 60, 0.01, "la Onda de luz alcanza a 10 m y hace 60")


func test_light_wave_goes_where_knight_looks() -> void:
	var p := await _with_only("onda_luz")  # mira hacia −Z
	var behind := _still("jefe", LANE + Vector3(0, 0, 6))
	await wait_physics(90)
	assert_true(tree.get_nodes_in_group("golden_wave").is_empty(), "no lanza la onda hacia un enemigo que tiene detrás")
	assert_near(behind.health.current, behind.health.max_health, 0.01, "ni lo daña")
	var f: Vector3 = -p.get_node("Model").global_basis.z
	assert_true(f.z < -0.95, "ni se gira hacia él")


func test_light_wave_is_a_single_wide_wave() -> void:
	var p := await _with_only("onda_luz")
	p.get_node("Arsenal").add_relic("cantidad", 3)  # la Cantidad no la multiplica
	var front := _still("jefe", LANE + Vector3(0, 0, -6))
	var left := _still("bruto", LANE + Vector3(-5.5, 0, -6))  # unos 42° a un lado
	var behind := _still("bruto", LANE + Vector3(0, 0, 8))
	var most := 0
	for i in 60:
		await wait_physics(1)
		most = maxi(most, tree.get_nodes_in_group("golden_wave").size())
	assert_true(most == 1, "lanza una sola onda (%d)" % most)
	assert_true(front.health.current < front.health.max_health, "la onda golpea al de delante")
	assert_true(left.health.current < left.health.max_health, "es ancha: alcanza también a los lados")
	assert_near(behind.health.current, behind.health.max_health, 0.01, "no golpea hacia atrás")


func test_lances_seek_enemies() -> void:
	await _with_only("lanzas")
	var e := _still("jefe", LANE + Vector3(6, 0, 3))  # a un lado y detrás: las lanzas lo buscan
	await wait_physics(80)
	assert_near(e.health.max_health - e.health.current, 30, 0.01, "dos lanzas de 15 encuentran al enemigo")


func test_lances_split_between_targets() -> void:
	await _with_only("lanzas")
	var a := _still("bruto", LANE + Vector3(4, 0, 0))
	var b := _still("bruto", LANE + Vector3(-5, 0, 0))
	await wait_physics(80)
	assert_true(a.health.current < a.health.max_health and b.health.current < b.health.max_health, "cada lanza busca un enemigo distinto")


func test_chain_lightning_jumps() -> void:
	await _with_only("rayo")
	var chain := []
	for i in 4:
		chain.append(_still("bruto", LANE + Vector3(0, 0, -3 - i * 3)))  # 3 m entre ellos
	var far := _still("bruto", LANE + Vector3(0, 0, -3 - 3 * 3 - 6))  # demasiado lejos del último
	await wait_physics(40)
	for e in chain:
		assert_near(e.health.max_health - e.health.current, 22, 0.01, "el rayo salta por toda la cadena (22 de daño)")
	assert_near(far.health.current, far.health.max_health, 0.01, "no salta a enemigos demasiado lejos")


func test_chain_respects_range() -> void:
	await _with_only("rayo")
	var e := _still("bruto", LANE + Vector3(0, 0, -12))
	await wait_physics(60)
	assert_near(e.health.current, e.health.max_health, 0.01, "el rayo no alcanza enemigos a más de 9 m")


func test_quantity_relic_adds_projectiles() -> void:
	var p := await _with_only("lanzas")
	p.get_node("Arsenal").add_relic("cantidad", 0)
	var e := _still("jefe", LANE + Vector3(5, 0, 0))
	await wait_physics(80)
	assert_near(e.health.max_health - e.health.current, 45, 0.01, "con Cantidad lanza 3 lanzas (45)")
