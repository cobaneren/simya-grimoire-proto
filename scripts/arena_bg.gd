extends Node2D
class_name ArenaBackground

## Draws a clean dark-slate arena floor, subtle grid lines, and border wall
## so player and enemy movement speeds are immediately readable.

@export var half_size: Vector2 = Vector2(900.0, 550.0)
@export var grid_step: float = 80.0


func _draw() -> void:
	var rect := Rect2(-half_size, half_size * 2.0)

	# Outer void background
	draw_rect(rect.grow(900.0), Color(0.06, 0.07, 0.10), true)

	# Arena floor
	draw_rect(rect, Color(0.11, 0.13, 0.18), true)

	# Grid lines
	var grid_color := Color(0.17, 0.21, 0.28)
	var x := -half_size.x
	while x <= half_size.x:
		draw_line(Vector2(x, -half_size.y), Vector2(x, half_size.y), grid_color, 1.5)
		x += grid_step

	var y := -half_size.y
	while y <= half_size.y:
		draw_line(Vector2(-half_size.x, y), Vector2(half_size.x, y), grid_color, 1.5)
		y += grid_step

	# Subtle center cross mark
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color(0.24, 0.30, 0.40, 0.6), 2.0, true)

	# Border wall
	draw_rect(rect, Color(0.86, 0.68, 0.34), false, 6.0)
