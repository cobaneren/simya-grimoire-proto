extends Node2D
class_name InkDecal

## Lingering dark ink/ooze splatter decal left behind when an enemy dies.

var _blobs: Array[Dictionary] = []
var _elapsed: float = 0.0
var _duration: float = 6.5


func setup(pos: Vector2, scale_factor: float = 1.0, tint: Color = Color(0.05, 0.07, 0.06, 0.72)) -> void:
	global_position = pos
	z_index = -5
	_blobs.clear()
	var count: int = randi_range(4, 7)
	for i in range(count):
		var ang: float = randf() * TAU
		var dist: float = randf_range(0.0, 20.0 * scale_factor) if i > 0 else 0.0
		var r: float = randf_range(7.0, 18.0) * scale_factor if i == 0 else randf_range(3.5, 11.0) * scale_factor
		_blobs.append({
			"offset": Vector2(cos(ang) * dist, sin(ang) * dist * 0.65),
			"r": r,
			"col": tint,
		})
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	if _elapsed > _duration - 2.0:
		queue_redraw()


func _draw() -> void:
	var fade: float = 1.0
	if _elapsed > _duration - 2.0:
		fade = clampf((_duration - _elapsed) / 2.0, 0.0, 1.0)
	for b in _blobs:
		var c: Color = b["col"]
		draw_set_transform(b["offset"], 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, float(b["r"]), Color(c.r, c.g, c.b, c.a * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
