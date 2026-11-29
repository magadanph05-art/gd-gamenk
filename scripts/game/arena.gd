extends Node3D
## Patio de un castillo gótico en ruinas (referencia: docs/referencias/tematica.webp).
## Suelo de losas, murallas almenadas con tramos derruidos, torres en las esquinas, una nave de
## columnas rotas, arcos, muros bajos y bloques caídos; estandartes con el sol, braseros con fuego y
## brasas. Al fondo, el castillo en llamas. El centro queda despejado para empezar.
## También indica dónde van los cofres y los santuarios.

## Mitad del lado del patio (m): el patio mide 2 × half_size.
@export var half_size: float = 34.0
@export var wall_height: float = 7.0
@export var wall_thickness: float = 2.0
@export var segments_per_side: int = 8
## Radio despejado en el centro (m).
@export var clear_radius: float = 9.0

## Sitios para los cofres y los santuarios (los colocan Game y sus nodos).
var chest_points: Array[Vector3] = [
	Vector3(-25, 0, -25), Vector3(25, 0, -25), Vector3(-25, 0, 25), Vector3(25, 0, 25),
	Vector3(0, 0, -17), Vector3(-19, 0, 1), Vector3(20, 0, 3), Vector3(0, 0, 25)]
var shrine_points: Array[Vector3] = [Vector3(0, 0, -27), Vector3(-24, 0, 14), Vector3(24, 0, 14)]

const FLICKER := preload("res://scripts/game/flicker.gd")

var _rng := RandomNumberGenerator.new()
var _stone: StandardMaterial3D
var _stone_dark: StandardMaterial3D
var _roof: StandardMaterial3D
var _cloth: StandardMaterial3D
var _gold: StandardMaterial3D
var _fire: StandardMaterial3D
var _window: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 1187  # siempre el mismo patio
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
	_stone = _mat(Color(0.36, 0.33, 0.31), 0.95)
	_stone_dark = _mat(Color(0.2, 0.18, 0.18), 0.95)
	_roof = _mat(Color(0.12, 0.1, 0.12), 0.8)
	_cloth = _mat(Color(0.45, 0.06, 0.07), 0.9)
	_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gold = _mat(Color(0.83, 0.65, 0.17), 0.3)
	_gold.metallic = 1.0
	_fire = _glow(Color(1.0, 0.5, 0.12), 4.0)
	_window = _glow(Color(1.0, 0.45, 0.1), 3.0)


func _mat(col: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	return m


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
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.09
	noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE  # losas de distinto tono
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.2, 0.19, 0.19))
	ramp.set_color(1, Color(0.38, 0.36, 0.34))
	tex.color_ramp = ramp
	var m := _mat(Color.WHITE, 0.95)
	m.albedo_texture = tex
	m.uv1_scale = Vector3(14, 14, 14)
	var size := half_size * 2.0 + 30.0
	_static_box("Floor", Vector3(size, 1, size), Transform3D(Basis(), Vector3(0, -0.5, 0)), m)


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
			var pos := basis * Vector3(along, h * 0.5, -half_size - wall_thickness * 0.5)
			var body := _static_box("Wall%d" % n, Vector3(seg + 0.05, h, wall_thickness), Transform3D(basis, pos), _stone)
			if ruined:
				for k in 3:  # bordes rotos
					var bx := _rng.randf_range(-seg * 0.4, seg * 0.4)
					_deco_box(body, Vector3(_rng.randf_range(0.8, 1.6), _rng.randf_range(0.4, 1.4), wall_thickness * 0.9),
						Vector3(bx, h * 0.5 + 0.3, 0), _stone, _rng.randf_range(-0.3, 0.3))
			else:
				for k in int(seg / 2.0):  # almenas
					_deco_box(body, Vector3(1.0, 1.0, wall_thickness), Vector3(-seg * 0.5 + 1.0 + k * 2.0, h * 0.5 + 0.5, 0), _stone)
			n += 1


