class_name GraphicsSettings
extends Node
## Calidad gráfica: Baja, Media o Alta (F2 la cambia y se guarda en user://ajustes.cfg) y contador
## de FPS (F3). Alta activa todo (iluminación global, niebla volumétrica, sombras 8K); Media quita la
## iluminación global; Baja quita además la niebla volumétrica, la oclusión, el MSAA y las sombras de
## los braseros.

enum { LOW, MEDIUM, HIGH }
const NAMES := ["Baja", "Media", "Alta"]
const SETTINGS_PATH := "user://ajustes.cfg"

var quality := HIGH

var _fps_label: Label
var _fps_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fps_layer = CanvasLayer.new()
	_fps_layer.layer = 20
	add_child(_fps_layer)
	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 4)
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	_fps_label.visible = false
	_fps_layer.add_child(_fps_label)
	var cfg := ConfigFile.new()
	var level := HIGH
	if cfg.load(SETTINGS_PATH) == OK:
		level = int(cfg.get_value("graficos", "calidad", HIGH))
	set_quality.call_deferred(level, false)


func _process(_delta: float) -> void:
	if _fps_label.visible:
		_fps_label.text = "%d FPS · Calidad %s (F2)" % [Engine.get_frames_per_second(), NAMES[quality]]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F2:
		set_quality((quality + 1) % 3)
		var hud := owner.get_node_or_null("HUD") if owner else null
		if hud:
			hud.show_message("Calidad gráfica: %s" % NAMES[quality])
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_F3:
		_fps_label.visible = not _fps_label.visible
		get_viewport().set_input_as_handled()


func fps_visible() -> bool:
	return _fps_label.visible


func set_quality(level: int, save: bool = true) -> void:
	quality = clampi(level, LOW, HIGH)
	var world := owner.get_node_or_null("WorldEnvironment") as WorldEnvironment if owner else null
	if world and world.environment:
		var env := world.environment
		env.sdfgi_enabled = quality == HIGH
		env.ssil_enabled = quality == HIGH
		env.ssao_enabled = quality >= MEDIUM
		env.volumetric_fog_enabled = quality >= MEDIUM
		env.fog_density = 0.004 if quality >= MEDIUM else 0.009  # sin niebla volumétrica, algo más de niebla normal
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	vp.positional_shadow_atlas_size = [2048, 4096, 8192][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][quality], true)
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 128][quality], [48, 64, 96][quality])
	for l in get_tree().get_nodes_in_group("fire_lights"):
		l.shadow_enabled = quality >= MEDIUM
	if save:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("graficos", "calidad", quality)
		cfg.save(SETTINGS_PATH)
