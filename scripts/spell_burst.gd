extends Node2D
class_name SpellBurst

## Lightweight expanding ring / spark visual for spell hits and bounces.

var _color: Color = Color.WHITE
var _start_radius: float = 6.0
var _end_radius: float = 28.0
var _duration: float = 0.22
var _elapsed: float = 0.0
var _line_end: Vector2 = Vector2.ZERO
var _is_line: bool = false


func setup_ring(pos: Vector2, color: Color, start_r: float, end_r: float, duration: float = 0.22) -> void:
	global_position = pos
	_color = color
	_start_radius = start_r
	_end_radius = end_r
	_duration = duration
	_is_line = false
	queue_redraw()


func setup_line(from_pos: Vector2, to_pos: Vector2, color: Color, duration: float = 0.16) -> void:
	global_position = from_pos
	_line_end = to_pos - from_pos
	_color = color
	_duration = duration
	_is_line = true
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var alpha := 1.0 - t
	if _is_line:
		draw_line(Vector2.ZERO, _line_end, Color(_color.r, _color.g, _color.b, alpha * 0.9), 3.0 * (1.0 - t * 0.5), true)
	else:
		var r := lerpf(_start_radius, _end_radius, t)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(_color.r, _color.g, _color.b, alpha * 0.85), 3.0 * (1.0 - t * 0.5), true)
