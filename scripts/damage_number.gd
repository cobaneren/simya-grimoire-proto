extends Node2D
class_name DamageNumber

## Crisp handcrafted 3x5 bitmap pixel-digit floating damage popup rendered at
## native 1:1 virtual pixel resolution (zero anti-aliased TTF blur).

const DIGITS: Dictionary = {
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "011", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"],
	"7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "111"],
}

var _text: String = "0"
var _color: Color = Color.WHITE
var _elapsed: float = 0.0
var _duration: float = 0.50
var _start_pos: Vector2 = Vector2.ZERO
var _rise_dist: float = 13.0
var _drift_x: float = 0.0
var _is_crit: bool = false


func setup(pos: Vector2, amount: float, color: Color = Color(1.0, 0.96, 0.82), is_crit: bool = false) -> void:
	_start_pos = PixelPipeline.snap_pos(pos + Vector2(randf_range(-4.0, 4.0), -2.0))
	global_position = _start_pos
	_text = str(maxi(1, int(round(amount))))
	_color = color
	_is_crit = is_crit
	_rise_dist = 16.0 if is_crit else 12.0
	_drift_x = randf_range(-4.0, 4.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	global_position = PixelPipeline.snap_pos(_start_pos + Vector2(_drift_x * ease_out, -_rise_dist * ease_out))
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = clampf(1.0 - pow(t, 2.2), 0.0, 1.0)
	var px_sz: int = 2 if (_is_crit and _elapsed < 0.14) else 1
	var step_x: int = 4 * px_sz
	var total_w: int = _text.length() * step_x - px_sz
	var x0: int = -total_w / 2
	var y0: int = -(5 * px_sz) / 2

	var outline := Color(0.08, 0.07, 0.11, alpha * 0.92)
	var fill := Color(_color.r, _color.g, _color.b, alpha)

	for i in range(_text.length()):
		var ch: String = _text.substr(i, 1)
		if not DIGITS.has(ch):
			continue
		var rows: Array = DIGITS[ch]
		var gx: int = x0 + i * step_x
		# 1px dark drop-outline pass
		for ry in range(5):
			var line: String = rows[ry]
			for rx in range(3):
				if line[rx] == "1":
					draw_rect(Rect2(gx + rx * px_sz - 1, y0 + ry * px_sz, px_sz + 2, px_sz + 1), outline, true)
		# Crisp bright digit pass
		for ry in range(5):
			var line: String = rows[ry]
			for rx in range(3):
				if line[rx] == "1":
					draw_rect(Rect2(gx + rx * px_sz, y0 + ry * px_sz, px_sz, px_sz), fill, true)
