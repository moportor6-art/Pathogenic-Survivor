class_name VideoPlayback
extends Control
## Sustituto del VideoPlayback de GoZen (FFmpeg) para el port: misma interfaz, pero reproduce con el
## VideoStreamPlayer de Godot la versión Theora (.ogv) de cada video, que arma tools/generar.py.
## Así funciona igual en Windows y Android sin la extensión nativa.

enum COLOR_PROFILE { AUTO, BT470, BT601, BT709, BT2020, BT2100 }
enum STREAM_TYPE { VIDEO = 0, AUDIO = 1, SUBTITLE = 2 }

signal frame_changed(frame_nr: int)
signal next_frame_called(frame_nr: int)
signal video_loaded
signal video_ended
signal playback_started
signal playback_paused
signal playback_ready

const PLAYBACK_SPEED_MIN: float = 0.25
const PLAYBACK_SPEED_MAX: float = 4
const FPS := 24.0  # los cuatro videos del juego van a 24 fps

@export var playback_speed_override: Vector2 = Vector2.ZERO
@export_file var path: String = "": set = set_video_path
@export var enable_audio: bool = true
@export var audio_speed_to_sync: bool = false
@export var enable_auto_play: bool = false
@export var playback_speed: float = 1.0: set = set_playback_speed
@export var pitch_adjust: bool = true: set = set_pitch_adjust
@export var loop: bool = false
@export var color_profile: COLOR_PROFILE = COLOR_PROFILE.AUTO
@export var debug: bool = false

var video_texture: TextureRect = TextureRect.new()  # se conserva por compatibilidad (no se usa)
## Los scripts del juego ajustan volumen y pausa aquí; se copian al reproductor real cada cuadro.
var audio_player: AudioStreamPlayer = AudioStreamPlayer.new()
var is_playing: bool = false
var current_frame: int = 0: set = _set_current_frame

var _reproductor := VideoStreamPlayer.new()
var _duracion := 0.0
var _abierto := false


func _enter_tree() -> void:
	if _reproductor.get_parent() == null:
		_reproductor.anchor_right = 1.0
		_reproductor.anchor_bottom = 1.0
		_reproductor.expand = true
		_reproductor.finished.connect(_al_terminar)
		add_child(_reproductor)
		add_child(audio_player)


func _ready() -> void:
	playback_ready.emit()


static func ruta_ogv(p: String) -> String:
	return p.get_basename() + ".ogv"


func set_video_path(new_path: String) -> void:
	path = new_path
	close()
	if new_path == "" or new_path.ends_with(".tscn"):
		return
	if new_path.begins_with("uid:"):
		new_path = ResourceUID.get_id_path(ResourceUID.text_to_id(new_path))
		path = new_path
	if !is_node_ready():
		await ready
	var flujo = load(ruta_ogv(new_path)) if ResourceLoader.exists(ruta_ogv(new_path)) else null
	if flujo == null:
		push_warning("VideoPlayback: no hay versión .ogv de %s" % new_path)
		return
	_reproductor.stream = flujo
	_reproductor.paused = false
	_abierto = true
	_duracion = 0.0
	video_loaded.emit()
	if enable_auto_play:
		play()


func is_open() -> bool:
	return _abierto


func _process(_delta: float) -> void:
	if not _abierto:
		return
	_reproductor.bus = audio_player.bus
	_reproductor.volume_db = -80.0 if (not enable_audio or audio_player.stream_paused) else audio_player.volume_db
	if is_playing:
		var f := int(_reproductor.stream_position * FPS)
		if f != current_frame:
			current_frame = f
			next_frame_called.emit(current_frame)
		if _duracion <= 0.0:
			_duracion = _reproductor.get_stream_length()


func play() -> void:
	if not _abierto:
		print("The video on '%s' isn't open yet!" % path)
		return
	if is_playing:
		return
	is_playing = true
	if _reproductor.is_playing():
		_reproductor.paused = false
	else:
		_reproductor.play()
		if current_frame > 0:
			_reproductor.stream_position = current_frame / FPS
	playback_started.emit()


func pause() -> void:
	is_playing = false
	_reproductor.paused = true
	playback_paused.emit()


func seek_frame(new_frame_nr: int) -> void:
	current_frame = clampi(new_frame_nr, 0, maxi(get_video_frame_count() - 1, 0))
	if _reproductor.is_playing():
		_reproductor.stream_position = current_frame / FPS
	frame_changed.emit(current_frame)


func next_frame(_skip: bool = false) -> bool:
	return is_playing


func close() -> void:
	if is_playing:
		pause()
	_reproductor.stop()
	_reproductor.stream = null
	_abierto = false
	current_frame = 0


func _al_terminar() -> void:
	if loop:
		_reproductor.play()
		current_frame = 0
		return
	is_playing = false
	video_ended.emit()


func _set_current_frame(n: int) -> void:
	current_frame = n


func set_playback_speed(v: float) -> void:
	playback_speed = clampf(v, PLAYBACK_SPEED_MIN, PLAYBACK_SPEED_MAX)  # Theora no cambia velocidad


func set_pitch_adjust(v: bool) -> void:
	pitch_adjust = v


func get_video_length_float() -> float:
	if _duracion <= 0.0 and _abierto:
		_duracion = _reproductor.get_stream_length()
	return _duracion


func get_video_length() -> int:
	return int(get_video_length_float())


func get_video_frame_count() -> int:
	return int(get_video_length_float() * FPS)


func get_video_framerate() -> float:
	return FPS


func get_current_playback_position() -> int:
	return int(_reproductor.stream_position)


func get_current_playback_position_float() -> float:
	return _reproductor.stream_position


func get_video_rotation() -> int:
	return 0


func is_video_alpha() -> bool:
	return false
