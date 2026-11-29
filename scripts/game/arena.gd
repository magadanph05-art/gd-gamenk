extends Node3D
## Patio de un castillo gótico en ruinas (referencia: docs/referencias/tematica.webp).
## Suelo de losas, murallas almenadas con tramos derruidos, torres en las esquinas, una nave de
## columnas rotas, arcos, muros bajos y bloques caídos; estandartes con el sol, braseros con fuego y
## brasas. Al fondo, el castillo en llamas. El centro queda despejado para empezar.
## También indica dónde van los cofres y los santuarios.

## Mitad del lado del patio (m): el patio mide 2 × half_size.
@export var half_size: float = 50.0
@export var wall_height: float = 7.0
@export var wall_thickness: float = 2.0
@export var segments_per_side: int = 12
## Radio despejado en el centro (m).
@export var clear_radius: float = 9.0

## Sitios para los cofres y los santuarios (los colocan Game y sus nodos).
var chest_points: Array[Vector3] = [
	Vector3(-25, 0, -25), Vector3(25, 0, -25), Vector3(-25, 0, 25), Vector3(25, 0, 25),
	Vector3(0, 0, -17), Vector3(-19, 0, 1), Vector3(20, 0, 3), Vector3(0, 0, 25)]
var shrine_points: Array[Vector3] = [Vector3(0, 0, -27), Vector3(-24, 0, 14), Vector3(24, 0, 14)]


## Texturas de las piezas de Blender (assets/models/props, tools/blender/build_props.py).
const PROP_TEXTURES := {"Stone": ["rock", 2.0, 1.0], "Stone_Dark": ["rock", 1.5, 1.0],
	"Roof": ["roof_tiles", 1.2, 1.0], "Gold": ["gold", 0.3, 0.6, 0.6], "Wood": ["wood_planks", 0.8]}

var _rng := RandomNumberGenerator.new()
## Escala de la disposición: las posiciones están pensadas para un patio de 68 m (mitad 34).
var _k := 1.0
var _prop_scenes := {}
var _cloth: StandardMaterial3D
var _gold: StandardMaterial3D
var _fire: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 1187  # siempre el mismo patio
	_k = half_size / 34.0
	for i in chest_points.size():
		chest_points[i] = _s(chest_points[i])
	for i in shrine_points.size():
		shrine_points[i] = _s(shrine_points[i])
	_make_materials()
	_build_floor()
	_build_walls()
	_build_towers()
	_build_nave()
	_build_arches()
	_build_rubble()
	_build_banners()
	_build_braziers()
	_build_embers()
	_build_background_castle()
	_build_moon()


## ¿Hay sitio libre (sin ruinas ni muros) para algo de `radius` metros en `point`?
## `exclude`: cuerpos que no cuentan (p. ej. los propios cofres).
func is_free(point: Vector3, radius: float = 0.6, exclude: Array[RID] = []) -> bool:
	if absf(point.x) > half_size - radius or absf(point.z) > half_size - radius:
		return false
	var shape := SphereShape3D.new()
	shape.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.collision_mask = 1
	params.exclude = exclude
	params.transform = Transform3D(Basis(), Vector3(point.x, radius + 0.25, point.z))
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


# --- Materiales ----------------------------------------------------------------

func _make_materials() -> void:
	_cloth = TextureLibrary.material("cloth", Color(0.5, 0.07, 0.08), 0.6, true)
	_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gold = TextureLibrary.material("gold", Color(0.9, 0.7, 0.2), 0.5, true, 0.45, 1.0)
	_fire = _glow(Color(1.0, 0.5, 0.12), 4.0)


func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


# --- Suelo y murallas -------------------------------------------------------------

func _build_floor() -> void:
	# Fondo oscuro (las juntas entre losas) con la colisión del suelo; fuera de la muralla, losas en
	# textura. Dentro del patio, losas modeladas (baldosas de 8 × 8 m repetidas con giros distintos).
	var m := TextureLibrary.material("flagstones", Color(0.16, 0.15, 0.15), 3.0, true)
	var size := half_size * 2.0 + 30.0
	var floor_body := _static_box("Floor", Vector3(size, 1, size), Transform3D(Basis(), Vector3(0, -0.5, 0)), m)
	(floor_body.get_child(0) as Node3D).position.y = -0.03  # justo por debajo de las losas
	_build_floor_slabs()


