extends CharacterBody2D
class_name Enemy

## Enemy entity supporting three archetypes (WEAK, FAST, TANK) and modular status effects:
## burn, slow, freeze, confuse, knockback, pull, and pin.
## WEAK uses the hand-drawn horned one-eyed slime sprite with code-driven bounce, squash, flip, and hit flash.

enum EnemyKind { WEAK, FAST, TANK }

signal died(enemy: Enemy)

const SLIME_TEX := preload("res://assets/art/slime.png")
const SLIME_BASE_SCALE: float = 0.115

@export var kind: EnemyKind = EnemyKind.WEAK

var max_hp: float = 30.0
var current_hp: float = 30.0
var base_move_speed: float = 68.0
var contact_damage: float = 8.0
var radius: float = 16.0
var knockback_resist: float = 1.0
var xp_reward: int = 10
var arena_half_size: Vector2 = Vector2(900.0, 550.0)
var fx_root: Node2D = null

var _target: Node2D = null
var _hit_flash: float = 0.0
var _dead: bool = false
var _sprite: Sprite2D = null

# Status effects
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_accum: float = 0.0

var _slow_timer: float = 0.0
var _slow_factor: float = 1.0

var _freeze_timer: float = 0.0
var _confuse_timer: float = 0.0
var _confuse_angle: float = 0.0
var _pin_timer: float = 0.0

var _knockback_vel: Vector2 = Vector2.ZERO
var _visual_time: float = 0.0


func setup(enemy_kind: EnemyKind, target: Node2D, half_size: Vector2, wave: int = 1, fx: Node2D = null) -> void:
	kind = enemy_kind
	_target = target
	arena_half_size = half_size
	fx_root = fx
	_visual_time = randf() * TAU

	var hp_mult: float = 1.0 + float(maxi(0, wave - 1)) * 0.14
	var spd_mult: float = 1.0 + minf(0.45, float(maxi(0, wave - 1)) * 0.05)

	match kind:
		EnemyKind.TANK:
			max_hp = 340.0 * hp_mult
			base_move_speed = 42.0 * spd_mult
			contact_damage = 16.0
			radius = 32.0
			knockback_resist = 0.40
			xp_reward = 45
		EnemyKind.FAST:
			max_hp = 18.0 * hp_mult
			base_move_speed = randf_range(118.0, 136.0) * spd_mult
			contact_damage = 6.0
			radius = 12.0
			knockback_resist = 1.25
			xp_reward = 16
		_:
			max_hp = 30.0 * hp_mult
			base_move_speed = randf_range(58.0, 76.0) * spd_mult
			contact_damage = 8.0
			radius = 16.0
			knockback_resist = 1.0
			xp_reward = 10

	current_hp = max_hp
	_dead = false

	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		var circle := CircleShape2D.new()
		circle.radius = radius
		col.shape = circle

	_ensure_sprite()
	queue_redraw()


func _ensure_sprite() -> void:
	if kind == EnemyKind.WEAK:
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.texture = SLIME_TEX
			_sprite.centered = true
			_sprite.offset = Vector2(0, -195)
			_sprite.position = Vector2(0, 12)
			_sprite.scale = Vector2(SLIME_BASE_SCALE, SLIME_BASE_SCALE)
			add_child(_sprite)
		_sprite.visible = true
	elif _sprite != null:
		_sprite.visible = false


