class_name SwordGrip
extends SkeletonModifier3D
## Postura de la espada sobre la animación (IK de dos huesos en los brazos):
## - quieto: el puño derecho delante del hombro y la hoja apoyada sobre la hombrera;
## - en movimiento (y en el aire): a dos manos delante del cuerpo, la punta arriba y adelante, en
##   guardia, como a punto de atacar (la mano izquierda coge la empuñadura bajo la derecha).
## Las posturas se definen respecto al pecho, así siguen el balanceo y el giro del torso al correr.
## Se ejecuta después de la animación (y del anclaje de los pies).

## Empuñadura (posición del puño derecho) y dirección de la hoja, en el espacio del esqueleto en
## reposo (x derecha, y arriba, −z delante).
const SHOULDER_GRIP := Vector3(0.21, 1.37, -0.2)
const SHOULDER_BLADE := Vector3(0.04, 0.45, 1.0)
const GUARD_GRIP := Vector3(0.05, 1.12, -0.36)
const GUARD_BLADE := Vector3(-0.05, 0.9, -0.6)
## Parte de la inclinación hacia delante del pecho que sigue la espada (la carrera de Mixamo
## inclina el pecho casi 50°: seguirla entera dejaría la espada horizontal y a la altura de las rodillas).
const PITCH_FOLLOW := 0.25
## Separación entre los dos puños a lo largo de la empuñadura (m).
const HANDS_GAP := 0.105
## Hacia dónde salen los codos (espacio del esqueleto en reposo).
const SHOULDER_POLE := Vector3(0.7, -1.0, 0.2)
const GUARD_POLE_R := Vector3(0.8, -1.0, 0.3)
const GUARD_POLE_L := Vector3(-0.8, -1.0, 0.3)
const ARM_R := ["upper_arm_R", "forearm_R", "hand_R"]
const ARM_L := ["upper_arm_L", "forearm_L", "hand_L"]
## Rapidez del cambio de postura (1/s).
const BLEND_SPEED := 6.0

## 0 = espada al hombro, 1 = a dos manos. Lo fija KnightVisual (se suaviza aquí).
var guard_target := 0.0
## 0 = sin efecto (animación pura, p. ej. al morir), 1 = postura completa.
var amount_target := 1.0
var guard := 0.0
var amount := 1.0
## Último resultado (espacio del esqueleto), para comprobarlo: espada y muñecas.
var last_sword := Transform3D()
var last_hand_r := Vector3.ZERO
var last_hand_l := Vector3.ZERO

var _r := PackedInt32Array()
var _l := PackedInt32Array()
var _sword := -1
var _chest := -1
var _len_r := Vector2.ZERO
var _len_l := Vector2.ZERO


func _setup(sk: Skeleton3D) -> void:
	for b in ARM_R:
		_r.append(sk.find_bone(b))
	for b in ARM_L:
		_l.append(sk.find_bone(b))
	_sword = sk.find_bone("sword")
	_chest = sk.find_bone("chest")
	_len_r = Vector2(sk.get_bone_rest(_r[1]).origin.length(), sk.get_bone_rest(_r[2]).origin.length())
	_len_l = Vector2(sk.get_bone_rest(_l[1]).origin.length(), sk.get_bone_rest(_l[2]).origin.length())


