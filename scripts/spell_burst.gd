extends Node2D
class_name SpellBurst

## Crisp pixel-stepped expanding ring / streak burst + dynamic PointLight2D light pool
## & soft HDR-style additive bloom halo so impacts and explosions illuminate nearby ground & enemies.

const PIXEL_SCALE: int = 4

var _color: Color = Color.WHITE
var _secondary: Color = Color(1.0, 0.96, 0.8)
var _start_radius: float = 8.0
var _end_radius: float = 32.0
var _duration: float = 0.24
var _elapsed: float = 0.0
var _line_end: Vector2 = Vector2.ZERO
var _is_line: bool = false
var _dual_tone: bool = false

var _glow: Sprite2D = null
var _light: PointLight2D = null
var _base_light_energy: float = 0.85


func setup_ring(
	pos: Vector2,
	color: Color,
	start_r: float,
	end_r: float,
	duration: float = 0.24,
	dual_merged: bool = false
) -> void:
	global_position = pos
	_color = color
	_secondary = Color("#ffd166") if dual_merged else color.lerp(Color.WHITE, 0.55)
	_start_radius = start_r
	_end_radius = end_r
	_duration = duration
	_is_line = false
	_dual_tone = dual_merged
	material = VfxTex.additive_mat()
	z_index = 7

	# Soft HDR-style additive bloom halo (linear filtered for smooth bloom)
	_glow = Sprite2D.new()
	_glow.texture = VfxTex.glow_tex()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.material = VfxTex.additive_mat()
	_glow.modulate = Color(color.r, color.g, color.b, 0.82)
	var sc: float = maxf(0.28, end_r / 42.0)
	_glow.scale = Vector2(sc, sc)
	add_child(_glow)

	# Dynamic radial PointLight2D flash punching warm/colored light through ambient darkness
	_light = PointLight2D.new()
	_light.texture = VfxTex.glow_tex()
	_light.color = Color("#d89bff").lerp(Color("#ffd166"), 0.5) if dual_merged else color.lerp(Color.WHITE, 0.25)
	_base_light_energy = clampf(end_r / 48.0, 0.65, 1.85)
	_light.energy = _base_light_energy
	_light.texture_scale = clampf(end_r / 24.0, 1.4, 4.4)
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


func setup_line(from_pos: Vector2, to_pos: Vector2, color: Color, duration: float = 0.16) -> void:
	global_position = from_pos
	_line_end = to_pos - from_pos
	_color = color
	_secondary = color.lerp(Color.WHITE, 0.65)
	_duration = duration
	_is_line = true
	material = VfxTex.additive_mat()
	z_index = 7
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var inv: float = 1.0 - t
	if _glow != null:
		_glow.modulate.a = inv * inv * 0.78
		var base_sc: float = maxf(0.28, _end_radius / 42.0)
		_glow.scale = Vector2.ONE * (base_sc * (0.52 + 0.65 * t))
	if _light != null:
		_light.energy = _base_light_energy * inv * inv
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var ease_t: float = 1.0 - pow(1.0 - t, 2.2)
	var alpha: float = 1.0 - t
	var ps: float = float(PIXEL_SCALE)

	if _is_line:
		# Crisp pixel-stepped streak dots along the bounce/chain path
		var dist: float = _line_end.length()
		var steps: int = maxi(2, int(dist / (ps * 1.6)))
		for i in range(steps + 1):
			var p: Vector2 = _line_end * (float(i) / float(steps))
			var sp := Vector2(roundf(p.x / ps) * ps, roundf(p.y / ps) * ps)
			draw_rect(Rect2(sp - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), Color(_color.r, _color.g, _color.b, alpha * 0.9), true)
			if i % 2 == 0:
				draw_rect(Rect2(sp - Vector2(ps * 0.5, ps * 0.5), Vector2(ps * 0.5, ps * 0.5)), Color(_secondary.r, _secondary.g, _secondary.b, alpha), true)
		return

	# Crisp expanding pixel ring plotted on the 4x virtual pixel grid
	var r: float = lerpf(_start_radius, _end_radius, ease_t)
	var dots: int = clampi(int(round(r * 0.55)), 12, 44)
	var col_outer := Color(_color.r, _color.g, _color.b, alpha * 0.95)
	var col_inner := Color(_secondary.r, _secondary.g, _secondary.b, alpha * 0.85)
	var violet := Color(0.71, 0.42, 1.0, alpha * 0.95)
	var gold := Color(1.0, 0.82, 0.40, alpha * 0.95)

	for i in range(dots):
		var ang: float = (TAU / float(dots)) * float(i) + t * 0.6
		var px: float = roundf((cos(ang) * r) / ps) * ps
		var py: float = roundf((sin(ang) * r) / ps) * ps
		var c: Color = (violet if (i % 2 == 0) else gold) if _dual_tone else col_outer
		draw_rect(Rect2(px - ps * 0.5, py - ps * 0.5, ps, ps), c, true)
		if i % 3 == 0:
			var r2: float = r * 0.72
			var px2: float = roundf((cos(ang) * r2) / ps) * ps
			var py2: float = roundf((sin(ang) * r2) / ps) * ps
			draw_rect(Rect2(px2 - ps * 0.5, py2 - ps * 0.5, ps, ps), col_inner, true)
