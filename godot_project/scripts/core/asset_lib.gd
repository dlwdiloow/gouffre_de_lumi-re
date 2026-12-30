class_name AssetLib
extends RefCounted
## Chargement tolérant des assets : tout fichier absent laisse le Placeholder en place.

const UI_DIR: String = "res://assets/ui/"
const SPRITE_DIR: String = "res://assets/2d_spritesheets/"
const SFX_DIR: String = "res://audio/sfx/"
## Opacité à partir de laquelle un pixel compte comme dessiné.
const DRAWN_ALPHA: float = 0.25
## Part de la largeur dessinée qu'une rangée de pixels doit remplir pour être la surface d'une dalle.
const SURFACE_PART: float = 0.6
## Cadre de chaque état d'un bouton : normal, sélectionné, appuyé.
const BUTTON_ROWS: Dictionary = {&"normal": 0, &"hover": 1, &"focus": 1, &"pressed": 2}
const BUTTON_CORNER: float = 6.0
const BUTTON_PADDING: float = 2.0


static func load_texture(file_name: String) -> Texture2D:
	var directory: String = UI_DIR if file_name.begins_with("ui_") else SPRITE_DIR
	var path: String = directory + file_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func apply_texture(sprite: Node, placeholder: CanvasItem, file_name: String) -> bool:
	var texture: Texture2D = load_texture(file_name)
	if texture == null:
		return false
	if sprite is Sprite2D:
		(sprite as Sprite2D).texture = texture
	elif sprite is TextureRect:
		(sprite as TextureRect).texture = texture
	else:
		return false
	if placeholder != null:
		placeholder.visible = false
	return true


## Animations d'une planche, une par ligne. Le Studio range à côté de l'image un fichier .tres qui connaît
## la taille exacte des cases : il passe avant. Sans lui, la planche est découpée ici.
static func build_frames(file_name: String, cell: Vector2i, anims: Dictionary) -> SpriteFrames:
	var texture: Texture2D = load_texture(file_name)
	if texture == null or cell.x <= 0 or cell.y <= 0:
		return null
	var ready_path: String = texture.resource_path.get_basename() + ".tres"
	if ResourceLoader.exists(ready_path):
		var ready: SpriteFrames = load(ready_path) as SpriteFrames
		if ready != null and ready.has_animation(StringName(str(anims.keys()[0]))):
			return ready
	var columns: int = floori(float(texture.get_width()) / float(cell.x))
	var rows: int = floori(float(texture.get_height()) / float(cell.y))
	if columns <= 0 or rows <= 0:
		return null

	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_name: String in anims:
		var data: Dictionary = anims[anim_name]
		var row: int = data.get("row", 0)
		if row >= rows:
			continue
		var count: int = mini(int(data.get("count", 1)), columns)
		var animation := StringName(anim_name)
		frames.add_animation(animation)
		frames.set_animation_speed(animation, float(data.get("fps", 8.0)))
		frames.set_animation_loop(animation, bool(data.get("loop", true)))
		for index: int in count:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(index * cell.x, row * cell.y, cell.x, cell.y)
			frames.add_frame(animation, atlas)

	if frames.get_animation_names().is_empty():
		return null
	return frames


## Dessins d'une planche sans animation (icônes), de gauche à droite puis de haut en bas.
static func load_cells(file_name: String, columns: int, rows: int) -> Array[Texture2D]:
	var cells: Array[Texture2D] = []
	var texture: Texture2D = load_texture(file_name)
	if texture == null:
		return cells
	var size := Vector2(texture.get_size()) / Vector2(columns, rows)
	for index: int in columns * rows:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(index % columns, floori(float(index) / float(columns))) * size, size)
		cells.append(atlas)
	return cells


## Donne à chaque particule l'une des variantes dessinées côte à côte, avec ses propres couleurs.
static func apply_particles(particles: CPUParticles2D, file_name: String, variants: int) -> void:
	var texture: Texture2D = load_texture(file_name)
	if texture == null:
		return
	var sheet := CanvasItemMaterial.new()
	sheet.particles_animation = true
	sheet.particles_anim_h_frames = variants
	sheet.particles_anim_v_frames = 1
	sheet.particles_anim_loop = false
	particles.material = sheet
	particles.texture = texture
	particles.anim_offset_min = 0.0
	particles.anim_offset_max = 1.0
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 1.0
	particles.color = Color.WHITE


