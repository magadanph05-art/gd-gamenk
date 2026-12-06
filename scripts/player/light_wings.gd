class_name LightWings
extends Node3D
## Alas de luz sagrada a la espalda del caballero: se abren al planear y dan un aleteo breve con el
## doble salto y la acometida. Plumas procedurales con un material emisivo aditivo (sin texturas).

## Plumas por ala y su largo (m).
const FEATHERS := 7
const SPAN := 1.25
const OPEN_SPEED := 9.0
const FLAP_TIME := 0.35

var _open := false
var _amount := 0.0  # 0 = plegadas e invisibles, 1 = abiertas del todo
var _flap := 0.0
var _left: MeshInstance3D
var _right: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	position = Vector3(0, 1.35, 0.18)  # entre los omóplatos (el caballero mira a −Z)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.albedo_color = Color(1.0, 0.85, 0.45, 0.0)
	var mesh := _build_wing_mesh()
	_left = _make_wing(mesh, 1.0)
	_right = _make_wing(mesh, -1.0)
	visible = false


func is_open() -> bool:
	return _open


func set_open(open: bool) -> void:
	_open = open


## Aleteo breve (doble salto, acometida).
func flap() -> void:
	_flap = FLAP_TIME


func _process(delta: float) -> void:
	_flap = maxf(_flap - delta, 0.0)
	var target := 1.0 if _open else (0.8 if _flap > 0.0 else 0.0)
	_amount = move_toward(_amount, target, OPEN_SPEED * delta)
	visible = _amount > 0.01
	if not visible:
		return
	var beat := sin((1.0 - _flap / FLAP_TIME) * PI) * 0.6 if _flap > 0.0 else sin(Time.get_ticks_msec() * 0.004) * 0.08
	for w in [_left, _right]:
		var side: float = w.get_meta("side")
		w.scale = Vector3.ONE * (0.3 + 0.7 * _amount)
		w.rotation = Vector3(0.0, side * (0.35 - 0.25 * _amount), side * (0.2 + beat))
	_material.albedo_color.a = 0.75 * _amount


func _make_wing(mesh: ArrayMesh, side: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.set_meta("side", side)
	if side < 0.0:
		m.mesh = _mirror(mesh)  # el ala derecha es la izquierda reflejada
	add_child(m)
	return m


## Abanico de plumas apuntadas hacia +X que suben en diagonal (ala izquierda vista desde atrás).
func _build_wing_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in FEATHERS:
		var t := float(i) / float(FEATHERS - 1)
		var angle := lerpf(deg_to_rad(55.0), deg_to_rad(-25.0), t)
		var length := SPAN * lerpf(0.7, 1.0, sin(t * PI * 0.8 + 0.3))
		var dir := Vector3(cos(angle), sin(angle), 0.0)
		var normal := Vector3(-dir.y, dir.x, 0.0)
		var root := Vector3(0.08, 0.0, 0.0)
		var width := 0.11 * lerpf(1.0, 0.7, t)
		var base_col := Color(1.0, 0.95, 0.75, 1.0)
		var tip_col := Color(1.0, 0.7, 0.25, 0.0)
		var mid := root + dir * length * 0.45
		var tip := root + dir * length
		var pts := [root, mid + normal * width, tip, mid - normal * width]
		var cols := [base_col, base_col.lerp(tip_col, 0.4), tip_col, base_col.lerp(tip_col, 0.4)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(cols[idx])
			st.set_normal(Vector3.BACK)
			st.add_vertex(pts[idx] + Vector3(0, 0, 0.002 * i))
	return st.commit()


func _mirror(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].x = -verts[i].x
	arrays[Mesh.ARRAY_VERTEX] = verts
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
