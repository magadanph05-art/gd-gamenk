class_name DemonVisual
extends Node3D
## Aspecto de un demonio: carga su modelo (piezas rígidas hechas con tools/blender/build_demons.py)
## y lo anima por código: andar o galopar, aviso de ataque (brazos arriba o agazaparse), golpe,
## alas y cola. El destello al recibir daño y el brillo rojo del aviso van por `material_overlay`.

const MODELS := {
	"diablillo": preload("res://assets/models/demons/diablillo.glb"),
	"sabueso": preload("res://assets/models/demons/sabueso.glb"),
	"bruto": preload("res://assets/models/demons/bruto.glb"),
	"senor": preload("res://assets/models/demons/senor.glb"),
	"piromante": preload("res://assets/models/demons/piromante.glb"),
	"brujo": preload("res://assets/models/demons/brujo.glb"),
}

## Texturas por material: [textura, metros por repetición, relieve, metálico].
## Los demonios tienen dos materiales: "Demon" (piel, cuernos, garras y alas, con el color en los
## vértices) y "Glow" (ojos y venas, emisivo, sin textura).
const TEXTURES := {"Demon": ["demon_skin", 0.22, 0.7]}

var model_name := "diablillo"
var quadruped := false
var _skeleton: Skeleton3D
## pieza → índice de hueso, y su reposo
var _bones := {}
var _rest := {}
## giro y desplazamiento de cada pieza en este fotograma (se aplican al final de animate)
var _extra := {}
var _offset := {}
var _meshes: Array[MeshInstance3D] = []
var _phase := randf() * TAU
var _time := randf() * 10.0
var _overlay := StandardMaterial3D.new()
var _glowing := false
var _flash_tween: Tween
## Fuera de cámara no se anima (ahorra procesador con hordas grandes).
var _on_screen := true
## Solo los demonios cercanos proyectan sombra (con 90 a la vez la pasada de sombras pesa mucho).
const SHADOW_DISTANCE := 16.0
var _shadow_check := randf() * 0.5


## Crea el modelo `model` escalado a `size`. El modelo es una sola malla con un hueso por pieza
## (Hips, Body, Head, Arm_L…): se dibuja en pocas llamadas y se anima moviendo los huesos.
func setup(model: String, size: float) -> void:
	model_name = model
	quadruped = model == "sabueso"
	var root: Node3D = MODELS[model].instantiate()
	root.name = "Model"
	root.scale = Vector3.ONE * size
	add_child(root)
	_skeleton = root.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skeleton.get_bone_count():
		var n := _skeleton.get_bone_name(i)
		_bones[n] = i
		_rest[n] = _skeleton.get_bone_rest(i)
	TextureLibrary.apply_to(root, TEXTURES)
	for m in root.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# fuera de la iluminación global: si no, SDFGI los vuelve a voxelizar al moverse la cámara
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in m.mesh.get_surface_count():
			var base: Material = m.mesh.surface_get_material(i)
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat and base and base.resource_name == "Demon":
				mat.vertex_color_use_as_albedo = true  # cada zona lleva su color en los vértices
				mat.albedo_color = Color.WHITE
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # las alas se ven por las dos caras
		_meshes.append(m)
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = AABB(Vector3(-1, 0, -1) * size, Vector3(2, 2.6, 2) * size)
	notifier.screen_entered.connect(func(): _on_screen = true)
	notifier.screen_exited.connect(func(): _on_screen = false)
	add_child(notifier)
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


## Índice del hueso de la pieza `part_name`, o null si este demonio no la tiene.
func part(part_name: String):
	return _bones.get(part_name)


## Giro actual (euler) de una pieza respecto a su reposo.
func part_euler(part_name: String) -> Vector3:
	if not _bones.has(part_name):
		return Vector3.ZERO
	return Basis(_skeleton.get_bone_pose_rotation(_bones[part_name])).get_euler()


## `speed01`: velocidad relativa (0–1). `state`: estado del enemigo; `t`: segundos en ese estado;
## `windup`: duración del aviso.
func animate(delta: float, speed01: float, state: int, t: float, windup: float) -> void:
	_time += delta
	_shadow_check -= delta
	if _shadow_check <= 0.0:
		_shadow_check = 0.5
		_update_shadow()
	if not _on_screen:
		return
	_phase += delta * (9.0 if quadruped else 7.0) * clampf(speed01, 0.15, 1.3)
	for n in _bones:
		_extra[n] = Basis.IDENTITY
		_offset[n] = Vector3.ZERO
	var walk := clampf(speed01, 0.0, 1.0)
	if quadruped:
		_animate_hound(walk, state, t, windup)
	else:
		_animate_humanoid(walk, state, t, windup)
	_rot("Tail", Vector3.UP, sin(_time * 3.0) * 0.35)
	for w in ["Wing_L", "Wing_R"]:
		var s := -1.0 if w.ends_with("L") else 1.0
		_rot(w, Vector3.FORWARD, s * (0.25 + sin(_time * 2.2) * 0.3))
	for n in _bones:
		var rest: Transform3D = _rest[n]
		_skeleton.set_bone_pose_rotation(_bones[n], (_extra[n] * rest.basis).get_rotation_quaternion())
		_skeleton.set_bone_pose_position(_bones[n], rest.origin + _offset[n])


