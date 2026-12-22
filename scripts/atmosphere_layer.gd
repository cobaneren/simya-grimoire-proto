extends CanvasLayer
class_name AtmosphereLayer

## Screen-space part of the 3-layer Eastward-style lighting pass:
## - Gentle midnight blue-slate radial edge vignette with a clear center cutout (NOT pitch black).
## - Two sparse layers of soft colored ambient mist drifting slowly across the clearing.


func _ready() -> void:
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_midnight_vignette()
	_build_ambient_mist()


func _build_midnight_vignette() -> void:
	var w: int = 256
	var h: int = 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var midnight_slate := Color("#0d1626")

	for y in range(h):
		var vy: float = (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var vx: float = (float(x) / float(w - 1)) * 2.0 - 1.0
			var dist: float = sqrt(vx * vx * 0.85 + vy * vy * 1.02)
			# Clear radial center cutout, gentle midnight blue-slate vignette near edges
			var vig: float = smoothstep(0.48, 1.38, dist)
			var alpha: float = clampf(vig * 0.44, 0.0, 0.46)
			img.set_pixel(x, y, Color(midnight_slate.r, midnight_slate.g, midnight_slate.b, alpha))

	var tex := ImageTexture.create_from_image(img)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth radial gradient
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


func _build_ambient_mist() -> void:
	# Layer A: Soft cool cyan-teal mist drifting slowly across the clearing
	var cyan_mist := _create_mist_emitter(
		12,
		12.5,
		Vector2(1.0, -0.18),
		9.0,
		20.0,
		1.8,
		3.6,
		Color(0.18, 0.56, 0.62, 0.11)
	)
	add_child(cyan_mist)

	# Layer B: Sparse warm-blue / twilight lavender upper mist wisps for depth
	var twilight_mist := _create_mist_emitter(
		8,
		15.0,
		Vector2(-0.85, 0.15),
		6.0,
		14.0,
		2.2,
		4.2,
		Color(0.32, 0.44, 0.68, 0.08)
	)
	add_child(twilight_mist)


func _create_mist_emitter(
	amount: int,
	lifetime: float,
	dir: Vector2,
	vel_min: float,
	vel_max: float,
	scale_min: float,
	scale_max: float,
	tint: Color
) -> CPUParticles2D:
	var mist := CPUParticles2D.new()
	mist.texture = VfxTex.glow_tex()
	mist.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mist.position = Vector2(640.0, 360.0)
	mist.amount = amount
	mist.lifetime = lifetime
	mist.preprocess = lifetime * 0.5
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(740.0, 420.0)
	mist.direction = dir
	mist.spread = 20.0
	mist.gravity = Vector2.ZERO
	mist.initial_velocity_min = vel_min
	mist.initial_velocity_max = vel_max
	mist.scale_amount_min = scale_min
	mist.scale_amount_max = scale_max
	mist.color = Color.WHITE

	var grad := Gradient.new()
	grad.set_color(0, Color(tint.r, tint.g, tint.b, 0.0))
	grad.add_point(0.25, tint)
	grad.add_point(0.75, Color(tint.r, tint.g, tint.b, tint.a * 0.85))
	grad.set_color(1, Color(tint.r, tint.g, tint.b, 0.0))
	mist.color_ramp = grad

	mist.emitting = true
	return mist
