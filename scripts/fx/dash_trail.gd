class_name DashTrail
extends MeshInstance3D
## Estela de luz dorada que deja la acometida divina entre su inicio y su final; se desvanece sola.

const LIFETIME := 0.4
const MAX_TRAILS := 6
static var _count := 0

var _age := 0.0
var _material: StandardMaterial3D


static func spawn(parent: Node, from: Vector3, to: Vector3) -> DashTrail:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if _count >= MAX_TRAILS or flat.length() < 0.5 or parent == null:
		return null
	var t := DashTrail.new()
	parent.add_child(t)
	t._setup(from, to)
	return t


func _setup(from: Vector3, to: Vector3) -> void:
	_count += 1
	var length := from.distance_to(to)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, length)
	mesh = quad
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(1.0, 0.8, 0.35, 0.8)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Plano horizontal a la altura de la cintura, alargado de `from` a `to`.
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	global_transform = Transform3D(Basis(side, dir, up), (from + to) * 0.5 + Vector3.UP * 0.9)


func _process(delta: float) -> void:
	_age += delta
	var k := 1.0 - _age / LIFETIME
	_material.albedo_color.a = 0.8 * k * k
	scale = Vector3(maxf(k, 0.05), 1.0, 1.0)
	if _age >= LIFETIME:
		queue_free()


func _exit_tree() -> void:
	_count -= 1
