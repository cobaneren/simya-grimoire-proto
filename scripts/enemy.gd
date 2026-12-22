extends CharacterBody2D
class_name Enemy

## Enemy entity supporting three illustrated dark-fantasy archetypes:
## WEAK = horned one-eyed tar slime (slime.png)
## FAST = hooded crow runner (crow.png)
## TANK = skull-faced deer construct (deer.png)
## Features hit-flash shader, rim highlight, radial blob shadow, organic waddle/hop,
## directional knockback lean, ink death bursts, and lingering ground splatter decals.

enum EnemyKind { WEAK, FAST, TANK }

signal died(enemy: Enemy)

const SLIME_TEX := preload("res://assets/art/slime.png")
const CROW_TEX := preload("res://assets/art/crow.png")
const DEER_TEX := preload("res://assets/art/deer.png")
const HIT_FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")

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
var _sprite_mat: ShaderMaterial = null
var _shadow: Sprite2D = null
var _base_scale: float = 0.115
var _sprite_y: float = 12.0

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
			_base_scale = 0.215
			_sprite_y = 22.0
		EnemyKind.FAST:
			max_hp = 18.0 * hp_mult
			base_move_speed = randf_range(118.0, 136.0) * spd_mult
			contact_damage = 6.0
			radius = 14.0
			knockback_resist = 1.25
			xp_reward = 16
			_base_scale = 0.125
			_sprite_y = 14.0
		_:
			max_hp = 30.0 * hp_mult
			base_move_speed = randf_range(58.0, 76.0) * spd_mult
			contact_damage = 8.0
			radius = 16.0
			knockback_resist = 1.0
			xp_reward = 10
			_base_scale = 0.118
			_sprite_y = 12.0

	current_hp = max_hp
	_dead = false

	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		var circle := CircleShape2D.new()
		circle.radius = radius
		col.shape = circle

	_ensure_visuals()
	queue_redraw()


func _ensure_visuals() -> void:
	if _shadow == null:
		_shadow = Sprite2D.new()
		_shadow.texture = VfxTex.shadow_tex()
		_shadow.z_index = -1
		add_child(_shadow)

	if _sprite == null:
		_sprite_mat = ShaderMaterial.new()
		_sprite_mat.shader = HIT_FLASH_SHADER
		_sprite_mat.set_shader_parameter("rim_color", Color(0.55, 0.78, 0.86, 0.30))
		_sprite_mat.set_shader_parameter("rim_strength", 0.28)
		_sprite = Sprite2D.new()
		_sprite.material = _sprite_mat
		_sprite.centered = true
		add_child(_sprite)

	match kind:
		EnemyKind.TANK:
			_sprite.texture = DEER_TEX
			_sprite.offset = Vector2(0, -210)
			_shadow.position = Vector2(0, 22)
			_shadow.scale = Vector2(1.55, 0.62)
		EnemyKind.FAST:
			_sprite.texture = CROW_TEX
			_sprite.offset = Vector2(0, -195)
			_shadow.position = Vector2(0, 14)
			_shadow.scale = Vector2(0.86, 0.38)
		_:
			_sprite.texture = SLIME_TEX
			_sprite.offset = Vector2(0, -195)
			_shadow.position = Vector2(0, 12)
			_shadow.scale = Vector2(0.92, 0.42)

	_sprite.position = Vector2(0, _sprite_y)
	_sprite.scale = Vector2(_base_scale, _base_scale)


func _ready() -> void:
	add_to_group("enemies")
	_ensure_visuals()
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

	_update_sprite_anim(move_vel)

	if needs_redraw:
		queue_redraw()


