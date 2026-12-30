class_name Player
extends CharacterBody2D
## La Silhouette : mouvement, saut, parois, dash de lumière et recul.

signal dash_state_changed(state: int)
signal jumped()
signal dashed(direction: Vector2)
signal landed(fall_distance: float)
signal knocked_back()
signal respawned()

enum DashState { READY, EMPTY, DISABLED }

const BODY_SIZE: Vector2 = Vector2(8, 14)
## Diamètre du halo au départ, quelle que soit la taille de son image (px).
const HALO_SIZE: float = 64.0
const SPRITE_CELL: Vector2i = Vector2i(16, 24)
const WALL_PROBE: float = 1.5
const KNOCKBACK_LOCK_TIME: float = 0.18
const FLOOR_RECOIL_RATIO: float = 0.5
const HEARTBEAT_COOLDOWN: float = 1.5
const HURT_TIME: float = 0.35
const BREATHE_DELAY: float = 2.0
const STEP_INTERVAL: float = 0.28
const HALO_MAX_GROWTH: float = 2.2

## Vitesse de course maximale (px/s).
@export var move_speed: float = 90.0
## Accélération horizontale (px/s²).
@export var acceleration: float = 900.0
## Décélération horizontale (px/s²).
@export var deceleration: float = 1100.0
## Gravité (px/s²).
@export var gravity: float = 700.0
## Vitesse de chute maximale (px/s).
@export var max_fall_speed: float = 260.0
## Impulsion verticale du saut (négative = vers le haut).
@export var jump_velocity: float = -230.0
## Part de vitesse conservée quand le saut est relâché tôt.
@export var jump_cut_factor: float = 0.45
## Délai de saut après avoir quitté un rebord (s).
@export var coyote_time: float = 0.12
## Mémoire de l'appui de saut avant l'atterrissage (s).
@export var jump_buffer_time: float = 0.1
## Vitesse de glissade contre une paroi (px/s).
@export var wall_slide_speed: float = 40.0
## Impulsion du wall jump (x à l'opposé de la paroi).
@export var wall_jump_velocity: Vector2 = Vector2(130, -220)
## Verrouillage horizontal après un wall jump (s).
@export var wall_jump_lock_time: float = 0.14
## Vitesse du dash (px/s).
@export var dash_speed: float = 280.0
## Durée du dash (s).
@export var dash_duration: float = 0.16
## Invulnérabilité après un recul (s).
@export var knockback_invulnerability: float = 0.6
## Multiplicateur de gravité en zone de lourdeur.
@export var heavy_gravity_factor: float = 1.25
## Multiplicateur de vitesse en zone de lourdeur.
@export var heavy_speed_factor: float = 0.6
## Intensité du halo au fond du gouffre.
@export var halo_energy_bottom: float = 1.15
## Intensité du halo au sommet, où tout est déjà clair.
@export var halo_energy_top: float = 0.2
## Hauteur de chute à partir de laquelle le cœur bat (px).
@export var hard_fall_distance: float = 96.0

var _control_enabled: bool = true
var _dash_ready: bool = true
var _dash_direction: Vector2 = Vector2.RIGHT
var _dash_time: float = 0.0
var _last_dash_state: int = DashState.READY
var _heavy_count: int = 0
var _facing: float = 1.0
var _jumping: bool = false
var _coyote_left: float = 0.0
var _buffer_left: float = 0.0
var _wall_coyote_left: float = 0.0
var _last_wall_side: float = 0.0
var _lock_left: float = 0.0
var _invulnerable_left: float = 0.0
var _heartbeat_left: float = 0.0
var _hurt_left: float = 0.0
var _idle_time: float = 0.0
var _step_left: float = 0.0
var _peak_y: float = 0.0
var _wall_sliding: bool = false
var _halo_base_scale: float = 1.0

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _scarf_trail: CPUParticles2D = $ScarfTrail
@onready var _visual: Node2D = $Visual
@onready var _placeholder: Polygon2D = $Visual/Placeholder
@onready var _scarf_placeholder: Polygon2D = $Visual/ScarfPlaceholder
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _halo: PointLight2D = $Halo
@onready var _step_audio: AudioStreamPlayer2D = $Step
@onready var _jump_audio: AudioStreamPlayer2D = $Jump
@onready var _land_audio: AudioStreamPlayer2D = $Land
@onready var _wall_audio: AudioStreamPlayer2D = $WallSlide
@onready var _dash_audio: AudioStreamPlayer2D = $Dash
@onready var _heartbeat_audio: AudioStreamPlayer = $Heartbeat


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = BODY_SIZE
	_collision.shape = shape
	_peak_y = global_position.y
	_halo_base_scale = _halo.texture_scale
	_setup_visuals()
	_setup_audio()
	_sprite.frame_changed.connect(_on_sprite_frame_changed)


