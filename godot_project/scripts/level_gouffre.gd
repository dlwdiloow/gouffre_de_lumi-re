class_name LevelGouffre
extends Node2D
## Le gouffre : géométrie, éléments, et liens entre joueur, caméra, interface et audio.

## Façon d'habiller un bloc avec les tuiles.
enum Look { LEDGE, PILLAR, FLOOR, WALL_LEFT, WALL_RIGHT }

const DOUBT_SCENE: PackedScene = preload("res://scenes/doubt_platform.tscn")
const WAVE_SCENE: PackedScene = preload("res://scenes/anxiety_wave_emitter.tscn")
const GAZE_SCENE: PackedScene = preload("res://scenes/gaze_beam.tscn")
const HEAVINESS_SCENE: PackedScene = preload("res://scenes/heaviness_zone.tscn")
const SPARK_SCENE: PackedScene = preload("res://scenes/hope_spark.tscn")
const CHECKPOINT_SCENE: PackedScene = preload("res://scenes/breathing_checkpoint.tscn")

const WALL_THICKNESS: float = 16.0
const WALL_TOP_MARGIN: float = 240.0
const FLOOR_THICKNESS: float = 32.0
const PLATFORM_SIZE: Vector2 = Vector2(48, 8)
const TILE_SIZE: float = 16.0
const FINAL_CLEARANCE: float = 24.0
const KNOCKBACK_SHAKE: float = 3.0
## Force des petites lumières dans la zone dorée, déjà très claire.
const BRIGHT_ZONE_LIGHT: float = 0.35
const ZONE_COLORS: Array[Color] = [Color("1e2738"), Color("3a4660"), Color("e8b864")]
const TILESETS: Array[String] = ["tileset_abyss.png", "tileset_hesitation.png", "tileset_light_well.png"]
## Disposition des trois tilesets (colonne, ligne) : bloc plein de 3 × 3 tuiles en haut à gauche, corniche fine
## (gauche, milieu, droite), puis variantes de remplissage sur la dernière ligne.
const LEDGE_TILES: Vector2i = Vector2i(3, 2)
const FILL_ROW: int = 3
const FILL_COUNT: int = 6

## Montées entre les points fixes : chaque x est une corniche, réparties à intervalles égaux.
## Écarts : 30 px au plus, 22,5 px dans la section qui contient la lourdeur.
const SECTIONS: Array[Dictionary] = [
	# Le Silence : premiers sauts jusqu'à la cheminée.
	{"from": 0.0, "to": -150.0, "xs": [72, 128, 184, 216], "doubt": []},
	{"from": -284.0, "to": -432.0, "xs": [216, 256, 208, 152], "doubt": []},
	# Découverte du dash et des étincelles.
	{"from": -432.0, "to": -900.0, "xs": [152, 208, 256, 216, 160, 104, 56, 104, 160, 216, 264, 216, 160, 120, 168], "doubt": []},
	# L'Hésitation : doute et premières ondes.
	{"from": -900.0, "to": -1512.0, "xs": [168, 112, 64, 112, 168, 224, 264, 216, 160, 104, 56, 96, 152, 208, 256, 208, 160, 112, 64, 56], "doubt": [2, 7, 11, 16]},
	{"from": -1512.0, "to": -2088.0, "xs": [152, 208, 264, 216, 160, 104, 64, 112, 168, 224, 264, 208, 152, 96, 56, 104, 160, 216, 264], "doubt": [3, 6, 10, 14, 17]},
	{"from": -2088.0, "to": -2700.0, "xs": [168, 112, 56, 104, 160, 216, 264, 224, 168, 112, 64, 112, 168, 224, 264, 216, 160, 104, 64, 56], "doubt": [1, 5, 9, 13, 17]},
	# Le Puits de Lumière.
	{"from": -2700.0, "to": -3240.0, "xs": [144, 192, 240, 264, 224, 176, 128, 80, 56, 96, 144, 192, 240, 264, 216, 168, 120, 72, 56, 104, 144, 184, 216], "doubt": [4, 10, 16, 20]},
	{"from": -3240.0, "to": -3480.0, "xs": [176, 128, 80, 112, 160, 208, 200], "doubt": []},
]