func _build_towers() -> void:
	var i := 0
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var pos := Vector3(sx * half_size, 0, sz * half_size)
			var body := StaticBody3D.new()
			body.name = "Tower%d" % i
			body.position = pos
			add_child(body)
			var mesh := CylinderMesh.new()
			mesh.top_radius = 4.2
			mesh.bottom_radius = 4.6
			mesh.height = 13.0
			_mesh_child(body, mesh, Vector3(0, 6.5, 0), _stone_dark)
			var roof := CylinderMesh.new()
			roof.top_radius = 0.0
			roof.bottom_radius = 5.0
			roof.height = 7.0
			_mesh_child(body, roof, Vector3(0, 16.5, 0), _roof)
			var shape := CylinderShape3D.new()
			shape.radius = 4.6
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
		while z >= -29.0:
			var h := _rng.randf_range(1.6, 6.0) if _rng.randf() < 0.7 else 7.0
			_column("Column%d" % n, Vector3(x, 0, z), h)
			n += 1
			z -= 3.6
	# columnas sueltas por el patio
	for pt in [Vector3(-14, 0, -12), Vector3(14, 0, -12), Vector3(-13, 0, 15), Vector3(13, 0, 17), Vector3(-28, 0, 6), Vector3(28, 0, -8)]:
		_column("Column%d" % n, pt, _rng.randf_range(2.0, 5.5))
		n += 1
	# columnas caídas
	for pt in [Vector3(-10, 0, -22), Vector3(17, 0, -16)]:
		var body := _static_box("Rubble_fallen%d" % n, Vector3(4.5, 1.1, 1.1),
			Transform3D(Basis(Vector3.UP, _rng.randf_range(0, PI)), pt + Vector3(0, 0.55, 0)), _stone)
		n += 1


