extends CharacterBody2D
class_name Player

## Player entity: walking only (no dash). Uses WASD/Arrows on PC and virtual joystick on mobile.

signal hp_changed(current_hp: float, max_hp: float)
signal died

@export var move_speed: float = 240.0
@export var max_hp: float = 100.0
@export var radius: float = 20.0
@export var invuln_duration: float = 0.55

var current_hp: float = 100.0
var facing: Vector2 = Vector2.RIGHT
var arena_half_size: Vector2 = Vector2(900.0, 550.0)
var joystick: VirtualJoystick = null

var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = max(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = max(0.0, _flash_timer - delta)
		queue_redraw()

	var move_vec := _read_input_vector()
	if move_vec.length_squared() > 0.001:
		facing = move_vec.normalized()
		queue_redraw()

	velocity = move_vec * move_speed
	move_and_slide()

	# Keep player strictly inside the arena walls
	var limit_x := arena_half_size.x - radius - 4.0
	var limit_y := arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)


func _read_input_vector() -> Vector2:
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joy := Vector2.ZERO
	if joystick != null:
		joy = joystick.direction
	var combined := kb + joy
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
	facing = Vector2.RIGHT
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _draw() -> void:
	var body_color := Color(1.0, 1.0, 1.0) if _flash_timer > 0.0 else Color(0.24, 0.68, 1.0)
	var outline_color := Color(1.0, 0.92, 0.72) if _flash_timer > 0.0 else Color(0.75, 0.92, 1.0)

	# Ground shadow
	draw_circle(Vector2(0, 6), radius * 0.95, Color(0.0, 0.0, 0.0, 0.28))

	# Player body (circle)
	draw_circle(Vector2.ZERO, radius, body_color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, outline_color, 3.0, true)

	# Small inner core + facing pip
	draw_circle(Vector2.ZERO, 6.0, Color(0.95, 0.98, 1.0))
	draw_circle(facing * (radius * 0.58), 4.5, Color(1.0, 0.85, 0.35))
