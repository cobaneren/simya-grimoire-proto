extends Node2D
class_name ArenaBackground

## Generates a seamless 512x512 offscreen procedural dark-fantasy ground texture
## and renders it directly in Canvas so it scrolls smoothly with camera/player movement
## and is 100% visible on Android GL Compatibility without shader z-index pitfalls.

@export var half_size: Vector2 = Vector2(900.0, 550.0)
@export var tile_size: int = 512

var _ground_tex: ImageTexture = null


func _ready() -> void:
	z_index = -100
	_build_ground_texture()
	queue_redraw()


func _build_ground_texture() -> void:
	var sz: int = tile_size
	var base_moss := Color("#161f1c")
	var dark_soil := Color("#221e1a")
	var moss_tint := Color("#1d2924")
	var shadow_tint := Color("#101614")

	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(base_moss)

	var rng := RandomNumberGenerator.new()
	rng.seed = 42079

	# 1. Soft organic dark soil patches (wrapped toroidally for seamless tiling)
	for _i in range(28):
		var cx: float = rng.randf_range(0.0, float(sz))
		var cy: float = rng.randf_range(0.0, float(sz))
		var rx: float = rng.randf_range(34.0, 82.0)
		var ry: float = rng.randf_range(26.0, 68.0)
		var strength: float = rng.randf_range(0.45, 0.88)
		_blend_wrapped_ellipse(img, cx, cy, rx, ry, dark_soil, strength)

	# 2. Subtle lighter moss & deeper shadow patches for painterly depth
	for _i in range(22):
		var cx: float = rng.randf_range(0.0, float(sz))
		var cy: float = rng.randf_range(0.0, float(sz))
		var r: float = rng.randf_range(28.0, 74.0)
		var col: Color = moss_tint if (_i % 2 == 0) else shadow_tint
		_blend_wrapped_ellipse(img, cx, cy, r, r * rng.randf_range(0.75, 1.25), col, rng.randf_range(0.28, 0.55))

	# 3. Occasional weathered stone tiles
	for _i in range(7):
		var cx: float = rng.randf_range(0.0, float(sz))
		var cy: float = rng.randf_range(0.0, float(sz))
		var w: float = rng.randf_range(28.0, 52.0)
		var h: float = rng.randf_range(22.0, 42.0)
		_draw_wrapped_stone_tile(img, int(cx), int(cy), int(w), int(h), rng)

	# 4. Subtle dark cracks across soil & stone
	for _i in range(16):
		var x: float = rng.randf_range(0.0, float(sz))
		var y: float = rng.randf_range(0.0, float(sz))
		var ang: float = rng.randf_range(0.0, TAU)
		var steps: int = rng.randi_range(6, 14)
		for _s in range(steps):
			var nx: float = x + cos(ang) * rng.randf_range(4.0, 9.0)
			var ny: float = y + sin(ang) * rng.randf_range(4.0, 9.0)
			_draw_wrapped_line(img, int(x), int(y), int(nx), int(ny), Color("#0c100f"), 0.65)
			x = fposmod(nx, float(sz))
			y = fposmod(ny, float(sz))
			ang += rng.randf_range(-0.65, 0.65)

	# 5. Dark grass tufts
	for _i in range(44):
		var gx: float = rng.randf_range(0.0, float(sz))
		var gy: float = rng.randf_range(0.0, float(sz))
		var blades: int = rng.randi_range(3, 5)
		var grass_col := Color("#1f3028") if (rng.randf() > 0.35) else Color("#283c32")
		for b in range(blades):
			var spread: float = (float(b) - float(blades - 1) * 0.5) * 3.0
			var tip_x: float = gx + spread + rng.randf_range(-2.0, 2.0)
			var tip_y: float = gy - rng.randf_range(5.0, 10.0)
			_draw_wrapped_line(img, int(gx + spread * 0.35), int(gy), int(tip_x), int(tip_y), grass_col, 0.82)

	# 6. Tiny pebbles with soft top-left highlight
	for _i in range(52):
		var px: float = rng.randf_range(0.0, float(sz))
		var py: float = rng.randf_range(0.0, float(sz))
		var pr: float = rng.randf_range(1.6, 3.8)
		var p_col := Color("#2e3434") if (rng.randf() > 0.4) else Color("#3a403f")
		_blend_wrapped_ellipse(img, px, py, pr, pr * 0.78, p_col, 0.85)
		_blend_wrapped_ellipse(img, px - 0.8, py - 0.6, pr * 0.45, pr * 0.38, Color("#4c5452"), 0.55)

	# 7. Subtle painted grain so surface feels organic and never flat
	for y in range(sz):
		for x in range(sz):
			var n: float = rng.randf_range(-0.018, 0.018)
			var c: Color = img.get_pixel(x, y)
			img.set_pixel(x, y, Color(
				clampf(c.r + n, 0.0, 1.0),
				clampf(c.g + n, 0.0, 1.0),
				clampf(c.b + n, 0.0, 1.0),
				1.0
			))

	_ground_tex = ImageTexture.create_from_image(img)


