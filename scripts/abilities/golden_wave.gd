class_name GoldenWave
extends Node3D
## Onda de luz: una única onda dorada en arco que nace del caballero y avanza ensanchándose
## (un anillo parcial que crece). Golpea una vez a cada enemigo que alcanza dentro de su arco y
## lo empuja hacia fuera. La forma es un muro bajo de luz con el borde delantero brillante.

## Velocidad a la que crece el radio (m/s).
const SPEED := 18.0
const START_RADIUS := 1.0
## Grosor de la franja que golpea (m).
const BAND := 1.4
const HEIGHT := 1.7
const SEGMENTS := 48
const KNOCKBACK := 9.0

var damage: float = 60.0
var max_radius: float = 16.0
var arc_degrees: float = 120.0
var direction: Vector3 = Vector3.FORWARD
var arsenal
var radius := START_RADIUS

var _hit: Array = []
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _light := OmniLight3D.new()


func setup(origin: Vector3, dir: Vector3, dmg: float, reach: float, arc: float) -> void:
	direction = Vector3(dir.x, 0.0, dir.z).normalized()
	damage = dmg
	max_radius = reach
	arc_degrees = arc
	global_position = Vector3(origin.x, origin.y, origin.z)


func _ready() -> void:
	add_to_group("golden_wave")
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_light.light_color = Color(1.0, 0.8, 0.4)
	_light.light_energy = 2.0
	_light.omni_range = 5.0
	add_child(_light)
	_rebuild()


func _physics_process(delta: float) -> void:
	var prev := radius
	radius += SPEED * delta
	_strike(prev - BAND * 0.5, radius + BAND * 0.5)
	if radius >= max_radius:
		queue_free()
		return
	_rebuild()


func _strike(inner: float, outer: float) -> void:
	var half := deg_to_rad(arc_degrees) * 0.5
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e == null or e.state == Enemy.State.DEAD or _hit.has(e):
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d < inner or d > outer:
			continue
		# margen angular por el tamaño del enemigo
		if d > 0.01 and direction.angle_to(to) > half + atan(0.5 / d):
			continue
		_hit.append(e)
		var push := to.normalized() * KNOCKBACK if d > 0.01 else direction * KNOCKBACK
		if arsenal:
			arsenal.deal_damage(e, damage, push)
		else:
			e.take_damage(damage, push)


## Dibuja el arco actual: franja en el suelo y muro de luz en el borde delantero.
func _rebuild() -> void:
	var t := clampf((radius - START_RADIUS) / maxf(max_radius - START_RADIUS, 0.01), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.65, 1.0, t)
	var arc := deg_to_rad(arc_degrees)
	var base_angle := atan2(direction.x, -direction.z)
	var gold := Color(1.0, 0.78, 0.3)
	var white := Color(1.0, 0.97, 0.85)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var a0 := base_angle - arc * 0.5 + arc * i / SEGMENTS
		var a1 := base_angle - arc * 0.5 + arc * (i + 1) / SEGMENTS
		# las puntas del arco se afinan
		var w0 := sin(PI * float(i) / SEGMENTS)
		var w1 := sin(PI * float(i + 1) / SEGMENTS)
		var d0 := Vector3(sin(a0), 0, -cos(a0))
		var d1 := Vector3(sin(a1), 0, -cos(a1))
		var h0 := HEIGHT * (0.35 + 0.65 * w0)
		var h1 := HEIGHT * (0.35 + 0.65 * w1)
		# muro de luz (borde delantero): brillante abajo, transparente arriba
		_quad(d0 * radius + Vector3.UP * 0.05, d1 * radius + Vector3.UP * 0.05,
			d1 * radius + Vector3.UP * h1, d0 * radius + Vector3.UP * h0,
			Color(white, 0.9 * fade * w0), Color(white, 0.9 * fade * w1), Color(gold, 0.0), Color(gold, 0.0))
		# estela en el suelo: dorada en el borde, se desvanece hacia dentro
		var back := BAND * 1.6
		_quad(d0 * maxf(radius - back * w0, 0.1) + Vector3.UP * 0.06, d1 * maxf(radius - back * w1, 0.1) + Vector3.UP * 0.06,
			d1 * radius + Vector3.UP * 0.06, d0 * radius + Vector3.UP * 0.06,
			Color(gold, 0.0), Color(gold, 0.0), Color(gold, 0.8 * fade * w1), Color(gold, 0.8 * fade * w0))
	_mesh.surface_end()
	_light.position = direction * radius + Vector3.UP
	_light.light_energy = 2.0 * fade


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	for v in [[a, ca], [b, cb], [c, cc], [a, ca], [c, cc], [d, cd]]:
		_mesh.surface_set_color(v[1])
		_mesh.surface_add_vertex(v[0])
