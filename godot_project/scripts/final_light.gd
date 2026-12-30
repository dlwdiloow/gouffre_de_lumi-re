class_name FinalLight
extends Area2D
## Faisceau final : la cible du dernier saut, déclenché une seule fois.

signal reached()

const SPRITE_CELL: Vector2i = Vector2i(64, 180)
const PULSE_SPEED: float = 1.6
const PULSE_STRENGTH: float = 0.12

## Taille du faisceau, centré sur l'origine (px).
@export var beam_size: Vector2 = Vector2(64, 180)

var _reached: bool = false
var _time: float = 0.0
var _light_energy: float = 1.0

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _placeholder: Polygon2D = $Visual/Placeholder
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _light: PointLight2D = $Light


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = beam_size
	_collision.shape = shape
	_placeholder.polygon = AssetLib.rect_points(beam_size)

	var frames: SpriteFrames = AssetLib.build_frames("final_beam.png", SPRITE_CELL, {
		"idle": {"row": 0, "count": 4, "fps": 6.0, "loop": true},
	})
	if frames != null:
		_sprite.sprite_frames = frames
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"idle"):
		_placeholder.visible = false
		_sprite.scale = beam_size / Vector2(SPRITE_CELL)
		_sprite.play(&"idle")

	if _light.texture == null:
		_light.texture = AssetLib.radial_texture(192)
	_light_energy = _light.energy
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	# Respiration lente du faisceau, coupée si les effets sont réduits.
	_time += delta
	var pulse: float = 0.0
	if not GameState.reduce_effects:
		pulse = sin(_time * PULSE_SPEED) * PULSE_STRENGTH
	_placeholder.self_modulate.a = 1.0 - PULSE_STRENGTH + pulse
	_light.energy = _light_energy * (1.0 + pulse)


func _on_body_entered(body: Node2D) -> void:
	if _reached or not body is Player:
		return
	_reached = true
	reached.emit()
