class_name Fireball
extends Node3D
## Bola de fuego de un lanzallamas: vuela en línea recta hacia donde estaba el caballero al lanzarla
## (se esquiva apartándose o rodando), se rompe contra muros y ruinas y dura como mucho 3 s.

const HIT_RADIUS := 0.7
const LIFETIME := 3.0

var velocity := Vector3.ZERO
var damage := 12.0
var _age := 0.0


static func launch(parent: Node, from: Vector3, to: Vector3, speed: float, dmg: float) -> Fireball:
	var f := Fireball.new()
	f.damage = dmg
	f.velocity = (to - from).normalized() * speed
	parent.add_child(f)
	f.global_position = from
	return f


func _ready() -> void:
	add_to_group("fireballs")
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	core.mesh = sphere
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.75, 0.3)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.1)
	m.emission_energy_multiplier = 6.0
	core.material_override = m
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(core)
	var trail := Fire.new()
	trail.size = 0.45
	trail.with_light = false
	trail.with_smoke = false
	add_child(trail)


func _physics_process(delta: float) -> void:
	_age += delta
	var from := global_position
	var to := from + velocity * delta
	# choque con muros y ruinas (capa del mundo)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_explode()
		return
	global_position = to
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player and (player.global_position + Vector3.UP).distance_to(global_position) < HIT_RADIUS:
		player.take_damage(damage, global_position)
		_explode()
		return
	if _age >= LIFETIME:
		queue_free()


func _explode() -> void:
	Sfx.play("explosion", global_position)
	Burst.death(get_parent(), global_position - Vector3.UP * 0.45, 0.5)
	queue_free()