func _column(node_name: String, pos: Vector3, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	add_child(body)
	_deco_box(body, Vector3(1.6, 0.5, 1.6), Vector3(0, 0.25, 0), _stone_dark)  # basa
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.55
	mesh.bottom_radius = 0.6
	mesh.height = height
	_mesh_child(body, mesh, Vector3(0, height * 0.5, 0), _stone)
	if height >= 6.5:
		_deco_box(body, Vector3(1.5, 0.45, 1.5), Vector3(0, height + 0.2, 0), _stone_dark)  # capitel
	else:  # rotura irregular
		_deco_box(body, Vector3(0.9, 0.5, 0.7), Vector3(0.15, height, 0.1), _stone, _rng.randf_range(-0.5, 0.5))
	var shape := CylinderShape3D.new()
	shape.radius = 0.75
	shape.height = maxf(height, 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.height * 0.5
	body.add_child(col)


func _build_arches() -> void:
	var arches := [[Vector3(19, 0, 9), 0.0], [Vector3(-20, 0, -8), PI / 2], [Vector3(-9, 0, 20), 0.4],
		[Vector3(18, 0, -22), -0.5]]
	for i in arches.size():
		var pos: Vector3 = arches[i][0]
		var basis := Basis(Vector3.UP, arches[i][1])
		var body := StaticBody3D.new()
		body.name = "Arch%d" % i
		body.transform = Transform3D(basis, pos)
		add_child(body)
		for sx in [-1.0, 1.0]:
			_deco_box(body, Vector3(1.2, 5.0, 1.2), Vector3(sx * 2.1, 2.5, 0), _stone)
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.2, 5.0, 1.2)
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = Vector3(sx * 2.1, 2.5, 0)
			body.add_child(col)
		# arco apuntado (gótico) hecho con dovelas
		for k in 9:
			var t := float(k) / 8.0
			var a := lerpf(PI * 0.95, PI * 0.05, t)
			var p := Vector3(cos(a) * 2.1, 5.0 + sin(a) * 2.2, 0)
			_deco_box(body, Vector3(0.9, 0.7, 1.2), p, _stone, a - PI / 2)


func _build_rubble() -> void:
	var walls := [[Vector3(-23, 0, -3), 8.0, 0.0], [Vector3(23, 0, -2), 6.0, PI / 2], [Vector3(-14, 0, 26), 7.0, 0.2],
		[Vector3(12, 0, 25), 9.0, -0.35], [Vector3(-26, 0, -18), 5.0, PI / 2], [Vector3(27, 0, 22), 5.0, 0.0]]
	for i in walls.size():
		var h := _rng.randf_range(1.3, 2.4)
		var basis := Basis(Vector3.UP, walls[i][2])
		var body := _static_box("Rubble%d" % i, Vector3(walls[i][1], h, 1.0), Transform3D(basis, walls[i][0] + Vector3(0, h * 0.5, 0)), _stone)
		for k in 3:
			_deco_box(body, Vector3(_rng.randf_range(0.6, 1.2), _rng.randf_range(0.3, 0.8), 0.9),
				Vector3(_rng.randf_range(-walls[i][1] * 0.4, walls[i][1] * 0.4), h * 0.5 + 0.2, 0), _stone_dark, _rng.randf_range(-0.4, 0.4))
	# bloques caídos sueltos
	var n := 0
	while n < 14:
		var pt := Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30))
		if Vector2(pt.x, pt.z).length() < clear_radius + 2.0 or _near_points(pt, 3.5):
			continue
		var s := _rng.randf_range(0.6, 1.3)
		_static_box("Rubble_block%d" % n, Vector3(s * 1.3, s, s), Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))), pt + Vector3(0, s * 0.45, 0)), _stone_dark)
		n += 1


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
		for along in [-20.0, 0.0, 20.0]:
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
	var points := [Vector3(-9, 0, -10), Vector3(9, 0, -10), Vector3(-9, 0, -30), Vector3(9, 0, -30),
		Vector3(-30, 0, 30), Vector3(30, 0, 30), Vector3(-30, 0, -3), Vector3(30, 0, 8)]
	for i in points.size():
		var body := StaticBody3D.new()
		body.name = "Brazier%d" % i
		body.position = points[i]
		add_child(body)
		var stand := CylinderMesh.new()
		stand.top_radius = 0.15
		stand.bottom_radius = 0.3
		stand.height = 1.0
		_mesh_child(body, stand, Vector3(0, 0.5, 0), _stone_dark)
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.6
		bowl.bottom_radius = 0.3
		bowl.height = 0.4
		_mesh_child(body, bowl, Vector3(0, 1.15, 0), _gold)
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = 0.45
		flame.height = 0.9
		var fm := _mesh_child(body, flame, Vector3(0, 1.75, 0), _fire, FLICKER)
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.light_energy = 1.6
		light.omni_range = 8.0
		light.position = Vector3(0, 2.0, 0)
		body.add_child(light)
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
	var keep := [[Vector3(0, 0, 0), Vector3(30, 26, 18)], [Vector3(-26, 0, 8), Vector3(14, 18, 14)],
		[Vector3(26, 0, 6), Vector3(16, 20, 14)]]
	for k in keep:
		_mesh_child(root, _box_mesh(k[1]), k[0] + Vector3(0, k[1].y * 0.5, 0), _stone_dark)
	var spires := [Vector3(-12, 0, 2), Vector3(12, 0, 2), Vector3(0, 0, -4), Vector3(-34, 0, 10), Vector3(34, 0, 8),
		Vector3(-22, 0, 0), Vector3(22, 0, -2)]
	for i in spires.size():
		var h := 30.0 + (i % 3) * 8.0
		var tower := CylinderMesh.new()
		tower.top_radius = 2.6
		tower.bottom_radius = 3.0
		tower.height = h
		_mesh_child(root, tower, spires[i] + Vector3(0, h * 0.5, 0), _stone_dark)
		var spire := CylinderMesh.new()
		spire.top_radius = 0.0
		spire.bottom_radius = 3.3
		spire.height = 12.0
		_mesh_child(root, spire, spires[i] + Vector3(0, h + 6.0, 0), _roof)
		for w in 3:  # ventanas encendidas
			_mesh_child(root, _box_mesh(Vector3(0.9, 1.8, 0.2)), spires[i] + Vector3(0, h * (0.45 + w * 0.15), 3.0), _window)
	for i in 10:
		var wx := _rng.randf_range(-14, 14)
		var wy := _rng.randf_range(6, 22)
		_mesh_child(root, _box_mesh(Vector3(1.0, 2.0, 0.2)), Vector3(wx, wy, 9.1), _window)
	for i in 6:  # incendios
		var fire := CylinderMesh.new()
		fire.top_radius = 0.0
		fire.bottom_radius = _rng.randf_range(2.0, 4.0)
		fire.height = _rng.randf_range(5.0, 9.0)
		_mesh_child(root, fire, Vector3(_rng.randf_range(-36, 36), _rng.randf_range(14, 26), 9.5), _fire, FLICKER)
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