func _physics_process(delta: float) -> void:
	_tick_timers(delta)

	var direction_input: Vector2 = Vector2.ZERO
	if _control_enabled:
		direction_input = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		if Input.is_action_just_pressed(&"jump"):
			_buffer_left = jump_buffer_time
		if Input.is_action_just_pressed(&"dash"):
			_try_dash(direction_input)

	var was_on_floor: bool = is_on_floor()
	var was_dashing: bool = _dash_time > 0.0
	if was_dashing:
		_process_dash(delta)
	else:
		_process_movement(direction_input.x, delta)

	move_and_slide()

	if was_dashing and _dash_time <= 0.0 and not _jumping:
		velocity = _dash_direction * move_speed

	_after_move(was_on_floor)
	_update_visuals(direction_input.x, delta)
	_update_halo(delta)
	_notify_dash_state()


## Recul vers le bas infligé par les ondes et les Regards.
func apply_knockback(force: Vector2) -> void:
	if _invulnerable_left > 0.0 or not _control_enabled:
		return
	_invulnerable_left = knockback_invulnerability
	_hurt_left = HURT_TIME
	_dash_time = 0.0
	_jumping = false
	_buffer_left = 0.0
	_coyote_left = 0.0
	_lock_left = KNOCKBACK_LOCK_TIME
	velocity = force
	# Sur un appui, la poussée vers le bas devient un recul qui déséquilibre.
	if is_on_floor() and absf(force.x) < 1.0:
		velocity.x = -_facing * absf(force.y) * FLOOR_RECOIL_RATIO
	_play_heartbeat()
	knocked_back.emit()


## Rend la charge ; true seulement si elle était vide.
func refill_dash() -> bool:
	if _dash_ready:
		return false
	_dash_ready = true
	_notify_dash_state()
	return true


func enter_heaviness() -> void:
	_heavy_count += 1
	_dash_time = 0.0
	_notify_dash_state()


func exit_heaviness() -> void:
	_heavy_count = maxi(_heavy_count - 1, 0)
	_notify_dash_state()


func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_dash_time = 0.0
	_dash_ready = true
	_jumping = false
	_buffer_left = 0.0
	_coyote_left = 0.0
	_wall_coyote_left = 0.0
	_lock_left = 0.0
	_invulnerable_left = 0.0
	_hurt_left = 0.0
	_peak_y = pos.y
	_scarf_trail.restart()
	_visual.modulate.a = 0.0
	create_tween().tween_property(_visual, "modulate:a", 1.0, 0.6)
	_notify_dash_state()
	respawned.emit()


func set_control_enabled(enabled: bool) -> void:
	_control_enabled = enabled
	if not enabled:
		_buffer_left = 0.0
		_jumping = false


func get_dash_state() -> int:
	if _heavy_count > 0:
		return DashState.DISABLED
	return DashState.READY if _dash_ready else DashState.EMPTY


func _setup_visuals() -> void:
	var frames: SpriteFrames = AssetLib.build_frames("player_silhouette.png", SPRITE_CELL, {
		"idle": {"row": 0, "count": 4, "fps": 4.0, "loop": true},
		"run": {"row": 1, "count": 6, "fps": 12.0, "loop": true},
		"jump": {"row": 2, "count": 2, "fps": 8.0, "loop": false},
		"fall": {"row": 3, "count": 2, "fps": 8.0, "loop": true},
		"wall_slide": {"row": 4, "count": 2, "fps": 6.0, "loop": true},
		"dash": {"row": 5, "count": 3, "fps": 18.0, "loop": false},
		"hurt": {"row": 6, "count": 2, "fps": 8.0, "loop": false},
		"breathe": {"row": 7, "count": 4, "fps": 3.0, "loop": true},
	})
	if frames != null:
		_sprite.sprite_frames = frames
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"idle"):
		_placeholder.visible = false
		_scarf_placeholder.visible = false
		_sprite.play(&"idle")

	AssetLib.apply_particles(_scarf_trail, "player_scarf_particle.png", 4)

	var halo_texture: Texture2D = AssetLib.load_texture("player_halo.png")
	if halo_texture != null:
		_halo.texture = halo_texture
		_halo.texture_scale *= HALO_SIZE / float(halo_texture.get_width())
	elif _halo.texture == null:
		_halo.texture = AssetLib.radial_texture(int(HALO_SIZE))


