extends Node2D
class_name InkDecal

## Fading 1:1 virtual-pixel ground combat stain rendered on GroundLevelEffects.

var _pixels: Array[Dictionary] = []
var _elapsed: float = 0.0
var _duration: float = 4.6


func setup(pos: Vector2, scale_factor: float = 1.0, tint: Color = PixelPipeline.INK_DARK) -> void:
	global_position = PixelPipeline.snap_pos(pos)
	z_as_relative = false
	z_index = -30
	_pixels.clear()

	var radius_px: int = maxi(2, int(round(3.5 * scale_factor)))
	for dy in range(-radius_px, radius_px + 1):
		for dx in range(-radius_px, radius_px + 1):
			var dist: float = Vector2(float(dx), float(dy) * 1.45).length()
			if dist <= float(radius_px) * 0.72 or (dist <= float(radius_px) * 1.05 and randf() < 0.45):
				var shade: Color = tint if randf() > 0.3 else Color("#232830")
				_pixels.append({
					"pos": Vector2(float(dx), float(dy)),
					"col": shade,
					"alpha": 0.70 if dist <= float(radius_px) * 0.65 else 0.46,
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
	for px in _pixels:
		var c: Color = px["col"]
		var a: float = float(px["alpha"]) * fade
		draw_rect(Rect2(px["pos"], Vector2.ONE), Color(c.r, c.g, c.b, a), true)
