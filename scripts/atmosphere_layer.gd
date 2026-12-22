extends CanvasLayer
class_name AtmosphereLayer

## Renders a subtle procedural radial dark vignette around screen edges
## and sparse, slow-drifting dark cyan mist particles for atmospheric depth.
## Pure TextureRect + CPUParticles2D so it renders reliably on Android GL Compatibility.


func _ready() -> void:
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_vignette()
	_build_mist_particles()


func _build_vignette() -> void:
	var w: int = 256
	var h: int = 144
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var vy: float = (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var vx: float = (float(x) / float(w - 1)) * 2.0 - 1.0
			var dist: float = sqrt(vx * vx * 0.86 + vy * vy * 1.04)
			var vig: float = smoothstep(0.45, 1.38, dist)
			var alpha: float = clampf(vig * 0.54, 0.0, 0.58)
			img.set_pixel(x, y, Color(0.02, 0.04, 0.05, alpha))

	var tex := ImageTexture.create_from_image(img)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


func _build_mist_particles() -> void:
	var mist := CPUParticles2D.new()
	mist.texture = VfxTex.glow_tex()
	mist.position = Vector2(640.0, 360.0)
	mist.amount = 14
	mist.lifetime = 11.0
	mist.preprocess = 6.0
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(720.0, 420.0)
	mist.direction = Vector2(1.0, -0.22)
	mist.spread = 22.0
	mist.gravity = Vector2.ZERO
	mist.initial_velocity_min = 8.0
	mist.initial_velocity_max = 22.0
	mist.scale_amount_min = 1.6
	mist.scale_amount_max = 3.6
	mist.color = Color(0.14, 0.42, 0.46, 0.11)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.14, 0.42, 0.46, 0.0))
	grad.add_point(0.25, Color(0.14, 0.42, 0.46, 0.12))
	grad.add_point(0.75, Color(0.12, 0.36, 0.42, 0.10))
	grad.set_color(1, Color(0.10, 0.30, 0.36, 0.0))
	mist.color_ramp = grad

	mist.emitting = true
	add_child(mist)