## Losas modeladas: una MultiMesh con la baldosa "suelo" (un único dibujado para todo el patio).
func _build_floor_slabs() -> void:
	var tile: Node3D = load("res://assets/models/props/suelo.glb").instantiate()
	var src: MeshInstance3D = tile.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = src.mesh.duplicate()
	for i in mesh.get_surface_count():
		var base := mesh.surface_get_material(i) as BaseMaterial3D
		var mat := TextureLibrary.textured(base, "rock", 2.0)
		mat.albedo_color = Color(0.42, 0.4, 0.39)
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.vertex_color_use_as_albedo = true  # el tono de cada baldosa varía un poco
		mesh.surface_set_material(i, mat)
	tile.free()
	var count := int(ceil((half_size * 2.0) / 8.0))
	# en trozos de 4 × 4 baldosas: así se descartan los que quedan fuera de cámara
	var chunk := 4
	var n := 0
	for cx in range(0, count, chunk):
		for cz in range(0, count, chunk):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			var tiles := []
			for ix in range(cx, mini(cx + chunk, count)):
				for iz in range(cz, mini(cz + chunk, count)):
					tiles.append(Vector3(-count * 4.0 + 4.0 + ix * 8.0, 0, -count * 4.0 + 4.0 + iz * 8.0))
			mm.instance_count = tiles.size()
			for k in tiles.size():
				mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, (_rng.randi() % 4) * PI / 2), tiles[k]))
				var tone := _rng.randf_range(0.86, 1.06)
				mm.set_instance_color(k, Color(tone, tone, tone * 0.98))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "FloorSlabs%d" % n
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # el suelo no necesita proyectar sombra
			mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED  # para la luz rebotada basta el suelo de fondo
			add_child(mmi)
			n += 1


func _build_walls() -> void:
	var seg := half_size * 2.0 / segments_per_side
	var n := 0
	for side in 4:
		var basis := Basis(Vector3.UP, side * PI / 2)
		for i in segments_per_side:
			var along := -half_size + seg * (i + 0.5)
			# tramos derruidos: más bajos, pero siguen cerrando el paso
			var ruined := (i + side * 3) % 5 == 2
			var h := wall_height * (0.5 if ruined else 1.0)
			var body := _body("Wall%d" % n, Transform3D(basis, basis * Vector3(along, 0, -half_size - wall_thickness * 0.5)))
			var wall := _prop("muro_roto" if ruined else "muro")
			wall.scale.x = seg / 8.5  # la pieza mide 8,5 m de largo
			body.add_child(wall)
			_collider(body, Vector3(seg + 0.05, h, wall_thickness), Vector3(0, h * 0.5, 0))
			n += 1


func _build_towers() -> void:
	var i := 0
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var body := _body("Tower%d" % i, Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(sx * half_size, 0, sz * half_size)))
			body.add_child(_prop("torre"))
			var shape := CylinderShape3D.new()
			shape.radius = 4.7
			shape.height = 13.0
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position.y = 6.5
			body.add_child(col)
			i += 1


# --- Ruinas interiores ---------------------------------------------------------------

