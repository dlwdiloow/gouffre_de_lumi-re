extends Node
## État de la partie : paliers allumés, dernier palier atteint et hauteur courante.

signal checkpoint_activated(checkpoint_id: int)
signal height_changed(ratio: float)
signal reduce_effects_changed(enabled: bool)

const WINDOW_SIZE: Vector2i = Vector2i(1280, 720)

## Hauteur totale du niveau en pixels (sol à y = 0).
@export var level_height: float = 3600.0

var last_checkpoint_position: Vector2 = Vector2.ZERO
var height_ratio: float = 0.0
var reduce_effects: bool = false

var _active_checkpoints: Dictionary = {}


func _ready() -> void:
	if OS.has_feature("web"):
		return
	var window: Window = get_window()
	window.size = WINDOW_SIZE
	window.move_to_center()
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER


func reset_run() -> void:
	_active_checkpoints.clear()
	last_checkpoint_position = Vector2.ZERO
	height_ratio = 0.0
	height_changed.emit(height_ratio)


## Mémorise le dernier palier touché ; renvoie true à sa première activation.
func activate_checkpoint(id: int, pos: Vector2) -> bool:
	last_checkpoint_position = pos
	if _active_checkpoints.has(id):
		return false
	_active_checkpoints[id] = true
	checkpoint_activated.emit(id)
	return true


func is_checkpoint_active(id: int) -> bool:
	return _active_checkpoints.has(id)


func set_start_position(pos: Vector2) -> void:
	last_checkpoint_position = pos


func set_height_from_y(y: float) -> void:
	var ratio: float = clampf(-y / level_height, 0.0, 1.0)
	if is_equal_approx(ratio, height_ratio):
		return
	height_ratio = ratio
	height_changed.emit(height_ratio)


func set_reduce_effects(value: bool) -> void:
	if reduce_effects == value:
		return
	reduce_effects = value
	reduce_effects_changed.emit(reduce_effects)
