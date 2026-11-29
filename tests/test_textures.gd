extends "res://tests/game_helpers.gd"
## Texturas procedurales en escenario, objetos y personajes.


func _albedo_of(node: Node) -> Texture2D:
	var mi := node as MeshInstance3D
	if mi == null:
		mi = node.find_children("*", "MeshInstance3D", true, false)[0]
	var mat := (mi.material_override if mi.material_override else mi.get_active_material(0)) as BaseMaterial3D
	return mat.albedo_texture if mat else null


func test_all_textures_exist() -> void:
	for kind in TextureLibrary.KINDS:
		for map in ["albedo", "normal", "rough"]:
			assert_true(ResourceLoader.exists("res://assets/textures/%s_%s.png" % [kind, map]), "existe %s_%s" % [kind, map])


func test_library_builds_textured_material() -> void:
	var m := TextureLibrary.material("stone_bricks", Color(0.5, 0.5, 0.5), 2.0, true)
	assert_true(m.albedo_texture != null and m.normal_enabled and m.normal_texture != null and m.roughness_texture != null,
		"el material lleva color, relieve y rugosidad")
	assert_true(m.uv1_triplanar and is_equal_approx(m.uv1_scale.x, 0.5), "triplanar con una repetición cada 2 m")


func test_scenery_is_textured() -> void:
	var main = await start_game()
	var arena = main.get_node("Arena")
	assert_true(_albedo_of(arena.get_node("Floor")).resource_path.contains("flagstones"), "el fondo del suelo es de losas")
	var tiles := 0
	var chunks := arena.find_children("FloorSlabs*", "MultiMeshInstance3D", true, false)
	for c in chunks:
		tiles += c.multimesh.instance_count
	assert_true(tiles >= 144 and chunks.size() >= 9, "el patio tiene losas modeladas en trozos (%d baldosas, %d trozos)" % [tiles, chunks.size()])
	assert_true(_albedo_of(arena.get_node("Wall0")).resource_path.contains("rock"), "la muralla es de sillares de piedra")
	assert_true(arena.get_node("Wall0").find_children("Muro*", "", true, false).size() >= 1, "la muralla es una pieza modelada")
	assert_true(_albedo_of(arena.find_children("Column*", "", true, false)[0]).resource_path.contains("rock"), "las columnas son de piedra")
	var chest = tree.get_nodes_in_group("chests")[0]
	assert_true(_albedo_of(chest).resource_path.contains("wood_planks"), "los cofres son de madera")


## Material efectivo (con sustituciones) de cada superficie, por nombre del material original.
func _surface_materials(root: Node) -> Dictionary:
	var out := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var base: Material = mi.mesh.surface_get_material(i)
			if base:
				out[base.resource_name] = mi.get_active_material(i)
	return out


func test_knight_is_textured() -> void:
	var v := spawn("res://scenes/player/knight_visual.tscn")
	await wait_physics(2)
	var mats := _surface_materials(v)
	var expected := {"Armor_White": "metal", "Armor_Gold": "gold", "Leather": "leather", "Cape_White": "cloth"}
	for name in expected:
		assert_true(mats.has(name), "el caballero tiene el material %s" % name)
		if mats.has(name):
			var tex: Texture2D = mats[name].albedo_texture
			assert_true(tex != null and tex.resource_path.contains(expected[name]), "%s lleva la textura %s" % [name, expected[name]])
	if mats.has("Cape_White"):
		assert_true(mats["Cape_White"].cull_mode == BaseMaterial3D.CULL_DISABLED, "la capa se sigue viendo por las dos caras")


func test_demons_are_textured() -> void:
	var e = load("res://scenes/enemies/enemy.tscn").instantiate()
	e.setup(EnemyStats.preset("bruto"))
	tree.root.add_child(e)
	_spawned.append(e)
	var mats := _surface_materials(e.get_node("Visual"))
	assert_true(mats.has("Skin_Dark") and mats["Skin_Dark"].albedo_texture.resource_path.contains("demon_skin"), "el demonio tiene piel escamada")
	assert_true(mats.has("Horn") and mats["Horn"].albedo_texture.resource_path.contains("horn"), "y cuernos con textura")
	var e2 = load("res://scenes/enemies/enemy.tscn").instantiate()
	e2.setup(EnemyStats.preset("bruto"))
	tree.root.add_child(e2)
	_spawned.append(e2)
	assert_true(_surface_materials(e2.get_node("Visual"))["Skin_Dark"] == mats["Skin_Dark"], "todos los demonios comparten el material (rendimiento)")


func test_braziers_have_particle_fire() -> void:
	var main = await start_game()
	var arena = main.get_node("Arena")
	var brazier = arena.find_children("Brazier*", "", true, false)[0]
	var fire: Fire = brazier.get_node("Fire")
	assert_true(fire != null, "los braseros tienen fuego de partículas")
	for part in ["Flames", "Smoke", "Sparks"]:
		var p: CPUParticles3D = fire.get_node(part)
		assert_true(p.emitting and p.amount > 0, "el fuego tiene %s" % part)
	var energies := []
	for i in 20:
		await wait_physics(1)
		energies.append(fire.light.light_energy)
	assert_true(energies.max() - energies.min() > 0.1, "la luz del fuego parpadea")
	assert_true(arena.find_children("Blaze*", "", true, false).size() == 6, "el castillo del fondo arde")
