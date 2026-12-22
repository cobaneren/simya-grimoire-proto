extends Node2D
class_name XpGem

## Collectible XP gem dropped by defeated enemies.
## Gently magnetizes toward the player when within magnet_radius.

signal collected(amount: int)

var xp_value: int = 10
var color: Color = Color(0.32, 0.88, 1.0)
var radius: float = 7.0
var magnet_radius: float = 145.0
var player: Player = null

var _magnetized: bool = false
var _speed: float = 0.0
var _bob_time: float = 0.0


func setup(pos: Vector2, value: int, target_player: Player, gem_color: Color, gem_radius: float = 7.0) -> void:
	global_position = pos
	xp_value = value
	player = target_player
	color = gem_color
	radius = gem_radius
	_bob_time = randf() * TAU
	queue_redraw()


func _physics_process(delta: float) -> void:
	_bob_time += delta * 5.0
	if player == null or not is_instance_valid(player):
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()

	if dist <= magnet_radius:
		_magnetized = true

	if _magnetized:
		_speed = minf(520.0, _speed + 980.0 * delta)
		if dist <= player.radius + radius + 6.0:
			collected.emit(xp_value)
			queue_free()
			return
		global_position += to_player.normalized() * _speed * delta

	queue_redraw()


func _draw() -> void:
	var bob: float = 0.0 if _magnetized else sin(_bob_time) * 2.0
	var r: float = radius
	var pts := PackedVector2Array([
		Vector2(0, -r + bob),
		Vector2(r * 0.82, bob),
		Vector2(0, r + bob),
		Vector2(-r * 0.82, bob),
	])
	draw_colored_polygon(pts, color)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.85), 1.6, true)
	draw_circle(Vector2(0, -r * 0.25 + bob), r * 0.28, Color(1.0, 1.0, 1.0, 0.7))
