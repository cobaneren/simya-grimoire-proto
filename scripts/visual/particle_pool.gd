extends Node2D
class_name PixelParticleSystem

## High-performance object-pooled pixel particle manager rendered in native
## 480x270 virtual pixel space with zero per-spawn Node or Timer allocations.
## Draws normal particles on self and additive magical particles on a single
## child Node2D, snapping every particle to integer virtual pixels.

enum Shape {
	DOT = 0,     # 1x1 pixel spark
	SQUARE = 1,  # 2x2 pixel ember / droplet
	CROSS = 2,   # 3x3 '+' arcane / crystal glint
	STREAK = 3,  # 3x1 directional wind / water streak
	SHARD = 4,   # 3x2 jagged stone / ice fragment
	PUFF = 5,    # 3x3 rounded smoke / dust cluster
}

const MAX_PARTICLES: int = 640

class _AdditiveLayer extends Node2D:
	var owner_pool: PixelParticleSystem = null

	func _draw() -> void:
		if owner_pool != null:
			owner_pool._draw_pass(self, true)

# Parallel PackedArrays for fast zero-GC iteration during large waves
var _active: PackedByteArray = PackedByteArray()
var _additive: PackedByteArray = PackedByteArray()
var _shape: PackedByteArray = PackedByteArray()
var _px: PackedFloat32Array = PackedFloat32Array()
var _py: PackedFloat32Array = PackedFloat32Array()
var _vx: PackedFloat32Array = PackedFloat32Array()
var _vy: PackedFloat32Array = PackedFloat32Array()
var _drag: PackedFloat32Array = PackedFloat32Array()
var _grav: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _col_a: PackedColorArray = PackedColorArray()
var _col_b: PackedColorArray = PackedColorArray()

var _cursor: int = 0
var _live_count: int = 0
var _add_layer: _AdditiveLayer = null
var _rng := RandomNumberGenerator.new()

static var instance: PixelParticleSystem = null


func _ready() -> void:
	instance = self
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()

	_active.resize(MAX_PARTICLES)
	_additive.resize(MAX_PARTICLES)
	_shape.resize(MAX_PARTICLES)
	_px.resize(MAX_PARTICLES)
	_py.resize(MAX_PARTICLES)
	_vx.resize(MAX_PARTICLES)
	_vy.resize(MAX_PARTICLES)
	_drag.resize(MAX_PARTICLES)
	_grav.resize(MAX_PARTICLES)
	_age.resize(MAX_PARTICLES)
	_life.resize(MAX_PARTICLES)
	_col_a.resize(MAX_PARTICLES)
	_col_b.resize(MAX_PARTICLES)
	_active.fill(0)

	_add_layer = _AdditiveLayer.new()
	_add_layer.owner_pool = self
	_add_layer.material = PixelPipeline.additive_mat()
	_add_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_add_layer)


func clear_all() -> void:
	_active.fill(0)
	_live_count = 0
	queue_redraw()
	if _add_layer != null:
		_add_layer.queue_redraw()


func emit_particle(
	pos: Vector2,
	vel: Vector2,
	col_start: Color,
	col_end: Color,
	lifetime: float = 0.32,
	shape_id: int = Shape.SQUARE,
	is_additive: bool = true,
	drag: float = 5.5,
	gravity_y: float = 0.0
) -> void:
	var idx: int = _cursor
	_cursor = (_cursor + 1) % MAX_PARTICLES
	if _active[idx] == 0:
		_live_count += 1

	_active[idx] = 1
	_additive[idx] = 1 if is_additive else 0
	_shape[idx] = shape_id
	_px[idx] = pos.x
	_py[idx] = pos.y
	_vx[idx] = vel.x
	_vy[idx] = vel.y
	_drag[idx] = drag
	_grav[idx] = gravity_y
	_age[idx] = 0.0
	_life[idx] = maxf(0.05, lifetime)
	_col_a[idx] = col_start
	_col_b[idx] = col_end


