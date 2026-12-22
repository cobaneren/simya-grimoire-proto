extends CharacterBody2D
class_name Enemy

## Simple enemy entity supporting two archetypes for the prototype:
## WEAK (slow, low HP, respawns) and TANK (slower, high HP, larger shape).

enum EnemyKind { WEAK, TANK }

signal died(enemy: Enemy)

@export var kind: EnemyKind = EnemyKind.WEAK

var max_hp: float = 30.0
var current_hp: float = 30.0
var move_speed: float = 68.0
var contact_damage: float = 8.0
var radius: float = 16.0
var arena_half_size: Vector2 = Vector2(900.0, 550.0)

var _target: Node2D = null
var _hit_flash: float = 0.0
var _dead: bool = false


func setup(enemy_kind: EnemyKind, target: Node2D, half_size: Vector2) -> void:
	kind = enemy_kind
	_target = target
	arena_half_size = half_size

	if kind == EnemyKind.TANK:
		max_hp = 260.0
		move_speed = 42.0
		contact_damage = 16.0
		radius = 32.0
	else:
		max_hp = 30.0
		move_speed = randf_range(58.0, 76.0)
		contact_damage = 8.0
		radius = 16.0

	current_hp = max_hp
	_dead = false

	# Ensure collision shape matches radius
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		var circle := CircleShape2D.new()
		circle.radius = radius
		col.shape = circle

	queue_redraw()


func _ready() -> void:
	add_to_group("enemies")
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		queue_redraw()

	if _target != null and is_instance_valid(_target):
		var to_player := _target.global_position - global_position
		var dist := to_player.length()
		if dist > 1.0:
			velocity = to_player.normalized() * move_speed
		else:
			velocity = Vector2.ZERO
		move_and_slide()

		# Contact damage check against player
		if dist <= radius + 22.0 and _target is Player:
			(_target as Player).take_damage(contact_damage)

	var limit_x := arena_half_size.x - radius - 4.0
	var limit_y := arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)


func take_damage(amount: float) -> void:
	if _dead:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_hit_flash = 0.12
	queue_redraw()
	if current_hp <= 0.0:
		_dead = true
		died.emit(self)
		queue_free()


func _draw() -> void:
	var shadow_offset := Vector2(0, 6)
	draw_circle(shadow_offset, radius * 0.92, Color(0.0, 0.0, 0.0, 0.25))

	if kind == EnemyKind.TANK:
		var fill := Color(1.0, 1.0, 1.0) if _hit_flash > 0.0 else Color(0.56, 0.20, 0.44)
		var stroke := Color(1.0, 0.85, 0.45) if _hit_flash > 0.0 else Color(0.95, 0.50, 0.68)
		var pts := PackedVector2Array()
		for i in range(6):
			var angle := (TAU / 6.0) * i - PI / 6.0
			pts.append(Vector2(cos(angle), sin(angle)) * radius)
		draw_colored_polygon(pts, fill)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, stroke, 4.0, true)
	else:
		var fill := Color(1.0, 1.0, 1.0) if _hit_flash > 0.0 else Color(0.90, 0.34, 0.34)
		var stroke := Color(1.0, 0.92, 0.78) if _hit_flash > 0.0 else Color(1.0, 0.68, 0.62)
		draw_circle(Vector2.ZERO, radius, fill)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, stroke, 2.5, true)

	# Simple HP bar when damaged or always for TANK
	if kind == EnemyKind.TANK or current_hp < max_hp:
		var bar_w := radius * 2.0
		var bar_h := 6.0 if kind == EnemyKind.TANK else 4.0
		var bar_pos := Vector2(-bar_w * 0.5, -radius - 14.0)
		var ratio := clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.08, 0.08, 0.12, 0.85), true)
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * ratio, bar_h - 2.0)), Color(0.95, 0.38, 0.38), true)
