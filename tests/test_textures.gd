extends "res://tests/game_helpers.gd"
## Texturas procedurales en escenario, objetos y personajes.


func _albedo_of(node: Node) -> Texture2D:
	var mi := node as MeshInstance3D
	if mi == null:
		mi = node.find_children("*", "MeshInstance3D", true, false)[0]
	var mat := mi.material_override as BaseMaterial3D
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
	assert_true(_albedo_of(arena.get_node("Floor")).resource_path.contains("flagstones"), "el suelo son losas")
	assert_true(_albedo_of(arena.get_node("Wall0")).resource_path.contains("stone_bricks"), "la muralla es de ladrillo")
	assert_true(_albedo_of(arena.find_children("Column*", "", true, false)[0]).resource_path.contains("rock"), "las columnas son de piedra")
	var chest = tree.get_nodes_in_group("chests")[0]
	assert_true(_albedo_of(chest).resource_path.contains("wood_planks"), "los cofres son de madera")
