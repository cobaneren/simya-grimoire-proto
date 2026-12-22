extends RefCounted
class_name WorldTileset

## Handcrafted 32x32 pixel-art ground tileset builder with multi-variant materials
## and normal-mapped CanvasTextures for 2D PointLight2D surface interaction.
## Materials:
## - MOSS_SLATE (4 variants): Moss-covered forest slate & layered turf clusters
## - DAMP_SOIL (4 variants): Rich damp dark earth with root veins & soft edge dither
## - CRACKED_STONE (4 variants): Weathered sanctuary courtyard slabs with mortar & moss
## - STONE_PATH (3 variants): Irregular worn cobble/flagstone pathway stones
## - WOOD_FLOOR (3 variants): Weathered laboratory timber planks with seams & nails
## - MUD_PATCH (2 variants): Wet muddy ground & subtle environmental stains
## - BROKEN_MASONRY (2 variants): Shattered slate & sunken ruin fragments in soil

enum Mat {
	MOSS_SLATE = 0,
	DAMP_SOIL = 1,
	CRACKED_STONE = 2,
	STONE_PATH = 3,
	WOOD_FLOOR = 4,
	MUD_PATCH = 5,
	BROKEN_MASONRY = 6,
}

const TS: int = PixelPipeline.TILE_SIZE # 32

static var _tile_cache: Dictionary = {} # "mat:variant" -> CanvasTexture


static func get_tile(mat: int, variant: int) -> CanvasTexture:
	var count: int = get_variant_count(mat)
	var v: int = posmod(variant, count)
	var key := "%d:%d" % [mat, v]
	if _tile_cache.has(key):
		return _tile_cache[key] as CanvasTexture

	var img := _paint_tile(mat, v)
	var bevel: float = 1.9 if (mat in [Mat.CRACKED_STONE, Mat.STONE_PATH, Mat.WOOD_FLOOR, Mat.BROKEN_MASONRY]) else 1.25
	var ct: CanvasTexture = PixelPipeline.make_canvas_tex(img, bevel, true)
	_tile_cache[key] = ct
	return ct


static func get_variant_count(mat: int) -> int:
	match mat:
		Mat.MOSS_SLATE, Mat.DAMP_SOIL, Mat.CRACKED_STONE:
			return 4
		Mat.STONE_PATH, Mat.WOOD_FLOOR:
			return 3
		_:
			return 2


