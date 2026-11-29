class_name Shrine
extends Node3D
## Santuario sagrado: si el caballero se queda dentro del círculo `channel_time` segundos, le cura
## toda la vida. Después se apaga hasta que empieza la siguiente oleada.

signal blessed(shrine: Shrine)

@export var radius: float = 2.5
@export var channel_time: float = 3.0

var active := true
## 0–1: cuánto lleva cargado.
var progress := 0.0
var player: Node3D

var _ring_mat: StandardMaterial3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _light: OmniLight3D
var _time := 0.0


func _ready() -> void:
	add_to_group("shrines")
	_build()
	_update_visual()


func recharge() -> void:
	active = true
	progress = 0.0
	_update_visual()


func _physics_process(delta: float) -> void:
	_time += delta
	if active and player and is_instance_valid(player):
		var inside := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= radius
		progress = clampf(progress + (delta / channel_time if inside else -delta / channel_time * 2.0), 0.0, 1.0)
		if progress >= 1.0:
			var hp: Health = player.get_node("Combat").health
			hp.heal(hp.max_health)
			active = false
			progress = 0.0
			blessed.emit(self)
	_update_visual()


func _update_visual() -> void:
	if _ring_mat == null:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	_ring_mat.emission_energy_multiplier = (1.5 + pulse + progress * 4.0) if active else 0.15
	_beam.visible = active
	_beam.scale = Vector3(1.0, 0.3 + progress * 0.7, 1.0)
	_beam_mat.albedo_color.a = 0.03 + progress * 0.1
	_light.light_energy = (0.6 + progress * 2.0) if active else 0.0


func _build() -> void:
	var stone := TextureLibrary.material("flagstones", Color(0.55, 0.53, 0.5), 2.0, true)
	var base := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius + 0.15
	disc.height = 0.12
	base.mesh = disc
	base.material_override = stone
	base.position.y = 0.06
	add_child(base)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.85, 0.45)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.8, 0.4)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	ring.mesh = torus
	ring.material_override = _ring_mat
	ring.position.y = 0.14
	add_child(ring)
	# cruz/sol en el centro
	for a in [0.0, PI / 2]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 0.04, 0.16)
		bar.mesh = bm
		bar.material_override = _ring_mat
		bar.position.y = 0.13
		bar.rotation.y = a
		add_child(bar)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.85, 0.5, 0.1)
	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.45
	cyl.bottom_radius = radius * 0.6
	cyl.height = 8.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam.mesh = cyl
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.add_child(_beam)
	_beam.position.y = 4.0
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.85, 0.5)
	_light.omni_range = 6.0
	_light.position.y = 1.5
	add_child(_light)
