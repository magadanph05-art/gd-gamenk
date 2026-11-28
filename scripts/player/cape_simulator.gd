class_name CapeSimulator
extends SkeletonModifier3D
## Simula la capa como tela: tres cadenas de partículas (izquierda, centro, derecha) integradas con
## Verlet en espacio global y unidas entre sí por restricciones de distancia. Al correr, el aire
## empuja la capa hacia atrás y arriba y la hace ondear (ondas que crecen con la velocidad); quieto,
## solo se mece un poco. Se ejecuta después de las animaciones, empuja la tela fuera del cuerpo con
## esferas de colisión y orienta los huesos cape_* hacia las partículas.

## Cadenas de huesos de izquierda a derecha; la del centro es la que devuelve get_points().
@export var chains: Array[PackedStringArray] = [
	PackedStringArray(["cape_L1", "cape_L2", "cape_L3", "cape_L4"]),
	PackedStringArray(["cape_1", "cape_2", "cape_3", "cape_4"]),
	PackedStringArray(["cape_R1", "cape_R2", "cape_R3", "cape_R4"]),
]
## Cuánto vuelve la tela a su forma de reposo en cada paso (0–1). Bajo = más inercia.
@export var stiffness: float = 0.1
## Pérdida de velocidad por paso (0–1).
@export var damping: float = 0.06
@export var gravity: float = 9.8
@export var solver_iterations: int = 4
## Resistencia del aire: cuánto se levanta la capa hacia atrás por cada m/s de carrera.
@export var drag: float = 0.032
## Ondeo: amplitud (m, en la punta) a plena carrera y frecuencia (Hz).
@export var flutter_amplitude: float = 0.13
@export var flutter_frequency: float = 2.2
## Vaivén suave en reposo (fracción del ondeo a plena carrera).
@export var idle_sway: float = 0.12
## Velocidad (m/s) a la que el ondeo alcanza su máximo.
@export var full_speed: float = 7.0
## Esferas de colisión: hueso, radio y desplazamiento en espacio del modelo
## (+Y arriba, +Z hacia la espalda) respecto al origen del hueso.
@export var colliders: Array[Dictionary] = [
	{"bone": "chest", "radius": 0.2, "offset": Vector3(0, 0.05, -0.03)},
	{"bone": "spine", "radius": 0.17, "offset": Vector3(0, 0.0, -0.02)},
	{"bone": "hips", "radius": 0.2, "offset": Vector3(0, -0.02, -0.02)},
	{"bone": "thigh_L", "radius": 0.12, "offset": Vector3(0, -0.2, 0)},
	{"bone": "thigh_R", "radius": 0.12, "offset": Vector3(0, -0.2, 0)},
	{"bone": "shin_L", "radius": 0.1, "offset": Vector3(0, -0.2, 0)},
	{"bone": "shin_R", "radius": 0.1, "offset": Vector3(0, -0.2, 0)},
]

var _idx: Array[PackedInt32Array] = []
var _lengths: Array[PackedFloat32Array] = []
var _points: Array[PackedVector3Array] = []
var _prev: Array[PackedVector3Array] = []
var _spheres: Array = []
var _initialized := false
var _last_anchor := Vector3.INF
var _body_velocity := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS


## Posiciones globales de las puntas de cada hueso de la cadena central.
func get_points() -> PackedVector3Array:
	return _points[_points.size() / 2] if not _points.is_empty() else PackedVector3Array()


## Puntas de los huesos de cada cadena (izquierda, centro, derecha), en espacio global.
func get_chain_points() -> Array[PackedVector3Array]:
	return _points


