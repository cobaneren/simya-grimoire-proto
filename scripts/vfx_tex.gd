extends RefCounted
class_name VfxTex

## Cached procedural textures for the unified Eastward pixel-art & layered lighting pipeline:
## - Soft radial glow_tex() (linear-filtered) for HDR-style bloom halos & PointLight2D light pools.
## - Crisp nearest-neighbor pixel particle textures (no blurry vector blobs) at PIXEL_SCALE = 4.

static var _glow_tex: ImageTexture = null
static var _shadow_tex: ImageTexture = null
static var _px4_tex: ImageTexture = null
static var _ember_tex: ImageTexture = null
static var _shard_tex: ImageTexture = null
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
			# Smooth HDR-like hot core + gentle radial falloff
			a = pow(a, 1.85) * 1.15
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


static func pixel_4_tex() -> ImageTexture:
	if _px4_tex != null:
		return _px4_tex
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_px4_tex = ImageTexture.create_from_image(img)
	return _px4_tex


static func pixel_ember_tex() -> ImageTexture:
	if _ember_tex != null:
		return _ember_tex
	# Crisp 3x3 virtual pixel diamond (scaled 4x -> 12x12)
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(4, 8):
		for x in range(0, 12):
			img.set_pixel(x, y, Color.WHITE)
	for y in range(0, 12):
		for x in range(4, 8):
			img.set_pixel(x, y, Color.WHITE)
	_ember_tex = ImageTexture.create_from_image(img)
	return _ember_tex


static func pixel_shard_tex() -> ImageTexture:
	if _shard_tex != null:
		return _shard_tex
	# Crisp 3x2 jagged pixel shard (scaled 4x -> 12x8)
	var img := Image.create(12, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(0, 8):
		for x in range(0, 8):
			img.set_pixel(x, y, Color.WHITE)
	for y in range(2, 6):
		for x in range(8, 12):
			img.set_pixel(x, y, Color.WHITE)
	_shard_tex = ImageTexture.create_from_image(img)
	return _shard_tex


static func additive_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func spawn_pixel_burst(
	parent: Node,
	pos: Vector2,
	color_a: Color,
	color_b: Color,
	count: int = 8,
	speed_min: float = 55.0,
	speed_max: float = 165.0,
	life: float = 0.34,
	use_additive: bool = true,
	use_shards: bool = false
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.texture = pixel_shard_tex() if use_shards else pixel_4_tex()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if use_additive:
		p.material = additive_mat()
	p.global_position = pos
	p.z_index = 9
	p.one_shot = true
	p.explosiveness = 0.94
	p.amount = maxi(2, count)
	p.lifetime = life
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = 160.0
	p.damping_max = 260.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0

	var grad := Gradient.new()
	grad.set_color(0, color_a)
	grad.add_point(0.55, color_b)
	grad.set_color(1, Color(color_b.r, color_b.g, color_b.b, 0.0))
	p.color_ramp = grad

	p.emitting = true
	parent.add_child(p)
	var tree: SceneTree = parent.get_tree()
	if tree != null:
		var t := tree.create_timer(life + 0.12)
		t.timeout.connect(func():
			if is_instance_valid(p):
				p.queue_free()
		)
