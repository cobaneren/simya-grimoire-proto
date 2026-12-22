extends CanvasLayer
class_name AtmosphereLayer

## Restrained screen-edge atmospheric compositing & player damage feedback:
## - Subtle cool midnight-blue perimeter vignette (never heavy or blurry in center).
## - Sparse pixel-grid-snapped drifting forest spores & ember motes.
## - Brief player damage crimson edge flash + controlled low-health pulse (<25% HP).

var _crimson_rect: TextureRect = null
var _motes_layer: _PixelMotesOverlay = null
var _damage_flash: float = 0.0
var _hp_ratio: float = 1.0
var _pulse_time: float = 0.0


class _PixelMotesOverlay extends Control:
	const PS: float = float(PixelPipeline.UI_PIXEL_SCALE) # 3.0 -> matches 480x270 grid
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		var rng := RandomNumberGenerator.new()
		rng.seed = 61209
		for i in range(18):
			var warm: bool = (i % 4 == 0)
			_motes.append({
				"x": rng.randf_range(0.0, 1440.0),
				"y": rng.randf_range(0.0, 810.0),
				"vx": rng.randf_range(8.0, 20.0) * (1.0 if i % 2 == 0 else -0.7),
				"vy": rng.randf_range(-14.0, -5.0) if warm else rng.randf_range(-4.0, 4.0),
				"phase": rng.randf() * TAU,
				"col": Color(1.0, 0.72, 0.36, 0.30) if warm else Color(0.45, 0.80, 0.88, 0.20),
				"sz": 1.0 if (i % 3 != 0) else 2.0,
			})

	func tick(delta: float, t: float) -> void:
		var bounds: Vector2 = size if size.x > 64.0 else Vector2(1440.0, 810.0)
		for m in _motes:
			var nx: float = float(m["x"]) + float(m["vx"]) * delta
			var ny: float = float(m["y"]) + (float(m["vy"]) + sin(t * 1.3 + float(m["phase"])) * 4.0) * delta
			m["x"] = fposmod(nx, bounds.x)
			m["y"] = fposmod(ny, bounds.y)
		queue_redraw()

	func _draw() -> void:
		for m in _motes:
			var sx: float = floor(float(m["x"]) / PS) * PS
			var sy: float = floor(float(m["y"]) / PS) * PS
			var s: float = float(m["sz"]) * PS
			draw_rect(Rect2(sx, sy, s, s), m["col"], true)


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_midnight_vignette()
	_motes_layer = _PixelMotesOverlay.new()
	add_child(_motes_layer)
	_build_crimson_edge_overlay()


func trigger_damage_flash() -> void:
	_damage_flash = 0.22


func set_hp_ratio(ratio: float) -> void:
	_hp_ratio = clampf(ratio, 0.0, 1.0)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _motes_layer != null and not get_tree().paused:
		_motes_layer.tick(delta, _pulse_time)

	if _damage_flash > 0.0:
		_damage_flash = maxf(0.0, _damage_flash - delta)

	if _crimson_rect == null:
		return

	var flash_alpha: float = (_damage_flash / 0.22) * 0.56
	var low_hp_alpha: float = 0.0
	if _hp_ratio > 0.0 and _hp_ratio < 0.25:
		var pulse: float = 0.55 + 0.45 * sin(_pulse_time * 5.0)
		var urgency: float = clampf((0.25 - _hp_ratio) / 0.25, 0.35, 1.0)
		low_hp_alpha = 0.30 * pulse * urgency

	var final_a: float = clampf(maxf(flash_alpha, low_hp_alpha), 0.0, 0.65)
	_crimson_rect.modulate.a = final_a
	_crimson_rect.visible = (final_a > 0.005)


func _build_midnight_vignette() -> void:
	# Virtual-resolution 160x90 dithered pixel vignette (upscaled nearest-neighbor)
	var w: int = 160
	var h: int = 90
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var midnight := Color("#0a111c")

	for y in range(h):
		var vy: float = (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var vx: float = (float(x) / float(w - 1)) * 2.0 - 1.0
			var dist: float = sqrt(vx * vx * 0.86 + vy * vy * 1.04)
			var vig: float = smoothstep(0.62, 1.38, dist)
			var dither: float = (PixelPipeline.bayer2(x, y) - 0.5) * 0.06
			var q: float = clampf(floor((vig + dither) * 7.0) / 7.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(midnight.r, midnight.g, midnight.b, q * 0.42))

	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(img)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


func _build_crimson_edge_overlay() -> void:
	var w: int = 160
	var h: int = 90
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var crimson := Color("#b81d26")

	for y in range(h):
		var vy: float = (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var vx: float = (float(x) / float(w - 1)) * 2.0 - 1.0
			var dist: float = sqrt(vx * vx * 0.88 + vy * vy * 1.04)
			var edge: float = smoothstep(0.54, 1.32, dist)
			var q: float = clampf(floor(edge * 6.0) / 6.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(crimson.r, crimson.g, crimson.b, q))

	_crimson_rect = TextureRect.new()
	_crimson_rect.texture = ImageTexture.create_from_image(img)
	_crimson_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crimson_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_crimson_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crimson_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crimson_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crimson_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_crimson_rect.visible = false
	add_child(_crimson_rect)