## Nave de columnas rotas al norte, que acaba en el santuario del altar.
func _build_nave() -> void:
	var n := 0
	for x in [-6.0, 6.0]:
		var z := -12.0
		while z >= -29.0 * _k:
			var h := _rng.randf_range(1.6, 6.0) if _rng.randf() < 0.7 else 7.0
			_column("Column%d" % n, Vector3(x, 0, z), h)
			n += 1
			z -= 3.6
	# columnas sueltas por el patio
	for pt in [Vector3(-14, 0, -12), Vector3(14, 0, -12), Vector3(-13, 0, 15), Vector3(13, 0, 17), Vector3(-28, 0, 6), Vector3(28, 0, -8),
			Vector3(-30, 0, -26), Vector3(30, 0, -24), Vector3(-24, 0, 29), Vector3(26, 0, 28), Vector3(0, 0, 31)]:
		_column("Column%d" % n, _s(pt), _rng.randf_range(2.0, 5.5))
		n += 1
	# columnas caídas: un fuste tumbado
	for pt in [Vector3(-10, 0, -22), Vector3(17, 0, -16), Vector3(-29, 0, 18), Vector3(22, 0, 31)]:
		var yaw := _rng.randf_range(0, PI)
		var body := _body("Rubble_fallen%d" % n, Transform3D(Basis(Vector3.UP, yaw), _s(pt)))
		var shaft := _prop("columna_fuste")
		shaft.transform = Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(1, 4.5, 1)), Vector3(2.25, 0.55, 0))
		body.add_child(shaft)
		_collider(body, Vector3(4.5, 1.1, 1.1), Vector3(0, 0.55, 0))
		n += 1


## Columna apilada: basa, fuste acanalado y capitel (o remate roto si no llega a 6,5 m).
func _column(node_name: String, pos: Vector3, height: float) -> void:
	var body := _body(node_name, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), pos))
	body.add_child(_prop("columna_basa"))
	var whole := height >= 6.5
	var shaft_h := maxf(height - 0.56 - (0.54 if whole else 0.35), 0.5)
	var shaft := _prop("columna_fuste")
	shaft.position.y = 0.56
	shaft.scale = Vector3(1, shaft_h, 1)
	body.add_child(shaft)
	var top := _prop("columna_capitel" if whole else "columna_rota")
	top.position.y = 0.56 + shaft_h
	body.add_child(top)
	var shape := CylinderShape3D.new()
	shape.radius = 0.75
	shape.height = maxf(height, 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.height * 0.5
	body.add_child(col)


func _build_arches() -> void:
	var arches := [[Vector3(19, 0, 9), 0.0], [Vector3(-20, 0, -8), PI / 2], [Vector3(-9, 0, 20), 0.4],
		[Vector3(18, 0, -22), -0.5], [Vector3(-26, 0, -27), 0.8], [Vector3(29, 0, 16), PI / 2], [Vector3(8, 0, 29), -0.3]]
	for i in arches.size():
		var body := _body("Arch%d" % i, Transform3D(Basis(Vector3.UP, arches[i][1]), _s(arches[i][0])))
		body.add_child(_prop("arco"))
		for sx in [-1.0, 1.0]:
			_collider(body, Vector3(1.2, 5.0, 1.2), Vector3(sx * 2.1, 2.5, 0))


func _build_rubble() -> void:
	var walls := [[Vector3(-23, 0, -3), 8.0, 0.0], [Vector3(23, 0, -2), 6.0, PI / 2], [Vector3(-14, 0, 26), 7.0, 0.2],
		[Vector3(12, 0, 25), 9.0, -0.35], [Vector3(-26, 0, -18), 5.0, PI / 2], [Vector3(27, 0, 22), 5.0, 0.0],
		[Vector3(-12, 0, -30), 7.0, 0.3], [Vector3(14, 0, -29), 6.0, -0.2], [Vector3(-31, 0, 11), 6.0, PI / 2],
		[Vector3(31, 0, -15), 7.0, PI / 2]]
	for i in walls.size():
		var body := _body("Rubble%d" % i, Transform3D(Basis(Vector3.UP, walls[i][2]), _s(walls[i][0])))
		var wall := _prop("muro_bajo")
		wall.scale = Vector3(walls[i][1] / 6.0, 1, 1)
		body.add_child(wall)
		_collider(body, Vector3(walls[i][1], 1.6, 1.0), Vector3(0, 0.8, 0))
	# rocas y bloques caídos sueltos
	var n := 0
	while n < 30:
		var pt := Vector3(_rng.randf_range(-half_size + 4, half_size - 4), 0, _rng.randf_range(-half_size + 4, half_size - 4))
		if Vector2(pt.x, pt.z).length() < clear_radius + 2.0 or _near_points(pt, 3.5):
			continue
		var s := _rng.randf_range(0.7, 1.4)
		var body := _body("Rubble_block%d" % n, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), pt))
		var rock := _prop("roca_%d" % (n % 4))
		rock.scale = Vector3(s * 1.2, s, s)
		body.add_child(rock)
		_collider(body, Vector3(s * 1.3, s, s * 1.1), Vector3(0, s * 0.45, 0))
		n += 1


