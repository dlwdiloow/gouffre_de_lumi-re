class_name DoubtPlatform
extends StaticBody2D
## Fissure de doute : tremble sous les pas, s'effrite puis revient.

signal crumbled()
signal restored()

enum State { INTACT, SHAKING, GONE }

const PLATFORM_HEIGHT: float = 8.0
const TRIGGER_HEIGHT: float = 3.0
const BASE_WIDTH: float = 48.0
const SPRITE_CELL: Vector2i = Vector2i(48, 16)
const PLAYER_LAYER_MASK: int = 2

## Temps entre le contact et l'effondrement (s).
@export var crumble_delay: float = 0.8
## Temps avant réapparition (s).
@export var respawn_delay: float = 3.0
## Largeur de la plateforme (px).
@export var width: float = 48.0

var _state: State = State.INTACT
var _time_left: float = 0.0
var _shape: RectangleShape2D
var _visual_origin: Vector2 = Vector2.ZERO

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _trigger: Area2D = $Trigger
@onready var _trigger_collision: CollisionShape2D = $Trigger/CollisionShape2D
@onready var _visual: Node2D = $Visual
@onready var _placeholder: Polygon2D = $Visual/Placeholder
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _debris: CPUParticles2D = $Debris
@onready var _crack_audio: AudioStreamPlayer2D = $Crack
@onready var _crumble_audio: AudioStreamPlayer2D = $Crumble


func _ready() -> void:
	_setup_shapes()
	_setup_assets()
	_visual_origin = _visual.position
	_visual.scale.x = width / BASE_WIDTH
	_debris.one_shot = true
	_debris.emitting = false
	_debris.emission_rect_extents = Vector2(width * 0.5, PLATFORM_HEIGHT * 0.5)
	_sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	match _state:
		State.INTACT:
			if _is_player_standing():
				_start_shaking()
		State.SHAKING:
			_time_left -= delta
			var amplitude: float = 0.5 if GameState.reduce_effects else 1.0
			_visual.position = _visual_origin + Vector2(randf_range(-amplitude, amplitude), 0.0)
			if _time_left <= 0.0:
				_crumble()
		State.GONE:
			_time_left -= delta
			if _time_left <= 0.0 and _is_space_free():
				_restore()


func _setup_shapes() -> void:
	_shape = RectangleShape2D.new()
	_shape.size = Vector2(width, PLATFORM_HEIGHT)
	_collision.shape = _shape

	var trigger_shape := RectangleShape2D.new()
	trigger_shape.size = Vector2(maxf(width - 2.0, 2.0), TRIGGER_HEIGHT)
	_trigger.position = Vector2.ZERO
	_trigger_collision.shape = trigger_shape
	_trigger_collision.position = Vector2(0.0, -(PLATFORM_HEIGHT + TRIGGER_HEIGHT) * 0.5)


func _setup_assets() -> void:
	var frames: SpriteFrames = AssetLib.build_frames("platform_doubt.png", SPRITE_CELL, {
		"intact": {"row": 0, "count": 1, "fps": 1.0, "loop": true},
		"shake": {"row": 1, "count": 4, "fps": 14.0, "loop": true},
		"crumble": {"row": 2, "count": 5, "fps": 12.0, "loop": false},
		"restore": {"row": 3, "count": 4, "fps": 10.0, "loop": false},
	})
	if frames != null:
		_sprite.sprite_frames = frames
	if _has_animation(&"intact"):
		_placeholder.visible = false
		AssetLib.fit_ledge(_sprite, &"intact", -PLATFORM_HEIGHT * 0.5, BASE_WIDTH)
		_sprite.play(&"intact")

	AssetLib.apply_particles(_debris, "debris_particle.png", 4)

	var crack: AudioStream = AssetLib.load_sfx("sfx_platform_crack", 1.06, 1.5)
	if crack != null:
		_crack_audio.stream = crack
	var crumble: AudioStream = AssetLib.load_sfx("sfx_platform_crumble", 1.06, 1.5)
	if crumble != null:
		_crumble_audio.stream = crumble


func _is_player_standing() -> bool:
	for body: Node2D in _trigger.get_overlapping_bodies():
		if body is Player and (body as Player).is_on_floor():
			return true
	return false


func _is_space_free() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = global_transform
	query.collision_mask = PLAYER_LAYER_MASK
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _has_animation(animation: StringName) -> bool:
	return _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation)


func _start_shaking() -> void:
	_state = State.SHAKING
	_time_left = crumble_delay
	if _has_animation(&"shake"):
		_sprite.play(&"shake")
	if _crack_audio.stream != null:
		_crack_audio.play()


func _crumble() -> void:
	_state = State.GONE
	_time_left = respawn_delay
	_visual.position = _visual_origin
	_collision.set_deferred(&"disabled", true)
	_debris.restart()
	if _has_animation(&"crumble"):
		_sprite.play(&"crumble")
	else:
		_visual.visible = false
	if _crumble_audio.stream != null:
		_crumble_audio.play()
	crumbled.emit()


func _restore() -> void:
	_state = State.INTACT
	_collision.set_deferred(&"disabled", false)
	_visual.visible = true
	_visual.modulate.a = 0.0
	create_tween().tween_property(_visual, "modulate:a", 1.0, 0.35)
	if _has_animation(&"restore"):
		_sprite.play(&"restore")
	elif _has_animation(&"intact"):
		_sprite.play(&"intact")
	restored.emit()


func _on_animation_finished() -> void:
	if _state == State.GONE and _sprite.animation == &"crumble":
		_visual.visible = false
	elif _state == State.INTACT and _sprite.animation == &"restore" and _has_animation(&"intact"):
		_sprite.play(&"intact")
