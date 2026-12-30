class_name HeightAtmosphere
extends Node2D
## Ambiance visuelle selon la hauteur : fonds, teinte, cendres et rayons.

const HESITATION_START: float = 0.25
const LIGHT_START: float = 0.75
const SMOOTHING: float = 2.0
const RAY_SWAY: float = 0.04
## Longueur d'un rayon : dépasse l'écran en haut et en bas, même incliné (px).
const RAY_LENGTH: float = 260.0

## Teinte au fond du gouffre.
@export var color_bottom: Color = Color(0.78, 0.82, 1.0)
## Teinte à mi-hauteur.
@export var color_middle: Color = Color(0.8, 0.8, 0.85)
## Teinte au sommet.
@export var color_top: Color = Color(1.0, 0.97, 0.9)
## Demi-largeur des fondus entre zones (part de la hauteur).
@export var transition_width: float = 0.08

var _ratio: float = 0.0
var _time: float = 0.0
var _ray_rotations: Array[float] = []

@onready var _modulate: CanvasModulate = $CanvasModulate
@onready var _abyss: Parallax2D = $Backgrounds/Abyss
@onready var _hesitation: Parallax2D = $Backgrounds/Hesitation
@onready var _light_well: Parallax2D = $Backgrounds/LightWell
@onready var _ash: CPUParticles2D = $AshParticles
@onready var _god_rays: Node2D = $GodRays
@onready var _rays: Array[Node2D] = [$GodRays/Ray1, $GodRays/Ray2]


func _ready() -> void:
	# Après la caméra, pour suivre sa position à jour.
	process_priority = 10
	_setup_background(_abyss, "bg_abyss.png")
	_setup_background(_hesitation, "bg_hesitation.png")
	_setup_background(_light_well, "bg_light_well.png")
	_setup_rays()

	AssetLib.apply_particles(_ash, "ash_particle.png", 4)

	_ratio = GameState.height_ratio
	_apply_atmosphere()


func _process(delta: float) -> void:
	_time += delta
	_ratio = lerpf(_ratio, GameState.height_ratio, 1.0 - exp(-SMOOTHING * delta))
	_follow_camera()
	_apply_atmosphere()
	_sway_rays()


func _setup_background(layer: Parallax2D, file_name: String) -> void:
	var sprite: Sprite2D = layer.get_node("Sprite") as Sprite2D
	var placeholder: ColorRect = layer.get_node("Placeholder") as ColorRect
	if not AssetLib.apply_texture(sprite, placeholder, file_name):
		return
	var texture_height: float = float(sprite.texture.get_height())
	sprite.centered = false
	layer.repeat_size = Vector2(layer.repeat_size.x, texture_height)
	var needed: int = ceili(get_viewport_rect().size.y / texture_height) + 2
	layer.repeat_times = maxi(layer.repeat_times, needed)


func _setup_rays() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for ray: Node2D in _rays:
		var placeholder: Polygon2D = ray.get_node("Placeholder") as Polygon2D
		var sprite: Sprite2D = ray.get_node("Sprite") as Sprite2D
		placeholder.material = additive
		sprite.material = additive
		if AssetLib.apply_texture(sprite, placeholder, "god_ray.png"):
			sprite.scale = Vector2.ONE * (RAY_LENGTH / float(sprite.texture.get_height()))
		_ray_rotations.append(ray.rotation)


func _follow_camera() -> void:
	var camera: Camera2D = get_viewport().get_camera_2d()
	if camera == null:
		return
	var center: Vector2 = camera.get_screen_center_position()
	_ash.global_position = center
	_god_rays.global_position = center


func _apply_atmosphere() -> void:
	var to_hesitation: float = _zone_blend(HESITATION_START)
	var to_light: float = _zone_blend(LIGHT_START)

	# Les fonds sont empilés : chacun recouvre le précédent en apparaissant.
	_abyss.visible = to_hesitation < 1.0
	_hesitation.visible = to_hesitation > 0.0 and to_light < 1.0
	_hesitation.modulate.a = to_hesitation
	_light_well.visible = to_light > 0.0
	_light_well.modulate.a = to_light

	if _ratio < 0.5:
		_modulate.color = color_bottom.lerp(color_middle, _ratio * 2.0)
	else:
		_modulate.color = color_middle.lerp(color_top, (_ratio - 0.5) * 2.0)

	_ash.modulate.a = 1.0 - smoothstep(HESITATION_START, LIGHT_START, _ratio)
	_ash.emitting = _ratio < LIGHT_START

	var ray_strength: float = smoothstep(LIGHT_START, LIGHT_START + maxf(transition_width, 0.01), _ratio)
	_god_rays.visible = ray_strength > 0.0
	_god_rays.modulate.a = ray_strength


func _zone_blend(threshold: float) -> float:
	var half_width: float = maxf(transition_width, 0.01)
	return smoothstep(threshold - half_width, threshold + half_width, _ratio)


func _sway_rays() -> void:
	if not _god_rays.visible:
		return
	var amplitude: float = 0.0 if GameState.reduce_effects else RAY_SWAY
	for index: int in _rays.size():
		var phase: float = _time * 0.4 + float(index) * PI * 0.7
		_rays[index].rotation = _ray_rotations[index] + sin(phase) * amplitude
