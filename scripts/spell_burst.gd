extends Node2D
class_name SpellBurst

## Native 1:1 virtual-pixel expanding impact rings & bounce/chain pixel streaks
## paired with restrained pixel-grid-aware PointLight2D illumination.
## Merged spells (dual_merged = true) render layered violet & gold pixel rings.

var _color: Color = Color.WHITE
var _secondary: Color = Color(1.0, 0.96, 0.8)
var _start_radius: float = 3.0
var _end_radius: float = 14.0
var _duration: float = 0.24
var _elapsed: float = 0.0
var _line_end: Vector2 = Vector2.ZERO
var _is_line: bool = false
var _dual_tone: bool = false

var _light: PointLight2D = null
var _base_light_energy: float = 0.75


func setup_ring(
	pos: Vector2,
	color: Color,
	start_r: float,
	end_r: float,
	duration: float = 0.24,
	dual_merged: bool = false
) -> void:
	global_position = PixelPipeline.snap_pos(pos)
	_color = color
	_secondary = PixelPipeline.ELEM_MERGED_GOLD if dual_merged else color.lerp(Color.WHITE, 0.55)
	_start_radius = start_r
	_end_radius = end_r
	_duration = duration
	_is_line = false
	_dual_tone = dual_merged
	material = PixelPipeline.additive_mat()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_light = PointLight2D.new()
	var diam: int = clampi(int(end_r * 3.4), 36, 160)
	_light.texture = PixelPipeline.get_light_tex(diam)
	_light.color = PixelPipeline.LIGHT_MERGED.lerp(PixelPipeline.ELEM_MERGED_GOLD, 0.45) if dual_merged else color.lerp(Color.WHITE, 0.2)
	_base_light_energy = clampf(end_r / 20.0, 0.55, 1.35)
	_light.energy = _base_light_energy
	_light.height = 14.0
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


func setup_line(from_pos: Vector2, to_pos: Vector2, color: Color, duration: float = 0.16) -> void:
	global_position = PixelPipeline.snap_pos(from_pos)
	_line_end = PixelPipeline.snap_pos(to_pos) - global_position
	_color = color
	_secondary = color.lerp(Color.WHITE, 0.65)
	_duration = duration
	_is_line = true
	material = PixelPipeline.additive_mat()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var inv: float = 1.0 - t
	if _light != null:
		_light.energy = _base_light_energy * inv * inv
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
	var alpha: float = 1.0 - t

	if _is_line:
		var dist: float = _line_end.length()
		var steps: int = maxi(2, int(dist / 2.0))
		for i in range(steps + 1):
			var p: Vector2 = (_line_end * (float(i) / float(steps))).round()
			draw_rect(Rect2(p.x, p.y, 1.0, 1.0), Color(_color.r, _color.g, _color.b, alpha * 0.92), true)
			if i % 2 == 0:
				draw_rect(Rect2(p.x, p.y - 1.0, 1.0, 1.0), Color(_secondary.r, _secondary.g, _secondary.b, alpha * 0.8), true)
		return

	var r: float = lerpf(_start_radius, _end_radius, ease_t)
	var dots: int = clampi(int(round(r * 2.2)), 12, 52)
	var col_outer := Color(_color.r, _color.g, _color.b, alpha * 0.95)
	var col_inner := Color(_secondary.r, _secondary.g, _secondary.b, alpha * 0.85)
	var violet := Color(PixelPipeline.ELEM_MERGED_VIOLET.r, PixelPipeline.ELEM_MERGED_VIOLET.g, PixelPipeline.ELEM_MERGED_VIOLET.b, alpha * 0.95)
	var gold := Color(PixelPipeline.ELEM_MERGED_GOLD.r, PixelPipeline.ELEM_MERGED_GOLD.g, PixelPipeline.ELEM_MERGED_GOLD.b, alpha * 0.95)

	for i in range(dots):
		var ang: float = (TAU / float(dots)) * float(i) + t * 0.5
		var px: float = roundf(cos(ang) * r)
		var py: float = roundf(sin(ang) * r * 0.86)
		var c: Color = (violet if (i % 2 == 0) else gold) if _dual_tone else col_outer
		draw_rect(Rect2(px, py, 1.0, 1.0), c, true)
		if _dual_tone and i % 4 == 0:
			var r_in: float = r * 0.68
			draw_rect(Rect2(roundf(cos(ang) * r_in), roundf(sin(ang) * r_in * 0.86), 2.0, 2.0), gold if (i % 8 == 0) else violet, true)
		elif i % 3 == 0:
			var r2: float = r * 0.72
			draw_rect(Rect2(roundf(cos(ang) * r2), roundf(sin(ang) * r2 * 0.86), 1.0, 1.0), col_inner, true)