func _update_sprite_anim(move_vel: Vector2) -> void:
	if _sprite == null:
		return

	if move_vel.x < -2.0:
		_sprite.flip_h = true
	elif move_vel.x > 2.0:
		_sprite.flip_h = false

	# Staggered organic waddle/hop curves per archetype
	var freq: float = 6.2
	var hop_h: float = 7.5
	var waddle_rot: float = 0.0
	if kind == EnemyKind.FAST:
		freq = 12.0
		hop_h = 10.0
		waddle_rot = sin(_visual_time * freq) * 0.11
	elif kind == EnemyKind.TANK:
		freq = 3.8
		hop_h = 4.5
		waddle_rot = sin(_visual_time * freq) * 0.06

	if _slow_timer > 0.0:
		freq *= 0.55

	var kb_lean: float = clampf(_knockback_vel.x / 360.0, -0.26, 0.26)

	if _freeze_timer > 0.0:
		_sprite.position = Vector2(0, _sprite_y)
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.rotation = kb_lean * 0.3
	else:
		var hop: float = absf(sin(_visual_time * freq))
		var sx: float = 1.0 + (0.12 if hop < 0.25 else -0.06) * (1.0 - hop * 0.4)
		var sy: float = 1.0 + (hop * 0.12 - 0.06)
		_sprite.position = Vector2(0, _sprite_y - hop * hop_h)
		_sprite.scale = Vector2(_base_scale * sx, _base_scale * sy)
		_sprite.rotation = waddle_rot + kb_lean

	if _sprite_mat != null:
		var flash_val: float = 1.0 if _hit_flash > 0.0 else 0.0
		_sprite_mat.set_shader_parameter("flash_amount", flash_val)
		var tint := Color.WHITE
		if _freeze_timer > 0.0:
			tint = Color(0.68, 1.08, 1.38, 1.0)
		elif _slow_timer > 0.0:
			tint = Color(0.70, 0.90, 1.20, 1.0)
		_sprite_mat.set_shader_parameter("tint_color", tint)


func take_damage(amount: float, flash: bool = true, num_color: Color = Color(1.0, 0.96, 0.82)) -> void:
	if _dead or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	if flash:
		_hit_flash = 0.09 # crisp ~2-3 frame white hit flash

	if fx_root != null and is_instance_valid(fx_root) and amount >= 1.5:
		var dn := DamageNumber.new()
		dn.setup(global_position, amount, num_color, amount >= 26.0)
		fx_root.add_child(dn)

	queue_redraw()
	if current_hp <= 0.0:
		_dead = true
		_spawn_death_fx()
		died.emit(self)
		queue_free()


func _spawn_death_fx() -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return

	# Lingering ground ink splatter decal
	var decal := InkDecal.new()
	var sc: float = 1.9 if kind == EnemyKind.TANK else (1.05 if kind == EnemyKind.FAST else 1.2)
	decal.setup(global_position + Vector2(0, 10), sc)
	fx_root.add_child(decal)

	# Dark ink/smoke particle dispersion burst
	var p := CPUParticles2D.new()
	p.texture = VfxTex.ink_tex()
	p.global_position = global_position
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 18 if kind == EnemyKind.TANK else 10
	p.lifetime = 0.55
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 155.0 if kind == EnemyKind.TANK else 115.0
	p.damping_min = 120.0
	p.damping_max = 220.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.35 if kind == EnemyKind.TANK else 0.9
	p.color = Color(0.08, 0.11, 0.10, 0.9)
	p.emitting = true
	fx_root.add_child(p)
	# Auto-cleanup after lifetime
	var timer := get_tree().create_timer(0.8)
	timer.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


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
	if _burn_timer > 0.0:
		var pulse: float = 0.85 + 0.15 * sin(_visual_time * 16.0)
		draw_arc(Vector2(0, -6), radius + 5.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.12, 0.85 * pulse), 2.5, true)
		var ember_pos := Vector2(cos(_visual_time * 8.0), sin(_visual_time * 8.0) - 0.25) * (radius + 6.0)
		draw_circle(ember_pos, 3.8, Color(1.0, 0.82, 0.25))

	if _slow_timer > 0.0 and _freeze_timer <= 0.0:
		draw_arc(Vector2(0, 8), radius + 2.5, 0.0, TAU, 20, Color(0.4, 0.85, 1.0, 0.65), 2.0, true)

	if _freeze_timer > 0.0:
		var s: float = radius + 4.0
		var cy: float = -10.0
		var box := PackedVector2Array([
			Vector2(0, cy - s), Vector2(s, cy), Vector2(0, cy + s), Vector2(-s, cy), Vector2(0, cy - s)
		])
		draw_polyline(box, Color(0.88, 0.98, 1.0, 0.92), 2.5, true)

	if kind == EnemyKind.TANK or current_hp < max_hp:
		var bar_w: float = radius * 1.9
		var bar_h: float = 6.0 if kind == EnemyKind.TANK else 4.0
		var top_y: float = -radius - 42.0 if kind == EnemyKind.TANK else -radius - 26.0
		var bar_pos := Vector2(-bar_w * 0.5, top_y)
		var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.05, 0.06, 0.08, 0.88), true)
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * ratio, bar_h - 2.0)), Color(0.86, 0.28, 0.24), true)
