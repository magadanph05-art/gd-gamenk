class_name GraphicsSettings
extends Node
## Calidad gráfica: Baja, Media o Alta (F2 la cambia y se guarda en user://ajustes.cfg) y contador
## de FPS (F3). Alta: luz rebotada en pantalla (SSIL), niebla volumétrica, FSR 2 al 77 %, sombras 4K
## y de los braseros cercanos (objetivo ≥ 120 FPS en una RTX 3060). Ultra: además iluminación global
## completa (SDFGI), que cuesta mucho al moverse la cámara. Media: sin iluminación global ni sombras de
## braseros, FXAA. Baja: además sin niebla volumétrica ni oclusión ni antialiasing.

enum { LOW, MEDIUM, HIGH, ULTRA }
const NAMES := ["Baja", "Media", "Alta", "Ultra"]
const SETTINGS_PATH := "user://ajustes.cfg"

var quality := HIGH
## Solo los braseros a menos de esta distancia de la cámara proyectan sombra (en Alta).
const FIRE_SHADOW_DISTANCE := 18.0
var _fire_check := 0.0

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


func _process(delta: float) -> void:
	_fire_check -= delta
	if _fire_check <= 0.0:
		_fire_check = 0.5
		_update_fire_shadows()
	if _fps_label.visible:
		_fps_label.text = "%d FPS · Calidad %s (F2)" % [Engine.get_frames_per_second(), NAMES[quality]]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F2:
		set_quality((quality + 1) % 4)
		var hud := owner.get_node_or_null("HUD") if owner else null
		if hud:
			hud.show_message("Calidad gráfica: %s" % NAMES[quality])
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_F3:
		_fps_label.visible = not _fps_label.visible
		get_viewport().set_input_as_handled()


## Sombras solo para los braseros cercanos a la cámara (en Alta): con 8 a la vez cuestan mucho.
func _update_fire_shadows() -> void:
	var cam := get_viewport().get_camera_3d()
	for l in get_tree().get_nodes_in_group("fire_lights"):
		var near := cam != null and cam.global_position.distance_to(l.global_position) < FIRE_SHADOW_DISTANCE
		l.shadow_enabled = quality >= HIGH and near


func fps_visible() -> bool:
	return _fps_label.visible


func set_quality(level: int, save: bool = true) -> void:
	quality = clampi(level, LOW, ULTRA)
	var world := owner.get_node_or_null("WorldEnvironment") as WorldEnvironment if owner else null
	if world and world.environment:
		var env := world.environment
		# Ultra: iluminación global completa (SDFGI), cara al moverse la cámara. Alta: luz rebotada en
		# pantalla (SSIL a media resolución), que no depende del movimiento.
		env.sdfgi_enabled = quality == ULTRA
		env.ssil_enabled = quality == HIGH
		env.ssao_enabled = quality >= MEDIUM
		env.volumetric_fog_enabled = quality >= MEDIUM
		env.fog_density = 0.004 if quality >= MEDIUM else 0.009  # sin niebla volumétrica, algo más de niebla normal
	var vp := get_viewport()
	# MSAA cuesta mucho con los efectos de pantalla: antialiasing temporal o FXAA en su lugar
	vp.msaa_3d = Viewport.MSAA_DISABLED
	# Alta: FSR 2 (dibuja al 77 % y reconstruye la imagen; incluye su propio antialiasing temporal)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if quality >= HIGH else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.77 if quality >= HIGH else 1.0
	vp.use_taa = false
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == MEDIUM else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 4096][quality], true)
	RenderingServer.environment_set_volumetric_fog_volume_size([64, 64, 96, 128][quality], [48, 48, 64, 96][quality])
	# Sombra de la luna: cada cascada vuelve a dibujar todo lo que proyecta sombra (era lo que más
	# pesaba). Alta: 2 cascadas hasta 45 m; Media y Baja: 1 hasta 30 m.
	var sun := owner.get_node_or_null("Sun") as DirectionalLight3D if owner else null
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality >= HIGH else DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 45.0 if quality >= HIGH else 30.0
	_update_fire_shadows()
	if save:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("graficos", "calidad", quality)
		cfg.save(SETTINGS_PATH)
