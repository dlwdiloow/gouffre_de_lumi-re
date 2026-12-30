class_name MainMenu
extends Control
## Écran titre.

const SILHOUETTE_CELL: Vector2i = Vector2i(16, 24)

## Scène du niveau.
@export var level_path: String = "res://scenes/level_gouffre.tscn"

var _silent_focus: bool = true
var _starting: bool = false

@onready var _background: ColorRect = $Background
@onready var _background_texture: TextureRect = $BackgroundTexture
@onready var _ash: CPUParticles2D = $Ash
@onready var _title_fallback: Label = $TitleFallback
@onready var _logo: TextureRect = $Logo
@onready var _play_button: Button = $Buttons/PlayButton
@onready var _quit_button: Button = $Buttons/QuitButton
@onready var _silhouette: Node2D = $Silhouette
@onready var _silhouette_placeholder: Polygon2D = $Silhouette/Placeholder


func _ready() -> void:
	get_tree().paused = false
	AudioManager.stop_all()
	_setup_assets()

	_play_button.pressed.connect(_on_play_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_quit_button.visible = not OS.has_feature("web")
	_play_button.focus_entered.connect(_on_focus_entered)
	_quit_button.focus_entered.connect(_on_focus_entered)
	_play_button.grab_focus()
	_silent_focus = false


func _setup_assets() -> void:
	AssetLib.apply_texture(_background_texture, _background, "bg_abyss.png")
	AssetLib.apply_texture(_logo, _title_fallback, "ui_title_logo.png")

	AssetLib.apply_particles(_ash, "ash_particle.png", 4)
	AssetLib.apply_button_frame([_play_button, _quit_button])

	_setup_silhouette()


func _setup_silhouette() -> void:
	var frames: SpriteFrames = AssetLib.build_frames("player_silhouette.png", SILHOUETTE_CELL, {
		"idle": {"row": 0, "count": 4, "fps": 4.0, "loop": true},
	})
	if frames == null or not frames.has_animation(&"idle"):
		return
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	_silhouette.add_child(sprite)
	sprite.play(&"idle")
	_silhouette_placeholder.visible = false


func _on_focus_entered() -> void:
	if not _silent_focus:
		AudioManager.play_ui()


func _on_play_pressed() -> void:
	if _starting:
		return
	_starting = true
	AudioManager.play_ui()
	GameState.reset_run()
	get_tree().change_scene_to_file(level_path)


func _on_quit_pressed() -> void:
	get_tree().quit()
