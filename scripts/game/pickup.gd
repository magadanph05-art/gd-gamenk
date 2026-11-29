class_name Pickup
extends Node3D
## Algo que se recoge del suelo: una gema de experiencia ("xp") o un alma redimida ("alma").
## Flota en el sitio; si el caballero entra en su radio de imán (o se la atrae al superar la
## oleada) vuela hacia él acelerando y, al alcanzarlo, avisa con `collected`.

signal collected(pickup: Pickup)

## Distancia (m) al pecho del caballero a la que se recoge.
const COLLECT_DISTANCE := 0.8
const START_SPEED := 3.0
const ACCELERATION := 35.0
## Gemas: color y tamaño por categoría (pequeña, mediana, grande).
const GEM_COLORS := [Color(0.55, 0.85, 1.0), Color(0.92, 0.96, 1.0), Color(1.0, 0.8, 0.3)]
const GEM_SIZES := [0.16, 0.22, 0.32]

var kind: String = "xp"
var value: int = 1
var player: Node3D
var attracted := false

var _speed := 0.0
var _time := 0.0
var _visual: Node3D


## Categoría de una gema según su experiencia: 0 pequeña (≤ 10), 1 mediana (≤ 30), 2 grande.
static func tier_for(xp_value: int) -> int:
	if xp_value <= 10:
		return 0
	if xp_value <= 30:
		return 1
	return 2


func _ready() -> void:
	add_to_group("pickups")
	_time = randf() * TAU
	_visual = _build_soul() if kind == "alma" else _build_gem()
	add_child(_visual)


func _physics_process(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		return
	var target := player.global_position + Vector3.UP * 0.9
	var to := target - global_position
	if not attracted:
		var radius: float = player.arsenal.magnet_radius() if player.get("arsenal") else 3.0
		if Vector2(to.x, to.z).length() <= radius:
			attracted = true
			_speed = START_SPEED
	if attracted:
		_speed += ACCELERATION * delta
		var step := _speed * delta
		if to.length() <= maxf(COLLECT_DISTANCE, step):
			collected.emit(self)
			queue_free()
			return
		global_position += to.normalized() * step
	# flotar y girar
	_visual.position.y = 0.45 + sin(_time * 3.0) * 0.08
	_visual.rotation.y += delta * 2.5


func _build_gem() -> Node3D:
	var t := tier_for(value)
	var size: float = GEM_SIZES[t]
	var col: Color = GEM_COLORS[t]
	var mesh := PrismMesh.new()  # dos pirámides: un cristal octaédrico
	mesh.size = Vector3(size, size, size)
	var mat := _glow_material(col, 2.5)
	var root := Node3D.new()
	for flip in [1.0, -1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = size * 0.5 * flip
		mi.scale.y = flip
		root.add_child(mi)
	return root


func _build_soul() -> Node3D:
	var root := Node3D.new()
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	core.mesh = sphere
	core.material_override = _glow_material(Color(1.0, 0.97, 0.85), 5.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var halo := MeshInstance3D.new()
	var outer := SphereMesh.new()
	outer.radius = 0.22
	outer.height = 0.44
	halo.mesh = outer
	var mat := _glow_material(Color(1.0, 0.8, 0.35, 0.35), 2.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.material_override = mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.5)
	light.light_energy = 0.6
	light.omni_range = 1.5
	root.add_child(light)
	return root


func _glow_material(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(col, 1.0)
	mat.emission_energy_multiplier = energy
	return mat
