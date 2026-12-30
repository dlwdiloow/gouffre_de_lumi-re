class_name PauseMenu
extends CanvasLayer
## Menu de pause : reprise, retour au titre, volumes et confort visuel.

signal resumed()

## Scène du menu principal.
@export var main_menu_path: String = "res://scenes/main_menu.tscn"

## Conservés d'un niveau à l'autre pour ne pas cumuler les réglages.
static var _base_volumes: Dictionary = {}
static var _levels: Dictionary = {}

var _enabled: bool = true
var _silent_focus: bool = false

@onready var _root: Control = $Root
@onready var _resume_button: Button = $Root/Layout/Buttons/ResumeButton
@onready var _menu_button: Button = $Root/Layout/Buttons/MainMenuButton
@onready var _quit_button: Button = $Root/Layout/Buttons/QuitButton
@onready var _music_slider: HSlider = $Root/Layout/Options/MusicSlider
@onready var _ambience_slider: HSlider = $Root/Layout/Options/AmbienceSlider
@onready var _sfx_slider: HSlider = $Root/Layout/Options/SfxSlider
@onready var _ui_slider: HSlider = $Root/Layout/Options/UiSlider
@onready var _reduce_effects: CheckBox = $Root/Layout/Options/ReduceEffects


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.visible = false

	_setup_slider(_music_slider, &"Music")
	_setup_slider(_ambience_slider, &"Ambience")
	_setup_slider(_sfx_slider, &"SFX")
	_setup_slider(_ui_slider, &"UI")

	_reduce_effects.set_pressed_no_signal(GameState.reduce_effects)
	_reduce_effects.toggled.connect(_on_reduce_effects_toggled)

	_resume_button.pressed.connect(_on_resume_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_quit_button.visible = not OS.has_feature("web")

	var focusables: Array[Control] = [
		_resume_button, _menu_button, _quit_button,
		_music_slider, _ambience_slider, _sfx_slider, _ui_slider, _reduce_effects,
	]
	for control: Control in focusables:
		control.focus_entered.connect(_on_focus_entered)

	AssetLib.apply_button_frame([_resume_button, _menu_button, _quit_button])
	AssetLib.apply_check_icons(_reduce_effects)


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled or not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if _root.visible:
		_close()
	else:
		_open()


## Bloque la pause pendant la séquence de fin.
func set_enabled(value: bool) -> void:
	_enabled = value
	if not value and _root.visible:
		_close()


func _open() -> void:
	_root.visible = true
	get_tree().paused = true
	_silent_focus = true
	_resume_button.grab_focus()
	_silent_focus = false
	AudioManager.play_ui()


func _close() -> void:
	_root.visible = false
	get_tree().paused = false
	resumed.emit()


func _setup_slider(slider: HSlider, bus_name: StringName) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus < 0:
		slider.editable = false
		return
	if not _base_volumes.has(bus_name):
		_base_volumes[bus_name] = AudioServer.get_bus_volume_db(bus)
		_levels[bus_name] = 1.0
	slider.set_value_no_signal(float(_levels[bus_name]))
	slider.value_changed.connect(_on_volume_changed.bind(bus_name))


func _on_volume_changed(value: float, bus_name: StringName) -> void:
	_levels[bus_name] = value
	var bus: int = AudioServer.get_bus_index(bus_name)
	var base_db: float = float(_base_volumes[bus_name])
	AudioServer.set_bus_mute(bus, value <= 0.0)
	AudioServer.set_bus_volume_db(bus, base_db + linear_to_db(maxf(value, 0.001)))


func _on_focus_entered() -> void:
	if not _silent_focus:
		AudioManager.play_ui()


func _on_reduce_effects_toggled(enabled: bool) -> void:
	GameState.set_reduce_effects(enabled)
	AudioManager.play_ui()


func _on_resume_pressed() -> void:
	AudioManager.play_ui()
	_close()


func _on_menu_pressed() -> void:
	AudioManager.play_ui()
	get_tree().paused = false
	AudioManager.stop_all()
	get_tree().change_scene_to_file(main_menu_path)


func _on_quit_pressed() -> void:
	get_tree().quit()
