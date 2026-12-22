extends Node2D
class_name InkDecal

## Brief fading pixel-snapped dark ink stain left on the ground after an enemy dies.

const PIXEL_SCALE: int = 4

var _pixels: Array[Dictionary] = []
var _elapsed: float = 0.0
var _duration: float = 4.6


func setup(pos: Vector2, scale_factor: float = 1.0, tint: Color = Color("#18141c")) -> void:
	global_position = Vector2(roundf(pos.x / float(PIXEL_SCALE)) * float(PIXEL_SCALE), roundf(pos.y / float(PIXEL_SCALE)) * float(PIXEL_SCALE))
	z_index = -5
	_pixels.clear()

	# Crisp pixel-grid cluster stain (core + scattered 1-2 virtual-pixel ink drops)
	var radius_px: int = maxi(2, int(round(3.0 * scale_factor)))
	for dy in range(-radius_px, radius_px + 1):
		for dx in range(-radius_px, radius_px + 1):
			var dist: float = Vector2(float(dx), float(dy) * 1.45).length()
			if dist <= float(radius_px) * 0.72 or (dist <= float(radius_px) * 1.05 and randf() < 0.45):
				var shade: Color = tint if randf() > 0.3 else Color("#24282e")
				_pixels.append({
					"pos": Vector2(float(dx * PIXEL_SCALE), float(dy * PIXEL_SCALE)),
					"col": shade,
					"alpha": 0.72 if dist <= float(radius_px) * 0.65 else 0.48,
				})
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	if _elapsed > _duration - 1.8:
		queue_redraw()


func _draw() -> void:
	var fade: float = 1.0
	if _elapsed > _duration - 1.8:
		fade = clampf((_duration - _elapsed) / 1.8, 0.0, 1.0)
	var ps: float = float(PIXEL_SCALE)
	for px in _pixels:
		var c: Color = px["col"]
		var a: float = float(px["alpha"]) * fade
		draw_rect(Rect2(px["pos"], Vector2(ps, ps)), Color(c.r, c.g, c.b, a), true)
