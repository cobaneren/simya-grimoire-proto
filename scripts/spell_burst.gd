extends Node2D
class_name SpellBurst

## Additive runic expanding ring / arc spark visual for spell hits, casts, and bounces.

var _color: Color = Color.WHITE
var _start_radius: float = 6.0
var _end_radius: float = 28.0
var _duration: float = 0.22
var _elapsed: float = 0.0
var _line_end: Vector2 = Vector2.ZERO
var _is_line: bool = false
var _glow: Sprite2D = null


func setup_ring(pos: Vector2, color: Color, start_r: float, end_r: float, duration: float = 0.22) -> void:
	global_position = pos
	_color = color
	_start_radius = start_r
	_end_radius = end_r
	_duration = duration
	_is_line = false
	material = VfxTex.additive_mat()
	z_index = 6

	_glow = Sprite2D.new()
	_glow.texture = VfxTex.glow_tex()
	_glow.material = VfxTex.additive_mat()
	_glow.modulate = Color(color.r, color.g, color.b, 0.72)
	var sc: float = maxf(0.18, end_r / 56.0)
	_glow.scale = Vector2(sc, sc)
	add_child(_glow)

	queue_redraw()


func setup_line(from_pos: Vector2, to_pos: Vector2, color: Color, duration: float = 0.16) -> void:
	global_position = from_pos
	_line_end = to_pos - from_pos
	_color = color
	_duration = duration
	_is_line = true
	material = VfxTex.additive_mat()
	z_index = 6
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	if _glow != null:
		_glow.modulate.a = (1.0 - t) * 0.65
		var base_sc: float = maxf(0.18, _end_radius / 56.0)
		_glow.scale = Vector2.ONE * (base_sc * (0.55 + 0.65 * t))
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
	var alpha: float = 1.0 - t
	if _is_line:
		draw_line(Vector2.ZERO, _line_end, Color(_color.r, _color.g, _color.b, alpha * 0.5), 7.5 * alpha, true)
		draw_line(Vector2.ZERO, _line_end, Color(1.0, 1.0, 1.0, alpha * 0.92), 2.5 * alpha, true)
	else:
		var r: float = lerpf(_start_radius, _end_radius, ease_t)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(_color.r, _color.g, _color.b, alpha * 0.92), 3.8 * (1.0 - t * 0.45), true)
		draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, alpha * 0.5), 1.8 * (1.0 - t * 0.5), true)
