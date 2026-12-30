class_name AnxietyWaveEmitter
extends Node2D
## Onde d'anxiété : avertit, puis émet un anneau qui repousse vers le bas.

signal pulse_warning()
signal pulse_emitted()

const RING_SEGMENTS: int = 32
const PREVIEW_COLOR: Color = Color(0.62, 0.36, 0.58, 0.35)

## Intervalle entre deux ondes (s).
@export var period: float = 4.0
## Décalage avant la première onde (s).
@export var start_offset: float = 0.0
## Durée de l'avertissement avant l'émission (s).
@export var warning_time: float = 1.2
## Rayon maximal de l'anneau (px).
@export var max_radius: float = 80.0
## Vitesse d'expansion (px/s).
@export var expand_speed: float = 90.0
## Épaisseur de la bande dangereuse (px).
@export var ring_thickness: float = 6.0
## Force du recul vers le bas (px/s).
@export var knockback_force: float = 260.0

var _countdown: float = 0.0
var _radius: float = 0.0
var _active: bool = false
var _warned: bool = false
var _has_hit: bool = false
## Partie dessinée de l'image de l'anneau : son bord doit suivre la zone dangereuse.
var _ring_drawn: Rect2 = Rect2()

@onready var _source: Polygon2D = $SourcePlaceholder
@onready var _ring: Node2D = $Ring
@onready var _ring_placeholder: Polygon2D = $Ring/Placeholder
@onready var _ring_sprite: Sprite2D = $Ring/Sprite
@onready var _wave_area: Area2D = $WaveArea
@onready var _wave_collision: CollisionShape2D = $WaveArea/CollisionShape2D
@onready var _audio: AudioStreamPlayer2D = $PulseAudio


func _ready() -> void:
	var shape := CircleShape2D.new()
	shape.radius = max_radius
	_wave_collision.shape = shape

	if AssetLib.apply_texture(_ring_sprite, _ring_placeholder, "anxiety_wave.png"):
		_ring_drawn = AssetLib.drawn_rect(_ring_sprite.texture)
	var stream: AudioStream = AssetLib.load_sfx("sfx_anxiety_pulse", 1.0, 1.0)
	if stream != null:
		_audio.stream = stream

	_ring.visible = false
	_countdown = warning_time + maxf(start_offset, 0.0)


func _physics_process(delta: float) -> void:
	_countdown -= delta
	if not _warned and _countdown <= warning_time:
		_start_warning()
	if _countdown <= 0.0:
		_emit_wave()
	if _active:
		_process_wave(delta)
	_update_source()


func _draw() -> void:
	# Portée annoncée pendant l'avertissement.
	if _warned:
		draw_arc(Vector2.ZERO, max_radius, 0.0, TAU, RING_SEGMENTS, PREVIEW_COLOR, 1.0)


func _start_warning() -> void:
	_warned = true
	if _audio.stream != null:
		_audio.play()
	queue_redraw()
	pulse_warning.emit()


func _emit_wave() -> void:
	_countdown += maxf(period, warning_time)
	_warned = false
	_active = true
	_has_hit = false
	_radius = 0.0
	_ring.visible = true
	_ring.modulate.a = 1.0
	queue_redraw()
	pulse_emitted.emit()


func _process_wave(delta: float) -> void:
	_radius = minf(_radius + expand_speed * delta, max_radius)
	_update_ring()
	if not _has_hit:
		_check_hit()
	if _radius >= max_radius:
		_active = false
		_ring.visible = false


## Touche le joueur seulement si son corps croise la bande de l'anneau.
func _check_hit() -> void:
	var half: Vector2 = Player.BODY_SIZE * 0.5
	for body: Node2D in _wave_area.get_overlapping_bodies():
		if not body is Player:
			continue
		var offset: Vector2 = (body.global_position - global_position).abs()
		var nearest: float = (offset - half).max(Vector2.ZERO).length()
		var farthest: float = (offset + half).length()
		if nearest <= _radius and farthest >= _radius - ring_thickness:
			_has_hit = true
			(body as Player).apply_knockback(Vector2(0.0, knockback_force))


func _update_ring() -> void:
	var outer: float = maxf(_radius, 1.0)
	var inner: float = maxf(_radius - ring_thickness, 0.5)
	var points := PackedVector2Array()
	points.append_array(AssetLib.circle_points(outer, RING_SEGMENTS))
	points.append_array(AssetLib.circle_points(inner, RING_SEGMENTS))

	var quads: Array = []
	for index: int in RING_SEGMENTS:
		var next: int = (index + 1) % RING_SEGMENTS
		quads.append(PackedInt32Array([index, next, next + RING_SEGMENTS, index + RING_SEGMENTS]))
	_ring_placeholder.polygon = points
	_ring_placeholder.polygons = quads

	if _ring_sprite.texture != null:
		var middle: Vector2 = Vector2(_ring_sprite.texture.get_size()) * 0.5
		_ring_sprite.scale = Vector2.ONE * (outer * 2.0 / _ring_drawn.size.x)
		_ring_sprite.position = (middle - _ring_drawn.get_center()) * _ring_sprite.scale

	# L'anneau s'efface en fin de course.
	_ring.modulate.a = 1.0 - smoothstep(0.75, 1.0, _radius / max_radius) * 0.6


func _update_source() -> void:
	if not _warned:
		_source.scale = Vector2.ONE
		_source.modulate = Color.WHITE
		return
	var progress: float = clampf(1.0 - _countdown / maxf(warning_time, 0.01), 0.0, 1.0)
	var beat: float = 0.0
	if not GameState.reduce_effects:
		beat = absf(sin(progress * progress * PI * 6.0)) * 0.2
	_source.scale = Vector2.ONE * (1.0 + progress * 0.4 + beat)
	_source.modulate = Color.WHITE.lerp(Color(1.6, 1.1, 1.5), progress)
