class_name FootLock
extends SkeletonModifier3D
## Ancla los pies al suelo para que no patinen ("foot IK"): cuando un pie se apoya, su punto de
## contacto queda fijo en el mundo y la pierna (muslo → espinilla) se recoloca con IK de dos huesos
## para que el pie no se mueva aunque el cuerpo avance. Al levantarlo vuelve a la animación con un
## fundido corto. Se ejecuta después de la animación.

## Pies: [muslo, espinilla, pie].
@export var legs: Array[PackedStringArray] = [
	PackedStringArray(["thigh_L", "shin_L", "foot_L"]),
	PackedStringArray(["thigh_R", "shin_R", "foot_R"]),
]
## Punto de contacto a lo largo del pie (m desde el tobillo, hacia la punta).
@export var contact_offset: float = 0.08
## Altura sobre el punto más bajo reciente a la que el pie se apoya (m)…
@export var contact_height: float = 0.045
## …y a la que se suelta (más alta: la vuelta a la animación ocurre ya en el aire).
@export var release_height: float = 0.07
## Tiempo de salida del anclaje (s). La entrada es instantánea: el pie se ancla justo donde toca.
@export var blend_out: float = 0.08
## Si el pie anclado se aleja más que esto de su posición animada, se suelta (m).
@export var max_offset: float = 0.3

## Lo activa KnightVisual solo al andar/correr en el suelo.
var enabled_lock := true

var _idx: Array[PackedInt32Array] = []
var _lengths: Array[Vector2] = []
var _locked: Array[Vector3] = []
var _was_contact: Array[bool] = []
var _weight: PackedFloat32Array = []
var _min_y: PackedFloat32Array = []
var _active: Array[bool] = []


func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS


func is_locked(leg: int) -> bool:
	return leg < _active.size() and _active[leg] and _weight[leg] > 0.5


func _setup(sk: Skeleton3D) -> void:
	for leg in legs:
		var idx := PackedInt32Array()
		for b in leg:
			idx.append(sk.find_bone(b))
		_idx.append(idx)
		_lengths.append(Vector2(sk.get_bone_rest(idx[1]).origin.length(), sk.get_bone_rest(idx[2]).origin.length()))
		_locked.append(Vector3.ZERO)
		_was_contact.append(false)
		_active.append(false)
	_weight.resize(legs.size())
	_min_y.resize(legs.size())
	_min_y.fill(INF)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _idx.is_empty():
		_setup(sk)
	var dt := maxf(get_physics_process_delta_time(), 0.0001)
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	for leg in _idx.size():
		var ids := _idx[leg]
		var hip_pose := sk.get_bone_global_pose(ids[0])
		var knee_pose := sk.get_bone_global_pose(ids[1])
		var foot_pose := sk.get_bone_global_pose(ids[2])
		var ankle_w := xf * foot_pose.origin
		var tip_w := xf * (foot_pose * Vector3(0, contact_offset, 0))

		# Apoyo: el pie está cerca del punto más bajo reciente (el mínimo sube despacio).
		_min_y[leg] = minf(_min_y[leg] + 0.05 * dt, tip_w.y) if _min_y[leg] != INF else tip_w.y
		var limit := release_height if _was_contact[leg] else contact_height  # histéresis
		var contact := enabled_lock and tip_w.y < _min_y[leg] + limit
		if contact and not _was_contact[leg]:
			_locked[leg] = tip_w
			_active[leg] = true
		_was_contact[leg] = contact
		if _active[leg] and Vector2(_locked[leg].x - tip_w.x, _locked[leg].z - tip_w.z).length() > max_offset:
			contact = false  # demasiado lejos: se suelta
			_active[leg] = false
		var target_w := 1.0 if contact and _active[leg] else 0.0
		_weight[leg] = 1.0 if target_w > 0.0 else move_toward(_weight[leg], 0.0, dt / blend_out)
		if _weight[leg] <= 0.0:
			_active[leg] = _active[leg] and contact
			continue

		# Tobillo deseado: el contacto anclado en horizontal (la altura sigue a la animación, así el
		# pie se ancla un poco antes de tocar sin quedarse flotando), con la orientación animada.
		var locked_flat := Vector3(_locked[leg].x, tip_w.y, _locked[leg].z)
		var tip_target := tip_w.lerp(locked_flat, _weight[leg])
		var ankle_target := tip_target + (ankle_w - tip_w)
		_solve(sk, ids, leg, xf, inv, hip_pose, knee_pose, foot_pose, ankle_target, tip_target)


## IK de dos huesos: coloca el tobillo en `ankle_target` (mundo) manteniendo la rodilla hacia donde
## la apunta la animación y la orientación animada del pie.
func _solve(sk: Skeleton3D, ids: PackedInt32Array, leg: int, xf: Transform3D, inv: Transform3D,
		hip_pose: Transform3D, knee_pose: Transform3D, foot_pose: Transform3D, ankle_target: Vector3,
		tip_target: Vector3) -> void:
	var hip := xf * hip_pose.origin
	var knee_anim := xf * knee_pose.origin
	var ankle_anim := xf * foot_pose.origin
	var l1 := _lengths[leg].x
	var l2 := _lengths[leg].y
	var reach := l1 + l2 - 0.002
	var foot_basis := xf.basis * foot_pose.basis
	if (ankle_target - hip).length() > reach:
		# La pierna no llega: el talón se levanta y el pie pivota sobre la punta anclada.
		ankle_target = hip + (ankle_target - hip).normalized() * reach
		var cur_dir := (foot_basis * Vector3(0, contact_offset, 0)).normalized()
		var new_dir := (tip_target - ankle_target).normalized()
		foot_basis = Basis(Quaternion(cur_dir, new_dir)) * foot_basis
	var to := ankle_target - hip
	var d := clampf(to.length(), 0.01, reach)
	var n := to.normalized()
	var pole := (knee_anim - hip) - n * (knee_anim - hip).dot(n)
	if pole.length() < 0.0001:
		pole = xf.basis.z * -1.0
	pole = pole.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var knee := hip + n * a + pole * h
	var ankle := hip + n * d

	# Muslo: girar de la dirección animada a la nueva.
	var q1 := Quaternion((knee_anim - hip).normalized(), (knee - hip).normalized())
	var thigh_basis := Basis(q1) * (xf.basis * hip_pose.basis)
	sk.set_bone_global_pose(ids[0], inv * Transform3D(thigh_basis, hip))
	# Espinilla: la dirección animada (ya girada con el muslo) hacia la nueva.
	var shin_dir_rotated := Basis(q1) * (ankle_anim - knee_anim).normalized()
	var q2 := Quaternion(shin_dir_rotated, (ankle - knee).normalized())
	var shin_basis := Basis(q2) * Basis(q1) * (xf.basis * knee_pose.basis)
	sk.set_bone_global_pose(ids[1], inv * Transform3D(shin_basis, knee))
	# Pie: misma orientación que en la animación, en el tobillo nuevo.
	sk.set_bone_global_pose(ids[2], inv * Transform3D(foot_basis, ankle))
