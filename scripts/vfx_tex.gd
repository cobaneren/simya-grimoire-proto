extends RefCounted
class_name VfxTex

## Cached procedural ImageTextures and additive CanvasItemMaterial helpers
## for smooth, zero-bloat lighting, glows, soft blob shadows, and ink splatters.

static var _glow_tex: ImageTexture = null
static var _shadow_tex: ImageTexture = null
static var _ink_tex: ImageTexture = null
static var _add_mat: CanvasItemMaterial = null


static func glow_tex() -> ImageTexture:
	if _glow_tex != null:
		return _glow_tex
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (1.25 - 0.25 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


static func shadow_tex() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.65)
			img.set_pixel(x, y, Color(0.02, 0.04, 0.06, a * 0.62))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func ink_tex() -> ImageTexture:
	if _ink_tex != null:
		return _ink_tex
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = clampf((1.0 - d) * 1.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.05, 0.07, 0.06, a))
	_ink_tex = ImageTexture.create_from_image(img)
	return _ink_tex


static func additive_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat
