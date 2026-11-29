class_name Chest
extends StaticBody3D
## Cofre sagrado: al acercarse muestra cuántas almas cuesta; con E se abre (si hay almas) y deja
## elegir 1 de 3 mejoras. Una vez abierto queda abierto.

signal open_requested(chest: Chest)

## Distancia (m) a la que se puede abrir.
const REACH := 2.4

var opened := false
## Partida (para leer el coste y las almas); la pone Game.
var game: Node
var player: Node3D

var _lid: Node3D
var _prompt: Label3D
var _glow: OmniLight3D


func _ready() -> void:
	add_to_group("chests")
	collision_layer = 1
	_build()


func _physics_process(_delta: float) -> void:
	var near := is_player_near()
	_prompt.visible = near and not opened
	if _prompt.visible and game:
		var cost: int = game.chest_cost()
		_prompt.text = "E · Abrir cofre (%d almas)" % cost
		_prompt.modulate = Color(1.0, 0.9, 0.6) if game.souls >= cost else Color(1.0, 0.45, 0.4)


func is_player_near() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= REACH


func _unhandled_input(event: InputEvent) -> void:
	if not opened and event.is_action_pressed("interact") and is_player_near():
		open_requested.emit(self)


## Abre la tapa (animación) y apaga el brillo.
func open() -> void:
	opened = true
	_prompt.visible = false
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", deg_to_rad(-110), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_glow, "light_energy", 0.0, 0.8)


func _build() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.18, 0.1)
	wood.roughness = 0.85
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.66, 0.2)
	gold.metallic = 1.0
	gold.roughness = 0.3
	var size := Vector3(1.3, 0.75, 0.85)
	_box(self, Vector3(size.x, size.y, size.z), Vector3(0, size.y * 0.5, 0), wood)
	for x in [-0.5, 0.0, 0.5]:  # flejes dorados
		_box(self, Vector3(0.08, size.y + 0.02, size.z + 0.02), Vector3(x, size.y * 0.5, 0), gold)
	# tapa con bisagra en el borde trasero (+Z)
	_lid = Node3D.new()
	_lid.position = Vector3(0, size.y, size.z * 0.5)
	add_child(_lid)
	_box(_lid, Vector3(size.x + 0.04, 0.3, size.z + 0.04), Vector3(0, 0.15, -size.z * 0.5), wood)
	for x in [-0.5, 0.0, 0.5]:
		_box(_lid, Vector3(0.08, 0.32, size.z + 0.06), Vector3(x, 0.15, -size.z * 0.5), gold)
	_box(_lid, Vector3(0.22, 0.26, 0.06), Vector3(0, 0.0, -size.z - 0.03), gold)  # cerradura
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y + 0.3, size.z)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = (size.y + 0.3) * 0.5
	add_child(col)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.8, 0.4)
	_glow.light_energy = 0.8
	_glow.omni_range = 3.0
	_glow.position = Vector3(0, 1.4, 0)
	add_child(_glow)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 48
	_prompt.outline_size = 12
	_prompt.pixel_size = 0.006
	_prompt.position = Vector3(0, 1.9, 0)
	_prompt.visible = false
	add_child(_prompt)


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
