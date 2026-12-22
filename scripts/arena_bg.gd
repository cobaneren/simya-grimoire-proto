extends Node2D
class_name ArenaBackground

## Draws the hand-drawn forest ritual clearing ground tile across the arena
## with a dark earthy border and outer void.

const GROUND_TILE_TEX := preload("res://assets/art/ground_tile.png")
const TILE_SIZE: float = 384.0

@export var half_size: Vector2 = Vector2(900.0, 550.0)


func _draw() -> void:
	var rect := Rect2(-half_size, half_size * 2.0)

	# Outer void background (deep muted navy-teal)
	draw_rect(rect.grow(900.0), Color(0.06, 0.08, 0.11), true)

	# Tiled hand-drawn ground texture across the arena
	var y: float = -half_size.y
	while y < half_size.y:
		var h: float = minf(TILE_SIZE, half_size.y - y)
		var v_ratio: float = h / TILE_SIZE
		var x: float = -half_size.x
		while x < half_size.x:
			var w: float = minf(TILE_SIZE, half_size.x - x)
			var u_ratio: float = w / TILE_SIZE
			var dst_rect := Rect2(x, y, w, h)
			var src_rect := Rect2(0.0, 0.0, GROUND_TILE_TEX.get_width() * u_ratio, GROUND_TILE_TEX.get_height() * v_ratio)
			draw_texture_rect_region(GROUND_TILE_TEX, dst_rect, src_rect)
			x += TILE_SIZE
		y += TILE_SIZE

	# Subtle darkening vignette edge near the boundary wall
	draw_rect(rect, Color(0.06, 0.09, 0.12, 0.55), false, 24.0)

	# Stone/earthy border line
	draw_rect(rect, Color(0.32, 0.28, 0.24), false, 8.0)
	draw_rect(rect.grow(-4.0), Color(0.14, 0.12, 0.10), false, 3.0)
