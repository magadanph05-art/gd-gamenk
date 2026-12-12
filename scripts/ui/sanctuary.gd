class_name Sanctuary
extends CanvasLayer
## Santuario de inicio: antes de cada partida se gastan las almas guardadas en bendiciones
## permanentes (ver MetaProgress) y se empieza la cruzada (botón o Intro).

signal started

## Las pruebas lo desactivan para que la partida empiece directamente.
static var skip := false

const GOLD := Color(0.95, 0.78, 0.3)
const DIM_TEXT := Color(0.75, 0.72, 0.65)

var meta: MetaProgress
var _souls_label: Label
var _rows: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	if _rows == null:
		visible = false
		_build()


## Interfaz (se crea al abrir si la partida lo abre antes de que este nodo esté listo).
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.04, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.95)
	style.border_color = Color(0.75, 0.6, 0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(_label("Santuario de la Luz", 44, GOLD))
	box.add_child(_label("Ofrece las almas redimidas a cambio de bendiciones permanentes", 18, DIM_TEXT))
	_souls_label = _label("", 26, Color(0.7, 0.85, 1.0))
	box.add_child(_souls_label)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	box.add_child(_rows)
	var start := Button.new()
	start.name = "Start"
	start.text = "Comenzar la cruzada (Intro)"
	start.add_theme_font_size_override("font_size", 26)
	start.pressed.connect(start_run)
	box.add_child(start)
	var help := _label("Movimiento: WASD · Salto: Espacio (doble salto; mantén para planear) · Acometida: Ctrl o Mayús", 15, DIM_TEXT)
	box.add_child(help)


func open(m: MetaProgress) -> void:
	if _rows == null:
		_build()
	meta = m
	_refresh()
	visible = true


func start_run() -> void:
	if not visible:
		return
	visible = false
	Sfx.play("ui_elegir")
	started.emit()


## Compra un nivel de la bendición `id` (botón de su fila). Devuelve si se pudo.
func buy(id: String) -> bool:
	var ok := meta.buy(id)
	Sfx.play("ui_elegir" if ok else "ui_clic")
	_refresh()
	return ok


func _refresh() -> void:
	_souls_label.text = "Almas redimidas: %d" % meta.souls
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for id in MetaProgress.ORDER:
		_rows.add_child(_row(id))


func _row(id: String) -> Control:
	var u: Dictionary = MetaProgress.UPGRADES[id]
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", 16)
	var text := VBoxContainer.new()
	text.custom_minimum_size.x = 520
	text.add_child(_label("%s   %d/%d" % [u.name, meta.level(id), u.max], 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	text.add_child(_label(u.desc, 16, DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	row.add_child(text)
	var b := Button.new()
	b.name = "Buy"
	b.custom_minimum_size = Vector2(190, 44)
	b.add_theme_font_size_override("font_size", 18)
	if meta.is_maxed(id):
		b.text = "Completa"
		b.disabled = true
	else:
		b.text = "Mejorar (%d almas)" % meta.cost(id)
		b.disabled = not meta.can_buy(id)
	b.pressed.connect(buy.bind(id))
	row.add_child(b)
	return row


func _label(t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		start_run()