## Posición de la disposición original (patio de 68 m) escalada al tamaño actual.
func _s(v: Vector3) -> Vector3:
	return Vector3(v.x * _k, v.y, v.z * _k)


## Pieza de Blender con sus texturas (proyectadas en el mundo: no se deforman al escalar).
func _prop(piece: String) -> Node3D:
	if not _prop_scenes.has(piece):
		_prop_scenes[piece] = load("res://assets/models/props/%s.glb" % piece)
	var node: Node3D = _prop_scenes[piece].instantiate()
	node.name = piece.capitalize().replace(" ", "")
	TextureLibrary.apply_to(node, PROP_TEXTURES, true)
	return node


func _body(node_name: String, xf: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.transform = xf
	add_child(body)
	return body


func _collider(body: Node3D, size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)


func _near_points(pt: Vector3, d: float) -> bool:
	for p in chest_points + shrine_points:
		if Vector2(p.x - pt.x, p.z - pt.z).length() < d:
			return true
	return false


# --- Decoración ------------------------------------------------------------------------

func _build_banners() -> void:
	var n := 0
	for side in 4:
		var basis := Basis(Vector3.UP, side * PI / 2)
		for along in [-36.0, -18.0, 0.0, 18.0, 36.0]:
			var pos := basis * Vector3(along, wall_height - 2.2, -half_size + 0.06)
			var banner := Node3D.new()
			banner.name = "Banner%d" % n
			banner.transform = Transform3D(basis, pos)
			add_child(banner)
			var cloth := QuadMesh.new()
			cloth.size = Vector2(1.8, 3.6)
			_mesh_child(banner, cloth, Vector3.ZERO, _cloth)
			var tip := PrismMesh.new()  # punta del estandarte
			tip.size = Vector3(1.8, 0.7, 0.02)
			var tip_mi := _mesh_child(banner, tip, Vector3(0, -2.15, 0), _cloth)
			tip_mi.rotation.z = PI
			# sol dorado
			var disc := CylinderMesh.new()
			disc.top_radius = 0.28
			disc.bottom_radius = 0.28
			disc.height = 0.02
			var d := _mesh_child(banner, disc, Vector3(0, 0.4, 0.02), _gold)
			d.rotation.x = PI / 2
			for r in 12:
				var a := TAU * r / 12.0
				var ray := _mesh_child(banner, _box_mesh(Vector3(0.07, 0.38 if r % 2 == 0 else 0.25, 0.02)),
					Vector3(0, 0.4, 0.02) + Vector3(sin(a), cos(a), 0) * 0.5, _gold)
				ray.rotation.z = -a
			_mesh_child(banner, _box_mesh(Vector3(2.1, 0.12, 0.12)), Vector3(0, 1.85, 0.05), _gold)  # barra
			n += 1


func _build_braziers() -> void:
	var points := [Vector3(-9, 0, -10), Vector3(9, 0, -10), Vector3(-9, 0, -30 * _k), Vector3(9, 0, -30 * _k),
		_s(Vector3(-30, 0, 30)), _s(Vector3(30, 0, 30)), _s(Vector3(-30, 0, -3)), _s(Vector3(30, 0, 8))]
	for i in points.size():
		var body := StaticBody3D.new()
		body.name = "Brazier%d" % i
		body.position = points[i]
		add_child(body)
		body.add_child(_prop("brasero"))
		var fire := Fire.new()
		fire.name = "Fire"
		fire.position = Vector3(0, 1.3, 0)
		body.add_child(fire)
		var coals := MeshInstance3D.new()  # brasas encendidas en el cuenco
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 0.05
		coals.mesh = cm
		coals.material_override = _fire
		coals.position = Vector3(0, 1.33, 0)
		body.add_child(coals)
		var shape := CylinderShape3D.new()
		shape.radius = 0.6
		shape.height = 1.4
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position.y = 0.7
		body.add_child(col)


func _build_embers() -> void:
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.amount = 260
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(half_size, 0.5, half_size)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.3, 0.4, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := _glow(Color(1.0, 0.45, 0.1), 5.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	p.position.y = 0.5
	add_child(p)


## Castillo en llamas detrás de la muralla norte (sin colisión).
func _build_background_castle() -> void:
	var root := Node3D.new()
	root.name = "BackgroundCastle"
	root.position = Vector3(0, 0, -half_size - 45)
	add_child(root)
	# torreones y agujas modelados (tools/blender/build_props.py); la fachada mira al patio (+Z)
	for k in [["torreon_grande", Vector3(0, 0, 0)], ["torreon_izq", Vector3(-26, 0, 8)], ["torreon_der", Vector3(26, 0, 6)]]:
		var keep := _prop(k[0])
		keep.position = k[1]
		root.add_child(keep)
	var spires := [Vector3(-12, 0, 2), Vector3(12, 0, 2), Vector3(0, 0, -4), Vector3(-34, 0, 10), Vector3(34, 0, 8),
		Vector3(-22, 0, 0), Vector3(22, 0, -2)]
	for i in spires.size():
		var spire := _prop("aguja_%d" % (30 + (i % 3) * 8))
		spire.position = spires[i]
		spire.rotation.y = _rng.randf_range(-0.3, 0.3)
		root.add_child(spire)
	for i in 6:  # incendios
		var fire := Fire.new()
		fire.name = "Blaze%d" % i
		fire.size = _rng.randf_range(5.0, 8.0)
		fire.with_light = false
		fire.with_smoke = false
		fire.position = Vector3(_rng.randf_range(-36, 36), _rng.randf_range(12, 24), 9.5)
		root.add_child(fire)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.4, 0.15)
	glow.light_energy = 3.0
	glow.omni_range = 60.0
	glow.position = Vector3(0, 20, 18)
	root.add_child(glow)


## Luna roja enorme detrás del castillo: un disco que siempre mira a la cámara, con halo.
func _build_moon() -> void:
	var moon := Node3D.new()
	moon.name = "RedMoon"
	moon.position = Vector3(60, 150, -330)
	add_child(moon)
	for layer in [[120.0, Color(1.0, 0.25, 0.15, 0.18)], [72.0, Color(1.0, 0.35, 0.25, 1.0)]]:
		var q := QuadMesh.new()
		q.size = Vector2(layer[0], layer[0])
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _disc_texture(layer[0] > 50.0)
		m.albedo_color = layer[1]
		m.emission_enabled = true
		m.emission = Color(layer[1], 1.0)
		m.emission_energy_multiplier = 1.5
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		moon.add_child(mi)


## Círculo blanco (nítido para la luna, difuso para el halo) sobre fondo transparente.
func _disc_texture(soft: bool) -> GradientTexture2D:
	var g := Gradient.new()
	if soft:
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
	else:
		g.offsets = PackedFloat32Array([0.0, 0.93, 0.97])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.85, 0.85, 0.85, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


# --- Utilidades --------------------------------------------------------------------------

func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _mesh_child(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, script: Script = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if script:
		mi.set_script(script)
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func _deco_box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, tilt: float = 0.0) -> MeshInstance3D:
	var mi := _mesh_child(parent, _box_mesh(size), pos, material)
	mi.rotation.z = tilt
	return mi


func _static_box(node_name: String, size: Vector3, xf: Transform3D, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.transform = xf
	add_child(body)
	_mesh_child(body, _box_mesh(size), Vector3.ZERO, material)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	return body