func _ready() -> void:
	add_to_group("enemies")
	_ensure_sprite()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_visual_time += delta
	var needs_redraw := false

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		needs_redraw = true

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_accum += delta
		if _burn_tick_accum >= 0.35:
			var dmg: float = _burn_dps * _burn_tick_accum
			_burn_tick_accum = 0.0
			take_damage(dmg, false, Color(1.0, 0.56, 0.18))
			if _dead:
				return
		needs_redraw = true

	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_factor = 1.0
		needs_redraw = true

	if _freeze_timer > 0.0:
		_freeze_timer = maxf(0.0, _freeze_timer - delta)
		needs_redraw = true

	if _confuse_timer > 0.0:
		_confuse_timer = maxf(0.0, _confuse_timer - delta)
		_confuse_angle += delta * 2.8
		needs_redraw = true

	if _pin_timer > 0.0:
		_pin_timer = maxf(0.0, _pin_timer - delta)
		needs_redraw = true

	if _knockback_vel.length_squared() > 4.0:
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
	else:
		_knockback_vel = Vector2.ZERO

	var move_vel := Vector2.ZERO
	if _freeze_timer <= 0.0 and _pin_timer <= 0.0 and _target != null and is_instance_valid(_target):
		var to_player: Vector2 = _target.global_position - global_position
		var dist: float = to_player.length()
		var speed: float = base_move_speed * _slow_factor
		if _confuse_timer > 0.0:
			move_vel = Vector2(cos(_confuse_angle), sin(_confuse_angle)) * speed
		elif dist > 1.0:
			move_vel = to_player.normalized() * speed

		if dist <= radius + 22.0 and _target is Player:
			(_target as Player).take_damage(contact_damage)

	velocity = move_vel + _knockback_vel
	move_and_slide()

	var limit_x: float = arena_half_size.x - radius - 4.0
	var limit_y: float = arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)

	_update_slime_anim(move_vel)

	if needs_redraw:
		queue_redraw()


func _update_slime_anim(move_vel: Vector2) -> void:
	if _sprite == null or not _sprite.visible:
		return

	if move_vel.x < -2.0:
		_sprite.flip_h = true
	elif move_vel.x > 2.0:
		_sprite.flip_h = false

	var hop_phase: float = _visual_time * (6.2 if _slow_timer <= 0.0 else 3.4)
	if _freeze_timer > 0.0:
		_sprite.position = Vector2(0, 12.0)
		_sprite.scale = Vector2(SLIME_BASE_SCALE, SLIME_BASE_SCALE)
	else:
		var hop: float = absf(sin(hop_phase))
		var sx: float = 1.0 + (0.14 if hop < 0.25 else -0.07) * (1.0 - hop * 0.4)
		var sy: float = 1.0 + (hop * 0.14 - 0.08)
		_sprite.position = Vector2(0, 12.0 - hop * 7.5)
		_sprite.scale = Vector2(SLIME_BASE_SCALE * sx, SLIME_BASE_SCALE * sy)

	if _hit_flash > 0.0:
		_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	elif _freeze_timer > 0.0:
		_sprite.modulate = Color(0.65, 1.1, 1.45, 1.0)
	elif _slow_timer > 0.0:
		_sprite.modulate = Color(0.65, 0.9, 1.25, 1.0)
	else:
		_sprite.modulate = Color.WHITE


func take_damage(amount: float, flash: bool = true, num_color: Color = Color(1.0, 0.96, 0.82)) -> void:
	if _dead or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	if flash:
		_hit_flash = 0.12

	if fx_root != null and is_instance_valid(fx_root) and amount >= 1.5:
		var dn := DamageNumber.new()
		dn.setup(global_position, amount, num_color, amount >= 26.0)
		fx_root.add_child(dn)

	queue_redraw()
	if current_hp <= 0.0:
		_dead = true
		died.emit(self)
		queue_free()


func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)
	queue_redraw()


func apply_slow(factor: float, duration: float) -> void:
	_slow_factor = minf(_slow_factor, clampf(factor, 0.15, 1.0))
	_slow_timer = maxf(_slow_timer, duration)
	queue_redraw()


func apply_freeze(duration: float) -> void:
	_freeze_timer = maxf(_freeze_timer, duration)
	queue_redraw()


func apply_confuse(duration: float) -> void:
	_confuse_timer = maxf(_confuse_timer, duration)
	_confuse_angle = randf() * TAU
	queue_redraw()


func apply_pin(duration: float) -> void:
	_pin_timer = maxf(_pin_timer, duration)
	queue_redraw()


func apply_knockback(impulse: Vector2) -> void:
	_knockback_vel += impulse * knockback_resist


func apply_pull(center: Vector2, strength: float, delta: float) -> void:
	var to_center: Vector2 = center - global_position
	var dist: float = to_center.length()
	if dist > 4.0:
		global_position += to_center.normalized() * strength * knockback_resist * delta