func _setup_audio() -> void:
	_set_stream(_step_audio, AssetLib.load_sfx("sfx_step_stone", 1.08, 2.0))
	_set_stream(_jump_audio, AssetLib.load_sfx("sfx_jump", 1.05, 1.5))
	_set_stream(_land_audio, AssetLib.load_sfx("sfx_land", 1.08, 2.0))
	_set_stream(_dash_audio, AssetLib.load_sfx("sfx_dash", 1.05, 1.5))

	var slide: AudioStream = AssetLib.load_sound("res://audio/sfx/sfx_wall_slide.wav")
	if slide is AudioStreamWAV:
		var wav := slide as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_set_stream(_wall_audio, slide)

	var heartbeat: AudioStream = AssetLib.load_sfx("sfx_heartbeat_hit", 1.0, 1.0)
	if heartbeat != null:
		_heartbeat_audio.stream = heartbeat


func _set_stream(player: AudioStreamPlayer2D, stream: AudioStream) -> void:
	if stream != null:
		player.stream = stream


func _play_sound(player: AudioStreamPlayer2D) -> void:
	if player.stream != null:
		player.play()


func _play_heartbeat() -> void:
	if _heartbeat_left > 0.0 or _heartbeat_audio.stream == null:
		return
	_heartbeat_left = HEARTBEAT_COOLDOWN
	_heartbeat_audio.play()


func _tick_timers(delta: float) -> void:
	_coyote_left = maxf(_coyote_left - delta, 0.0)
	_buffer_left = maxf(_buffer_left - delta, 0.0)
	_wall_coyote_left = maxf(_wall_coyote_left - delta, 0.0)
	_lock_left = maxf(_lock_left - delta, 0.0)
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_heartbeat_left = maxf(_heartbeat_left - delta, 0.0)
	_hurt_left = maxf(_hurt_left - delta, 0.0)


func _try_dash(direction_input: Vector2) -> void:
	if not _dash_ready or _heavy_count > 0 or _dash_time > 0.0:
		return
	var direction: Vector2 = direction_input
	if direction.length() < 0.3:
		direction = Vector2(_facing, 0.0)
	# Visée ramenée aux 8 directions.
	_dash_direction = Vector2.from_angle(snappedf(direction.angle(), PI / 4.0))
	_dash_time = dash_duration
	_dash_ready = false
	_jumping = false
	_lock_left = 0.0
	_hurt_left = 0.0
	if absf(_dash_direction.x) > 0.1:
		_facing = signf(_dash_direction.x)
	_play_sound(_dash_audio)
	dashed.emit(_dash_direction)


func _process_dash(delta: float) -> void:
	_wall_sliding = false
	# Un saut depuis le sol interrompt le dash.
	if _buffer_left > 0.0 and _coyote_left > 0.0:
		_dash_time = 0.0
		_jump()
		return
	_dash_time = maxf(_dash_time - delta, 0.0)
	velocity = _dash_direction * dash_speed


func _process_movement(input_x: float, delta: float) -> void:
	var heavy: bool = _heavy_count > 0

	if _lock_left <= 0.0:
		var speed: float = move_speed * (heavy_speed_factor if heavy else 1.0)
		var rate: float = acceleration if not is_zero_approx(input_x) else deceleration
		velocity.x = move_toward(velocity.x, input_x * speed, rate * delta)
		if not is_zero_approx(input_x):
			_facing = signf(input_x)

	var fall_acceleration: float = gravity * (heavy_gravity_factor if heavy else 1.0)
	if velocity.y < max_fall_speed:
		velocity.y = minf(velocity.y + fall_acceleration * delta, max_fall_speed)
	else:
		velocity.y = move_toward(velocity.y, max_fall_speed, fall_acceleration * delta)

	var wall_side: float = 0.0 if is_on_floor() else _get_wall_side()
	if wall_side != 0.0:
		_last_wall_side = wall_side
		_wall_coyote_left = coyote_time

	_wall_sliding = wall_side != 0.0 and velocity.y > 0.0 and input_x * wall_side > 0.0
	if _wall_sliding:
		velocity.y = minf(velocity.y, wall_slide_speed)

	if _buffer_left > 0.0:
		if _coyote_left > 0.0:
			_jump()
		elif _wall_coyote_left > 0.0:
			_wall_jump()

	if _jumping and _control_enabled and velocity.y < 0.0 and not Input.is_action_pressed(&"jump"):
		velocity.y *= jump_cut_factor
		_jumping = false
	elif velocity.y >= 0.0:
		_jumping = false


## Côté de la paroi touchée : -1 à gauche, 1 à droite, 0 sinon.
func _get_wall_side() -> float:
	if test_move(global_transform, Vector2(-WALL_PROBE, 0.0)):
		return -1.0
	if test_move(global_transform, Vector2(WALL_PROBE, 0.0)):
		return 1.0
	return 0.0


func _jump() -> void:
	velocity.y = jump_velocity
	_jumping = true
	_buffer_left = 0.0
	_coyote_left = 0.0
	_play_sound(_jump_audio)
	jumped.emit()


