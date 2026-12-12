class_name Game
extends Node
## Partida: experiencia, almas redimidas, niveles, elección de mejoras, victoria y derrota.
## Los enemigos sueltan gemas de experiencia y almas que hay que recoger (con el imán).

signal xp_changed(xp: int, needed: int, level: int)
signal souls_changed(souls: int)
## Aviso para el jugador (lo muestra el HUD).
signal notice(text: String)

const PICKUP_SCRIPT := preload("res://scripts/game/pickup.gd")

enum State { PLAYING, LEVEL_UP, CHEST, VICTORY, DEFEAT, SANCTUARY }

const CHEST_SCRIPT := preload("res://scripts/game/chest.gd")
const SHRINE_SCRIPT := preload("res://scripts/game/shrine.gd")
## Coste del primer cofre y lo que sube con cada uno abierto (almas).
const CHEST_BASE_COST := 5
const CHEST_COST_STEP := 5
## Suerte extra de las mejoras de los cofres.
const CHEST_LUCK := 0.5

var state: State = State.PLAYING
var xp: int = 0
var level: int = 1
## Almas redimidas recogidas (moneda; se gastarán en los cofres).
var souls: int = 0
var chests_opened: int = 0
var _pending_level_ups: int = 0
var _rng := RandomNumberGenerator.new()
## Progreso entre partidas (almas guardadas y bendiciones del santuario).
var meta: MetaProgress
## Almas guardadas al terminar esta partida.
var souls_banked: int = 0

@onready var waves: WaveManager = $WaveManager
@onready var player: Player = owner.get_node("Player")
@onready var level_up_ui = owner.get_node("LevelUp")
@onready var end_screen = owner.get_node("EndScreen")
@onready var sanctuary: Sanctuary = owner.get_node_or_null("Sanctuary")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	waves.process_mode = Node.PROCESS_MODE_PAUSABLE
	waves.enemy_killed.connect(_drop_rewards)
	waves.wave_cleared.connect(func(_n): attract_all_pickups())
	waves.all_waves_cleared.connect(_on_victory)
	player.combat.died.connect(_on_defeat)
	level_up_ui.chosen.connect(_on_upgrade_chosen)
	end_screen.restart_requested.connect(restart)
	_place_chests_and_shrines()
	meta = MetaProgress.load_saved()
	if sanctuary and not Sanctuary.skip:
		state = State.SANCTUARY
		get_tree().paused = true
		player.set_mouse_captured(false)
		sanctuary.started.connect(_on_sanctuary_started, CONNECT_ONE_SHOT)
		sanctuary.open(meta)
	else:
		meta.apply_to(player, _rng)


func _on_sanctuary_started() -> void:
	meta.apply_to(player, _rng)
	state = State.PLAYING
	get_tree().paused = false
	player.set_mouse_captured(true)


func xp_to_next(for_level: int) -> int:
	# 70, 120, 170…: con las hordas grandes, unos 6 niveles en las 3 primeras oleadas y ~18 al final
	return 70 + 50 * (for_level - 1)


func add_xp(amount: int) -> void:
	if state == State.VICTORY or state == State.DEFEAT:
		return
	xp += amount
	while xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		_pending_level_ups += 1
		Burst.level_up(owner, player.global_position)
		Sfx.play("subir_nivel")
	xp_changed.emit(xp, xp_to_next(level), level)
	_try_open_level_up()


func chest_cost() -> int:
	return CHEST_BASE_COST + CHEST_COST_STEP * chests_opened


## Intenta abrir un cofre: paga las almas y deja elegir 1 de 3 mejoras.
func try_open_chest(chest: Chest) -> bool:
	if state != State.PLAYING or chest.opened:
		return false
	var cost := chest_cost()
	if souls < cost:
		notice.emit("Necesitas %d almas para abrir el cofre" % cost)
		return false
	var options: Array = player.arsenal.roll_options(_rng, 3, CHEST_LUCK)
	if options.is_empty():
		return false
	add_souls(-cost)
	chests_opened += 1
	chest.open()
	state = State.CHEST
	get_tree().paused = true
	player.set_mouse_captured(false)
	level_up_ui.open(options, "Cofre sagrado: elige una bendición")
	return true


func _place_chests_and_shrines() -> void:
	var arena := owner.get_node_or_null("Arena")
	if arena == null:
		return
	for pt in arena.chest_points:
		var c: Chest = CHEST_SCRIPT.new()
		c.game = self
		c.player = player
		c.open_requested.connect(try_open_chest)
		arena.add_child(c)
		c.global_position = pt
		c.look_at(Vector3(0, pt.y, 0), Vector3.UP)  # la cerradura mira al centro
		c.rotate_y(PI)
	for pt in arena.shrine_points:
		var s: Shrine = SHRINE_SCRIPT.new()
		s.player = player
		s.blessed.connect(func(_s):
			notice.emit("Santuario: vida restaurada")
			Sfx.play("santuario"))
		arena.add_child(s)
		s.global_position = pt
		waves.wave_started.connect(func(_n): s.recharge())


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
	Sfx.play("alma" if p.kind == "alma" else "gema")
	if p.kind == "alma":
		add_souls(p.value)
	else:
		add_xp(p.value)


## Abandona la cruzada desde el menú de pausa: se guardan las almas (como al caer) y se vuelve
## al santuario.
func abandon() -> void:
	if state == State.VICTORY or state == State.DEFEAT:
		return
	state = State.DEFEAT
	souls_banked = meta.bank_run(souls, waves.current_wave, false)
	restart()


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
	if state != State.LEVEL_UP and state != State.CHEST:
		return
	player.arsenal.apply_option(option)
	Sfx.play("ui_elegir")
	if state == State.LEVEL_UP:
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
	souls_banked = meta.bank_run(souls, waves.current_wave, result == State.VICTORY)
	end_screen.show_result(result == State.VICTORY, waves.current_wave, level, souls_banked, meta.souls)