func _update_shadow() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var near := cam != null and cam.global_position.distance_to(global_position) < SHADOW_DISTANCE
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _meshes:
		m.cast_shadow = mode


func _animate_humanoid(walk: float, state: int, t: float, windup: float) -> void:
	var swing := sin(_phase) * 0.7 * walk
	_rot("Leg_L", Vector3.RIGHT, swing)
	_rot("Leg_R", Vector3.RIGHT, -swing)
	_move("Body", Vector3.UP * absf(sin(_phase)) * 0.04 * walk)
	_rot("Body", Vector3.RIGHT, -0.15 * walk)  # inclinado hacia delante al correr
	var arm := -swing * 0.8
	match state:
		Enemy.State.WINDUP:  # brazos arriba: aviso de golpe (o de lanzamiento/conjuro)
			var k := clampf(t / maxf(windup, 0.01), 0.0, 1.0)
			_rot("Arm_L", Vector3.RIGHT, lerpf(0.0, 2.6, k))
			_rot("Arm_R", Vector3.RIGHT, lerpf(0.0, 2.6, k))
			_rot("Body", Vector3.RIGHT, 0.25 * k)
			return
		Enemy.State.RECOVER:  # zarpazo hacia abajo
			var k := clampf(t / 0.15, 0.0, 1.0)
			_rot("Arm_L", Vector3.RIGHT, lerpf(2.6, -0.4, k))
			_rot("Arm_R", Vector3.RIGHT, lerpf(2.6, -0.4, k))
			_rot("Body", Vector3.RIGHT, lerpf(0.25, -0.3, k))
			return
	_rot("Arm_L", Vector3.RIGHT, arm)
	_rot("Arm_R", Vector3.RIGHT, -arm)
	_rot("Head", Vector3.FORWARD, sin(_time * 1.7) * 0.08)


func _animate_hound(walk: float, state: int, t: float, windup: float) -> void:
	var g := sin(_phase) * 0.8 * walk
	_rot("Leg_FL", Vector3.RIGHT, g)
	_rot("Leg_BR", Vector3.RIGHT, g)
	_rot("Leg_FR", Vector3.RIGHT, -g)
	_rot("Leg_BL", Vector3.RIGHT, -g)
	_move("Hips", Vector3.UP * absf(cos(_phase)) * 0.05 * walk)
	match state:
		Enemy.State.WINDUP:  # se agazapa, con la cabeza alta
			var k := clampf(t / maxf(windup, 0.01), 0.0, 1.0)
			_move("Hips", Vector3.DOWN * 0.12 * k)
			_rot("Hips", Vector3.RIGHT, -0.2 * k)
			_rot("Head", Vector3.RIGHT, 0.4 * k)
		Enemy.State.RECOVER:  # mordisco hacia delante
			var k := 1.0 - clampf(t / 0.2, 0.0, 1.0)
			_move("Hips", Vector3.FORWARD * 0.35 * k)
			_rot("Hips", Vector3.RIGHT, 0.15 * k)
			_rot("Head", Vector3.RIGHT, -0.3 * k)


func _rot(part_name: String, axis: Vector3, angle: float) -> void:
	if angle != 0.0 and _extra.has(part_name):
		_extra[part_name] = _extra[part_name] * Basis(axis, angle)


func _move(part_name: String, by: Vector3) -> void:
	if _offset.has(part_name):
		_offset[part_name] += by


## Brillo rojo mientras avisa del golpe.
func set_glow(on: bool) -> void:
	_glowing = on
	if on:
		if _flash_tween:
			_flash_tween.kill()
		_overlay.albedo_color = Color(1.0, 0.12, 0.05, 0.45)
		_set_overlay(_overlay)
	else:
		_set_overlay(null)


## Destello blanco al recibir daño.
func flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	# destello cálido y tenue: con muchas armas golpeando a la vez, uno blanco fuerte los dejaba
	# casi siempre blancos
	_overlay.albedo_color = Color(1.0, 0.7, 0.45, 0.3)
	_set_overlay(_overlay)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_overlay, "albedo_color:a", 0.0, 0.1)
	_flash_tween.tween_callback(func():
		if _glowing:
			set_glow(true)
		else:
			_set_overlay(null))


func _set_overlay(mat: Material) -> void:
	for m in _meshes:
		m.material_overlay = mat
