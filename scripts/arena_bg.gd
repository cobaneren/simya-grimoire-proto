extends Node2D
class_name ArenaBackground

## Unified Eastward-inspired retro pixel-art ground & world lighting pass.
## - Enforces nearest-neighbor integer scaling (PIXEL_SCALE = 4 -> 128x128 tex = 512x512 world px).
## - Procedurally generates a seamless dithered pixel-art ground texture:
##   desaturated mossy slate-green (#1c2724), organic damp earth patches (#2b231e),
##   subtle cracks, tiny pixel pebbles, weathered stone tiles, and sparse grass tufts.
## - Layer 1: Soft permanent ground shadows anchored to the clearing.
## - Layer 2: Cool midnight blue-slate ambient darkness (CanvasModulate, never pitch black).
## - Layer 3 (world): Subtle radial light cutouts (PointLight2D) dappled across the clearing.

const PIXEL_SCALE: int = 4
const TILE_PIXELS: int = 128 # 128 * 4 = 512 world units per seamless tile

# Muted, moody cool-warm pixel palette
const COL_MOSS_BASE := Color("#1c2724")
const COL_MOSS_LIGHT := Color("#25342f")
const COL_MOSS_DARK := Color("#151e1c")
const COL_SOIL_BASE := Color("#2b231e")
const COL_SOIL_LIGHT := Color("#362c25")
const COL_SOIL_DARK := Color("#1f1916")
const COL_STONE_BASE := Color("#30383a")
const COL_STONE_HI := Color("#465052")
const COL_STONE_EDGE := Color("#13181a")
const COL_CRACK := Color("#101514")
const COL_GRASS_DARK := Color("#23362c")
const COL_GRASS_LIGHT := Color("#314a3b")
const COL_PEBBLE := Color("#444c4d")
const COL_PEBBLE_HI := Color("#5d6766")

@export var half_size: Vector2 = Vector2(900.0, 550.0)

var _ground_tex: ImageTexture = null
var _ambient_modulate: CanvasModulate = null
var _light_cutouts: Array[PointLight2D] = []
var _light_base_energies: Array[float] = []
var _pulse_time: float = 0.0


func _ready() -> void:
	z_index = -100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_pixel_ground_texture()
	_setup_world_lighting()
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	# Gentle Eastward-style breathing shimmer on clearing light cutouts
	for i in range(_light_cutouts.size()):
		var light: PointLight2D = _light_cutouts[i]
		if is_instance_valid(light):
			var wave: float = sin(_pulse_time * (1.1 + float(i) * 0.23) + float(i) * 1.4)
			light.energy = _light_base_energies[i] + wave * 0.05


func _setup_world_lighting() -> void:
	# Layer 2: Cool midnight blue-slate ambient darkness tint (moody dusk, NOT pitch black)
	_ambient_modulate = CanvasModulate.new()
	_ambient_modulate.name = "AmbientMidnightSlate"
	_ambient_modulate.color = Color("#a8bbd6")
	add_child(_ambient_modulate)

	# Layer 3 (world): Subtle radial light cutouts across the clearing
	var cutouts: Array[Dictionary] = [
		{"pos": Vector2(0.0, 0.0), "col": Color("#ffe0a6"), "energy": 0.42, "scale": 4.6},
		{"pos": Vector2(-460.0, -240.0), "col": Color("#70d6e6"), "energy": 0.34, "scale": 3.8},
		{"pos": Vector2(480.0, -220.0), "col": Color("#f5c484"), "energy": 0.32, "scale": 3.6},
		{"pos": Vector2(-500.0, 260.0), "col": Color("#f5c484"), "energy": 0.30, "scale": 3.5},
		{"pos": Vector2(440.0, 250.0), "col": Color("#70d6e6"), "energy": 0.34, "scale": 3.9},
		{"pos": Vector2(0.0, -340.0), "col": Color("#6cc4dc"), "energy": 0.28, "scale": 3.2},
		{"pos": Vector2(0.0, 340.0), "col": Color("#6cc4dc"), "energy": 0.28, "scale": 3.2},
	]
	for item in cutouts:
		var light := PointLight2D.new()
		light.texture = VfxTex.glow_tex()
		light.position = item["pos"]
		light.color = item["col"]
		light.energy = float(item["energy"])
		light.texture_scale = float(item["scale"])
		light.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(light)
		_light_cutouts.append(light)
		_light_base_energies.append(float(item["energy"]))


func _bayer2(x: int, y: int) -> float:
	# 2x2 ordered dithering threshold in [0.125, 0.875] for crisp retro pixel transitions
	var idx: int = (posmod(x, 2)) + (posmod(y, 2) * 2)
	match idx:
		0: return 0.125
		1: return 0.625
		2: return 0.875
		_: return 0.375


