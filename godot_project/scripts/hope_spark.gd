class_name HopeSpark
extends Area2D
## Étincelle d'espoir : rend la charge de dash puis se rallume.

signal collected()

const SPRITE_CELL: Vector2i = Vector2i(16, 16)
const BOB_SPEED: float = 3.0
const DIM_ALPHA: float = 0.25

## Temps avant réapparition (s).
@export var respawn_delay: float = 2.5
## Amplitude du flottement vertical (px).
@export var bob_amplitude: float = 2.0

var _available: bool = true
var _time_left: float = 0.0
var _time: float = 0.0
var _visual_origin: Vector2 = Vector2.ZERO

@onready var _visual: Node2D = $Visual
@onready var _placeholder: Polygon2D = $Visual/Placeholder
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _light: PointLight2D = $Light
@onready var _audio: AudioStreamPlayer2D = $CollectAudio


func _ready() -> void:
	_visual_origin = _visual.position
	_time = randf() * TAU

	var frames: SpriteFrames = AssetLib.build_frames("hope_spark.png", SPRITE_CELL, {
		"idle": {"row": 0, "count": 4, "fps": 8.0, "loop": true},
		"off": {"row": 1, "count": 1, "fps": 1.0, "loop": true},
	})
	if frames != null:
		_sprite.sprite_frames = frames
	if _has_animation(&"idle"):
		_placeholder.visible = false
		_sprite.play(&"idle")

	if _light.texture == null:
		_light.texture = AssetLib.radial_texture(48)

	var stream: AudioStream = AssetLib.load_sfx("sfx_hope_spark", 1.0, 1.0)
	if stream != null:
		_audio.stream = stream


func _physics_process(delta: float) -> void:
	_time += delta
	_visual.position = _visual_origin + Vector2(0.0, sin(_time * BOB_SPEED) * bob_amplitude)

	if not _available:
		_time_left -= delta
		if _time_left <= 0.0:
			_set_available(true)
		return

	# Vérifié en continu : la charge peut se vider pendant le chevauchement.
	for body: Node2D in get_overlapping_bodies():
		if body is Player and (body as Player).refill_dash():
			_collect()
			return


func _collect() -> void:
	_time_left = respawn_delay
	_set_available(false)
	if _audio.stream != null:
		_audio.play()
	collected.emit()


func _set_available(value: bool) -> void:
	_available = value
	_light.enabled = value
	# L'état éteint est déjà dessiné pâle : seule la forme provisoire est estompée.
	_visual.modulate.a = 1.0 if value or _has_animation(&"off") else DIM_ALPHA
	var animation: StringName = &"idle" if value else &"off"
	if _has_animation(animation):
		_sprite.play(animation)


func _has_animation(animation: StringName) -> bool:
	return _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation)