## Habille des boutons avec les trois cadres empilés de ui_button_frame.png.
static func apply_button_frame(buttons: Array[Button]) -> void:
	var cells: Array[Texture2D] = load_cells("ui_button_frame.png", 1, 3)
	if cells.is_empty():
		return
	for style_name: StringName in BUTTON_ROWS:
		var cell: AtlasTexture = cells[int(BUTTON_ROWS[style_name])] as AtlasTexture
		var drawn: Rect2 = drawn_rect(cell)
		var style := StyleBoxTexture.new()
		style.texture = cell.atlas
		style.region_rect = Rect2(cell.region.position + drawn.position, drawn.size)
		style.set_texture_margin_all(BUTTON_CORNER)
		style.set_content_margin_all(BUTTON_PADDING)
		for button: Button in buttons:
			button.add_theme_stylebox_override(style_name, style)


## Case à cocher dessinée aux couleurs du jeu : celle de Godot, vide, est invisible sur le fond sombre.
static func apply_check_icons(box: CheckBox) -> void:
	box.add_theme_icon_override(&"unchecked", _check_icon(false))
	box.add_theme_icon_override(&"checked", _check_icon(true))


static func _check_icon(checked: bool) -> Texture2D:
	const SIZE: int = 11
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color("e8b864") if checked else Color("8a97b8"))
	image.fill_rect(Rect2i(1, 1, SIZE - 2, SIZE - 2), Color("0b0e17"))
	if checked:
		image.fill_rect(Rect2i(3, 3, SIZE - 6, SIZE - 6), Color("fff3c4"))
	return ImageTexture.create_from_image(image)


## Partie dessinée d'une image, en pixels. Image entière si rien n'est dessiné.
static func drawn_rect(texture: Texture2D) -> Rect2:
	var image: Image = _readable_image(texture)
	if image == null:
		return Rect2(Vector2.ZERO, texture.get_size())
	var first := Vector2i(image.get_size())
	var last := Vector2i(-1, -1)
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a >= DRAWN_ALPHA:
				first = first.min(Vector2i(x, y))
				last = last.max(Vector2i(x, y))
	if last.x < 0:
		return Rect2(Vector2.ZERO, image.get_size())
	return Rect2(first, last - first + Vector2i.ONE)


## Pose la dalle dessinée sur sa collision : même surface de marche, même largeur.
static func fit_ledge(sprite: AnimatedSprite2D, animation: StringName, surface_y: float, width: float) -> void:
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(animation, 0)
	var image: Image = _readable_image(texture)
	if image == null:
		return
	var drawn: Rect2 = drawn_rect(texture)
	var surface: int = int(drawn.position.y)
	for y: int in range(int(drawn.position.y), int(drawn.end.y)):
		var filled: int = 0
		for x: int in image.get_width():
			if image.get_pixel(x, y).a >= DRAWN_ALPHA:
				filled += 1
		if float(filled) >= drawn.size.x * SURFACE_PART:
			surface = y
			break
	var middle: Vector2 = Vector2(image.get_size()) * 0.5
	sprite.scale.x = width / drawn.size.x
	sprite.position = Vector2((middle.x - drawn.get_center().x) * sprite.scale.x, surface_y + middle.y - float(surface))


static func _readable_image(texture: Texture2D) -> Image:
	var image: Image = texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	return image


static func load_sound(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


static func load_sfx(base_name: String, pitch: float = 1.0, volume_offset_db: float = 0.0) -> AudioStream:
	var streams: Array[AudioStream] = []
	var first: AudioStream = load_sound(SFX_DIR + base_name + ".wav")
	if first != null:
		streams.append(first)
	var variant: int = 2
	while true:
		var stream: AudioStream = load_sound("%s%s_%02d.wav" % [SFX_DIR, base_name, variant])
		if stream == null:
			break
		streams.append(stream)
		variant += 1
	if streams.is_empty():
		return null

	var randomizer := AudioStreamRandomizer.new()
	randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	randomizer.random_pitch = maxf(pitch, 1.0)
	randomizer.random_volume_offset_db = maxf(volume_offset_db, 0.0)
	for stream: AudioStream in streams:
		randomizer.add_stream(-1, stream)
	return randomizer


static func radial_texture(size: int) -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = size
	texture.height = size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func circle_points(radius: float, segments: int = 16) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index: int in segments:
		points.append(Vector2.from_angle(TAU * float(index) / float(segments)) * radius)
	return points


static func rect_points(size: Vector2) -> PackedVector2Array:
	var half: Vector2 = size * 0.5
	return PackedVector2Array([
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
	])
