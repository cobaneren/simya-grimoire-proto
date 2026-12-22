extends Node2D
class_name DamageNumber

## Clean floating damage popup with smooth vertical ease-out and subtle pop scale.

var _text: String = "0"
var _color: Color = Color.WHITE
var _elapsed: float = 0.0
var _duration: float = 0.52
var _start_pos: Vector2 = Vector2.ZERO
var _rise_dist: float = 38.0
var _drift_x: float = 0.0
var _font_size: int = 14


func setup(pos: Vector2, amount: float, color: Color = Color(1.0, 0.96, 0.82), is_crit: bool = false) -> void:
	_start_pos = pos + Vector2(randf_range(-10.0, 10.0), -22.0)
	global_position = _start_pos
	_text = str(maxi(1, int(round(amount))))
	_color = color
	_font_size = 19 if is_crit else 14
	_rise_dist = 46.0 if is_crit else 34.0
	_drift_x = randf_range(-12.0, 12.0)
	z_index = 25
	scale = Vector2(1.35, 1.35) if is_crit else Vector2(1.15, 1.15)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	global_position = _start_pos + Vector2(_drift_x * ease_out, -_rise_dist * ease_out)
	scale = scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var font: Font = UiTheme.heading_font()
	if font == null:
		font = ThemeDB.fallback_font
	if font == null:
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = clampf(1.0 - pow(t, 2.0), 0.0, 1.0)
	var shadow_col := Color(0.02, 0.03, 0.04, alpha * 0.88)
	var main_col := Color(_color.r, _color.g, _color.b, alpha)
	draw_string(font, Vector2(-13, 1.5), _text, HORIZONTAL_ALIGNMENT_CENTER, 30, _font_size, shadow_col)
	draw_string(font, Vector2(-14, 0), _text, HORIZONTAL_ALIGNMENT_CENTER, 30, _font_size, main_col)
