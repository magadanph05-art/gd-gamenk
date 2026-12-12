class_name PauseMenu
extends CanvasLayer
## Menú de pausa (Esc): para el juego y permite ajustar volumen de música y efectos, sensibilidad
## del ratón y calidad gráfica (se guardan en user://ajustes.cfg), abandonar la cruzada (se guardan
## las almas y se vuelve al santuario) o salir del juego.

const SETTINGS_PATH := "user://ajustes.cfg"
## Sensibilidad del ratón: 1 = la de por defecto del caballero.
const SENSITIVITY_RANGE := Vector2(0.3, 2.5)

const GOLD := Color(0.95, 0.78, 0.3)
const DIM_TEXT := Color(0.75, 0.72, 0.65)

var _music: HSlider
var _effects: HSlider
var _sensitivity: HSlider
var _quality: OptionButton
var _base_sensitivity := 0.002

@onready var _game: Game = owner.get_node("Game") if owner else null
@onready var _player: Player = owner.get_node("Player") if owner else null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	visible = false
	_build()
	if _player:
		_base_sensitivity = _player.mouse_sensitivity
		_player.mouse_sensitivity = _base_sensitivity * sensitivity()


func is_open() -> bool:
	return visible


## Abre el menú (solo en plena partida: no sobre la elección de mejoras ni al terminar).
func open() -> void:
	if visible or _game == null or _game.state != Game.State.PLAYING:
		return
	var sfx: Sfx = Sfx.instance()
	_music.set_value_no_signal(sfx.music_volume * 100.0)
	_effects.set_value_no_signal(sfx.effects_volume * 100.0)
	_sensitivity.set_value_no_signal(sensitivity() * 100.0)
	var gfx := owner.get_node_or_null("Graphics")
	if gfx:
		_quality.select(gfx.quality)
	visible = true
	get_tree().paused = true
	_player.set_mouse_captured(false)
	Sfx.play("ui_clic")


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	_player.set_mouse_captured(true)
	Sfx.play("ui_clic")


## Multiplicador de sensibilidad guardado (1 = normal).
static func sensitivity() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		return clampf(float(cfg.get_value("control", "sensibilidad", 1.0)), SENSITIVITY_RANGE.x, SENSITIVITY_RANGE.y)
	return 1.0


func set_sensitivity(mult: float) -> void:
	mult = clampf(mult, SENSITIVITY_RANGE.x, SENSITIVITY_RANGE.y)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("control", "sensibilidad", mult)
	cfg.save(SETTINGS_PATH)
	if _player:
		_player.mouse_sensitivity = _base_sensitivity * mult


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _abandon() -> void:
	visible = false
	_game.abandon()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.01, 0.03, 0.75)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.96)
	style.border_color = Color(0.75, 0.6, 0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size.x = 520
	panel.add_child(box)
	box.add_child(_label("Pausa", 44, GOLD))
	_music = _slider(box, "Música", func(v): Sfx.instance().set_music_volume(v / 100.0))
	_effects = _slider(box, "Efectos", func(v):
		Sfx.instance().set_effects_volume(v / 100.0)
		Sfx.play("gema"))
	_sensitivity = _slider(box, "Sensibilidad del ratón", func(v): set_sensitivity(v / 100.0),
		SENSITIVITY_RANGE.x * 100.0, SENSITIVITY_RANGE.y * 100.0)
	var row := HBoxContainer.new()
	row.add_child(_label("Calidad gráfica", 20, DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 240))
	_quality = OptionButton.new()
	_quality.name = "Quality"
	for n in GraphicsSettings.NAMES:
		_quality.add_item(n)
	_quality.add_theme_font_size_override("font_size", 18)
	_quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quality.item_selected.connect(func(i):
		var gfx := owner.get_node_or_null("Graphics")
		if gfx:
			gfx.set_quality(i))
	row.add_child(_quality)
	box.add_child(row)
	box.add_child(_button("Continuar (Esc)", close))
	box.add_child(_button("Abandonar y volver al santuario", _abandon))
	box.add_child(_button("Salir del juego", func(): get_tree().quit()))


func _slider(box: Container, title: String, on_change: Callable, lo := 0.0, hi := 100.0) -> HSlider:
	var row := HBoxContainer.new()
	row.add_child(_label(title, 20, DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 240))
	var s := HSlider.new()
	s.name = title
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	row.add_child(s)
	box.add_child(row)
	return s


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(on_press)
	return b


func _label(t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, width := 0) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.custom_minimum_size.x = width
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
