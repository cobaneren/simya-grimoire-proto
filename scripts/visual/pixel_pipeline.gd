extends RefCounted
class_name PixelPipeline

## Central visual architecture & rendering pipeline utilities for Simya Grimoire.
## - Virtual world resolution: 480x270 (16:9), integer-upscaled 3x to 1440x810 canvas.
## - 1 world unit = 1 native virtual pixel (zero subpixel scaling or vector blur).
## - UNIT_SCALE (0.375 = 480 / 1280) maps existing 720p SpellData spatial stats
##   to 270p virtual pixels while preserving exact gameplay timing and screen coverage.
## - Generates cached tangent-space normal maps (CanvasTexture), dithered pixel
##   contact shadows, and restrained pixel-aware PointLight2D textures.

const VIRTUAL_WIDTH: int = 480
const VIRTUAL_HEIGHT: int = 270
const VIEWPORT_SCALE: int = 3
const UI_PIXEL_SCALE: int = 3
const UNIT_SCALE: float = 0.375 # 480.0 / 1280.0
const TILE_SIZE: int = 32

# ==============================================================================
# CONTROLLED MASTER PALETTE (Eastward-inspired cool dusk vs warm handcrafted tones)
# ==============================================================================

# Outlines & selvedge
const INK_DARK := Color("#17131d")
const INK_SLATE := Color("#1c242b")
const INK_UMBER := Color("#241915")
const INK_MOSS := Color("#16211c")

# Ground: Mossy slate & forest undergrowth
const MOSS_DEEP := Color("#192421")
const MOSS_BASE := Color("#22302b")
const MOSS_MID := Color("#2d3f37")
const MOSS_LIGHT := Color("#3d5447")
const MOSS_TIP := Color("#536e58")

# Ground: Damp soil, mud & decayed leaves
const SOIL_DEEP := Color("#1d1614")
const SOIL_DARK := Color("#281f1b")
const SOIL_BASE := Color("#362a23")
const SOIL_WARM := Color("#47372d")
const SOIL_HI := Color("#5c473a")
const MUD_WET := Color("#211b19")
const MUD_SHEEN := Color("#3d3533")
const LEAF_RUST := Color("#6e3b2b")
const LEAF_OCHRE := Color("#8f6234")

# Stonework, masonry & ruins
const STONE_SHADOW := Color("#20272e")
const STONE_DARK := Color("#2d363f")
const STONE_BASE := Color("#3f4b54")
const STONE_LIGHT := Color("#56646e")
const STONE_RIM := Color("#73828c")
const MORTAR_DARK := Color("#161b20")

# Weathered timber, crates, shelves & books
const WOOD_SHADOW := Color("#2a1d17")
const WOOD_DARK := Color("#3f2c21")
const WOOD_BASE := Color("#593f2f")
const WOOD_LIGHT := Color("#785741")
const WOOD_RIM := Color("#967156")
const BRASS_DARK := Color("#6e532c")
const BRASS_LIGHT := Color("#bd944d")
const BRASS_GLEAM := Color("#ebd086")

# Bone, parchment & wax
const BONE_SHADOW := Color("#736a5c")
const BONE_MID := Color("#a39884")
const BONE_LIGHT := Color("#cfc5b0")
const BONE_HI := Color("#ebe3d0")

# Ambient & localized illumination
const AMBIENT_MIDNIGHT := Color("#8397ba")
const LIGHT_LANTERN := Color("#ffb457")
const LIGHT_CANDLE := Color("#ff9e44")
const LIGHT_ARCANE := Color("#68e4ff")
const LIGHT_EMBER := Color("#ff7433")
const LIGHT_MERGED := Color("#d49eff")

# Elemental & Merged UI / VFX accents
const ELEM_FIRE := Color("#e05834")
const ELEM_FIRE_HI := Color("#ffd15c")
const ELEM_WATER := Color("#2f89c9")
const ELEM_WATER_HI := Color("#75e6ff")
const ELEM_EARTH := Color("#bd883c")
const ELEM_EARTH_HI := Color("#f0c86e")
const ELEM_WIND := Color("#2fa38d")
const ELEM_WIND_HI := Color("#7cf0d1")
const ELEM_MERGED_VIOLET := Color("#9b5cff")
const ELEM_MERGED_GOLD := Color("#ffd25e")

static var _shadow_cache: Dictionary = {}
static var _light_cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial = null


static func vpx(val_720p: float) -> float:
	return val_720p * UNIT_SCALE


static func snap_pos(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x), roundf(p.y))


static func additive_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func bayer2(x: int, y: int) -> float:
	var idx: int = posmod(x, 2) + posmod(y, 2) * 2
	match idx:
		0: return 0.125
		1: return 0.625
		2: return 0.875
		_: return 0.375


