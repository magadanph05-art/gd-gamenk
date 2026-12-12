class_name Sfx
extends Node
## Efectos de sonido: Sfx.play("golpe", posición). El nodo se crea solo la primera vez que se usa
## (bajo la raíz del árbol), así funciona igual en el juego, en las pruebas y en las capturas.
## Sonidos en assets/audio/sfx/ (los genera tools/audio/generate_sfx.py). Grupo de voces reutilizadas
## con un máximo por sonido y un intervalo mínimo entre repeticiones (con 80 demonios a la vez los
## golpes no saturan), ligera variación de tono y atenuación con la distancia a la cámara.
## Crea los buses "Musica" y "Efectos" y aplica los volúmenes guardados en user://ajustes.cfg.

const DIR := "res://assets/audio/sfx/"
const VOICES := 32
const SETTINGS_PATH := "user://ajustes.cfg"
## Más allá de esta distancia a la cámara no se oye (m).
const MAX_DISTANCE := 45.0
## sonido: [volumen dB, voces a la vez, segundos mínimos entre dos, variación de tono]
const SOUNDS := {
	"tajo": [-9.0, 3, 0.05, 0.06], "remate": [-7.0, 2, 0.1, 0.04],
	"golpe": [-13.0, 5, 0.035, 0.12], "critico": [-11.0, 3, 0.06, 0.06],
	"muerte_demonio": [-12.0, 5, 0.05, 0.12], "muerte_grande": [-6.0, 2, 0.2, 0.05],
	"onda_luz": [-9.0, 2, 0.2, 0.03], "lanza": [-14.0, 4, 0.05, 0.1], "rayo": [-13.0, 3, 0.08, 0.08],
	"acometida": [-8.0, 2, 0.1, 0.05], "salto": [-13.0, 2, 0.08, 0.08], "aleteo": [-10.0, 2, 0.1, 0.05],
	"aterrizaje": [-11.0, 2, 0.15, 0.06], "herido": [-7.0, 2, 0.15, 0.06],
	"alma": [-12.0, 4, 0.04, 0.08], "gema": [-19.0, 4, 0.03, 0.15],
	"subir_nivel": [-7.0, 1, 0.3, 0.0], "cofre": [-6.0, 1, 0.3, 0.0], "santuario": [-6.0, 1, 0.3, 0.0],
	"bola_fuego": [-13.0, 3, 0.1, 0.1], "explosion": [-11.0, 3, 0.08, 0.1], "invocar": [-9.0, 2, 0.3, 0.05],
	"oleada": [-8.0, 1, 1.0, 0.0], "jefe_aparece": [-4.0, 1, 1.0, 0.0],
	"ui_clic": [-14.0, 2, 0.03, 0.0], "ui_elegir": [-9.0, 1, 0.1, 0.0],
}

## Volumen de cada bus (0–1, lineal).
var music_volume := 0.8
var effects_volume := 0.8
## Reproducciones por sonido desde el arranque (para pruebas).
var played := {}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}

static var _instance: Sfx


## El gestor de sonido (se crea si aún no existe).
static func instance() -> Sfx:
	ensure_buses()
	if is_instance_valid(_instance):
		return _instance
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	_instance = Sfx.new()
	_instance.name = "Sfx"
	tree.root.add_child.call_deferred(_instance)
	return _instance


## Reproduce `name` (ver `play_sound`).
static func play(name: String, at: Vector3 = Vector3.INF, volume_offset_db: float = 0.0) -> bool:
	var s := instance()
	return s.play_sound(name, at, volume_offset_db) if s else false


## Crea los buses "Musica" y "Efectos" si no están (Godot carga la disposición de buses por
## defecto al arrancar y puede quitar los creados antes, así que se comprueba en cada uso).
static func ensure_buses() -> void:
	var added := false
	for bus in ["Musica", "Efectos"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
			added = true
	if added and is_instance_valid(_instance):
		_instance._apply_volumes()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # la interfaz suena también en pausa
	ensure_buses()
	for name in SOUNDS:
		var path: String = DIR + name + ".wav"
		if ResourceLoader.exists(path):
			_streams[name] = load(path)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Efectos"
		add_child(p)
		_players.append(p)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		music_volume = float(cfg.get_value("sonido", "musica", music_volume))
		effects_volume = float(cfg.get_value("sonido", "efectos", effects_volume))
	_apply_volumes()


## Reproduce `name`. `at`: posición en el mundo (se atenúa con la distancia; INF = sin posición).
## Devuelve false si no ha sonado (lejos, demasiadas voces o demasiado seguido).
func play_sound(name: String, at: Vector3 = Vector3.INF, volume_offset_db: float = 0.0) -> bool:
	var cfg: Array = SOUNDS.get(name, [])
	if cfg.is_empty():
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -10.0)) < cfg[2]:
		return false
	var volume: float = cfg[0] + volume_offset_db
	if at != Vector3.INF and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position.distance_to(at)
			if d > MAX_DISTANCE:
				return false
			volume -= clampf((d - 6.0) * 0.45, 0.0, 20.0)
	var busy := 0
	var free: AudioStreamPlayer = null
	for p in _players:
		if p.playing:
			if p.get_meta("sound", "") == name:
				busy += 1
		elif free == null:
			free = p
	if busy >= cfg[1] or free == null:
		return false
	_last[name] = now
	played[name] = int(played.get(name, 0)) + 1
	var stream: AudioStream = _streams.get(name)
	if stream == null or not is_inside_tree():
		return true  # sin archivo (o recién creado): cuenta como hecho, pero no suena
	free.stream = stream
	free.volume_db = volume
	free.pitch_scale = 1.0 + randf_range(-cfg[3], cfg[3])
	free.set_meta("sound", name)
	free.play()
	return true


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save()


func set_effects_volume(v: float) -> void:
	effects_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save()


func _ready() -> void:
	ensure_buses()
	_apply_volumes()


func _apply_volumes() -> void:
	for pair in [["Musica", music_volume], ["Efectos", effects_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i != -1:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.0001)))
			AudioServer.set_bus_mute(i, pair[1] <= 0.001)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # conserva lo demás (calidad gráfica, sensibilidad)
	cfg.set_value("sonido", "musica", music_volume)
	cfg.set_value("sonido", "efectos", effects_volume)
	cfg.save(SETTINGS_PATH)
