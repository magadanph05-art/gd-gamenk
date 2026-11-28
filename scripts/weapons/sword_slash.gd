class_name SwordSlash
extends Node3D
## Tajo de luz de la Espada divina: una media luna dorada que barre el arco delante del caballero
## y se desvanece enseguida. Solo es visual; el daño lo aplica el arma en el mismo instante.

const LIFETIME := 0.24
## Grados que gira el tajo mientras barre (da sensación de movimiento).
const SWEEP_DEGREES := 28.0

var radius: float = 4.5
var arc_degrees: float = 150.0
## Barre de derecha a izquierda (true) o al revés: los golpes del combo se alternan.
var mirrored := false
## Golpe final del combo: más grueso y brillante.
var strong := false

var _age := 0.0
var _mesh_instance := MeshInstance3D.new()
var _material := StandardMaterial3D.new()
var _base_yaw := 0.0


## Coloca el tajo en `origin` (a la altura del pecho) mirando hacia `direction`.
func setup(origin: Vector3, direction: Vector3, slash_radius: float, arc: float, mirror: bool, is_strong: bool) -> void:
	radius = slash_radius
	arc_degrees = arc
	mirrored = mirror
	strong = is_strong
	var d := Vector3(direction.x, 0.0, direction.z).normalized()
	global_position = origin
	if d.length() > 0.01:
		look_at(origin + d, Vector3.UP)


func _ready() -> void:
	add_to_group("sword_slash")
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = false
	_mesh_instance.mesh = _build_mesh()
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Inclinación diagonal, distinta en cada sentido del combo.
	_mesh_instance.rotation.z = deg_to_rad(-14.0 if mirrored else 14.0) if not strong else 0.0
	add_child(_mesh_instance)
	_base_yaw = rotation.y
	_update(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_update(_age / LIFETIME)


func _update(t: float) -> void:
	# Barrido rápido al principio y desvanecido al final.
	var ease_t := 1.0 - pow(1.0 - t, 3.0)
	var sweep := deg_to_rad(SWEEP_DEGREES) * (ease_t - 0.5) * (-1.0 if mirrored else 1.0)
	_mesh_instance.rotation.y = sweep
	var s := lerpf(0.82, 1.06, ease_t)
	_mesh_instance.scale = Vector3(s, 1.0, s)
	_material.albedo_color = Color(1, 1, 1, clampf(1.6 * (1.0 - t), 0.0, 1.0))


## Media luna: anillo parcial más grueso en el centro, con el borde exterior blanco y brillante
## y el interior dorado que se funde con el aire.
func _build_mesh() -> ArrayMesh:
	var segments := 40
	var arc := deg_to_rad(arc_degrees)
	var max_width := radius * (0.3 if strong else 0.22)
	var white := Color(1.0, 0.98, 0.9, 1.0)
	var gold := Color(1.0, 0.78, 0.3, 0.75)
	var clear := Color(1.0, 0.6, 0.15, 0.0)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in segments + 1:
		var u := float(i) / segments
		var a := -arc * 0.5 + arc * u
		if mirrored:
			a = -a
		var dir := Vector3(sin(a), 0.0, -cos(a))
		# grosor: máximo un poco antes del centro (la cabeza del tajo), afilado en las puntas
		var w := max_width * pow(sin(PI * u), 0.9) * lerpf(0.75, 1.0, 1.0 - u)
		var fade := pow(sin(PI * u), 0.5)
		verts.append(dir * radius)
		colors.append(Color(white, white.a * fade))
		verts.append(dir * (radius - w * 0.25))
		colors.append(Color(gold, gold.a * fade))
		verts.append(dir * (radius - w))
		colors.append(clear)
	for i in segments:
		for r in 2:
			var a0 := i * 3 + r
			var b0 := (i + 1) * 3 + r
			indices.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