## Posición de la empuñadura y dirección de la hoja ahora (para pruebas), en espacio del esqueleto.
func desired_grip() -> Transform3D:
	var sk := get_skeleton()
	return _chest_frame(sk) * _sword_frame()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _r.is_empty():
		_setup(sk)
	if _r.has(-1) or _l.has(-1) or _sword < 0 or _chest < 0:
		return
	var dt := maxf(get_physics_process_delta_time(), 0.0001)
	var k := 1.0 - exp(-BLEND_SPEED * dt)
	guard = lerpf(guard, guard_target, k)
	amount = lerpf(amount, amount_target, 1.0 - exp(-10.0 * dt))
	if amount < 0.001:
		return
	var frame := _chest_frame(sk)
	var basis_only := Transform3D(frame.basis, Vector3.ZERO)
	# Puño derecho: la espada (hueso "sword") en la postura deseada.
	var hand_r := sk.get_bone_global_pose(_r[2])
	var rel := hand_r.affine_inverse() * sk.get_bone_global_pose(_sword)  # mano → espada (fijo)
	var sword_xf := frame * _sword_frame()
	var hand_target := sword_xf * rel.affine_inverse()
	hand_target = _blend(hand_r, hand_target, amount)
	var pole_r := basis_only * SHOULDER_POLE.lerp(GUARD_POLE_R, guard)
	_solve(sk, _r, _len_r, hand_target, pole_r)
	last_sword = sk.get_bone_global_pose(_sword)
	last_hand_r = sk.get_bone_global_pose(_r[2]).origin
	last_hand_l = sk.get_bone_global_pose(_l[2]).origin
	# Mano izquierda: en la empuñadura bajo la derecha, como el reflejo de una mano derecha que
	# cogiera ahí la espada (la hoja va casi en el plano central del cuerpo).
	var w_left := guard * amount
	if w_left < 0.001:
		return
	var blade := sword_xf.basis.y.normalized()
	var grip_l := sword_xf.origin - blade * HANDS_GAP
	var to_model := frame.affine_inverse()
	var mirror := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	var local := to_model * Transform3D(sword_xf.basis, grip_l)  # en el marco del pecho en reposo
	var mirrored := Transform3D(mirror * local.basis * mirror, mirror * local.origin)
	var virtual_hand := mirrored * rel.affine_inverse()
	var left_local := Transform3D(mirror * virtual_hand.basis * mirror, mirror * virtual_hand.origin)
	var left_target := _blend(sk.get_bone_global_pose(_l[2]), frame * left_local, w_left)
	_solve(sk, _l, _len_l, left_target, basis_only * GUARD_POLE_L)
	last_hand_l = sk.get_bone_global_pose(_l[2]).origin


## Marco del pecho ahora respecto a su reposo: sigue su posición y su giro, pero solo una parte de
## su inclinación (las posturas siguen al torso sin hundirse con él).
func _chest_frame(sk: Skeleton3D) -> Transform3D:
	var pose := sk.get_bone_global_pose(_chest)
	var rest := sk.get_bone_global_rest(_chest)
	var back := pose.basis.z  # en reposo, +Z (hacia atrás)
	var yaw := atan2(back.x, back.z)
	var flat := Vector2(back.x, back.z).length()
	var pitch := atan2(back.y, flat)  # > 0 si el pecho se inclina hacia delante
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch * PITCH_FOLLOW)
	return Transform3D(rot, pose.origin) * Transform3D(Basis.IDENTITY, -rest.origin)


## Espada deseada en el espacio de reposo: origen en la empuñadura, eje Y = hoja, eje X de lado.
func _sword_frame() -> Transform3D:
	var grip := SHOULDER_GRIP.lerp(GUARD_GRIP, guard)
	var y := SHOULDER_BLADE.normalized().slerp(GUARD_BLADE.normalized(), guard).normalized()
	var x := (Vector3.RIGHT - y * y.dot(Vector3.RIGHT)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), grip)


static func _blend(a: Transform3D, b: Transform3D, w: float) -> Transform3D:
	if w >= 0.999:
		return b
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), w)
	return Transform3D(Basis(q), a.origin.lerp(b.origin, w))


## IK de dos huesos (hombro → codo → muñeca) con el codo hacia `pole`; la mano toma la
## orientación de `hand_target`.
func _solve(sk: Skeleton3D, ids: PackedInt32Array, lengths: Vector2, hand_target: Transform3D, pole: Vector3) -> void:
	var up_pose := sk.get_bone_global_pose(ids[0])
	var fore_pose := sk.get_bone_global_pose(ids[1])
	var hand_pose := sk.get_bone_global_pose(ids[2])
	var shoulder := up_pose.origin
	var elbow_anim := fore_pose.origin
	var wrist_anim := hand_pose.origin
	var l1 := lengths.x
	var l2 := lengths.y
	var reach := l1 + l2 - 0.002
	var to := hand_target.origin - shoulder
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, reach)
	var n := to.normalized()
	var p := pole - n * pole.dot(n)
	if p.length() < 0.0001:
		p = Vector3.DOWN - n * Vector3.DOWN.dot(n)
	p = p.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var elbow := shoulder + n * a + p * h
	var wrist := shoulder + n * d
	var q1 := Quaternion((elbow_anim - shoulder).normalized(), (elbow - shoulder).normalized())
	sk.set_bone_global_pose(ids[0], Transform3D(Basis(q1) * up_pose.basis, shoulder))
	var fore_dir := Basis(q1) * (wrist_anim - elbow_anim).normalized()
	var q2 := Quaternion(fore_dir, (wrist - elbow).normalized())
	sk.set_bone_global_pose(ids[1], Transform3D(Basis(q2) * Basis(q1) * fore_pose.basis, elbow))
	sk.set_bone_global_pose(ids[2], Transform3D(hand_target.basis, wrist))
