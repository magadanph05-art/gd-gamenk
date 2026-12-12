class_name MusicManager
extends Node
## Música de la partida con fundidos: "combate" en las oleadas, "jefe" en la oleada del Señor de
## las Sombras, "victoria" o "derrota" al terminar. Lee assets/music/<pista>.ogg (o .mp3 / .wav);
## si falta un archivo, esa pista no suena y el juego sigue igual.
## Las pistas se generan con ACE-Step: ver docs/musica-ace-step.md.

const TRACKS := ["combate", "jefe", "victoria", "derrota"]
## Pistas que se repiten en bucle.
const LOOPING := ["combate", "jefe"]
const FADE_TIME := 1.5
## Ajuste de volumen por pista (dB) para que todas suenen parecido (medido con ffmpeg volumedetect).
const TRACK_GAIN_DB := {"combate": 0.0, "jefe": -4.5, "victoria": -6.0, "derrota": 0.0}

@export var volume_db: float = -8.0

## pista → AudioStream (se rellena al empezar; las pruebas pueden sustituirlo).
var streams := {}
var current_track := ""

var _players: Array[AudioStreamPlayer] = []
var _active := 0


static func track_for_wave(number: int) -> String:
	return "jefe" if WaveManager.WAVES[number - 1].has("jefe") else "combate"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue sonando con el juego en pausa
	Sfx.instance()  # crea los buses de música y efectos
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.bus = "Musica"
		add_child(p)
		_players.append(p)
	for t in TRACKS:
		var s := _load(t)
		if s:
			streams[t] = s
	var game := owner.get_node_or_null("Game") if owner else null
	if game:
		game.waves.wave_started.connect(func(n): play_track(track_for_wave(n)))
		game.waves.all_waves_cleared.connect(func(): play_track("victoria"))
		game.player.combat.died.connect(func(): play_track("derrota"))


func is_playing() -> bool:
	return _players[_active].playing


## Cambia a `track` con un fundido (si ya suena, no hace nada).
func play_track(track: String) -> void:
	if track == current_track and is_playing():
		return
	current_track = track
	var old := _players[_active]
	_fade(old, -80.0, true)
	var stream: AudioStream = streams.get(track)
	if stream == null:
		return
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = -40.0
	p.play()
	_fade(p, target_db(track), false)


## Volumen final de una pista: el general más su ajuste.
func target_db(track: String) -> float:
	return volume_db + TRACK_GAIN_DB.get(track, 0.0)


func _fade(p: AudioStreamPlayer, to_db: float, stop_after: bool) -> void:
	if not p.playing:
		return
	var tween := create_tween()
	tween.tween_property(p, "volume_db", to_db, FADE_TIME)
	if stop_after:
		tween.tween_callback(p.stop)


func _load(track: String) -> AudioStream:
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/music/%s.%s" % [track, ext]
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if track in LOOPING:
				if s is AudioStreamOggVorbis or s is AudioStreamMP3:
					s.loop = true
				elif s is AudioStreamWAV:
					s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			return s
	return null