## Corniches fixes : (x, surface, largeur).
const FIXED_LEDGES: Array[Vector3] = [
	Vector3(160, -150, 96),
	Vector3(160, -284, 48),
	Vector3(160, -3480, 64),
]

## Cheminée du wall jump : piliers pleins (centre et taille).
const PILLARS: Array[Rect2] = [
	Rect2(132, -215, 16, 90),
	Rect2(188, -215, 16, 90),
]

## Paliers à 12, 25, 42, 58, 75 et 90 % de la hauteur.
const CHECKPOINTS: Array[Vector2] = [
	Vector2(96, -432),
	Vector2(224, -900),
	Vector2(96, -1512),
	Vector2(224, -2088),
	Vector2(96, -2700),
	Vector2(224, -3240),
]

const SPARKS: Array[Vector2] = [
	Vector2(184, -560), Vector2(80, -680), Vector2(240, -810),
	Vector2(124, -1090), Vector2(232, -1260),
	Vector2(232, -1640), Vector2(80, -1900),
	Vector2(88, -2200), Vector2(240, -2320), Vector2(100, -2600),
	Vector2(200, -2800), Vector2(90, -3150),
]

## Ondes : (x, y, décalage). Tenues à l'écart des paliers.
const WAVES: Array[Vector3] = [
	Vector3(220, -1200, 0.0),
	Vector3(80, -1340, 2.0),
	Vector3(200, -1720, 1.0),
	Vector3(72, -2380, 0.0),
	Vector3(250, -2540, 2.0),
	Vector3(250, -2860, 1.5),
]

## Regards : [position, angle de départ, angle d'arrivée, décalage].
const GAZES: Array[Array] = [
	[Vector2(304, -1880), 155.0, 205.0, 0.0],
	[Vector2(16, -2280), -25.0, 25.0, 1.0],
	[Vector2(304, -2460), 155.0, 205.0, 3.0],
	[Vector2(16, -3060), -25.0, 25.0, 0.5],
]

## Zones de lourdeur : centre et taille.
const HEAVY_ZONES: Array[Rect2] = [
	Rect2(160, -2960, 288, 144),
]

## Largeur du puits (px).
@export var level_width: float = 320.0
## Distance hors limites avant le filet de sécurité (px).
@export var out_of_bounds_margin: float = 64.0
## Position de départ de la silhouette.
@export var start_position: Vector2 = Vector2(160, -16)

## Une image par zone, vide si elle manque encore.
var _tiles: Array[Texture2D] = []

@onready var _floor: StaticBody2D = $Geometry/Floor
@onready var _wall_left: StaticBody2D = $Geometry/WallLeft
@onready var _wall_right: StaticBody2D = $Geometry/WallRight
@onready var _platforms: Node2D = $Geometry/Platforms
@onready var _checkpoints: Node2D = $Elements/Checkpoints
@onready var _doubts: Node2D = $Elements/DoubtPlatforms
@onready var _heavy_zones: Node2D = $Elements/HeavinessZones
@onready var _sparks: Node2D = $Elements/HopeSparks
@onready var _waves: Node2D = $Elements/WaveEmitters
@onready var _gazes: Node2D = $Elements/GazeBeams
@onready var _final_light: FinalLight = $FinalLight
@onready var _player: Player = $Player
@onready var _camera: PlayerCamera = $PlayerCamera
@onready var _hud: Hud = $Hud
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _ending: EndingScreen = $EndingScreen


func _ready() -> void:
	_load_tiles()
	_build_bounds()
	_build_ledges()
	_spawn_elements()
	_place_final_light()

	GameState.set_start_position(start_position)
	_player.global_position = start_position
	_camera.set_target(_player)
	_hud.bind_player(_player)
	_player.knocked_back.connect(_camera.shake.bind(KNOCKBACK_SHAKE))
	_final_light.reached.connect(_on_final_reached)

	AudioManager.start_level()
	_update_height()


func _physics_process(_delta: float) -> void:
	if _is_out_of_bounds(_player.global_position):
		_player.respawn_at(GameState.last_checkpoint_position)
		_camera.set_target(_player)
	_update_height()


func _update_height() -> void:
	GameState.set_height_from_y(_player.global_position.y)
	AudioManager.set_height(GameState.height_ratio)


