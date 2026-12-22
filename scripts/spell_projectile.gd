extends Node2D
class_name SpellProjectile

## Projectile handler for Level 1 base spells (Fire, Water, Earth, Wind).
## Each element has a distinct geometric shape, trail, and hit behavior.

var spell: SpellData
var direction: Vector2 = Vector2.RIGHT
var speed: float = 360.0
var radius: float = 10.0
var lifetime: float = 2.0
var bounces_left: int = 0
var pierce_left: int = 0
var enemies_root: Node2D = null
var fx_root: Node2D = null

var _hit_ids: Dictionary = {}
var _elapsed: float = 0.0
var _spin: float = 0.0


func setup(data: SpellData, origin: Vector2, dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	global_position = origin
	direction = dir.normalized()
	speed = data.projectile_speed
	radius = data.projectile_radius
	lifetime = data.projectile_lifetime
	bounces_left = data.bounces
	pierce_left = data.pierce
	enemies_root = enemies
	fx_root = fx
	rotation = direction.angle()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
		return

	global_position += direction * speed * delta

	if spell.shape == "square":
		_spin += delta * 5.2
		rotation = _spin
	else:
		rotation = direction.angle()

	_check_collisions()
	queue_redraw()


func _check_collisions() -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return

	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy.is_dead():
			continue
		var eid := enemy.get_instance_id()
		if _hit_ids.has(eid):
			continue

		if global_position.distance_to(enemy.global_position) <= radius + enemy.radius:
			_on_hit_enemy(enemy)
			return


func _on_hit_enemy(enemy: Enemy) -> void:
	var eid := enemy.get_instance_id()
	_hit_ids[eid] = true

	enemy.take_damage(spell.damage)

	if spell.burn_duration > 0.0 and spell.burn_dps > 0.0:
		enemy.apply_burn(spell.burn_dps, spell.burn_duration)
	if spell.slow_duration > 0.0 and spell.slow_factor < 1.0:
		enemy.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.knockback > 0.0:
		enemy.apply_knockback(direction * spell.knockback)

	_spawn_ring_fx(global_position, spell.color, radius * 0.8, radius * 2.6, 0.2)

	# Water bounce behavior
	if bounces_left > 0:
		var next_target := _find_next_bounce_target(enemy.global_position)
		if next_target != null:
			bounces_left -= 1
			_spawn_line_fx(enemy.global_position, next_target.global_position, spell.secondary_color, 0.16)
			direction = (next_target.global_position - global_position).normalized()
			_elapsed = maxf(0.0, _elapsed - 0.35)
			return
		queue_free()
		return

	# Wind pierce behavior
	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()


func _find_next_bounce_target(from_pos: Vector2) -> Enemy:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return null
	var best: Enemy = null
	var best_dist := 340.0
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy.is_dead() or _hit_ids.has(enemy.get_instance_id()):
			continue
		var d := from_pos.distance_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func _spawn_ring_fx(pos: Vector2, color: Color, r0: float, r1: float, dur: float) -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return
	var burst := SpellBurst.new()
	burst.setup_ring(pos, color, r0, r1, dur)
	fx_root.add_child(burst)


func _spawn_line_fx(from_pos: Vector2, to_pos: Vector2, color: Color, dur: float) -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return
	var burst := SpellBurst.new()
	burst.setup_line(from_pos, to_pos, color, dur)
	fx_root.add_child(burst)


func _draw() -> void:
	if spell == null:
		return

	match spell.shape:
		"drop":
			# Water droplet pointing along +X
			var pts := PackedVector2Array([
				Vector2(radius * 1.45, 0),
				Vector2(0, -radius * 0.85),
				Vector2(-radius * 1.05, 0),
				Vector2(0, radius * 0.85),
			])
			draw_colored_polygon(pts, spell.color)
			draw_circle(Vector2(-radius * 0.15, 0), radius * 0.42, spell.secondary_color)
			draw_line(Vector2(-radius * 1.1, 0), Vector2(-radius * 2.2, 0), Color(spell.color.r, spell.color.g, spell.color.b, 0.5), 3.0, true)

		"square":
			# Heavy rotating Earth boulder
			var r := radius
			var rect := Rect2(-r, -r, r * 2.0, r * 2.0)
			draw_rect(rect, spell.color, true)
			draw_rect(rect, spell.secondary_color, false, 3.0)
			draw_rect(Rect2(-r * 0.42, -r * 0.42, r * 0.84, r * 0.84), Color(0.45, 0.31, 0.16), true)

		"chevron":
			# Fast piercing Wind crescent / chevron blade
			var pts := PackedVector2Array([
				Vector2(radius * 1.5, 0),
				Vector2(-radius * 0.7, -radius * 1.15),
				Vector2(-radius * 0.1, 0),
				Vector2(-radius * 0.7, radius * 1.15),
			])
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, spell.secondary_color, 2.2, true)
			draw_line(Vector2(-radius * 0.5, 0), Vector2(-radius * 2.6, 0), Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.45), 2.5, true)

		_:
			# Fire glowing orb + tail
			draw_line(Vector2.ZERO, Vector2(-radius * 2.0, 0), Color(spell.color.r, spell.color.g, spell.color.b, 0.5), radius * 1.1, true)
			draw_circle(Vector2.ZERO, radius, spell.color)
			draw_circle(Vector2(radius * 0.12, 0), radius * 0.55, spell.secondary_color)
			draw_arc(Vector2.ZERO, radius + 2.0, 0.0, TAU, 16, Color(1.0, 0.7, 0.2, 0.5), 2.0, true)