func _build_pixel_ground_texture() -> void:
	var sz: int = TILE_PIXELS
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(COL_MOSS_BASE)

	var rng := RandomNumberGenerator.new()
	rng.seed = 91827

	# 1. Subtle mossy slate-green variation (light & dark patches with ordered dithering)
	for _i in range(18):
		var cx: float = rng.randf_range(0.0, float(sz))
		var cy: float = rng.randf_range(0.0, float(sz))
		var rx: float = rng.randf_range(9.0, 22.0)
		var ry: float = rng.randf_range(7.0, 18.0)
		var col: Color = COL_MOSS_LIGHT if (_i % 2 == 0) else COL_MOSS_DARK
		_dither_wrapped_ellipse(img, cx, cy, rx, ry, col, 0.72)

	# 2. Organic damp earth patches (#2b231e) with warm inner highlight & dithered moss edge
	for _i in range(14):
		var cx: float = rng.randf_range(0.0, float(sz))
		var cy: float = rng.randf_range(0.0, float(sz))
		var rx: float = rng.randf_range(10.0, 22.0)
		var ry: float = rng.randf_range(8.0, 18.0)
		_dither_wrapped_ellipse(img, cx + 1.0, cy + 1.0, rx, ry, COL_SOIL_DARK, 0.88)
		_dither_wrapped_ellipse(img, cx, cy, rx * 0.90, ry * 0.88, COL_SOIL_BASE, 0.95)
		_dither_wrapped_ellipse(img, cx - 1.5, cy - 1.5, rx * 0.48, ry * 0.44, COL_SOIL_LIGHT, 0.65)

	# 3. Occasional weathered pixel-art stone tiles (beveled top-left highlight, mortar edge, moss corner)
	for _i in range(6):
		var cx: int = rng.randi_range(0, sz - 1)
		var cy: int = rng.randi_range(0, sz - 1)
		var w: int = rng.randi_range(9, 15)
		var h: int = rng.randi_range(7, 12)
		_draw_pixel_stone_tile(img, cx, cy, w, h, rng)

	# 4. Subtle 1px cracks across earth & stone
	for _i in range(11):
		var x: int = rng.randi_range(0, sz - 1)
		var y: int = rng.randi_range(0, sz - 1)
		var steps: int = rng.randi_range(5, 11)
		var dx: int = 1 if rng.randf() > 0.5 else -1
		var dy: int = 1 if rng.randf() > 0.5 else -1
		for _s in range(steps):
			img.set_pixel(posmod(x, sz), posmod(y, sz), COL_CRACK)
			if rng.randf() > 0.42:
				x += dx
			if rng.randf() > 0.42:
				y += dy
			if rng.randf() < 0.2:
				dx = -dx

	# 5. Sparse crisp pixel grass tufts (3-4px clusters with base shadow pixel)
	for _i in range(28):
		var gx: int = rng.randi_range(0, sz - 1)
		var gy: int = rng.randi_range(0, sz - 1)
		_set_px(img, gx, gy + 1, COL_MOSS_DARK)
		_set_px(img, gx + 1, gy + 1, COL_MOSS_DARK)
		_set_px(img, gx, gy, COL_GRASS_DARK)
		_set_px(img, gx - 1, gy - 1, COL_GRASS_LIGHT)
		_set_px(img, gx + 1, gy, COL_GRASS_DARK)
		_set_px(img, gx + 2, gy - 1, COL_GRASS_LIGHT)
		if rng.randf() > 0.45:
			_set_px(img, gx, gy - 2, COL_GRASS_LIGHT)

	# 6. Tiny pixel pebbles (1-2px stones + 1px drop shadow)
	for _i in range(34):
		var px: int = rng.randi_range(0, sz - 1)
		var py: int = rng.randi_range(0, sz - 1)
		_set_px(img, px, py + 1, COL_CRACK)
		_set_px(img, px, py, COL_PEBBLE_HI if rng.randf() > 0.45 else COL_PEBBLE)
		if rng.randf() > 0.55:
			_set_px(img, px + 1, py, COL_PEBBLE)
			_set_px(img, px + 1, py + 1, COL_CRACK)

	_ground_tex = ImageTexture.create_from_image(img)


func _set_px(img: Image, x: int, y: int, col: Color) -> void:
	var sz: int = img.get_width()
	img.set_pixel(posmod(x, sz), posmod(y, sz), col)


func _dither_wrapped_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color, strength: float) -> void:
	var sz: int = img.get_width()
	var min_x: int = int(floor(cx - rx))
	var max_x: int = int(ceil(cx + rx))
	var min_y: int = int(floor(cy - ry))
	var max_y: int = int(ceil(cy + ry))

	for py in range(min_y, max_y + 1):
		var dy: float = (float(py) - cy) / maxf(1.0, ry)
		var dy2: float = dy * dy
		if dy2 >= 1.0:
			continue
		var wy: int = posmod(py, sz)
		for px in range(min_x, max_x + 1):
			var dx: float = (float(px) - cx) / maxf(1.0, rx)
			var d2: float = dx * dx + dy2
			if d2 >= 1.0:
				continue
			var weight: float = (1.0 - d2) * strength
			var wx: int = posmod(px, sz)
			if weight > _bayer2(wx, wy):
				img.set_pixel(wx, wy, col)