func _is_out_of_bounds(pos: Vector2) -> bool:
	var top: float = -GameState.level_height - out_of_bounds_margin
	return (
		pos.x < -out_of_bounds_margin
		or pos.x > level_width + out_of_bounds_margin
		or pos.y > out_of_bounds_margin
		or pos.y < top
	)


func _load_tiles() -> void:
	for file_name: String in TILESETS:
		_tiles.append(AssetLib.load_texture(file_name))


func _build_bounds() -> void:
	var floor_size := Vector2(level_width, FLOOR_THICKNESS)
	_setup_block(_floor, Vector2(level_width * 0.5, FLOOR_THICKNESS * 0.5), floor_size, Look.FLOOR)

	var wall_top: float = -GameState.level_height - WALL_TOP_MARGIN
	var wall_size := Vector2(WALL_THICKNESS, FLOOR_THICKNESS - wall_top)
	var center_y: float = (FLOOR_THICKNESS + wall_top) * 0.5
	_setup_block(_wall_left, Vector2(WALL_THICKNESS * 0.5, center_y), wall_size, Look.WALL_LEFT)
	_setup_block(_wall_right, Vector2(level_width - WALL_THICKNESS * 0.5, center_y), wall_size, Look.WALL_RIGHT)


func _setup_block(body: StaticBody2D, center: Vector2, size: Vector2, look: Look) -> void:
	body.position = center
	var shape := RectangleShape2D.new()
	shape.size = size
	(body.get_node("CollisionShape2D") as CollisionShape2D).shape = shape
	var placeholder: Polygon2D = body.get_node("Placeholder") as Polygon2D
	placeholder.polygon = AssetLib.rect_points(size)
	_apply_tiles(body, placeholder, size, look)


func _build_ledges() -> void:
	for section: Dictionary in SECTIONS:
		var xs: Array = section["xs"]
		var doubts: Array = section["doubt"]
		var from_y: float = section["from"]
		var to_y: float = section["to"]
		var step: float = (from_y - to_y) / float(xs.size() + 1)
		for index: int in xs.size():
			var x: float = float(xs[index])
			var surface: float = roundf(from_y - step * float(index + 1))
			if doubts.has(index):
				_add_doubt_platform(x, surface)
			else:
				_add_ledge(x, surface, PLATFORM_SIZE.x)

	for ledge: Vector3 in FIXED_LEDGES:
		_add_ledge(ledge.x, ledge.y, ledge.z)

	for pillar: Rect2 in PILLARS:
		_add_block(pillar.position, pillar.size, Look.PILLAR)


func _add_ledge(x: float, surface: float, width: float) -> void:
	var size := Vector2(width, PLATFORM_SIZE.y)
	_add_block(Vector2(x, surface + size.y * 0.5), size, Look.LEDGE)


func _add_block(center: Vector2, size: Vector2, look: Look) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0

	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	# Les corniches se traversent par le dessous pour ne jamais bloquer la montée.
	collision.one_way_collision = look == Look.LEDGE
	body.add_child(collision)

	var placeholder := Polygon2D.new()
	placeholder.name = "Placeholder"
	placeholder.polygon = AssetLib.rect_points(size)
	placeholder.color = ZONE_COLORS[_zone_index(center.y)]
	body.add_child(placeholder)

	_platforms.add_child(body)
	_apply_tiles(body, placeholder, size, look)


## Habille un bloc avec les tuiles de sa zone. La forme provisoire reste derrière tant qu'un tileset manque.
func _apply_tiles(body: Node2D, placeholder: Polygon2D, size: Vector2, look: Look) -> void:
	# Un pilier n'a qu'une tuile de large : une moitié de tuile pour chacun de ses deux bords.
	var step: float = TILE_SIZE * 0.5 if look == Look.PILLAR else TILE_SIZE
	var columns: int = ceili(size.x / step)
	var rows: int = ceili(size.y / TILE_SIZE)
	var complete: bool = true
	for row: int in rows:
		var top: float = -size.y * 0.5 + float(row) * TILE_SIZE
		var height: float = minf(TILE_SIZE, size.y * 0.5 - top)
		var texture: Texture2D = _tiles[_zone_index(body.position.y + top)]
		if texture == null:
			complete = false
			continue
		for column: int in columns:
			var region := Rect2(Vector2(_pick_tile(look, column, columns, row, rows)) * TILE_SIZE, Vector2(step, height))
			if look == Look.PILLAR:
				region.position.x += float(column) * step
				if row == rows - 1:
					region.position.y += TILE_SIZE - height
			var sprite := Sprite2D.new()
			sprite.texture = texture
			sprite.centered = false
			sprite.region_enabled = true
			sprite.region_rect = region
			sprite.position = Vector2(-size.x * 0.5 + float(column) * step, top)
			body.add_child(sprite)
	placeholder.visible = not complete


