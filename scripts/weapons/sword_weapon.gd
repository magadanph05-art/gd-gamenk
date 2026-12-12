extends Weapon
## Espada divina: tajo de luz de largo alcance hacia donde mira el caballero (sin girarlo ni apuntar
## solo: así el cuerpo sigue a la carrera y los pies no patinan). Ataca siempre, cada `cooldown`,
## haya o no enemigos delante. La espada va siempre en la mano y no hay animación de ataque: solo
## aparece el tajo (media luna dorada), que daña a todos los enemigos del arco. Encadena el combo
## 1 → 2 → 3 (tajos alternos; el tercero, más grande y fuerte) mientras siga habiendo enemigos.

## Daño de cada golpe del combo respecto al daño del arma.
const COMBO_MULT := [1.0, 1.0, 1.75]
## Alcance del tajo (m), antes de la reliquia Tamaño; el golpe final llega un poco más lejos.
const RANGE := 4.5
const FINISHER_RANGE := 1.15
## Apertura del arco del tajo (grados).
const ARC_DEGREES := 150.0
## Enemigos pegados al caballero reciben el golpe aunque queden fuera del arco.
const CLOSE_RADIUS := 1.0
## Altura del tajo sobre los pies (m).
const SLASH_HEIGHT := 1.0
const KNOCKBACK := 6.0

const SLASH_SCRIPT := preload("res://scripts/weapons/sword_slash.gd")

var _combo := 0
var _since_swing := 99.0


func _init() -> void:
	weapon_name = "Espada divina"
	description = "Tajos de luz de largo alcance contra el enemigo más cercano"
	damage = 20.0
	cooldown = 0.8
	# La velocidad de ataque no va al azar: es una mejora propia que siempre puede salir.
	stats = ["damage", "area"]


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_since_swing += delta


func fire() -> bool:
	if player.state != Player.State.MOVE:
		return false
	var dir: Vector3 = player.facing()  # ataca siempre, a su ritmo, hacia donde mira
	var continuing := _since_swing < effective_cooldown() + 0.4
	_combo = (_combo % 3) + 1 if continuing else 1
	_since_swing = 0.0
	var finisher := _combo == 3
	var reach := RANGE * effective_area() * (FINISHER_RANGE if finisher else 1.0)
	_spawn_slash(dir, reach, finisher)
	Sfx.play("remate" if finisher else "tajo", player.global_position)
	var hits := enemies_in_slash(dir, reach)
	for e in hits:
		arsenal.deal_damage(e, damage * COMBO_MULT[_combo - 1], dir * KNOCKBACK)
	if finisher and not hits.is_empty():
		player.add_trauma(0.15)  # el remate del combo se nota
	return true


## Enemigos vivos dentro del arco del tajo hacia `dir`, hasta `reach` metros.
func enemies_in_slash(dir: Vector3, reach: float) -> Array:
	var half := deg_to_rad(ARC_DEGREES) * 0.5
	var out := []
	for e in enemies_by_distance(reach):
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0.0
		if to.length() <= CLOSE_RADIUS or dir.angle_to(to) <= half:
			out.append(e)
	return out


func _spawn_slash(dir: Vector3, reach: float, finisher: bool) -> void:
	var slash: SwordSlash = SLASH_SCRIPT.new()
	player.get_parent().add_child(slash)
	slash.setup(player.global_position + Vector3.UP * SLASH_HEIGHT, dir, reach, ARC_DEGREES, _combo == 2, finisher)