func _draw_pixel_stone_tile(img: Image, cx: int, cy: int, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var hw: int = w / 2
	var hh: int = h / 2
	for dy in range(-hh, hh + 1):
		for dx in range(-hw, hw + 1):
			# Chamfered pixel corners
			if absi(dx) == hw and absi(dy) == hh:
				continue
			var is_edge: bool = (absi(dx) == hw or absi(dy) == hh)
			var is_hi: bool = (dy == -hh + 1 or dx == -hw + 1)
			if is_edge:
				_set_px(img, cx + dx, cy + dy, COL_STONE_EDGE)
			elif is_hi:
				_set_px(img, cx + dx, cy + dy, COL_STONE_HI)
			else:
				_set_px(img, cx + dx, cy + dy, COL_STONE_BASE)

	# 1px ground shadow under bottom edge + optional moss pixel on corner
	for dx in range(-hw + 1, hw):
		_set_px(img, cx + dx, cy + hh + 1, COL_CRACK)
	if rng.randf() > 0.35:
		_set_px(img, cx - hw + 1, cy - hh + 1, COL_GRASS_DARK)
		_set_px(img, cx - hw + 2, cy - hh + 1, COL_GRASS_LIGHT)


func get_ground_texture() -> ImageTexture:
	return _ground_tex


func _draw() -> void:
	if _ground_tex == null:
		return

	var world_tile: float = float(TILE_PIXELS * PIXEL_SCALE) # 512.0 px

	# Seamless pixel-art ground scrolling smoothly across the arena + wide outer margin
	var margin: float = world_tile * 2.0
	var start_x: float = floor((-half_size.x - margin) / world_tile) * world_tile
	var end_x: float = half_size.x + margin
	var start_y: float = floor((-half_size.y - margin) / world_tile) * world_tile
	var end_y: float = half_size.y + margin

	var y: float = start_y
	while y < end_y:
		var x: float = start_x
		while x < end_x:
			draw_texture_rect(_ground_tex, Rect2(x, y, world_tile, world_tile), false)
			x += world_tile
		y += world_tile

	# Layer 1: Soft permanent ground shadows (outer forest canopy overhang & clearing landmarks)
	var shadow_outer := Color(0.05, 0.08, 0.12, 0.44)
	var shadow_inner := Color(0.05, 0.08, 0.12, 0.22)
	var bw: float = margin + 128.0
	# Deep forest canopy shadow outside clearing borders
	draw_rect(Rect2(-half_size.x - bw, -half_size.y - bw, half_size.x * 2.0 + bw * 2.0, bw), shadow_outer, true)
	draw_rect(Rect2(-half_size.x - bw, half_size.y, half_size.x * 2.0 + bw * 2.0, bw), shadow_outer, true)
	draw_rect(Rect2(-half_size.x - bw, -half_size.y, bw, half_size.y * 2.0), shadow_outer, true)
	draw_rect(Rect2(half_size.x, -half_size.y, bw, half_size.y * 2.0), shadow_outer, true)

	# Stepped canopy shadow lip creeping inside the clearing perimeter
	var rect := Rect2(-half_size, half_size * 2.0)
	draw_rect(rect.grow(-18.0), shadow_inner, false, 36.0)

	# Permanent elliptical tree-canopy ground shadow pools near corners
	var corner_shadows: Array[Vector2] = [
		Vector2(-half_size.x + 110.0, -half_size.y + 85.0),
		Vector2(half_size.x - 125.0, -half_size.y + 95.0),
		Vector2(-half_size.x + 130.0, half_size.y - 90.0),
		Vector2(half_size.x - 115.0, half_size.y - 85.0),
	]
	for cs in corner_shadows:
		draw_set_transform(cs, 0.0, Vector2(1.0, 0.56))
		draw_circle(Vector2.ZERO, 130.0, Color(0.04, 0.07, 0.11, 0.24))
		draw_circle(Vector2.ZERO, 84.0, Color(0.04, 0.07, 0.11, 0.20))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Subtle pixel-snapped ritual clearing ring in center for clear locomotion speed reference
	var ps: float = float(PIXEL_SCALE)
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color(0.27, 0.37, 0.36, 0.34), ps, false)
	draw_arc(Vector2.ZERO, 88.0, 0.0, TAU, 48, Color(0.08, 0.12, 0.14, 0.35), ps, false)

	# Weathered stone border blocks around playable clearing
	draw_rect(rect, Color("#30383a"), false, ps * 2.0)
	draw_rect(rect.grow(-ps), Color("#101518"), false, ps)
