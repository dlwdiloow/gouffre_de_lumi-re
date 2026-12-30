class_name EndingScreen
extends CanvasLayer
## Fin : fondu vers le blanc, la phrase, puis retour au titre.

signal finished()

const PHRASE_FADE_TIME: float = 2.0

## Durée du fondu vers le blanc (s).
@export var fade_time: float = 3.0
## Délai avant d'accepter une touche (s).
@export var input_delay: float = 6.0
## Scène du menu principal.
@export var main_menu_path: String = "res://scenes/main_menu.tscn"

var _playing: bool = false
var _leaving: bool = false
var _elapsed: float = 0.0

@onready var _fade: ColorRect = $Fade
@onready var _phrase: Label = $Phrase


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_fade.modulate.a = 0.0
	_phrase.modulate.a = 0.0


func play() -> void:
	if _playing:
		return
	_playing = true
	_elapsed = 0.0
	visible = true
	AudioManager.play_ending()
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, fade_time)
	tween.tween_property(_phrase, "modulate:a", 1.0, PHRASE_FADE_TIME)


func _process(delta: float) -> void:
	if _playing:
		_elapsed += delta


func _input(event: InputEvent) -> void:
	if not _playing or _leaving or _elapsed < input_delay:
		return
	var is_press: bool = event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton
	if not is_press or not event.is_pressed() or event.is_echo():
		return
	_leaving = true
	get_viewport().set_input_as_handled()
	finished.emit()
	AudioManager.stop_all()
	get_tree().change_scene_to_file(main_menu_path)
