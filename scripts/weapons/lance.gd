class_name DivineLance
extends Node3D
## Lanza de luz que persigue a un enemigo; si muere, busca al más cercano.

var target: Enemy
var arsenal
var damage: float = 15.0
var speed: float = 16.0
var turn_rate: float = 10.0
var lifetime: float = 3.0
var _velocity: Vector3


func setup(origin: Vector3, first_target: Enemy, dmg: float, start_dir: Vector3) -> void:
	global_position = origin
	target = first_target
	damage = dmg
	_velocity = start_dir.normalized() * speed


func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.08, 0.9)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = AbilityEffects.glow_material(0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if target == null or not is_instance_valid(target) or target.state == Enemy.State.DEAD:
		target = _nearest()
		if target == null:
			queue_free()
			return
	var aim := target.global_position + Vector3.UP * 0.9 * target.stats.size
	var desired := (aim - global_position).normalized() * speed
	_velocity = _velocity.lerp(desired, clampf(turn_rate * delta, 0.0, 1.0)).normalized() * speed
	global_position += _velocity * delta
	if _velocity.length() > 0.01:
		look_at(global_position + _velocity, Vector3.UP)
	if global_position.distance_to(aim) < 0.5 + 0.4 * target.stats.size:
		if arsenal:
			arsenal.deal_damage(target, damage, _velocity.normalized() * 2.0)
		else:
			target.take_damage(damage, _velocity.normalized() * 2.0)
		queue_free()


func _nearest() -> Enemy:
	var best: Enemy = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e and e.state != Enemy.State.DEAD:
			var d := e.global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = e
	return best
