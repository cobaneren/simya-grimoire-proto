extends Node2D
class_name XpGem

## Crisp faceted pixel crystal XP gem (PIXEL_SCALE = 4, #18141c dark outline).
## Bobs gently on the pixel grid, emits a tiny soft light halo + PointLight2D,
## and leaves a subtle crisp pixel trail when magnetized toward the wizard.

signal collected(amount: int)

const PIXEL_SCALE: int = 4
const INK := Color("#18141c")

var xp_value: int = 10
var color: Color = Color("#5ef2ff")
var radius: float = 7.0
var magnet_radius: float = 160.0
var player: Player = null

var _magnetized: bool = false
var _speed: float = 0.0
var _bob_time: float = 0.0
var _trail_timer: float = 0.0
var _crystal_tex: ImageTexture = null
var _glow: Sprite2D = null
var _light: PointLight2D = null


func setup(pos: Vector2, value: int, target_player: Player, gem_color: Color, gem_radius: float = 7.0) -> void:
	global_position = pos
	xp_value = value
	player = target_player
	color = gem_color
	radius = gem_radius
	_bob_time = randf() * TAU
	z_index = 4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_crystal_tex = _build_crystal_texture(gem_color, gem_radius >= 10.0)

	# Soft tiny additive bloom halo
	_glow = Sprite2D.new()
	_glow.texture = VfxTex.glow_tex()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.material = VfxTex.additive_mat()
	_glow.modulate = Color(gem_color.r, gem_color.g, gem_color.b, 0.52)
	var sc: float = 0.34 if gem_radius >= 10.0 else 0.24
	_glow.scale = Vector2(sc, sc)
	add_child(_glow)

	# Tiny soft radial PointLight2D punching through the ambient darkness
	_light = PointLight2D.new()
	_light.texture = VfxTex.glow_tex()
	_light.color = gem_color.lerp(Color.WHITE, 0.2)
	_light.energy = 0.58 if gem_radius >= 10.0 else 0.36
	_light.texture_scale = 1.25 if gem_radius >= 10.0 else 0.85
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


func _build_crystal_texture(base_col: Color, is_large: bool) -> ImageTexture:
	var c_mid: Color = base_col
	var c_hi: Color = base_col.lerp(Color.WHITE, 0.45)
	var c_sh: Color = base_col.darkened(0.35)
	var c_spec := Color("#ffffff")

	var pat: Array[String]
	if is_large:
		pat = [
			"...O...",
			"..OHO..",
			".OHSBO.",
			".OHMBO.",
			".OHMBO.",
			"..OMBO.",
			"...O...",
		]
	else:
		pat = [
			"..O..",
			".OHO.",
			"OHSBO",
			"OHMBO",
			".OMBO",
			"..O..",
		]

	var h: int = pat.size()
	var w: int = pat[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		for x in range(w):
			match pat[y][x]:
				"O": img.set_pixel(x, y, INK)
				"H": img.set_pixel(x, y, c_hi)
				"M": img.set_pixel(x, y, c_mid)
				"B": img.set_pixel(x, y, c_sh)
				"S": img.set_pixel(x, y, c_spec)
	return ImageTexture.create_from_image(img)


func _physics_process(delta: float) -> void:
	_bob_time += delta * 4.8
	if player == null or not is_instance_valid(player):
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()

	if dist <= magnet_radius:
		_magnetized = true

	if _magnetized:
		_speed = minf(580.0, _speed + 1120.0 * delta)
		if dist <= player.radius + radius + 6.0:
			var parent_node: Node = get_parent()
			if parent_node != null:
				VfxTex.spawn_pixel_burst(parent_node, global_position, Color.WHITE, color, 5, 30.0, 95.0, 0.20, true, false)
			collected.emit(xp_value)
			queue_free()
			return
		global_position += to_player.normalized() * _speed * delta

		# Subtle crisp pixel trail while flying toward wizard
		_trail_timer += delta
		if _trail_timer >= 0.035:
			_trail_timer = 0.0
			var parent_node: Node = get_parent()
			if parent_node != null:
				VfxTex.spawn_pixel_burst(parent_node, global_position, color.lerp(Color.WHITE, 0.5), color, 1, 5.0, 18.0, 0.18, true, false)

	if _glow != null:
		_glow.modulate.a = 0.44 + 0.14 * sin(_bob_time * 1.4)
	queue_redraw()


func _draw() -> void:
	if _crystal_tex == null:
		return
	var ps: float = float(PIXEL_SCALE)
	var bob_y: float = 0.0 if _magnetized else roundf(sin(_bob_time)) * (ps * 0.5)
	var w: float = float(_crystal_tex.get_width()) * ps
	var h: float = float(_crystal_tex.get_height()) * ps

	# Tiny grounded shadow under bobbing crystal
	draw_rect(Rect2(-w * 0.28, h * 0.42, w * 0.56, ps), Color(0.03, 0.04, 0.06, 0.38), true)
	draw_texture_rect(_crystal_tex, Rect2(-w * 0.5, -h * 0.5 + bob_y, w, h), false)