func _blend_wrapped_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color, strength: float) -> void:
	var sz: int = img.get_width()
	var min_x: int = int(floor(cx - rx))
	var max_x: int = int(ceil(cx + rx))
	var min_y: int = int(floor(cy - ry))
	var max_y: int = int(ceil(cy + ry))

	for py in range(min_y, max_y + 1):
		var dy: float = (float(py) - cy) / maxf(0.5, ry)
		var dy2: float = dy * dy
		if dy2 >= 1.0:
			continue
		var wy: int = posmod(py, sz)
		for px in range(min_x, max_x + 1):
			var dx: float = (float(px) - cx) / maxf(0.5, rx)
			var d2: float = dx * dx + dy2
			if d2 >= 1.0:
				continue
			var falloff: float = pow(1.0 - d2, 1.45) * strength
			var wx: int = posmod(px, sz)
			var dst: Color = img.get_pixel(wx, wy)
			img.set_pixel(wx, wy, dst.lerp(col, clampf(falloff, 0.0, 1.0)))


func _draw_wrapped_stone_tile(img: Image, cx: int, cy: int, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var sz: int = img.get_width()
	var hw: int = w / 2
	var hh: int = h / 2
	var stone_base := Color("#2a3030")
	var stone_edge := Color("#121716")
	var stone_hi := Color("#39403f")
	for dy in range(-hh, hh + 1):
		var wy: int = posmod(cy + dy, sz)
		for dx in range(-hw, hw + 1):
			var wx: int = posmod(cx + dx, sz)
			# Softly round corners
			if (abs(dx) >= hw - 2 and abs(dy) >= hh - 2):
				continue
			var dst: Color = img.get_pixel(wx, wy)
			var is_border: bool = (abs(dx) >= hw - 1 or abs(dy) >= hh - 1)
			var is_hi: bool = (dy == -hh + 2 or dx == -hw + 2)
			if is_border:
				img.set_pixel(wx, wy, dst.lerp(stone_edge, 0.78))
			elif is_hi:
				img.set_pixel(wx, wy, dst.lerp(stone_hi, 0.55))
			else:
				var jitter: float = rng.randf_range(-0.02, 0.02)
				var sc := Color(stone_base.r + jitter, stone_base.g + jitter, stone_base.b + jitter, 1.0)
				img.set_pixel(wx, wy, dst.lerp(sc, 0.76))


func _draw_wrapped_line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float) -> void:
	var sz: int = img.get_width()
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var steps: int = maxi(1, maxi(dx, dy))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var wx: int = posmod(int(round(lerpf(float(x0), float(x1), t))), sz)
		var wy: int = posmod(int(round(lerpf(float(y0), float(y1), t))), sz)
		var dst: Color = img.get_pixel(wx, wy)
		img.set_pixel(wx, wy, dst.lerp(col, alpha))


func get_ground_texture() -> ImageTexture:
	return _ground_tex


func _draw() -> void:
	if _ground_tex == null:
		return

	# Tile seamlessly across the entire play area plus generous outer margin
	# so scrolling never exposes a pitch-black void.
	var margin: float = float(tile_size) * 2.0
	var start_x: float = floor((-half_size.x - margin) / float(tile_size)) * float(tile_size)
	var end_x: float = half_size.x + margin
	var start_y: float = floor((-half_size.y - margin) / float(tile_size)) * float(tile_size)
	var end_y: float = half_size.y + margin

	var y: float = start_y
	while y < end_y:
		var x: float = start_x
		while x < end_x:
			draw_texture_rect(_ground_tex, Rect2(x, y, float(tile_size), float(tile_size)), false)
			x += float(tile_size)
		y += float(tile_size)

	# Soft dark tint outside the playable arena border (still showing terrain subtly)
	var outer_tint := Color(0.03, 0.05, 0.05, 0.52)
	var bw: float = margin + 128.0
	draw_rect(Rect2(-half_size.x - bw, -half_size.y - bw, half_size.x * 2.0 + bw * 2.0, bw), outer_tint, true)
	draw_rect(Rect2(-half_size.x - bw, half_size.y, half_size.x * 2.0 + bw * 2.0, bw), outer_tint, true)
	draw_rect(Rect2(-half_size.x - bw, -half_size.y, bw, half_size.y * 2.0), outer_tint, true)
	draw_rect(Rect2(half_size.x, -half_size.y, bw, half_size.y * 2.0), outer_tint, true)

	# Subtle ritual center circle landmark for motion reference
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 56, Color(0.24, 0.34, 0.32, 0.35), 3.0, true)

	# Weathered stone border around playable clearing
	var rect := Rect2(-half_size, half_size * 2.0)
	draw_rect(rect, Color(0.24, 0.27, 0.25, 0.85), false, 8.0)
	draw_rect(rect.grow(-3.0), Color(0.07, 0.09, 0.09, 0.85), false, 3.0)