func _wall_jump() -> void:
	velocity = Vector2(-_last_wall_side * wall_jump_velocity.x, wall_jump_velocity.y)
	_facing = -_last_wall_side
	_lock_left = wall_jump_lock_time
	_jumping = true
	_wall_sliding = false
	_buffer_left = 0.0
	_wall_coyote_left = 0.0
	_play_sound(_jump_audio)
	jumped.emit()


func _after_move(was_on_floor: bool) -> void:
	if is_on_floor():
		if not was_on_floor:
			_on_landed(maxf(global_position.y - _peak_y, 0.0))
		_peak_y = global_position.y
		if not _jumping:
			_coyote_left = coyote_time
		if _dash_time <= 0.0:
			_dash_ready = true
	elif _wall_sliding:
		_peak_y = global_position.y
	else:
		_peak_y = minf(_peak_y, global_position.y)


func _on_landed(fall_distance: float) -> void:
	if fall_distance > 4.0:
		_play_sound(_land_audio)
	if fall_distance > hard_fall_distance:
		_hurt_left = HURT_TIME
		_play_heartbeat()
	landed.emit(fall_distance)


func _update_visuals(input_x: float, delta: float) -> void:
	_visual.scale.x = _facing
	var moving: bool = velocity.length() > 20.0

	if is_on_floor() and not moving and is_zero_approx(input_x):
		_idle_time += delta
	else:
		_idle_time = 0.0

	# Écharpe : elle s'étire et se soulève avec la vitesse.
	_scarf_trail.emitting = moving
	if moving:
		_scarf_trail.direction = -velocity.normalized()
	var stretch: float = 1.0 + clampf(absf(velocity.x) / move_speed, 0.0, 1.5) * 0.4
	var lift: float = clampf(velocity.y / max_fall_speed, -1.0, 1.0) * 0.5
	var weight: float = 1.0 - exp(-14.0 * delta)
	_scarf_placeholder.scale.x = lerpf(_scarf_placeholder.scale.x, stretch, weight)
	_scarf_placeholder.rotation = lerp_angle(_scarf_placeholder.rotation, lift, weight)

	# Clignotement pendant l'invulnérabilité.
	if _invulnerable_left > 0.0:
		var dimmed: bool = not GameState.reduce_effects and int(_invulnerable_left * 16.0) % 2 == 0
		_visual.modulate.a = 0.45 if dimmed else 1.0
	elif _visual.modulate.a < 1.0:
		_visual.modulate.a = minf(_visual.modulate.a + delta * 4.0, 1.0)

	var sliding_sound: bool = _wall_sliding and _wall_audio.stream != null
	if sliding_sound and not _wall_audio.playing:
		_wall_audio.play()
	elif not sliding_sound and _wall_audio.playing:
		_wall_audio.stop()

	_update_animation(delta)


func _update_animation(delta: float) -> void:
	var animation: StringName = &"idle"
	if _hurt_left > 0.0:
		animation = &"hurt"
	elif _dash_time > 0.0:
		animation = &"dash"
	elif _wall_sliding:
		animation = &"wall_slide"
	elif not is_on_floor():
		animation = &"jump" if velocity.y < 0.0 else &"fall"
	elif absf(velocity.x) > 8.0:
		animation = &"run"
	elif _idle_time > BREATHE_DELAY:
		animation = &"breathe"
	_play_animation(animation)

	# Sans spritesheet, les pas suivent un minuteur.
	if animation == &"run" and not _has_animation(&"run"):
		_step_left -= delta
		if _step_left <= 0.0:
			_step_left = STEP_INTERVAL
			_play_sound(_step_audio)
	else:
		_step_left = 0.0


func _has_animation(animation: StringName) -> bool:
	return _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation)


func _play_animation(animation: StringName) -> void:
	if not _has_animation(animation):
		return
	var stopped_loop: bool = not _sprite.is_playing() and _sprite.sprite_frames.get_animation_loop(animation)
	if _sprite.animation != animation or stopped_loop:
		_sprite.play(animation)


func _on_sprite_frame_changed() -> void:
	# Images de contact de la course.
	if _sprite.animation == &"run" and _sprite.frame % 3 == 0:
		_play_sound(_step_audio)


func _update_halo(delta: float) -> void:
	var ratio: float = GameState.height_ratio
	var target: float = _halo_base_scale * lerpf(1.0, HALO_MAX_GROWTH, ratio)
	_halo.texture_scale = lerpf(_halo.texture_scale, target, 1.0 - exp(-2.0 * delta))
	_halo.energy = lerpf(halo_energy_bottom, halo_energy_top, smoothstep(0.62, 0.82, ratio))


func _notify_dash_state() -> void:
	var state: int = get_dash_state()
	if state == _last_dash_state:
		return
	_last_dash_state = state
	dash_state_changed.emit(state)
