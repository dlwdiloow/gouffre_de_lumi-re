class_name BreathingCheckpoint
extends Area2D
## Palier de respiration : corniche calme qui reste allumée après le passage.

signal activated(checkpoint_id: int)

const LEDGE_HEIGHT: float = 8.0
const TRIGGER_HEIGHT: float = 16.0
const SPRITE_CELL: Vector2i = Vector2i(64, 24)
const RESPAWN_OFFSET: Vector2 = Vector2(0, -8)
const UNLIT_TINT: Color = Color(0.45, 0.5, 0.65)
const LIT_TINT: Color = Color(1.5, 1.3, 1.0)
const IGNITE_TIME: float = 0.8

## Identifiant unique du palier.
@export var checkpoint_id: int = 0
## Largeur de la corniche (px).
@export var ledge_width: float = 64.0

var _lit: bool = false
var _glow_energy: float = 1.0

@onready var _trigger_collision: CollisionShape2D = $CollisionShape2D
@onready var _ledge_collision: CollisionShape2D = $Ledge/CollisionShape2D
@onready var _placeholder: Polygon2D = $Visual/Placeholder
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _glow: PointLight2D = $Glow
@onready var _chime: AudioStreamPlayer2D = $Chime


func _ready() -> void:
	_setup_shapes()
	_setup_assets()
	_glow_energy = _glow.energy
	_glow.enabled = false
	_placeholder.self_modulate = UNLIT_TINT
	if GameState.is_checkpoint_active(checkpoint_id):
		_light_up(false)
	body_entered.connect(_on_body_entered)
	_sprite.animation_finished.connect(_on_animation_finished)


func _setup_shapes() -> void:
	var ledge_shape := RectangleShape2D.new()
	ledge_shape.size = Vector2(ledge_width, LEDGE_HEIGHT)
	_ledge_collision.shape = ledge_shape
	_ledge_collision.position = Vector2(0.0, LEDGE_HEIGHT * 0.5)

	var trigger_shape := RectangleShape2D.new()
	trigger_shape.size = Vector2(ledge_width, TRIGGER_HEIGHT)
	_trigger_collision.shape = trigger_shape
	_trigger_collision.position = Vector2(0.0, -TRIGGER_HEIGHT * 0.5)

	var half_width: float = ledge_width * 0.5
	_placeholder.polygon = PackedVector2Array([
		Vector2(-half_width, 0.0),
		Vector2(half_width, 0.0),
		Vector2(half_width, LEDGE_HEIGHT),
		Vector2(-half_width, LEDGE_HEIGHT),
	])


func _setup_assets() -> void:
	var frames: SpriteFrames = AssetLib.build_frames("checkpoint_ledge.png", SPRITE_CELL, {
		"off": {"row": 0, "count": 1, "fps": 1.0, "loop": true},
		"ignite": {"row": 1, "count": 5, "fps": 10.0, "loop": false},
		"lit": {"row": 2, "count": 4, "fps": 5.0, "loop": true},
	})
	if frames != null:
		_sprite.sprite_frames = frames
	if _has_animation(&"off"):
		_placeholder.visible = false
		AssetLib.fit_ledge(_sprite, &"off", 0.0, ledge_width)
		_sprite.play(&"off")

	var glow_texture: Texture2D = AssetLib.load_texture("checkpoint_glow.png")
	if glow_texture != null:
		_glow.texture = glow_texture
	elif _glow.texture == null:
		_glow.texture = AssetLib.radial_texture(128)

	var stream: AudioStream = AssetLib.load_sound("res://audio/sfx/sfx_checkpoint_chime.wav")
	if stream != null:
		_chime.stream = stream


func _on_body_entered(body: Node2D) -> void:
	if not body is Player:
		return
	var first_time: bool = GameState.activate_checkpoint(checkpoint_id, global_position + RESPAWN_OFFSET)
	(body as Player).refill_dash()
	if first_time and not _lit:
		_light_up(true)
		if _chime.stream != null:
			_chime.play()
		activated.emit(checkpoint_id)


func _light_up(animated: bool) -> void:
	_lit = true
	_glow.enabled = true
	if animated:
		_glow.energy = 0.0
		var tween: Tween = create_tween().set_parallel(true)
		tween.tween_property(_glow, "energy", _glow_energy, IGNITE_TIME)
		tween.tween_property(_placeholder, "self_modulate", LIT_TINT, IGNITE_TIME)
	else:
		_glow.energy = _glow_energy
		_placeholder.self_modulate = LIT_TINT

	if animated and _has_animation(&"ignite"):
		_sprite.play(&"ignite")
	elif _has_animation(&"lit"):
		_sprite.play(&"lit")


func _has_animation(animation: StringName) -> bool:
	return _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation)


func _on_animation_finished() -> void:
	if _sprite.animation == &"ignite" and _has_animation(&"lit"):
		_sprite.play(&"lit")