## Builds a nearest-neighbor CanvasTexture pairing a crisp diffuse pixel image
## with an automatically derived tangent-space normal map so 2D PointLight2D
## illumination catches pixel bevels, stone edges, and cloth folds without blur.
static func make_canvas_tex(diffuse: Image, bevel_strength: float = 1.65, wrap_edges: bool = false) -> CanvasTexture:
	var w: int = diffuse.get_width()
	var h: int = diffuse.get_height()
	var heights := PackedFloat32Array()
	heights.resize(w * h)

	for y in range(h):
		for x in range(w):
			var c: Color = diffuse.get_pixel(x, y)
			if c.a < 0.05:
				heights[y * w + x] = 0.0
			else:
				# Combine perceptual luminance with solid silhouette presence
				var lum: float = c.r * 0.30 + c.g * 0.52 + c.b * 0.18
				heights[y * w + x] = 0.32 + lum * 0.68

	var norm := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var c: Color = diffuse.get_pixel(x, y)
			if c.a < 0.05:
				norm.set_pixel(x, y, Color(0.5, 0.5, 1.0, 0.0))
				continue
			var hl: float = _sample_h(heights, w, h, x - 1, y, wrap_edges)
			var hr: float = _sample_h(heights, w, h, x + 1, y, wrap_edges)
			var hu: float = _sample_h(heights, w, h, x, y - 1, wrap_edges)
			var hd: float = _sample_h(heights, w, h, x, y + 1, wrap_edges)

			var dx: float = (hl - hr) * bevel_strength
			var dy: float = (hu - hd) * bevel_strength
			var v := Vector3(dx, dy, 1.0).normalized()
			norm.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5, 1.0))

	var ct := CanvasTexture.new()
	ct.diffuse_texture = ImageTexture.create_from_image(diffuse)
	ct.normal_texture = ImageTexture.create_from_image(norm)
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return ct


static func _sample_h(heights: PackedFloat32Array, w: int, h: int, x: int, y: int, wrap: bool) -> float:
	var sx: int = posmod(x, w) if wrap else clampi(x, 0, w - 1)
	var sy: int = posmod(y, h) if wrap else clampi(y, 0, h - 1)
	return heights[sy * w + sx]


## Crisp pixel-art elliptical contact shadow with inner umbra & Bayer-dithered edge.
static func get_shadow_tex(rx: int, ry: int) -> ImageTexture:
	var crx: int = maxi(2, rx)
	var cry: int = maxi(1, ry)
	var key := "%d:%d" % [crx, cry]
	if _shadow_cache.has(key):
		return _shadow_cache[key] as ImageTexture

	var w: int = crx * 2 + 2
	var h: int = cry * 2 + 2
	var cx: float = (w - 1) * 0.5
	var cy: float = (h - 1) * 0.5
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var umbra := Color(0.03, 0.05, 0.09, 0.48)
	var penumbra := Color(0.04, 0.06, 0.11, 0.28)

	for y in range(h):
		var ny: float = (float(y) - cy) / float(cry)
		for x in range(w):
			var nx: float = (float(x) - cx) / float(crx)
			var d2: float = nx * nx + ny * ny
			if d2 <= 0.58:
				img.set_pixel(x, y, umbra)
			elif d2 <= 1.0:
				var edge_w: float = (1.0 - d2) / 0.42
				if edge_w > bayer2(x, y) * 0.65:
					img.set_pixel(x, y, penumbra)

	var tex := ImageTexture.create_from_image(img)
	_shadow_cache[key] = tex
	return tex


## Controlled pixel-grid-aware PointLight2D radial texture (subtle quantized bands +
## gentle dither so lighting respects pixel artwork without harsh rings or huge blurry blobs).
static func get_light_tex(diameter: int = 96) -> ImageTexture:
	var sz: int = clampi(diameter, 24, 256)
	if _light_cache.has(sz):
		return _light_cache[sz] as ImageTexture

	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (sz - 1) * 0.5
	var bands: float = 10.0

	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - c, float(y) - c).length() / c
			if d >= 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var raw: float = pow(1.0 - d, 1.95)
			# Subtle ordered-dither quantization so falloff feels warm and pixel-native
			var dither: float = (bayer2(x, y) - 0.5) * (0.45 / bands)
			var q: float = clampf(floor((raw + dither) * bands) / bands, 0.0, 1.0)
			var blended: float = lerpf(raw, q, 0.55)
			img.set_pixel(x, y, Color(blended, blended, blended, 1.0))

	var tex := ImageTexture.create_from_image(img)
	_light_cache[sz] = tex
	return tex
