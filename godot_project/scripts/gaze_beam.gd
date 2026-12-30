class_name GazeBeam
extends Area2D
## Regard : l'œil s'ouvre, balaie le puits d'un faisceau puis se referme.
## Angles en degrés : 0 = vers la droite, 90 = vers le bas, 180 = vers la gauche.

signal eye_opening()
signal beam_started()
signal beam_stopped()

enum State { IDLE, OPENING, SWEEPING, CLOSING }

const CLOSE_TIME: float = 0.4
## Six dessins sur une ligne, de fermé à grand ouvert.
const EYE_CELL: Vector2i = Vector2i(32, 32)
const CLOSED_EYE_SCALE: float = 0.15
const PREVIEW_ALPHA: float = 0.25

## Durée œil fermé (s).
@export var idle_time: float = 2.0
## Durée de l'ouverture, qui sert d'avertissement (s).
@export var warning_time: float = 1.2
## Durée du balayage (s).
@export var sweep_time: float = 2.5
## Décalage avant le premier cycle (s).
@export var start_offset: float = 0.0
## Angle de départ du balayage (degrés).
@export var angle_from_deg: float = -25.0
## Angle d'arrivée du balayage (degrés).
@export var angle_to_deg: float = 25.0
## Longueur du faisceau (px).
@export var beam_length: float = 160.0
## Largeur du faisceau (px).
@export var beam_width: float = 14.0
## Force du recul vers le bas (px/s).
@export var knockback_force: float = 260.0

var _state: State = State.IDLE
var _time_left: float = 0.0
var _has_hit: bool = false

@onready var _beam: Node2D = $BeamVisual
@onready var _beam_placeholder: Polygon2D = $BeamVisual/Placeholder
@onready var _beam_sprite: Sprite2D = $BeamVisual/Sprite
@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _eye: Node2D = $Eye
@onready var _eye_placeholder: Polygon2D = $Eye/Placeholder
@onready var _eye_sprite: AnimatedSprite2D = $Eye/Sprite
@onready var _audio: AudioStreamPlayer2D = $PulseAudio


func _ready() -> void:
	_setup_beam()
	_setup_assets()
	_time_left = idle_time + maxf(start_offset, 0.0)
	_beam.visible = false
	_collision.disabled = true
	_set_eye_openness(0.0)
	_set_beam_angle(angle_from_deg)


func _physics_process(delta: float) -> void:
	_time_left -= delta
	match _state:
		State.IDLE:
			if _time_left <= 0.0:
				_start_opening()
		State.OPENING:
			_process_opening()
		State.SWEEPING:
			_process_sweep()
		State.CLOSING:
			_process_closing()


func _setup_beam() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(beam_length, beam_width)
	_collision.shape = shape

	var half_width: float = beam_width * 0.5
	_beam_placeholder.polygon = PackedVector2Array([
		Vector2(0.0, -half_width),
		Vector2(beam_length, -half_width),
		Vector2(beam_length, half_width),
		Vector2(0.0, half_width),
	])


func _setup_assets() -> void:
	var beam_texture: Texture2D = AssetLib.load_texture("gaze_beam.png")
	if beam_texture != null:
		var texture_height: float = float(beam_texture.get_height())
		_beam_sprite.texture = beam_texture
		_beam_sprite.centered = false
		_beam_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_beam_sprite.region_enabled = true
		_beam_sprite.region_rect = Rect2(0.0, 0.0, beam_length, texture_height)
		_beam_sprite.position = Vector2(0.0, -beam_width * 0.5)
		_beam_sprite.scale = Vector2(1.0, beam_width / texture_height)
		_beam_placeholder.visible = false

	var frames: SpriteFrames = AssetLib.build_frames("gaze_eye.png", EYE_CELL, {
		"open": {"row": 0, "count": 6, "fps": 8.0, "loop": false},
	})
	if frames != null:
		_eye_sprite.sprite_frames = frames
		_eye_sprite.animation = &"open"
		_eye_placeholder.visible = false

	var stream: AudioStream = AssetLib.load_sfx("sfx_anxiety_pulse", 1.0, 1.0)
	if stream != null:
		_audio.stream = stream


func _start_opening() -> void:
	_state = State.OPENING
	_time_left = warning_time
	_set_beam_angle(angle_from_deg)
	_beam.visible = true
	_beam.modulate.a = 0.0
	if _audio.stream != null:
		_audio.play()
	eye_opening.emit()


func _process_opening() -> void:
	var progress: float = clampf(1.0 - _time_left / maxf(warning_time, 0.01), 0.0, 1.0)
	_set_eye_openness(progress)
	# Trace pâle : la zone visée est lisible avant le danger.
	_beam.modulate.a = progress * PREVIEW_ALPHA
	if _time_left <= 0.0:
		_state = State.SWEEPING
		_time_left = sweep_time
		_has_hit = false
		_beam.modulate.a = 1.0
		_collision.set_deferred(&"disabled", false)
		beam_started.emit()


func _process_sweep() -> void:
	var progress: float = clampf(1.0 - _time_left / maxf(sweep_time, 0.01), 0.0, 1.0)
	_set_beam_angle(lerpf(angle_from_deg, angle_to_deg, smoothstep(0.0, 1.0, progress)))
	if not _has_hit:
		for body: Node2D in get_overlapping_bodies():
			if body is Player:
				_has_hit = true
				(body as Player).apply_knockback(Vector2(0.0, knockback_force))
	if _time_left <= 0.0:
		_state = State.CLOSING
		_time_left = CLOSE_TIME
		_collision.set_deferred(&"disabled", true)
		beam_stopped.emit()


func _process_closing() -> void:
	var remaining: float = clampf(_time_left / CLOSE_TIME, 0.0, 1.0)
	_set_eye_openness(remaining)
	_beam.modulate.a = remaining * PREVIEW_ALPHA
	if _time_left <= 0.0:
		_state = State.IDLE
		_time_left = idle_time
		_beam.visible = false


func _set_beam_angle(degrees: float) -> void:
	var angle: float = deg_to_rad(degrees)
	_beam.rotation = angle
	_collision.rotation = angle
	_collision.position = Vector2.from_angle(angle) * beam_length * 0.5


## Ouverture de l'œil, de 0 (fermé) à 1 : choisit le dessin, ou étire la forme provisoire.
func _set_eye_openness(amount: float) -> void:
	if _eye_placeholder.visible:
		_eye.scale.y = lerpf(CLOSED_EYE_SCALE, 1.0, amount)
		return
	var count: int = _eye_sprite.sprite_frames.get_frame_count(&"open")
	_eye_sprite.frame = mini(int(amount * float(count)), count - 1)
