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
const TEXTURES := {
	"Skin_Red": ["demon_skin", 0.22, 0.7],
	"Skin_Dark": ["demon_skin", 0.22, 0.7],
	"Skin_Black": ["demon_skin", 0.22, 0.7],
	"Horn": ["horn", 0.12, 0.8],
	"Claw": ["horn", 0.08, 0.5],
	"Wing": ["leather", 0.35, 0.8],
}

var model_name := "diablillo"
var quadruped := false
var _parts := {}
var _rest := {}
var _meshes: Array[MeshInstance3D] = []
var _phase := randf() * TAU
var _time := randf() * 10.0
var _overlay := StandardMaterial3D.new()
var _glowing := false
var _flash_tween: Tween
## Fuera de cámara no se anima (ahorra procesador con hordas grandes).
var _on_screen := true


## Crea el modelo `model` escalado a `size`.
func setup(model: String, size: float) -> void:
	model_name = model
	quadruped = model == "sabueso"
	var root: Node3D = MODELS[model].instantiate()
	root.name = "Model"
	root.scale = Vector3.ONE * size
	add_child(root)
	for n in root.find_children("*", "Node3D", true, false):
		if n.name in ["Hips", "Body", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R", "Leg_FL", "Leg_FR",
				"Leg_BL", "Leg_BR", "Tail", "Wing_L", "Wing_R"]:
			_parts[String(n.name)] = n
			_rest[String(n.name)] = n.transform
	TextureLibrary.apply_to(root, TEXTURES)
	for m in root.find_children("*", "MeshInstance3D", true, false):
		# solo el tronco proyecta sombra: con 90 demonios, cada garra y cuerno en cada pasada de
		# sombra cuesta mucho y apenas se nota
		var trunk := m.get_parent() and String(m.get_parent().name) in ["Body", "Hips"] or String(m.name) in ["Body", "Hips"]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if trunk else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_meshes.append(m)
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = AABB(Vector3(-1, 0, -1) * size, Vector3(2, 2.6, 2) * size)
	notifier.screen_entered.connect(func(): _on_screen = true)
	notifier.screen_exited.connect(func(): _on_screen = false)
	add_child(notifier)
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


func part(part_name: String) -> Node3D:
	return _parts.get(part_name)


## `speed01`: velocidad relativa (0–1). `state`: estado del enemigo; `t`: segundos en ese estado;
## `windup`: duración del aviso.
func animate(delta: float, speed01: float, state: int, t: float, windup: float) -> void:
	_time += delta
	if not _on_screen:
		return
	_phase += delta * (9.0 if quadruped else 7.0) * clampf(speed01, 0.15, 1.3)
	for n in _parts:
		_parts[n].transform = _rest[n]
	var walk := clampf(speed01, 0.0, 1.0)
	if quadruped:
		_animate_hound(walk, state, t, windup)
	else:
		_animate_humanoid(walk, state, t, windup)
	if _parts.has("Tail"):
		_rot(_parts["Tail"], Vector3.UP, sin(_time * 3.0) * 0.35)
	for w in ["Wing_L", "Wing_R"]:
		if _parts.has(w):
			var s := -1.0 if w.ends_with("L") else 1.0
			_rot(_parts[w], Vector3.FORWARD, s * (0.25 + sin(_time * 2.2) * 0.3))


func _animate_humanoid(walk: float, state: int, t: float, windup: float) -> void:
	var swing := sin(_phase) * 0.7 * walk
	_rot(part("Leg_L"), Vector3.RIGHT, swing)
	_rot(part("Leg_R"), Vector3.RIGHT, -swing)
	var body := part("Body")
	if body:
		body.position.y += absf(sin(_phase)) * 0.04 * walk
		_rot(body, Vector3.RIGHT, -0.15 * walk)  # inclinado hacia delante al correr
	var arm := -swing * 0.8
	match state:
		Enemy.State.WINDUP:  # brazos arriba: aviso de golpe
			var k := clampf(t / maxf(windup, 0.01), 0.0, 1.0)
			_rot(part("Arm_L"), Vector3.RIGHT, lerpf(0.0, 2.6, k))
			_rot(part("Arm_R"), Vector3.RIGHT, lerpf(0.0, 2.6, k))
			if body:
				_rot(body, Vector3.RIGHT, 0.25 * k)
			return
		Enemy.State.RECOVER:  # zarpazo hacia abajo
			var k := clampf(t / 0.15, 0.0, 1.0)
			_rot(part("Arm_L"), Vector3.RIGHT, lerpf(2.6, -0.4, k))
			_rot(part("Arm_R"), Vector3.RIGHT, lerpf(2.6, -0.4, k))
			if body:
				_rot(body, Vector3.RIGHT, lerpf(0.25, -0.3, k))
			return
	_rot(part("Arm_L"), Vector3.RIGHT, arm)
	_rot(part("Arm_R"), Vector3.RIGHT, -arm)
	_rot(part("Head"), Vector3.FORWARD, sin(_time * 1.7) * 0.08)


func _animate_hound(walk: float, state: int, t: float, windup: float) -> void:
	var g := sin(_phase) * 0.8 * walk
	_rot(part("Leg_FL"), Vector3.RIGHT, g)
	_rot(part("Leg_BR"), Vector3.RIGHT, g)
	_rot(part("Leg_FR"), Vector3.RIGHT, -g)
	_rot(part("Leg_BL"), Vector3.RIGHT, -g)
	var hips := part("Hips")
	if hips:
		hips.position.y += absf(cos(_phase)) * 0.05 * walk
	match state:
		Enemy.State.WINDUP:  # se agazapa, con la cabeza alta
			var k := clampf(t / maxf(windup, 0.01), 0.0, 1.0)
			if hips:
				hips.position.y -= 0.12 * k
				_rot(hips, Vector3.RIGHT, -0.2 * k)
			_rot(part("Head"), Vector3.RIGHT, 0.4 * k)
		Enemy.State.RECOVER:  # mordisco hacia delante
			var k := 1.0 - clampf(t / 0.2, 0.0, 1.0)
			if hips:
				hips.position.z -= 0.35 * k
				_rot(hips, Vector3.RIGHT, 0.15 * k)
			_rot(part("Head"), Vector3.RIGHT, -0.3 * k)


func _rot(node: Node3D, axis: Vector3, angle: float) -> void:
	if node and angle != 0.0:
		node.transform.basis = node.transform.basis * Basis(axis, angle)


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
	_overlay.albedo_color = Color(1, 1, 1, 0.75)
	_set_overlay(_overlay)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_overlay, "albedo_color:a", 0.0, 0.15)
	_flash_tween.tween_callback(func():
		if _glowing:
			set_glow(true)
		else:
			_set_overlay(null))


func _set_overlay(mat: Material) -> void:
	for m in _meshes:
		m.material_overlay = mat
