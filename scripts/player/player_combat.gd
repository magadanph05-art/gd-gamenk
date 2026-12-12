class_name PlayerCombat
extends Node
## Vida del caballero y daño recibido. El daño que hace lo gestionan las armas del Arsenal.

signal died

@onready var player: Player = get_parent()
@onready var health: Health = $Health


func _ready() -> void:
	health.died.connect(func(): died.emit())


func is_dead() -> bool:
	return health.is_dead()


## Daño de un enemigo situado en `from`. Se ignora durante la voltereta; la reliquia Armadura lo
## reduce. Devuelve "hit" o "ignored".
func take_damage(amount: float, _from: Vector3 = Vector3.INF) -> String:
	if player.is_invulnerable() or health.is_dead():
		return "ignored"
	var damage: float = amount * (1.0 - player.get_node("Arsenal").armor())
	if not health.take_damage(damage):
		return "ignored"
	if not health.is_dead():
		player.model.play_hit()
	player.add_trauma(0.45)
	Sfx.play("herido")
	return "hit"


## Enemigos vivos dentro de una caja delante del caballero (consulta de física, capa de enemigos).
## `box`: ancho, alto y alcance (m).
func enemies_in_front(box: Vector3) -> Array[Enemy]:
	var model: Node3D = player.model
	var shape := BoxShape3D.new()
	shape.size = box
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.collision_mask = 4
	var xf := model.global_transform.orthonormalized()
	params.transform = Transform3D(xf.basis, xf.origin + Vector3.UP * box.y * 0.5 - xf.basis.z * box.z * 0.5)
	var out: Array[Enemy] = []
	for hit in player.get_world_3d().direct_space_state.intersect_shape(params, 64):
		var e := hit.collider as Enemy
		if e and not out.has(e) and e.state != Enemy.State.DEAD:
			out.append(e)
	return out
