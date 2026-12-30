extends Node
## Couches d'ambiance et de musique pilotées par la hauteur.

const MUSIC_DIR: String = "res://audio/music/"
const UI_SOUND_PATH: String = "res://audio/sfx/ui_select.wav"
const SILENT_DB: float = -60.0
const CUTOFF_BOTTOM_HZ: float = 600.0
const CUTOFF_TOP_HZ: float = 16000.0

## Vitesse de lissage des courbes (plus grand = plus réactif).
@export var smoothing: float = 1.5
## Durée du fondu des couches au début de la fin, en secondes.
@export var ending_fade_time: float = 3.0

var _target: float = 0.0
var _height: float = 0.0
var _music_base_db: float = 0.0
var _fade: Tween
var _low_pass: AudioEffectLowPassFilter

@onready var _drone: AudioStreamPlayer = $Drone
@onready var _wind: AudioStreamPlayer = $Wind
@onready var _voices: AudioStreamPlayer = $Voices
@onready var _music: AudioStreamPlayer = $MusicLayers
@onready var _ending: AudioStreamPlayer = $Ending
@onready var _ui_player: AudioStreamPlayer = $UiSelect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_music_base_db = _music.volume_db
	_load_streams()
	_setup_ambience_bus()
	_setup_master_bus()


func start_level() -> void:
	stop_all()
	_target = 0.0
	_height = 0.0
	_music.volume_db = _music_base_db
	_apply_mix()
	for player: AudioStreamPlayer in [_drone, _wind, _voices, _music]:
		if player.stream != null:
			player.play()
	set_process(true)


func set_height(ratio: float) -> void:
	_target = clampf(ratio, 0.0, 1.0)


func play_ui() -> void:
	if _ui_player.stream != null:
		_ui_player.play()


func play_ending() -> void:
	set_process(false)
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	for player: AudioStreamPlayer in [_drone, _wind, _voices, _music]:
		_fade.tween_property(player, "volume_db", SILENT_DB, ending_fade_time)
	_fade.chain().tween_callback(_stop_loops)
	if _ending.stream != null:
		_ending.play()


func stop_all() -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	set_process(false)
	_stop_loops()
	_ending.stop()


func _process(delta: float) -> void:
	# Lissage : une chute rapide ne coupe pas brutalement les couches.
	_height = lerpf(_height, _target, 1.0 - exp(-smoothing * delta))
	_apply_mix()


func _stop_loops() -> void:
	for player: AudioStreamPlayer in [_drone, _wind, _voices, _music]:
		player.stop()


func _load_streams() -> void:
	_assign_loop(_drone, MUSIC_DIR + "amb_abyss_drone.ogg")
	_assign_loop(_wind, MUSIC_DIR + "amb_muffled_wind.ogg")
	_assign_loop(_voices, MUSIC_DIR + "amb_distant_voices.ogg")

	var piano: AudioStream = _load_looped(MUSIC_DIR + "music_piano_sparse.ogg")
	var warm: AudioStream = _load_looped(MUSIC_DIR + "music_light_warm.ogg")
	if piano != null or warm != null:
		var layers := AudioStreamSynchronized.new()
		layers.stream_count = 2
		layers.set_sync_stream(0, piano)
		layers.set_sync_stream(1, warm)
		_music.stream = layers

	var ending_stream: AudioStream = AssetLib.load_sound(MUSIC_DIR + "music_ending.ogg")
	if ending_stream != null:
		if ending_stream is AudioStreamOggVorbis:
			(ending_stream as AudioStreamOggVorbis).loop = false
		_ending.stream = ending_stream

	var ui_stream: AudioStream = AssetLib.load_sound(UI_SOUND_PATH)
	if ui_stream != null:
		_ui_player.stream = ui_stream


func _load_looped(path: String) -> AudioStream:
	var stream: AudioStream = AssetLib.load_sound(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


func _assign_loop(player: AudioStreamPlayer, path: String) -> void:
	var stream: AudioStream = _load_looped(path)
	if stream != null:
		player.stream = stream


func _setup_ambience_bus() -> void:
	var bus: int = AudioServer.get_bus_index(&"Ambience")
	if bus < 0:
		return
	var has_reverb: bool = false
	for index: int in AudioServer.get_bus_effect_count(bus):
		var effect: AudioEffect = AudioServer.get_bus_effect(bus, index)
		if effect is AudioEffectLowPassFilter:
			_low_pass = effect as AudioEffectLowPassFilter
		elif effect is AudioEffectReverb:
			has_reverb = true
	if _low_pass == null:
		_low_pass = AudioEffectLowPassFilter.new()
		_low_pass.cutoff_hz = CUTOFF_BOTTOM_HZ
		_low_pass.resonance = 0.5
		AudioServer.add_bus_effect(bus, _low_pass, 0)
	if not has_reverb:
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.8
		reverb.damping = 0.6
		reverb.wet = 0.18
		reverb.dry = 0.85
		reverb.hipass = 0.15
		AudioServer.add_bus_effect(bus, reverb)


func _setup_master_bus() -> void:
	var bus: int = AudioServer.get_bus_index(&"Master")
	for index: int in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, index) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.release = 0.1
	AudioServer.add_bus_effect(bus, limiter)


func _apply_mix() -> void:
	_drone.volume_db = lerpf(0.0, -30.0, smoothstep(0.25, 1.0, _height))
	_wind.volume_db = lerpf(-14.0, -6.0, smoothstep(0.0, 0.5, _height))
	_voices.volume_db = _fade_in_db(0.70, 1.0)

	var layers := _music.stream as AudioStreamSynchronized
	if layers != null:
		layers.set_sync_stream_volume(0, _fade_in_db(0.25, 0.40))
		layers.set_sync_stream_volume(1, _fade_in_db(0.70, 0.90))

	if _low_pass != null:
		_low_pass.cutoff_hz = CUTOFF_BOTTOM_HZ * pow(CUTOFF_TOP_HZ / CUTOFF_BOTTOM_HZ, _height)


func _fade_in_db(from: float, to: float) -> float:
	return maxf(linear_to_db(smoothstep(from, to, _height)), SILENT_DB)
