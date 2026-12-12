extends CanvasLayer
## HUD: vida, experiencia y nivel, oleada, enemigos restantes y avisos.

const GOLD := Color(0.95, 0.78, 0.3)

var _health_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _wave_label: Label
var _enemies_label: Label
var _souls_label: Label
var _message: Label
var _arsenal_label: Label
var _dash_bar: ProgressBar
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_name: Label
var _boss: Enemy
var _message_tween: Tween
var _flash: ColorRect
var _shown_level := 0

@onready var _game: Game = owner.get_node("Game")
@onready var _player: Player = owner.get_node("Player")


func _ready() -> void:
	_build()
	var health: Health = _player.combat.health
	health.changed.connect(func(c, m): _set_bar(_health_bar, c, m))
	_set_bar(_health_bar, health.current if health.current > 0 else health.max_health, health.max_health)
	_game.xp_changed.connect(_on_xp_changed)
	_on_xp_changed(_game.xp, _game.xp_to_next(_game.level), _game.level)
	_game.waves.wave_started.connect(_on_wave_started)
	_game.waves.wave_cleared.connect(func(n): show_message("¡Oleada %d superada!" % n))
	_wave_label.text = "Oleada 0/%d" % WaveManager.WAVES.size()
	_game.souls_changed.connect(func(s): _souls_label.text = "Almas: %d" % s)
	_game.notice.connect(func(t): show_message(t))
	_game.waves.boss_spawned.connect(show_boss)


func _process(_delta: float) -> void:
	_enemies_label.text = "Enemigos: %d" % _game.waves.remaining_in_wave()
	_arsenal_label.text = arsenal_text()
	_dash_bar.value = dash_ready_ratio() * _dash_bar.max_value


## 1 = acometida lista; 0 = recién usada.
func dash_ready_ratio() -> float:
	var full := _player.dash_cooldown * _player.roll_cooldown_multiplier
	return 1.0 - clampf(_player.dash_cooldown_left() / maxf(full, 0.001), 0.0, 1.0)


## Armas y reliquias actuales (esquina inferior izquierda).
func arsenal_text() -> String:
	var arsenal: Arsenal = _player.get_node("Arsenal")
	var lines := ["ARMAS"]
	for id in arsenal.weapon_ids():
		lines.append("  " + arsenal.weapon(id).weapon_name)
	if not arsenal.relic_ids().is_empty():
		lines.append("RELIQUIAS")
		for id in arsenal.relic_ids():
			lines.append("  %s" % Relics.info(id).name)
	return "\n".join(lines)


## Barra de vida del jefe (abajo, en el centro) hasta que muere.
func show_boss(e: Enemy) -> void:
	_boss = e
	_boss_name.text = e.stats.display_name
	var hp: Health = e.health
	_set_bar(_boss_bar, hp.current, hp.max_health)
	hp.changed.connect(func(c, m): _set_bar(_boss_bar, c, m))
	e.died.connect(func(_e): _boss_box.visible = false)
	_boss_box.visible = true


func boss_bar_visible() -> bool:
	return _boss_box.visible


func boss_ratio() -> float:
	return _boss_bar.value / _boss_bar.max_value


func souls_text() -> String:
	return _souls_label.text


func wave_text() -> String:
	return _wave_label.text


func health_ratio() -> float:
	return _health_bar.value / _health_bar.max_value


func xp_ratio() -> float:
	return _xp_bar.value / _xp_bar.max_value


func show_message(text: String, seconds: float = 2.0) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func _on_wave_started(n: int) -> void:
	_wave_label.text = "Oleada %d/%d" % [n, WaveManager.WAVES.size()]
	Sfx.play("jefe_aparece" if WaveManager.WAVES[n - 1].has("jefe") else "oleada")
	if WaveManager.WAVES[n - 1].has("jefe"):
		show_message("¡Oleada final! El Señor de las Sombras se acerca", 3.0)
	else:
		show_message("Oleada %d" % n)


func _on_xp_changed(xp: int, needed: int, level: int) -> void:
	_set_bar(_xp_bar, xp, needed)
	if level > _shown_level and _shown_level > 0:
		_flash_level_up()
	_shown_level = level
	_level_label.text = "Nivel %d" % level


## Destello dorado en toda la pantalla al subir de nivel.
func _flash_level_up() -> void:
	_flash.color.a = 0.45
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_flash, "color:a", 0.0, 0.45)


func flash_alpha() -> float:
	return _flash.color.a


func _set_bar(bar: ProgressBar, value: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = value


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1.0, 0.85, 0.4, 0.0)
	root.add_child(_flash)

	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	box.custom_minimum_size = Vector2(340, 0)
	root.add_child(box)
	_health_bar = _bar(Color(0.8, 0.15, 0.15), 22)
	box.add_child(_label("Vida", 16))
	box.add_child(_health_bar)
	var row := HBoxContainer.new()
	_level_label = _label("Nivel 1", 16, GOLD)
	row.add_child(_level_label)
	box.add_child(row)
	_xp_bar = _bar(GOLD, 12)
	box.add_child(_xp_bar)
	box.add_child(_label("Acometida", 14, Color(0.8, 0.85, 1.0)))
	_dash_bar = _bar(Color(0.75, 0.85, 1.0), 6)
	_dash_bar.custom_minimum_size.x = 120
	_dash_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_dash_bar)

	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-260, 20)
	right.custom_minimum_size = Vector2(240, 0)
	root.add_child(right)
	_wave_label = _label("Oleada 0/10", 28, GOLD)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_wave_label)
	_enemies_label = _label("Enemigos: 0", 18)
	_enemies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_enemies_label)
	_souls_label = _label("Almas: 0", 22, Color(1.0, 0.95, 0.8))
	_souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_souls_label)

	_arsenal_label = _label("", 16)
	_arsenal_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_arsenal_label.position = Vector2(24, -260)
	_arsenal_label.custom_minimum_size = Vector2(300, 240)
	_arsenal_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	root.add_child(_arsenal_label)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.position = Vector2(-330, -90)
	_boss_box.custom_minimum_size = Vector2(660, 0)
	_boss_box.visible = false
	root.add_child(_boss_box)
	_boss_name = _label("", 24, Color(1.0, 0.55, 0.2))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_name)
	_boss_bar = _bar(Color(0.55, 0.08, 0.12), 18)
	_boss_box.add_child(_boss_bar)

	_message = _label("", 40, GOLD)
	_message.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.position = Vector2(-500, 120)
	_message.custom_minimum_size = Vector2(1000, 0)
	_message.modulate.a = 0.0
	root.add_child(_message)


static func _label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


static func _bar(color: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b
