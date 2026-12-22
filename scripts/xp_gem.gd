extends Node2D
class_name XpGem

## Handcrafted RPG inventory crystal XP pickups rendered at native 1:1 virtual
## pixel resolution (480x270) with 4-frame specular glint animation, grounded
## contact shadow, restrained PointLight2D, magnetic pixel trail, and pickup pop.

signal collected(amount: int)

const INK := PixelPipeline.INK_DARK

var xp_value: int = 10
var color: Color = Color("#5ef2ff")
var radius: float = 4.0
var magnet_radius: float = 62.0 # 165 * 0.375 -> identical screen magnet reach
var player: Player = null

var _magnetized: bool = false
var _speed: float = 0.0
var _bob_time: float = 0.0
var _trail_timer: float = 0.0
var _tier: int = 0 # 0=cyan shard, 1=amber prism, 2=grand violet-gold reliquary crystal
var _frames: Array[ImageTexture] = []
var _light: PointLight2D = null

static var _gem_cache: Dictionary = {} # tier -> Array[ImageTexture]


func setup(pos: Vector2, value: int, target_player: Player, gem_color: Color, gem_radius: float = 7.0) -> void:
	global_position = PixelPipeline.snap_pos(pos)
	xp_value = value
	player = target_player
	color = gem_color
	radius = 5.5 if gem_radius >= 10.0 else (4.5 if gem_radius >= 7.8 else 4.0)
	_tier = 2 if gem_radius >= 10.0 else (1 if gem_radius >= 7.8 else 0)
	_bob_time = randf() * TAU
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_frames = _get_tier_frames(_tier)

	_light = PointLight2D.new()
	_light.texture = PixelPipeline.get_light_tex(56 if _tier == 2 else 36)
	_light.color = gem_color.lerp(Color.WHITE, 0.2)
	_light.energy = 0.52 if _tier == 2 else 0.30
	_light.height = 10.0
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


static func _get_tier_frames(tier: int) -> Array[ImageTexture]:
	if _gem_cache.has(tier):
		return _gem_cache[tier] as Array[ImageTexture]

	var c_hi: Color
	var c_mid: Color
	var c_sh: Color
	var c_rim: Color
	var pat: Array[String]

	match tier:
		2: # Grand Reliquary Crystal (Tank / Elite — Violet & Gold)
			c_hi = Color("#e0b8ff")
			c_mid = Color("#9b5cff")
			c_sh = Color("#592e9e")
			c_rim = Color("#ffd25e")
			pat = [
				".....OO.....",
				"....OHMO....",
				"...OHSMBO...",
				"..ORHSMBBO..",
				"..OHHMMMBO..",
				"..OHMMMMBO..",
				"...ORMMBRO..",
				"....OMBO....",
				".....OO.....",
			]
		1: # Uncommon Amber Prism (Fast)
			c_hi = Color("#fff0a6")
			c_mid = Color("#f0ad35")
			c_sh = Color("#9e5c1e")
			c_rim = Color("#ffd86b")
			pat = [
				"....OO....",
				"...OHMO...",
				"..OHSMBO..",
				"..OHMMBO..",
				"..OHMMBO..",
				"...OMBO...",
				"....OO....",
			]
		_: # Standard Arcane Cyan Shard (Weak)
			c_hi = Color("#c8fbff")
			c_mid = Color("#3dbbe0")
			c_sh = Color("#1d648c")
			c_rim = Color("#7ef2ff")
			pat = [
				"...OO...",
				"..OHMO..",
				".OHSMBO.",
				".OHMMBO.",
				"..OMBO..",
				"...OO...",
			]

	var out: Array[ImageTexture] = []
	var h: int = pat.size()
	var w: int = pat[0].length()
	for f in range(4):
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in range(h):
			for x in range(w):
				var ch: String = pat[y][x]
				match ch:
					"O": img.set_pixel(x, y, INK)
					"H": img.set_pixel(x, y, Color.WHITE if (f == 1 and y == 2) else c_hi)
					"M": img.set_pixel(x, y, c_mid)
					"B": img.set_pixel(x, y, c_sh)
					"R": img.set_pixel(x, y, Color.WHITE if f == 2 else c_rim)
					"S": img.set_pixel(x, y, Color.WHITE if f != 3 else c_hi)
		out.append(ImageTexture.create_from_image(img))

	_gem_cache[tier] = out
	return out


func _physics_process(delta: float) -> void:
	_bob_time += delta * 4.6
	if player == null or not is_instance_valid(player):
		return

	var to_player: Vector2 = (player.global_position + Vector2(0, -5)) - global_position
	var dist: float = to_player.length()

	if dist <= magnet_radius:
		_magnetized = true

	if _magnetized:
		_speed = minf(225.0, _speed + 430.0 * delta)
		if dist <= player.radius + radius + 2.5:
			VfxTex.spawn_pixel_burst(
				get_parent(),
				global_position,
				Color.WHITE,
				color,
				6 if _tier == 2 else 4,
				14.0,
				42.0,
				0.22,
				true,
				false,
				PixelParticleSystem.Shape.CROSS
			)
			collected.emit(xp_value)
			queue_free()
			return
		global_position += to_player.normalized() * _speed * delta

		_trail_timer += delta
		if _trail_timer >= 0.032 and PixelParticleSystem.instance != null:
			_trail_timer = 0.0
			PixelParticleSystem.instance.emit_particle(
				global_position,
				Vector2(randf_range(-4.0, 4.0), randf_range(-6.0, 2.0)),
				color.lerp(Color.WHITE, 0.55),
				color,
				0.18,
				PixelParticleSystem.Shape.DOT,
				true
			)

	queue_redraw()


func _draw() -> void:
	if _frames.is_empty():
		return
	var f_idx: int = int(_bob_time * 1.3) % _frames.size()
	var tex: ImageTexture = _frames[f_idx]
	var sd: Vector2 = PixelPipeline.snap_pos(global_position) - global_position
	var bob_y: float = 0.0 if _magnetized else roundf(sin(_bob_time) * 1.2)
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())

	# Grounded contact shadow pixel strip
	draw_rect(Rect2(sd.x - roundf(w * 0.25), sd.y + 1.0, roundf(w * 0.5), 2.0), Color(0.03, 0.05, 0.09, 0.42), true)
	draw_texture(tex, Vector2(sd.x - roundf(w * 0.5), sd.y - h + 1.0 + bob_y))
