extends Weapon
## Rayo en cadena: golpea al enemigo más cercano (hasta 9 m) y salta `cantidad` veces más, cada
## vez al enemigo más cercano aún no alcanzado (hasta 4 m, más con la reliquia Tamaño).

const RANGE := 9.0
const JUMP := 4.0


func _init() -> void:
	weapon_name = "Rayo en cadena"
	description = "Un rayo sagrado que salta de un enemigo a otro"
	damage = 22.0
	cooldown = 2.0
	amount = 3  # saltos tras el primer golpe


func _ready() -> void:
	fire_sound = "rayo"


func fire() -> bool:
	var first := enemies_by_distance(RANGE)
	if first.is_empty():
		return false
	var hit: Array = [first[0]]
	var jump := JUMP * effective_area()
	for i in effective_amount():
		var from: Enemy = hit[-1]
		var best: Enemy = null
		var best_d := jump
		for node in get_tree().get_nodes_in_group("enemies"):
			var e := node as Enemy
			if e and e.state != Enemy.State.DEAD and not hit.has(e):
				var d := e.global_position.distance_to(from.global_position)
				if d <= best_d:
					best_d = d
					best = e
		if best == null:
			break
		hit.append(best)
	var points: Array[Vector3] = [player.global_position + Vector3.UP * 1.4]
	for e in hit:
		points.append(e.global_position + Vector3.UP * 0.9 * e.stats.size)
		arsenal.deal_damage(e, damage, Vector3.ZERO)
	_draw_bolt(points)
	return true


## Destello del rayo: segmentos brillantes entre los puntos que se desvanecen.
func _draw_bolt(points: Array[Vector3]) -> void:
	var root := Node3D.new()
	player.get_parent().add_child(root)
	var mat := AbilityEffects.glow_material(0.95)
	mat.albedo_color = Color(0.85, 0.9, 1.0, 0.95)
	mat.emission = Color(0.7, 0.85, 1.0)
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.07, 0.07, a.distance_to(b))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = (a + b) / 2.0
		if a.distance_to(b) > 0.01:
			mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.FORWARD)
	var tween := root.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tween.tween_callback(root.queue_free)
