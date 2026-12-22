extends RefCounted
class_name VfxTex

## Shared lightweight texture & pooled particle facade for the 480x270 virtual
## pixel pipeline. Delegates particle bursts to PixelParticleSystem so combat
## effects allocate zero Nodes or Timers during large enemy waves.


static func glow_tex(diameter: int = 96) -> ImageTexture:
	return PixelPipeline.get_light_tex(diameter)


static func shadow_tex(rx: int = 10, ry: int = 4) -> ImageTexture:
	return PixelPipeline.get_shadow_tex(rx, ry)


static func additive_mat() -> CanvasItemMaterial:
	return PixelPipeline.additive_mat()


static func spawn_pixel_burst(
	_parent: Node,
	pos: Vector2,
	color_a: Color,
	color_b: Color,
	count: int = 8,
	speed_min: float = 20.0,
	speed_max: float = 65.0,
	life: float = 0.34,
	use_additive: bool = true,
	use_shards: bool = false,
	shape_override: int = -1,
	gravity_y: float = 0.0
) -> void:
	var pool: PixelParticleSystem = PixelParticleSystem.instance
	if pool == null or not is_instance_valid(pool):
		return
	var sh: int = PixelParticleSystem.Shape.SHARD if use_shards else PixelParticleSystem.Shape.SQUARE
	if shape_override >= 0:
		sh = shape_override
	pool.emit_burst(pos, color_a, color_b, count, speed_min, speed_max, life, use_additive, sh, gravity_y)
