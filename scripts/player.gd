extends CharacterBody2D
class_name Player

## Chibi wizard protagonist (high-contrast focal point against dark terrain).
## Walking only (no dash). Uses WASD/Arrows on PC and virtual joystick on mobile.
## Animations: idle breathing, locomotion squash/stretch, directional lean,
## spring-damped secondary follow-through, staff-recoil cast pulse, hit-flash shader, and focal PointLight2D.

signal hp_changed(current_hp: float, max_hp: float)
signal died

const HERO_TEX := preload("res://assets/art/hero.png")
const HIT_FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
const BASE_SPRITE_SCALE: float = 0.168

@export var move_speed: float = 240.0
@export var max_hp: float = 100.0
@export var radius: float = 20.0
@export var invuln_duration: float = 0.55

var current_hp: float = 100.0
var facing: Vector2 = Vector2.RIGHT
var arena_half_size: Vector2 = Vector2(900.0, 550.0)
var joystick: TouchJoystick = null

var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0
var _anim_time: float = 0.0
var _sprite: Sprite2D = null
var _sprite_mat: ShaderMaterial = null
var _shadow: Sprite2D = null
var _light: PointLight2D = null

# Secondary spring motion & cast recoil
var _spring_tilt: float = 0.0
var _spring_tilt_vel: float = 0.0
var _recoil_timer: float = 0.0
var _recoil_dir: Vector2 = Vector2.RIGHT


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")

	# Soft elliptical radial blob shadow beneath boots
	_shadow = Sprite2D.new()
	_shadow.texture = VfxTex.shadow_tex()
	_shadow.position = Vector2(0, 15)
	_shadow.scale = Vector2(0.95, 0.42)
	_shadow.z_index = -1
	add_child(_shadow)

	# Wizard sprite with hit-flash & top-left rim highlight shader
	_sprite_mat = ShaderMaterial.new()
	_sprite_mat.shader = HIT_FLASH_SHADER
	_sprite_mat.set_shader_parameter("rim_color", Color(0.75, 0.92, 1.0, 0.42))
	_sprite_mat.set_shader_parameter("rim_strength", 0.34)

	_sprite = Sprite2D.new()
	_sprite.texture = HERO_TEX
	_sprite.material = _sprite_mat
	_sprite.centered = true
	_sprite.offset = Vector2(0, -210)
	_sprite.scale = Vector2(BASE_SPRITE_SCALE, BASE_SPRITE_SCALE)
	_sprite.position = Vector2(0, 14)
	add_child(_sprite)

	# Subtle warm-cyan PointLight2D so hero always reads clearly as focal point
	_light = PointLight2D.new()
	_light.texture = VfxTex.glow_tex()
	_light.texture_scale = 2.4
	_light.color = Color(0.85, 0.94, 1.0)
	_light.energy = 0.52
	_light.position = Vector2(0, -10)
	add_child(_light)

	hp_changed.emit(current_hp, max_hp)


func trigger_cast_recoil(dir: Vector2) -> void:
	_recoil_timer = 0.14
	_recoil_dir = dir.normalized() if dir.length_squared() > 0.001 else facing


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)

	var move_vec: Vector2 = _read_input_vector()
	var moving: bool = move_vec.length_squared() > 0.001
	if moving:
		facing = move_vec.normalized()

	velocity = move_vec * move_speed
	move_and_slide()

	var limit_x: float = arena_half_size.x - radius - 4.0
	var limit_y: float = arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)

	_update_sprite_anim(delta, moving, move_vec)


func _update_sprite_anim(delta: float, moving: bool, move_vec: Vector2) -> void:
	if _sprite == null:
		return

	if move_vec.x < -0.05:
		_sprite.flip_h = true
	elif move_vec.x > 0.05:
		_sprite.flip_h = false

	# Spring-damped secondary lean for floppy hat & coat hem follow-through
	var target_tilt: float = move_vec.x * 0.13
	var spring_k: float = 120.0
	var damping: float = 11.5
	var accel: float = (target_tilt - _spring_tilt) * spring_k - _spring_tilt_vel * damping
	_spring_tilt_vel += accel * delta
	_spring_tilt += _spring_tilt_vel * delta

	var recoil_offset := Vector2.ZERO
	var recoil_squash: float = 0.0
	if _recoil_timer > 0.0:
		var rt: float = _recoil_timer / 0.14
		recoil_offset = -_recoil_dir * (6.5 * rt)
		recoil_squash = 0.11 * rt

	if moving:
		_anim_time += delta * 13.0
		var bounce: float = absf(sin(_anim_time))
		var sx: float = 1.0 + (0.10 if bounce < 0.28 else -0.05) * (1.0 - bounce * 0.35) + recoil_squash
		var sy: float = 1.0 + (bounce * 0.11 - 0.05) - recoil_squash * 0.7
		_sprite.position = Vector2(0, 14.0 - bounce * 10.5) + recoil_offset
		_sprite.scale = Vector2(BASE_SPRITE_SCALE * sx, BASE_SPRITE_SCALE * sy)
		_sprite.rotation = _spring_tilt + sin(_anim_time) * 0.055
		if _shadow != null:
			var sh_scale: float = 0.96 - bounce * 0.18
			_shadow.scale = Vector2(sh_scale, 0.42 * sh_scale)
	else:
		_anim_time += delta * 3.1
		var breath: float = sin(_anim_time) * 0.038
		_sprite.position = Vector2(0, 14.0) + recoil_offset
		_sprite.scale = Vector2(
			BASE_SPRITE_SCALE * (1.0 - breath * 0.5 + recoil_squash),
			BASE_SPRITE_SCALE * (1.0 + breath - recoil_squash * 0.7)
		)
		_sprite.rotation = _spring_tilt
		if _shadow != null:
			_shadow.scale = Vector2(0.95, 0.42)

	if _sprite_mat != null:
		var flash_val: float = clampf(_flash_timer / 0.12, 0.0, 1.0)
		_sprite_mat.set_shader_parameter("flash_amount", flash_val)


func _read_input_vector() -> Vector2:
	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joy := Vector2.ZERO
	if joystick != null:
		joy = joystick.direction
	var combined: Vector2 = kb + joy
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func take_damage(amount: float) -> void:
	if _invuln_timer > 0.0 or current_hp <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_invuln_timer = invuln_duration
	_flash_timer = 0.16
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		died.emit()


func reset_for_run() -> void:
	global_position = Vector2.ZERO
	velocity = Vector2.ZERO
	current_hp = max_hp
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_anim_time = 0.0
	_spring_tilt = 0.0
	_spring_tilt_vel = 0.0
	_recoil_timer = 0.0
	facing = Vector2.RIGHT
	if _sprite != null:
		_sprite.flip_h = false
	if _sprite_mat != null:
		_sprite_mat.set_shader_parameter("flash_amount", 0.0)
	hp_changed.emit(current_hp, max_hp)
