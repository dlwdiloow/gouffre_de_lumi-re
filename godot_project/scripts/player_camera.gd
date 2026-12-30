class_name PlayerCamera
extends Camera2D
## Caméra verticale : suivi lissé, légère anticipation et secousses.

const LEFT_EDGE: int = 0
const RIGHT_EDGE: int = 320
const LOOK_REFERENCE_SPEED: float = 200.0
const SHAKE_DECAY: float = 14.0

## Réactivité du suivi vertical.
@export var follow_speed: float = 6.0
## Anticipation maximale dans le sens du mouvement (px).
@export var look_ahead: float = 16.0
## Limite basse de la caméra (px sous le sol).
@export var bottom_limit: int = 16

var _target: Node2D
var _smoothed_y: float = 0.0
var _look: float = 0.0
var _shake_strength: float = 0.0


func _ready() -> void:
	limit_left = LEFT_EDGE
	limit_right = RIGHT_EDGE
	limit_bottom = bottom_limit
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_smoothed_y = global_position.y
	make_current()


func _physics_process(delta: float) -> void:
	if is_instance_valid(_target):
		var look_target: float = 0.0
		if _target is CharacterBody2D:
			var vertical_speed: float = (_target as CharacterBody2D).velocity.y
			look_target = clampf(vertical_speed / LOOK_REFERENCE_SPEED, -1.0, 1.0) * look_ahead
		_look = lerpf(_look, look_target, 1.0 - exp(-3.0 * delta))
		var goal: float = _clamp_y(_target.global_position.y + _look)
		_smoothed_y = lerpf(_smoothed_y, goal, 1.0 - exp(-follow_speed * delta))
		_apply_position()
	_update_shake(delta)


func set_target(node: Node2D) -> void:
	_target = node
	if not is_instance_valid(_target):
		return
	_look = 0.0
	_smoothed_y = _clamp_y(_target.global_position.y)
	_apply_position()
	reset_smoothing()
	force_update_scroll()


func shake(strength: float) -> void:
	if GameState.reduce_effects:
		return
	_shake_strength = maxf(_shake_strength, strength)


func _clamp_y(value: float) -> float:
	var half_height: float = get_viewport_rect().size.y * 0.5 / zoom.y
	return minf(value, float(bottom_limit) - half_height)


func _apply_position() -> void:
	var center_x: float = float(LEFT_EDGE + RIGHT_EDGE) * 0.5
	global_position = Vector2(center_x, roundf(_smoothed_y))


func _update_shake(delta: float) -> void:
	if _shake_strength <= 0.0:
		return
	_shake_strength = maxf(_shake_strength - SHAKE_DECAY * delta, 0.0)
	if _shake_strength <= 0.0 or GameState.reduce_effects:
		_shake_strength = 0.0
		offset = Vector2.ZERO
		return
	offset = Vector2(
		randf_range(-_shake_strength, _shake_strength),
		randf_range(-_shake_strength, _shake_strength)
	).round()
