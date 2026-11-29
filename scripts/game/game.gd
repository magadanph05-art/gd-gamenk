class_name Game
extends Node
## Partida: experiencia, almas redimidas, niveles, elección de mejoras, victoria y derrota.
## Los enemigos sueltan gemas de experiencia y almas que hay que recoger (con el imán).

signal xp_changed(xp: int, needed: int, level: int)
signal souls_changed(souls: int)

const PICKUP_SCRIPT := preload("res://scripts/game/pickup.gd")

enum State { PLAYING, LEVEL_UP, VICTORY, DEFEAT }

var state: State = State.PLAYING
var xp: int = 0
var level: int = 1
## Almas redimidas recogidas (moneda; se gastarán en los cofres).
var souls: int = 0
var _pending_level_ups: int = 0
var _rng := RandomNumberGenerator.new()

@onready var waves: WaveManager = $WaveManager
@onready var player: Player = owner.get_node("Player")
@onready var level_up_ui = owner.get_node("LevelUp")
@onready var end_screen = owner.get_node("EndScreen")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	waves.process_mode = Node.PROCESS_MODE_PAUSABLE
	waves.enemy_killed.connect(_drop_rewards)
	waves.wave_cleared.connect(func(_n): attract_all_pickups())
	waves.all_waves_cleared.connect(_on_victory)
	player.combat.died.connect(_on_defeat)
	level_up_ui.chosen.connect(_on_upgrade_chosen)
	end_screen.restart_requested.connect(restart)


func xp_to_next(for_level: int) -> int:
	return 40 + 20 * (for_level - 1)


func add_xp(amount: int) -> void:
	if state == State.VICTORY or state == State.DEFEAT:
		return
	xp += amount
	while xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		_pending_level_ups += 1
	xp_changed.emit(xp, xp_to_next(level), level)
	_try_open_level_up()


func add_souls(amount: int) -> void:
	souls += amount
	souls_changed.emit(souls)


## Deja en el suelo una gema ("xp") o un alma ("alma") con su valor.
func spawn_pickup(kind: String, value: int, at: Vector3) -> Pickup:
	var p: Pickup = PICKUP_SCRIPT.new()
	p.kind = kind
	p.value = value
	p.player = player
	p.collected.connect(_on_pickup_collected)
	owner.add_child(p)
	p.global_position = Vector3(at.x, 0.0, at.z)
	return p


## Todo lo que queda en el suelo vuela hacia el caballero.
func attract_all_pickups() -> void:
	for p in get_tree().get_nodes_in_group("pickups"):
		p.attracted = true


func _drop_rewards(e: Enemy) -> void:
	var at := e.global_position
	spawn_pickup("xp", e.stats.xp, at)
	var chance: float = e.stats.soul_chance * (1.0 + player.arsenal.luck())
	if e.stats.souls > 0 and _rng.randf() < chance:
		spawn_pickup("alma", e.stats.souls, at + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5)))


func _on_pickup_collected(p: Pickup) -> void:
	if p.kind == "alma":
		add_souls(p.value)
	else:
		add_xp(p.value)


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _try_open_level_up() -> void:
	if state != State.PLAYING or _pending_level_ups <= 0:
		return
	var options: Array = player.arsenal.roll_options(_rng, 3)
	if options.is_empty():
		_pending_level_ups = 0
		return
	state = State.LEVEL_UP
	get_tree().paused = true
	player.set_mouse_captured(false)
	level_up_ui.open(options)


func _on_upgrade_chosen(option: Dictionary) -> void:
	if state != State.LEVEL_UP:
		return
	player.arsenal.apply_option(option)
	_pending_level_ups -= 1
	state = State.PLAYING
	if _pending_level_ups > 0:
		_try_open_level_up()
	if state == State.PLAYING:
		level_up_ui.close()
		get_tree().paused = false
		player.set_mouse_captured(true)


func _on_victory() -> void:
	_finish(State.VICTORY)


func _on_defeat() -> void:
	_finish(State.DEFEAT)


func _finish(result: State) -> void:
	if state == State.VICTORY or state == State.DEFEAT:
		return
	state = result
	level_up_ui.close()
	get_tree().paused = true
	player.set_mouse_captured(false)
	end_screen.show_result(result == State.VICTORY, waves.current_wave, level)