func emit_burst(
	pos: Vector2,
	col_start: Color,
	col_end: Color,
	count: int = 8,
	speed_min: float = 20.0,
	speed_max: float = 65.0,
	lifetime: float = 0.34,
	is_additive: bool = true,
	shape_id: int = Shape.SQUARE,
	gravity_y: float = 0.0,
	base_dir: Vector2 = Vector2.ZERO,
	spread_rad: float = TAU
) -> void:
	var base_ang: float = base_dir.angle() if base_dir.length_squared() > 0.001 else 0.0
	for _i in range(count):
		var ang: float = base_ang + _rng.randf_range(-spread_rad * 0.5, spread_rad * 0.5)
		if spread_rad >= TAU - 0.01:
			ang = _rng.randf() * TAU
		var spd: float = _rng.randf_range(speed_min, speed_max)
		var jitter := Vector2(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1.5, 1.5))
		var p_shape: int = shape_id
		if shape_id == Shape.SQUARE and _rng.randf() < 0.35:
			p_shape = Shape.DOT
		emit_particle(
			pos + jitter,
			Vector2(cos(ang), sin(ang)) * spd,
			col_start,
			col_end,
			lifetime * _rng.randf_range(0.82, 1.18),
			p_shape,
			is_additive,
			6.0,
			gravity_y
		)


func _process(delta: float) -> void:
	if _live_count <= 0:
		return

	var remaining: int = 0
	for i in range(MAX_PARTICLES):
		if _active[i] == 0:
			continue
		var a: float = _age[i] + delta
		var l: float = _life[i]
		if a >= l:
			_active[i] = 0
			continue
		_age[i] = a
		remaining += 1

		var damp: float = maxf(0.0, 1.0 - _drag[i] * delta)
		var vx: float = _vx[i] * damp
		var vy: float = (_vy[i] + _grav[i] * delta) * damp
		_vx[i] = vx
		_vy[i] = vy
		_px[i] += vx * delta
		_py[i] += vy * delta

	_live_count = remaining
	queue_redraw()
	if _add_layer != null:
		_add_layer.queue_redraw()


func _draw() -> void:
	_draw_pass(self, false)


func _draw_pass(target: CanvasItem, want_additive: bool) -> void:
	if _live_count <= 0:
		return
	var target_flag: int = 1 if want_additive else 0

	for i in range(MAX_PARTICLES):
		if _active[i] == 0 or _additive[i] != target_flag:
			continue
		var t: float = clampf(_age[i] / _life[i], 0.0, 1.0)
		var c: Color = _col_a[i].lerp(_col_b[i], minf(1.0, t * 1.25))
		var fade: float = 1.0 - pow(t, 2.2)
		c.a *= fade
		if c.a <= 0.02:
			continue

		var sx: float = roundf(_px[i])
		var sy: float = roundf(_py[i])
		var sh: int = _shape[i]
		if t > 0.72 and sh != Shape.STREAK:
			sh = Shape.DOT

		match sh:
			Shape.DOT:
				target.draw_rect(Rect2(sx, sy, 1.0, 1.0), c, true)
			Shape.SQUARE:
				target.draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.0, 2.0), c, true)
			Shape.CROSS:
				target.draw_rect(Rect2(sx - 1.0, sy, 3.0, 1.0), c, true)
				target.draw_rect(Rect2(sx, sy - 1.0, 1.0, 3.0), c, true)
			Shape.STREAK:
				if absf(_vx[i]) >= absf(_vy[i]):
					target.draw_rect(Rect2(sx - 1.0, sy, 3.0, 1.0), c, true)
				else:
					target.draw_rect(Rect2(sx, sy - 1.0, 1.0, 3.0), c, true)
			Shape.SHARD:
				target.draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.0, 2.0), c, true)
				target.draw_rect(Rect2(sx + 1.0, sy, 1.0, 1.0), c.darkened(0.22), true)
			Shape.PUFF:
				target.draw_rect(Rect2(sx - 1.0, sy, 3.0, 1.0), c, true)
				target.draw_rect(Rect2(sx, sy - 1.0, 1.0, 3.0), c, true)
				target.draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.0, 2.0), Color(c.r, c.g, c.b, c.a * 0.75), true)
