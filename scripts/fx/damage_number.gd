class_name DamageNumber
extends Label3D
## Número de daño flotante: sube, crece un instante y se desvanece. Los críticos son más grandes y
## amarillos. Como mucho MAX_ALIVE a la vez (con hordas grandes no se llena la pantalla).

const MAX_ALIVE := 45
const LIFETIME := 0.65

static var _alive := 0

var _age := 0.0
var _rise := Vector3.ZERO


## Crea un número en `pos` (mundo). Devuelve null si ya hay demasiados.
static func spawn(parent: Node, pos: Vector3, amount: float, crit: bool) -> DamageNumber:
	if _alive >= MAX_ALIVE or parent == null:
		return null
	var n := DamageNumber.new()
	n.text = str(int(round(amount)))
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.no_depth_test = true
	n.fixed_size = true
	n.pixel_size = 0.0019 if crit else 0.0013
	n.font_size = 56
	n.outline_size = 18
	n.render_priority = 10  # por encima de partículas y niebla
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.modulate = Color(1.0, 0.85, 0.2) if crit else Color(1, 1, 1)
	n.outline_modulate = Color(0.25, 0.02, 0.0) if crit else Color(0, 0, 0)
	parent.add_child(n)
	n.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	n._rise = Vector3(randf_range(-0.4, 0.4), 2.2, 0)
	return n


func _ready() -> void:
	_alive += 1
	add_to_group("damage_numbers")


func _exit_tree() -> void:
	_alive -= 1


func _process(delta: float) -> void:
	_age += delta
	global_position += _rise * delta
	_rise.y = maxf(_rise.y - 4.0 * delta, 0.3)
	var t := _age / LIFETIME
	scale = Vector3.ONE * (1.0 + 0.5 * maxf(0.0, 1.0 - t * 6.0))  # "pop" al aparecer
	modulate.a = clampf(1.5 - t * 1.5, 0.0, 1.0)
	outline_modulate.a = modulate.a
	if _age >= LIFETIME:
		queue_free()
