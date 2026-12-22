extends CharacterBody2D
class_name Player

## Player entity: walking only (no dash). Uses WASD/Arrows on PC and virtual joystick on mobile.
## Renders the hand-drawn hero sprite with code-driven bounce, squash & stretch, flip, and hit flash.

signal hp_changed(current_hp: float, max_hp: float)
signal died

const HERO_TEX := preload("res://assets/art/hero.png")
const BASE_SPRITE_SCALE: float = 0.165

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


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")

	_sprite = Sprite2D.new()
	_sprite.texture = HERO_TEX
	_sprite.centered = true
	_sprite.offset = Vector2(0, -210) # anchor boots right at ground position
	_sprite.scale = Vector2(BASE_SPRITE_SCALE, BASE_SPRITE_SCALE)
	_sprite.position = Vector2(0, 14)
	add_child(_sprite)

	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = max(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = max(0.0, _flash_timer - delta)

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

	# Code-driven character animation (bounce, squash/stretch, flip, hit flash)
	_update_sprite_anim(delta, moving, move_vec)


func _update_sprite_anim(delta: float, moving: bool, move_vec: Vector2) -> void:
	if _sprite == null:
		return

	if move_vec.x < -0.05:
		_sprite.flip_h = true
	elif move_vec.x > 0.05:
		_sprite.flip_h = false

	if moving:
		_anim_time += delta * 12.5
		var bounce: float = absf(sin(_anim_time))
		var sx: float = 1.0 + (0.09 if bounce < 0.25 else -0.05) * (1.0 - bounce * 0.4)
		var sy: float = 1.0 + (bounce * 0.09 - 0.04)
		_sprite.position = Vector2(0, 14.0 - bounce * 9.0)
		_sprite.scale = Vector2(BASE_SPRITE_SCALE * sx, BASE_SPRITE_SCALE * sy)
		_sprite.rotation = sin(_anim_time) * 0.06
	else:
		_anim_time += delta * 3.0
		var breath: float = sin(_anim_time) * 0.035
		_sprite.position = Vector2(0, 14.0)
		_sprite.scale = Vector2(BASE_SPRITE_SCALE * (1.0 - breath * 0.5), BASE_SPRITE_SCALE * (1.0 + breath))
		_sprite.rotation = 0.0

	if _flash_timer > 0.0:
		_sprite.modulate = Color(2.2, 2.0, 1.8, 1.0)
	else:
		_sprite.modulate = Color.WHITE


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
	queue_redraw()
	if current_hp <= 0.0:
		died.emit()


func reset_for_run() -> void:
	global_position = Vector2.ZERO
	velocity = Vector2.ZERO
	current_hp = max_hp
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_anim_time = 0.0
	facing = Vector2.RIGHT
	if _sprite != null:
		_sprite.flip_h = false
		_sprite.modulate = Color.WHITE
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _draw() -> void:
	# Soft oval shadow underneath the wizard's boots
	draw_set_transform(Vector2(0, 15), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 24.0, Color(0.03, 0.05, 0.07, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
