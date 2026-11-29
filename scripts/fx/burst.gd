class_name Burst
extends Node3D
## Estallido de partículas de un solo disparo (muerte de un demonio, subida de nivel) con un
## destello de luz breve. Se borra solo al terminar.

## Destellos de luz a la vez como mucho (con muchas muertes seguidas no se llena de luces).
const MAX_LIGHTS := 4
static var _lights := 0
## Estallidos a la vez como mucho (cada uno son partículas calculadas en el procesador).
const MAX_BURSTS := 24
static var _bursts := 0

var color_a := Color(1.0, 0.55, 0.15)
var color_b := Color(0.6, 0.05, 0.02)
var amount := 26
var speed := 5.0
var size := 1.0
var light_energy := 2.0
var lifetime := 0.8
var group_name := "death_fx"

var _light: OmniLight3D
var _age := 0.0


## Estallido de brasas rojas y naranjas al morir un demonio de tamaño `s`.
static func death(parent: Node, pos: Vector3, s: float) -> Burst:
	if _bursts >= MAX_BURSTS:
		return null
	var b := Burst.new()
	b.size = s
	b.amount = int(16 * clampf(s, 1.0, 2.5))
	parent.add_child(b)
	b.global_position = pos + Vector3.UP * 0.9 * s
	return b


## Anillo de luz dorada al subir de nivel.
static func level_up(parent: Node, pos: Vector3) -> Burst:
	var b := Burst.new()
	b.color_a = Color(1.0, 0.95, 0.6)
	b.color_b = Color(1.0, 0.7, 0.2)
	b.amount = 60
	b.speed = 7.0
	b.size = 1.2
	b.light_energy = 4.0
	b.lifetime = 1.0
	b.group_name = "levelup_fx"
	b.process_mode = Node.PROCESS_MODE_ALWAYS  # se ve aunque se pause para elegir mejora
	parent.add_child(b)
	b.global_position = pos + Vector3.UP
	return b


func _ready() -> void:
	add_to_group(group_name)
	_bursts += 1
	var p := CPUParticles3D.new()
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3 * size
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4 * size
	p.initial_velocity_max = speed * size
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.set_color(0, color_a)
	g.set_color(1, Color(color_b, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14) * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = Fire.soft_texture()
	q.material = m
	p.mesh = q
	add_child(p)
	p.emitting = true
	if _lights < MAX_LIGHTS:
		_lights += 1
		_light = OmniLight3D.new()
		_light.light_color = color_a
		_light.light_energy = light_energy
		_light.omni_range = 3.5 * size
		add_child(_light)


func _process(delta: float) -> void:
	_age += delta
	if _light:
		_light.light_energy = light_energy * maxf(0.0, 1.0 - _age / 0.3)
	if _age >= lifetime + 0.1:
		queue_free()


func _exit_tree() -> void:
	_bursts -= 1
	if _light:
		_lights -= 1
