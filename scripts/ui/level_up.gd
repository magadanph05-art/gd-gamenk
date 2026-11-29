extends CanvasLayer
## Elección de mejora al subir de nivel: 3 cartas, ratón o teclas 1/2/3.

signal chosen(id: String)

var options: Array = []
## Tiempo tras abrirse durante el que se ignoran clics y teclas (evita elegir sin leer).
var input_lock: float = 0.4
var _open_time: float = 0.0
var _cards: HBoxContainer
var _title: Label

const LEVEL_UP_TITLE := "¡Subes de nivel! Elige una bendición"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	_title = Label.new()
	_title.text = LEVEL_UP_TITLE
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 36)
	_title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.3))
	box.add_child(_title)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 24)
	box.add_child(_cards)


## `new_options`: opciones del Arsenal ({kind, id, rarity, text, ...}).
func open(new_options: Array, title: String = LEVEL_UP_TITLE) -> void:
	options = new_options
	_title.text = title
	_open_time = 0.0
	for c in _cards.get_children():
		c.queue_free()
	for i in options.size():
		_cards.add_child(_card(i, options[i]))
	visible = true


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible:
		_open_time += delta


func choose(index: int) -> void:
	if not visible or index < 0 or index >= options.size() or _open_time < input_lock:
		return
	chosen.emit(options[index])


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var keys := [KEY_1, KEY_2, KEY_3]
	var idx := keys.find(event.physical_keycode)
	if idx != -1:
		get_viewport().set_input_as_handled()
		choose(idx)


func _card(index: int, option: Dictionary) -> Button:
	var rarity: int = option.rarity
	var color: Color = Rarity.COLORS[rarity]
	var kind: String = {"new_weapon": "Arma nueva", "weapon_up": "Mejora de arma",
		"new_relic": "Reliquia nueva", "relic_up": "Mejora de reliquia"}[option.kind]
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 230)
	b.focus_mode = Control.FOCUS_NONE
	b.text = "[%d]  %s · %s\n\n%s" % [index + 1, Rarity.NAMES[rarity], kind, option.text]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.08, 0.95)
	style.border_color = color
	style.set_border_width_all(4 + rarity)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	b.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = color.darkened(0.6)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(choose.bind(index))
	return b
