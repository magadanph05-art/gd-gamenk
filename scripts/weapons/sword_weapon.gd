extends Weapon
## Espada divina: ataca sola al enemigo más cercano. El caballero se gira hacia él y el golpe se
## anima solo en la parte superior del cuerpo, así que no frena al moverse. Encadena el combo
## 1 → 2 → 3 (con las animaciones de enlace) mientras siga habiendo enemigos cerca.

## Daño de cada golpe del combo respecto al daño del arma.
const COMBO_MULT := [1.0, 1.0, 1.75]
## Momento del impacto de cada golpe (el 2 y el 3 usan las animaciones de enlace).
const HIT_TIMES := [0.30, 0.3333, 0.3333]
## Distancia a la que busca enemigos (m), antes de la reliquia Tamaño.
const RANGE := 2.4
## Caja de impacto delante del caballero: ancho, alto, alcance (m).
const BOX := Vector3(2.2, 1.8, 2.0)
const KNOCKBACK := 6.0

var _combo := 0
var _since_swing := 99.0
var _hit_left := -1.0
var _hit_mult := 1.0


func _init() -> void:
	weapon_name = "Espada divina"
	description = "Ataca sola con la espada al enemigo más cercano"
	damage = 20.0
	cooldown = 0.55
	stats = ["damage", "cooldown", "area"]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_since_swing += delta
	if _hit_left >= 0.0:
		_hit_left -= delta
		if _hit_left < 0.0:
			_strike()


func fire() -> bool:
	if player.state != Player.State.MOVE:
		return false
	var targets := enemies_by_distance(RANGE * effective_area())
	if targets.is_empty():
		return false
	var target: Enemy = targets[0]
	player.face_toward(target.global_position - player.global_position, 0.6)
	var model: KnightVisual = player.model
	if not model.is_sword_drawn():
		model.draw_sword()  # el primer golpe llega en el siguiente ataque
		_combo = 0
		return true
	var continuing := _since_swing < effective_cooldown() + 0.4
	_combo = (_combo % 3) + 1 if continuing else 1
	model.play_attack_upper(_combo, _combo > 1)
	_hit_left = HIT_TIMES[_combo - 1]
	_hit_mult = COMBO_MULT[_combo - 1]
	_since_swing = 0.0
	return true


func _strike() -> void:
	var a := effective_area()
	var forward: Vector3 = -player.model.global_basis.z
	for e in player.combat.enemies_in_front(BOX * Vector3(a, 1.0, a)):
		arsenal.deal_damage(e, damage * _hit_mult, forward * KNOCKBACK)
