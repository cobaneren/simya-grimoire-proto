extends Node2D
class_name DamageNumber

## Lightweight floating damage number that rises and fades out.

var _text: String = "0"
var _color: Color = Color.WHITE
var _elapsed: float = 0.0
var _duration: float = 0.48
var _velocity: Vector2 = Vector2(0, -48.0)
var _font_size: int = 14


func setup(pos: Vector2, amount: float, color: Color = Color(1.0, 0.96, 0.82), is_crit: bool = false) -> void:
	global_position = pos + Vector2(randf_range(-10.0, 10.0), -18.0)
	_text = str(maxi(1, int(round(amount))))
	_color = color
	_font_size = 18 if is_crit else 14
	_velocity = Vector2(randf_range(-14.0, 14.0), -58.0 if is_crit else -44.0)
	z_index = 20
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	global_position += _velocity * delta
	_velocity.y *= 0.94
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var alpha: float = clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	var shadow_col := Color(0.0, 0.0, 0.0, alpha * 0.75)
	var main_col := Color(_color.r, _color.g, _color.b, alpha)
	draw_string(font, Vector2(-12, 1), _text, HORIZONTAL_ALIGNMENT_CENTER, 28, _font_size, shadow_col)
	draw_string(font, Vector2(-13, 0), _text, HORIZONTAL_ALIGNMENT_CENTER, 28, _font_size, main_col)