## Esferas de colisión actuales en espacio global: [{center: Vector3, radius: float}, ...].
func get_collider_spheres() -> Array:
	return _spheres


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _idx.is_empty():
		_setup(sk)
	var xf := sk.global_transform
	var dt := maxf(get_physics_process_delta_time(), 0.0001)
	_time += dt
	var up := xf.basis.y.normalized()
	var back := xf.basis.z.normalized()
	var side := xf.basis.x.normalized()

	# Cadenas "de reposo" (sin simular) colgando del pecho animado.
	var rest_chains: Array = []
	var targets: Array[PackedVector3Array] = []
	for c in _idx.size():
		var t := sk.get_bone_global_pose(sk.get_bone_parent(_idx[c][0]))
		var rc: Array[Transform3D] = []
		var tg := PackedVector3Array()
		for i in _idx[c].size():
			t = t * sk.get_bone_rest(_idx[c][i])
			rc.append(xf * t)
			tg.append(xf * (t * Vector3(0, _lengths[c][i], 0)))
		rest_chains.append(rc)
		targets.append(tg)

	# Velocidad del cuerpo (suavizada) a partir del anclaje central.
	var anchor_c: Vector3 = rest_chains[rest_chains.size() / 2][0].origin
	if _last_anchor != Vector3.INF:
		var v := (anchor_c - _last_anchor) / dt
		if v.length() > 30.0:  # teletransporte: no es viento
			v = Vector3.ZERO
		_body_velocity = _body_velocity.lerp(v, 0.15)
	_last_anchor = anchor_c
	var forward_speed := maxf(0.0, -_body_velocity.dot(back))
	var horiz := _body_velocity - up * _body_velocity.dot(up)
	var speed01 := clampf(horiz.length() / full_speed, 0.0, 1.0)

	if not _initialized:
		for c in targets.size():
			_points.append(targets[c].duplicate())
			_prev.append(targets[c].duplicate())
		_initialized = true

	# Distancias de reposo entre cadenas vecinas (la tela no se estira ni se arruga de lado).
	var widths: Array[PackedFloat32Array] = []
	for c in targets.size() - 1:
		var wr := PackedFloat32Array()
		for i in targets[c].size():
			wr.append(targets[c][i].distance_to(targets[c + 1][i]))
		widths.append(wr)

	# Objetivos con viento: la tela se levanta hacia atrás y ondea, más cuanto más abajo.
	var flutter := flutter_amplitude * lerpf(idle_sway, 1.0, speed01)
	var lift := minf(forward_speed * drag, 0.26)
	var w := TAU * flutter_frequency * lerpf(0.45, 1.0, speed01)
	for c in targets.size():
		var n := targets[c].size()
		var lateral := float(c) - (targets.size() - 1) * 0.5  # -1, 0, 1
		for i in n:
			var k := float(i + 1) / n  # 0.25 … 1 hacia el borde inferior
			var phase := _time * w - k * 2.4 + lateral * 1.3
			var wave := sin(phase) + 0.35 * sin(phase * 1.9 + lateral * 2.0)
			var off := back * (lift * k + wave * flutter * k * 0.6) \
				+ up * (lift * k * k * 0.8 + wave * flutter * k) \
				+ side * (cos(phase * 0.7) * flutter * 0.25 * k * absf(lateral))
			targets[c][i] += off

	_update_spheres(sk, xf)

	var g := Vector3.DOWN * gravity * dt * dt
	for c in _points.size():
		for i in _points[c].size():
			var p := _points[c][i]
			var vel := (p - _prev[c][i]) * (1.0 - damping)
			_prev[c][i] = p
			p += vel + g
			p = p.lerp(targets[c][i], stiffness)
			_points[c][i] = p


	for _it in solver_iterations:
		for c in _points.size() - 1:
			for i in _points[c].size():
				var a := _points[c][i]
				var b := _points[c + 1][i]
				var d := b - a
				var len := d.length()
				if len > 0.0001:
					var corr := d * (0.5 * 0.6 * (len - widths[c][i]) / len)
					_points[c][i] = a + corr
					_points[c + 1][i] = b - corr
		for c in _points.size():
			var anchor: Vector3 = rest_chains[c][0].origin
			for i in _points[c].size():
				var head := anchor if i == 0 else _points[c][i - 1]
				var seg := _points[c][i] - head
				var p := head + (seg.normalized() if seg.length() > 0.0001 else Vector3.DOWN) * _lengths[c][i]
				for s in _spheres:
					var ds: Vector3 = p - s.center
					if ds.length() < s.radius:
						p = s.center + (ds.normalized() if ds.length() > 0.0001 else back) * s.radius
				_points[c][i] = p

	# Orientar los huesos hacia las partículas.
	var inv := xf.affine_inverse()
	for c in _idx.size():
		var anchor: Vector3 = rest_chains[c][0].origin
		for i in _idx[c].size():
			var head := anchor if i == 0 else _points[c][i - 1]
			var rest_basis: Basis = rest_chains[c][i].basis.orthonormalized()
			var dir := (_points[c][i] - head).normalized()
			var basis := Basis(Quaternion(rest_basis.y.normalized(), dir)) * rest_basis
			sk.set_bone_global_pose(_idx[c][i], inv * Transform3D(basis, head))


func _setup(sk: Skeleton3D) -> void:
	for chain in chains:
		var idx := PackedInt32Array()
		for b in chain:
			var i := sk.find_bone(b)
			assert(i != -1, "CapeSimulator: no existe el hueso " + b)
			idx.append(i)
		var lengths := PackedFloat32Array()
		for k in idx.size():
			if k + 1 < idx.size():
				lengths.append(sk.get_bone_rest(idx[k + 1]).origin.length())
			else:
				lengths.append(lengths[k - 1] if k > 0 else 0.2)
		_idx.append(idx)
		_lengths.append(lengths)


func _update_spheres(sk: Skeleton3D, xf: Transform3D) -> void:
	_spheres.clear()
	for c in colliders:
		var bi := sk.find_bone(c.bone)
		if bi == -1:
			continue
		var pose := sk.get_bone_global_pose(bi)
		var rest := sk.get_bone_global_rest(bi)
		# El desplazamiento se define en espacio del modelo en reposo y gira con el hueso.
		var rot := pose.basis.orthonormalized() * rest.basis.orthonormalized().inverse()
		var center := xf * (pose.origin + rot * (c.offset as Vector3))
		_spheres.append({"center": center, "radius": float(c.radius)})
