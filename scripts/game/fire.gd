class_name Fire
extends Node3D
## Fuego de partículas: llamas (amarillo → naranja → rojo, aditivas), humo oscuro que sube,
## chispas y, si se pide, una luz que parpadea. `size` escala todo (1 = brasero).

@export var size: float = 1.0
@export var with_light: bool = true
## Humo (los incendios lejanos no lo llevan: de lejos se ve como manchas oscuras).
@export var with_smoke: bool = true
@export var light_energy: float = 1.6
@export var light_range: float = 8.0

var light: OmniLight3D
var flames: CPUParticles3D
var _time := randf() * 100.0

static var _soft_texture: GradientTexture2D


func _ready() -> void:
	flames = _flames()
	add_child(flames)
	if with_smoke:
		add_child(_smoke())
	add_child(_sparks())
	if with_light:
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.light_energy = light_energy
		light.omni_range = light_range
		light.shadow_enabled = true  # los braseros cercanos proyectan sombras (lo regula GraphicsSettings)
		light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID  # 2 pasadas en vez de 6
		light.add_to_group("fire_lights")  # la calidad gráfica Baja les quita la sombra
		light.shadow_bias = 0.05
		light.light_volumetric_fog_energy = 2.5
		light.position.y = 0.5 * size
		add_child(light)


func _process(delta: float) -> void:
	_time += delta
	if light:  # parpadeo irregular
		var f := 0.85 + 0.1 * sin(_time * 11.0) + 0.07 * sin(_time * 23.7 + 1.3) + 0.05 * sin(_time * 5.3)
		light.light_energy = light_energy * f


static func soft_texture() -> GradientTexture2D:
	if _soft_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft_texture = GradientTexture2D.new()
		_soft_texture.gradient = g
		_soft_texture.fill = GradientTexture2D.FILL_RADIAL
		_soft_texture.fill_from = Vector2(0.5, 0.5)
		_soft_texture.fill_to = Vector2(1.0, 0.5)
		_soft_texture.width = 64
		_soft_texture.height = 64
	return _soft_texture


func _particle_material(additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = soft_texture()
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _quad(side: float, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(side, side)
	q.material = _particle_material(additive)
	return q


func _ramp(points: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(points.map(func(p): return p[0]))
	g.colors = PackedColorArray(points.map(func(p): return p[1]))
	return g


func _shrink_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.6))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1.0, 0.15))
	return c


func _flames() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.name = "Flames"
	p.amount = int(26 * clampf(size, 1.0, 3.0))
	p.lifetime = 0.75 * sqrt(size)
	p.mesh = _quad(0.55 * size, true)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22 * size
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 2.2 * size, 0)
	p.initial_velocity_min = 0.4 * size
	p.initial_velocity_max = 1.0 * size
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _shrink_curve()
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.95, 0.6, 0.0)], [0.12, Color(1.0, 0.85, 0.4, 0.9)],
		[0.5, Color(1.0, 0.42, 0.08, 0.7)], [1.0, Color(0.5, 0.05, 0.02, 0.0)]])
	return p


func _smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = int(8 * clampf(size, 1.0, 3.0))
	p.lifetime = 2.6 * sqrt(size)
	p.mesh = _quad(0.7 * size, false)
	p.position.y = 1.0 * size
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2 * size
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0.15, 0.5 * size, 0)
	p.initial_velocity_min = 0.5 * size
	p.initial_velocity_max = 0.9 * size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = grow
	p.color_ramp = _ramp([[0.0, Color(0.3, 0.14, 0.1, 0.0)], [0.4, Color(0.2, 0.12, 0.11, 0.22 / maxf(1.0, size * 0.6))],
		[1.0, Color(0.1, 0.08, 0.08, 0.0)]])
	return p


func _sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.amount = int(6 * clampf(size, 1.0, 3.0))
	p.lifetime = 1.3
	p.mesh = _quad(0.05 * maxf(size * 0.6, 1.0), true)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2 * size
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, -1.0, 0)
	p.initial_velocity_min = 1.5 * sqrt(size)
	p.initial_velocity_max = 3.0 * sqrt(size)
	p.color_ramp = _ramp([[0.0, Color(1.0, 0.9, 0.5, 1.0)], [1.0, Color(1.0, 0.3, 0.05, 0.0)]])
	return p
