class_name HeavinessZone
extends Area2D
## Zone de lourdeur : gravité accrue, pas ralenti et dash désactivé.

const DRIFT_SPEED: float = 4.0

## Taille de la zone, centrée sur l'origine (px).
@export var zone_size: Vector2 = Vector2(128, 96)

var _time: float = 0.0

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _placeholder: Polygon2D = $Placeholder
@onready var _mist: Sprite2D = $Mist


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = zone_size
	_collision.shape = shape
	_placeholder.polygon = AssetLib.rect_points(zone_size)

	if AssetLib.apply_texture(_mist, _placeholder, "heaviness_mist.png"):
		_mist.centered = true
		_mist.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_mist.region_enabled = true
		_mist.region_rect = Rect2(Vector2.ZERO, zone_size)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	# La brume dérive lentement pour rester lisible sans distraire.
	_time += delta
	if _mist.region_enabled:
		_mist.region_rect.position.x = fposmod(_time * DRIFT_SPEED, float(_mist.texture.get_width()))
	else:
		_placeholder.self_modulate.a = 0.85 + sin(_time * 1.2) * 0.15


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		(body as Player).enter_heaviness()


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		(body as Player).exit_heaviness()