static func _paint_tile(mat: int, variant: int) -> Image:
	var img := Image.create(TS, TS, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + mat * 137 + variant * 53

	match mat:
		Mat.MOSS_SLATE:
			_paint_moss_slate(img, rng, variant)
		Mat.DAMP_SOIL:
			_paint_damp_soil(img, rng, variant)
		Mat.CRACKED_STONE:
			_paint_cracked_stone(img, rng, variant)
		Mat.STONE_PATH:
			_paint_stone_path(img, rng, variant)
		Mat.WOOD_FLOOR:
			_paint_wood_floor(img, rng, variant)
		Mat.MUD_PATCH:
			_paint_mud_patch(img, rng, variant)
		Mat.BROKEN_MASONRY:
			_paint_broken_masonry(img, rng, variant)
		_:
			_paint_moss_slate(img, rng, variant)
	return img


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < TS and y >= 0 and y < TS:
		img.set_pixel(x, y, c)


static func _cluster_blob(img: Image, cx: int, cy: int, rx: int, ry: int, col: Color, wrap: bool = false) -> void:
	for dy in range(-ry, ry + 1):
		for dx in range(-rx, rx + 1):
			var nx: float = float(dx) / maxf(1.0, float(rx))
			var ny: float = float(dy) / maxf(1.0, float(ry))
			var d2: float = nx * nx + ny * ny
			var px: int = posmod(cx + dx, TS) if wrap else (cx + dx)
			var py: int = posmod(cy + dy, TS) if wrap else (cy + dy)
			if px < 0 or px >= TS or py < 0 or py >= TS:
				continue
			if d2 <= 0.68:
				img.set_pixel(px, py, col)
			elif d2 <= 1.0 and (1.0 - d2) * 2.4 > PixelPipeline.bayer2(px, py):
				img.set_pixel(px, py, col)


static func _paint_moss_slate(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	img.fill(PixelPipeline.MOSS_BASE)
	# Broad organic mossy turf clusters (deliberate 4-8px shapes, never single-pixel noise)
	for i in range(4):
		var cx: int = (7 + i * 8 + variant * 5) % TS
		var cy: int = (5 + i * 9 + variant * 7) % TS
		_cluster_blob(img, cx, cy, rng.randi_range(4, 7), rng.randi_range(3, 5), PixelPipeline.MOSS_DEEP, true)
	for i in range(4):
		var cx: int = (12 + i * 7 + variant * 9) % TS
		var cy: int = (10 + i * 7 + variant * 5) % TS
		_cluster_blob(img, cx, cy, rng.randi_range(3, 6), rng.randi_range(2, 4), PixelPipeline.MOSS_MID, true)

	# 2-3 intentional leaf-cluster highlights (3-4px crescent clusters with bottom shadow)
	for _i in range(3):
		var lx: int = rng.randi_range(3, TS - 5)
		var ly: int = rng.randi_range(3, TS - 5)
		_px(img, lx, ly + 1, PixelPipeline.MOSS_DEEP)
		_px(img, lx + 1, ly + 1, PixelPipeline.MOSS_DEEP)
		_px(img, lx, ly, PixelPipeline.MOSS_LIGHT)
		_px(img, lx + 1, ly, PixelPipeline.MOSS_LIGHT)
		_px(img, lx + 2, ly + 1, PixelPipeline.MOSS_MID)
		if variant % 2 == 0:
			_px(img, lx + 1, ly - 1, PixelPipeline.MOSS_TIP)

	# Occasional peek of sunken dark slate stone beneath moss on variant 2
	if variant == 2:
		_draw_sunken_stone(img, 9, 13, 11, 7, false)


static func _paint_damp_soil(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	img.fill(PixelPipeline.SOIL_BASE)
	for _i in range(4):
		_cluster_blob(
			img,
			rng.randi_range(2, TS - 3),
			rng.randi_range(2, TS - 3),
			rng.randi_range(4, 7),
			rng.randi_range(3, 5),
			PixelPipeline.SOIL_DARK,
			true
		)
	for _i in range(3):
		_cluster_blob(
			img,
			rng.randi_range(4, TS - 5),
			rng.randi_range(4, TS - 5),
			rng.randi_range(3, 5),
			rng.randi_range(2, 3),
			PixelPipeline.SOIL_WARM,
			true
		)
	# Subtle earthen clod bevels (2-3px warm ridge + 2px deep furrow)
	for _i in range(3):
		var rx: int = rng.randi_range(4, TS - 7)
		var ry: int = rng.randi_range(4, TS - 5)
		_px(img, rx, ry, PixelPipeline.SOIL_HI)
		_px(img, rx + 1, ry, PixelPipeline.SOIL_WARM)
		_px(img, rx, ry + 1, PixelPipeline.SOIL_DEEP)
		_px(img, rx + 1, ry + 1, PixelPipeline.SOIL_DEEP)
	# Creeping moss tuft at one corner on variants 1 and 3
	if variant % 2 == 1:
		_cluster_blob(img, 4 if variant == 1 else 27, 5, 4, 3, PixelPipeline.MOSS_BASE, false)
		_px(img, 4 if variant == 1 else 27, 4, PixelPipeline.MOSS_LIGHT)


static func _paint_cracked_stone(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	img.fill(PixelPipeline.MORTAR_DARK)
	# Coursed 3/4 sanctuary stone slabs: two rows of staggered rectangular blocks
	# Row A: y = 1..14, Row B: y = 17..30, with staggered vertical mortar seams
	var split_a: int = 15 if (variant % 2 == 0) else 19
	var split_b: int = 9 if (variant % 2 == 0) else 22

	_paint_slab_rect(img, 1, 1, split_a - 2, 14, rng)
	_paint_slab_rect(img, split_a + 1, 1, TS - split_a - 2, 14, rng)
	_paint_slab_rect(img, 1, 17, split_b - 2, 14, rng)
	_paint_slab_rect(img, split_b + 1, 17, TS - split_b - 2, 14, rng)

	# Intentional diagonal hairline crack on variants 1 and 3
	if variant == 1 or variant == 3:
		var cx: int = 6 + variant * 4
		var cy: int = 4
		for s in range(9):
			_px(img, cx, cy, PixelPipeline.MORTAR_DARK)
			_px(img, cx + 1, cy, PixelPipeline.STONE_LIGHT)
			if s % 2 == 0:
				cx += 1
			cy += 1

	# Moss nestling inside mortar intersection
	var mx: int = split_a if (variant < 2) else split_b
	var my: int = 15
	_cluster_blob(img, mx, my, 3, 2, PixelPipeline.MOSS_BASE, false)
	_px(img, mx, my - 1, PixelPipeline.MOSS_LIGHT)


static func _paint_slab_rect(img: Image, x0: int, y0: int, w: int, h: int, rng: RandomNumberGenerator) -> void:
	if w < 3 or h < 3:
		return
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			# Chamfer 1px corners so slabs look hand-cut
			var is_corner: bool = (x == x0 or x == x0 + w - 1) and (y == y0 or y == y0 + h - 1)
			if is_corner:
				continue
			var col: Color = PixelPipeline.STONE_BASE
			if y == y0 or x == x0:
				col = PixelPipeline.STONE_LIGHT
			elif y == y0 + 1 and x < x0 + w - 2 and (x + y) % 3 == 0:
				col = PixelPipeline.STONE_RIM
			elif y == y0 + h - 1 or x == x0 + w - 1:
				col = PixelPipeline.STONE_DARK
			elif y == y0 + h - 2:
				col = PixelPipeline.STONE_SHADOW
			_px(img, x, y, col)

	# Subtle weathered surface pit cluster inside slab
	var px0: int = x0 + w / 2 + rng.randi_range(-2, 1)
	var py0: int = y0 + h / 2
	_px(img, px0, py0, PixelPipeline.STONE_DARK)
	_px(img, px0 + 1, py0, PixelPipeline.STONE_DARK)
	_px(img, px0 + 1, py0 + 1, PixelPipeline.STONE_LIGHT)


static func _paint_stone_path(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	# Irregular hand-fitted cobblestones set into damp mossy earth
	_paint_damp_soil(img, rng, variant)
	var stones: Array = [
		Rect2i(2, 2, 11, 8),
		Rect2i(15, 3, 14, 9),
		Rect2i(4, 12, 13, 8),
		Rect2i(19, 14, 10, 7),
		Rect2i(3, 22, 10, 8),
		Rect2i(15, 22, 13, 8),
	]
	if variant == 1:
		stones = [
			Rect2i(3, 2, 13, 9),
			Rect2i(18, 2, 11, 8),
			Rect2i(2, 13, 10, 8),
			Rect2i(14, 12, 15, 9),
			Rect2i(5, 23, 12, 7),
			Rect2i(19, 22, 10, 8),
		]
	elif variant == 2:
		stones = [
			Rect2i(2, 3, 10, 8),
			Rect2i(14, 2, 15, 8),
			Rect2i(4, 13, 14, 7),
			Rect2i(20, 12, 9, 9),
			Rect2i(2, 22, 13, 8),
		]
	for r in stones:
		var rect: Rect2i = r
		_draw_sunken_stone(img, rect.position.x, rect.position.y, rect.size.x, rect.size.y, rng.randf() > 0.45)


static func _draw_sunken_stone(img: Image, x0: int, y0: int, w: int, h: int, add_moss: bool) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var corner: bool = (x == x0 or x == x0 + w - 1) and (y == y0 or y == y0 + h - 1)
			if corner:
				continue
			if y == y0 + h - 1:
				_px(img, x, y, PixelPipeline.MORTAR_DARK)
			elif y == y0 or x == x0:
				_px(img, x, y, PixelPipeline.STONE_LIGHT)
			elif y == y0 + h - 2 or x == x0 + w - 1:
				_px(img, x, y, PixelPipeline.STONE_DARK)
			else:
				_px(img, x, y, PixelPipeline.STONE_BASE)
	if add_moss:
		_px(img, x0 + 1, y0 + h - 2, PixelPipeline.MOSS_MID)
		_px(img, x0 + 2, y0 + h - 2, PixelPipeline.MOSS_LIGHT)


static func _paint_wood_floor(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	# 4 horizontal weathered timber planks (8px tall each) with dark plank gaps,
	# vertical butt joints, wood-grain streaks, and iron nail pixels.
	img.fill(PixelPipeline.WOOD_SHADOW)
	var joints: Array[int] = [14, 26, 9, 21]
	if variant == 1:
		joints = [20, 8, 24, 12]
	elif variant == 2:
		joints = [10, 22, 16, 27]

	for p in range(4):
		var py0: int = p * 8
		var jx: int = joints[p]
		for y in range(py0, py0 + 7):
			for x in range(TS):
				if x == jx:
					_px(img, x, y, PixelPipeline.WOOD_SHADOW)
					continue
				var col: Color = PixelPipeline.WOOD_BASE
				if y == py0:
					col = PixelPipeline.WOOD_LIGHT
				elif y == py0 + 6:
					col = PixelPipeline.WOOD_DARK
				elif y == py0 + 3 and ((x + p * 5) % 9 < 4):
					col = PixelPipeline.WOOD_DARK
				elif y == py0 + 1 and (x == jx + 1 or x == 1):
					col = PixelPipeline.WOOD_RIM
				_px(img, x, y, col)
		# Nail heads beside the plank butt joint
		_px(img, posmod(jx - 2, TS), py0 + 2, PixelPipeline.WOOD_SHADOW)
		_px(img, posmod(jx - 2, TS), py0 + 5, PixelPipeline.WOOD_SHADOW)
		_px(img, posmod(jx + 2, TS), py0 + 2, PixelPipeline.WOOD_SHADOW)
		_px(img, posmod(jx + 2, TS), py0 + 5, PixelPipeline.WOOD_SHADOW)

	# Subtle laboratory stain / damp mark on variant 2
	if variant == 2:
		_cluster_blob(img, 18, 13, 5, 3, PixelPipeline.WOOD_DARK.darkened(0.22), false)
	rng.randi()


static func _paint_mud_patch(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	_paint_damp_soil(img, rng, variant)
	# Dark wet mud depression with subtle specular sheen edge
	var cx: int = 15 if variant == 0 else 17
	var cy: int = 16
	_cluster_blob(img, cx, cy, 11, 8, PixelPipeline.SOIL_DEEP, false)
	_cluster_blob(img, cx, cy, 8, 6, PixelPipeline.MUD_WET, false)
	# Restrained damp reflection cluster along upper-left interior rim
	_px(img, cx - 4, cy - 2, PixelPipeline.MUD_SHEEN)
	_px(img, cx - 3, cy - 2, PixelPipeline.MUD_SHEEN)
	_px(img, cx - 2, cy - 3, PixelPipeline.MUD_SHEEN)
	_px(img, cx + 3, cy + 1, PixelPipeline.MUD_SHEEN)


static func _paint_broken_masonry(img: Image, rng: RandomNumberGenerator, variant: int) -> void:
	_paint_moss_slate(img, rng, variant)
	# Shattered fallen temple blocks half-buried in moss & damp earth
	_cluster_blob(img, 16, 17, 11, 8, PixelPipeline.SOIL_DARK, false)
	_draw_sunken_stone(img, 5, 7, 13, 9, true)
	_draw_sunken_stone(img, 16, 15, 11, 8, true)
	_draw_sunken_stone(img, 8, 19, 6, 5, false)