## Tuile (colonne, ligne) à poser à cet endroit d'un bloc.
func _pick_tile(look: Look, column: int, columns: int, row: int, rows: int) -> Vector2i:
	var end: int = 0 if column == 0 else (2 if column == columns - 1 else 1)
	match look:
		Look.LEDGE:
			return LEDGE_TILES + Vector2i(end, 0)
		Look.PILLAR:
			return Vector2i(end, 0 if row == 0 else (2 if row == rows - 1 else 1))
		Look.WALL_LEFT:
			return Vector2i(2, 1)
		Look.WALL_RIGHT:
			return Vector2i(0, 1)
	return Vector2i(1, 0) if row == 0 else Vector2i((column * 5 + row) % FILL_COUNT, FILL_ROW)


func _zone_index(y: float) -> int:
	var ratio: float = -y / GameState.level_height
	if ratio < 0.25:
		return 0
	if ratio < 0.75:
		return 1
	return 2


func _add_doubt_platform(x: float, surface: float) -> void:
	var platform: DoubtPlatform = DOUBT_SCENE.instantiate() as DoubtPlatform
	platform.position = Vector2(x, surface + PLATFORM_SIZE.y * 0.5)
	_doubts.add_child(platform)
	(platform.get_node("CollisionShape2D") as CollisionShape2D).one_way_collision = true


func _spawn_elements() -> void:
	for index: int in CHECKPOINTS.size():
		var checkpoint: BreathingCheckpoint = CHECKPOINT_SCENE.instantiate() as BreathingCheckpoint
		checkpoint.position = CHECKPOINTS[index]
		checkpoint.checkpoint_id = index + 1
		_soften_light(checkpoint.get_node("Glow") as PointLight2D, checkpoint.position.y)
		_checkpoints.add_child(checkpoint)
		(checkpoint.get_node("Ledge/CollisionShape2D") as CollisionShape2D).one_way_collision = true

	for spark_position: Vector2 in SPARKS:
		var spark: HopeSpark = SPARK_SCENE.instantiate() as HopeSpark
		spark.position = spark_position
		_soften_light(spark.get_node("Light") as PointLight2D, spark_position.y)
		_sparks.add_child(spark)

	for data: Vector3 in WAVES:
		var wave: AnxietyWaveEmitter = WAVE_SCENE.instantiate() as AnxietyWaveEmitter
		wave.position = Vector2(data.x, data.y)
		wave.start_offset = data.z
		_waves.add_child(wave)

	for data: Array in GAZES:
		var gaze: GazeBeam = GAZE_SCENE.instantiate() as GazeBeam
		gaze.position = data[0]
		gaze.angle_from_deg = data[1]
		gaze.angle_to_deg = data[2]
		gaze.start_offset = data[3]
		_gazes.add_child(gaze)

	for area: Rect2 in HEAVY_ZONES:
		var zone: HeavinessZone = HEAVINESS_SCENE.instantiate() as HeavinessZone
		zone.position = area.position
		zone.zone_size = area.size
		_heavy_zones.add_child(zone)


## Dans la zone dorée, une lumière trop forte ferait une tache jaune.
func _soften_light(light: PointLight2D, y: float) -> void:
	if _zone_index(y) == 2:
		light.energy *= BRIGHT_ZONE_LIGHT


## Place le faisceau juste au-dessus de la dernière corniche : il faut sauter pour l'atteindre.
func _place_final_light() -> void:
	var last: Vector3 = FIXED_LEDGES[FIXED_LEDGES.size() - 1]
	_final_light.position = Vector2(last.x, last.y - FINAL_CLEARANCE - _final_light.beam_size.y * 0.5)


func _on_final_reached() -> void:
	_pause_menu.set_enabled(false)
	_player.set_control_enabled(false)
	_ending.play()
