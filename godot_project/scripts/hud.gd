class_name Hud
extends CanvasLayer
## Indicateur discret de la charge de dash.

const READY_TINT: Color = Color(1.0, 1.0, 1.0, 1.0)
const EMPTY_TINT: Color = Color(0.35, 0.38, 0.55, 0.6)
const DISABLED_TINT: Color = Color(0.45, 0.3, 0.45, 0.85)
const STILL_SPEED: float = 5.0
const FADE_SPEED: float = 3.0

## Opacité quand la charge est pleine et le joueur immobile.
@export var idle_alpha: float = 0.35
## Immobilité nécessaire avant d'estomper l'indicateur (s).
@export var idle_delay: float = 1.5

var _player: Player
var _state: int = Player.DashState.READY
var _still_time: float = 0.0
## Une icône par état, dans l'ordre de Player.DashState : pleine, vide, désactivée.
var _icons: Array[Texture2D] = []

@onready var _charge: Control = $DashCharge
@onready var _placeholder: ColorRect = $DashCharge/Placeholder
@onready var _icon: TextureRect = $DashCharge/Icon


func _ready() -> void:
	_icons = AssetLib.load_cells("ui_dash_charge.png", 3, 1)
	_placeholder.visible = _icons.is_empty()
	_apply_state()


func bind_player(player: Player) -> void:
	_player = player
	_player.dash_state_changed.connect(_on_dash_state_changed)
	_on_dash_state_changed(_player.get_dash_state())


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if _state == Player.DashState.READY and _player.velocity.length() < STILL_SPEED:
		_still_time += delta
	else:
		_still_time = 0.0
	var goal: float = idle_alpha if _still_time >= idle_delay else 1.0
	_charge.modulate.a = move_toward(_charge.modulate.a, goal, FADE_SPEED * delta)


func _on_dash_state_changed(state: int) -> void:
	_state = state
	_still_time = 0.0
	_charge.modulate.a = 1.0
	_apply_state()


func _apply_state() -> void:
	var tint: Color = READY_TINT
	if _state == Player.DashState.EMPTY:
		tint = EMPTY_TINT
	elif _state == Player.DashState.DISABLED:
		tint = DISABLED_TINT
	_placeholder.self_modulate = tint
	if not _icons.is_empty():
		_icon.texture = _icons[_state]