func is_dead() -> bool:
	return _dead


func _draw() -> void:
	# Soft oval shadow for all enemies
	draw_set_transform(Vector2(0, 12 if kind == EnemyKind.WEAK else 6), 0.0, Vector2(1.0, 0.44))
	draw_circle(Vector2.ZERO, radius * 1.15 if kind == EnemyKind.WEAK else radius * 0.95, Color(0.03, 0.05, 0.07, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# WEAK uses the hand-drawn slime sprite; FAST and TANK remain simple shapes for now
	if kind != EnemyKind.WEAK:
		var fill: Color
		var stroke: Color
		match kind:
			EnemyKind.TANK:
				fill = Color(0.56, 0.20, 0.44)
				stroke = Color(0.95, 0.50, 0.68)
			_:
				fill = Color(0.98, 0.68, 0.18)
				stroke = Color(1.0, 0.92, 0.62)

		if _slow_timer > 0.0:
			fill = fill.lerp(Color(0.24, 0.68, 1.0), 0.48)
			stroke = Color(0.75, 0.94, 1.0)
		if _freeze_timer > 0.0:
			fill = Color(0.58, 0.92, 1.0)
			stroke = Color(1.0, 1.0, 1.0)
		if _hit_flash > 0.0:
			fill = Color(1.0, 1.0, 1.0)
			stroke = Color(1.0, 0.92, 0.78)

		if kind == EnemyKind.TANK:
			var pts := PackedVector2Array()
			for i in range(6):
				var angle: float = (TAU / 6.0) * i - PI / 6.0
				pts.append(Vector2(cos(angle), sin(angle)) * radius)
			draw_colored_polygon(pts, fill)
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, stroke, 4.0, true)
		else:
			var ang: float = velocity.angle() if velocity.length_squared() > 1.0 else 0.0
			var pts := PackedVector2Array([
				Vector2(cos(ang), sin(ang)) * (radius * 1.35),
				Vector2(cos(ang + 2.35), sin(ang + 2.35)) * radius,
				Vector2(cos(ang - 2.35), sin(ang - 2.35)) * radius,
			])
			draw_colored_polygon(pts, fill)
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, stroke, 2.2, true)

	if _burn_timer > 0.0:
		var pulse: float = 0.85 + 0.15 * sin(_visual_time * 16.0)
		draw_arc(Vector2(0, -6 if kind == EnemyKind.WEAK else 0), radius + 5.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.12, 0.85 * pulse), 2.5, true)
		var ember_pos := Vector2(cos(_visual_time * 8.0), sin(_visual_time * 8.0) - (0.3 if kind == EnemyKind.WEAK else 0.0)) * (radius + 6.0)
		draw_circle(ember_pos, 3.8, Color(1.0, 0.82, 0.25))

	if _slow_timer > 0.0 and _freeze_timer <= 0.0:
		draw_arc(Vector2(0, 8 if kind == EnemyKind.WEAK else 0), radius + 2.5, 0.0, TAU, 20, Color(0.4, 0.85, 1.0, 0.7), 2.0, true)

	if _freeze_timer > 0.0:
		var s: float = radius + 4.0
		var cy: float = -8.0 if kind == EnemyKind.WEAK else 0.0
		var box := PackedVector2Array([
			Vector2(0, cy - s), Vector2(s, cy), Vector2(0, cy + s), Vector2(-s, cy), Vector2(0, cy - s)
		])
		draw_polyline(box, Color(0.9, 0.98, 1.0, 0.95), 2.5, true)

	if kind == EnemyKind.TANK or current_hp < max_hp:
		var bar_w: float = radius * 2.0
		var bar_h: float = 6.0 if kind == EnemyKind.TANK else 4.0
		var top_y: float = -radius - 26.0 if kind == EnemyKind.WEAK else -radius - 14.0
		var bar_pos := Vector2(-bar_w * 0.5, top_y)
		var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.08, 0.08, 0.12, 0.85), true)
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * ratio, bar_h - 2.0)), Color(0.95, 0.38, 0.38), true)
