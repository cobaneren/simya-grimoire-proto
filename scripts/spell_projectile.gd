extends Node2D
class_name SpellProjectile

## Projectile handler for Level 1 base spells (Fire, Water, Earth, Wind)
## and Level 2 projectile spells (Fireball, Ice, Rock).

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
		if spell != null and spell.behavior_type == "fireball":
			_explode_aoe()
		queue_free()
		return

	global_position += direction * speed * delta

	if spell.shape == "square" or spell.shape == "boulder":
		_spin += delta * (4.2 if spell.shape == "boulder" else 5.2)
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
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var eid: int = enemy.get_instance_id()
		if _hit_ids.has(eid):
			continue

		if global_position.distance_to(enemy.global_position) <= radius + enemy.radius:
			_on_hit_enemy(enemy)
			return


func _on_hit_enemy(enemy: Enemy) -> void:
	var eid: int = enemy.get_instance_id()
	_hit_ids[eid] = true

	# Fireball explodes in AoE
	if spell.behavior_type == "fireball":
		_explode_aoe()
		queue_free()
		return

	enemy.take_damage(spell.damage)

	if spell.burn_duration > 0.0 and spell.burn_dps > 0.0:
		enemy.apply_burn(spell.burn_dps, spell.burn_duration)
	if spell.slow_duration > 0.0 and spell.slow_factor < 1.0:
		enemy.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.freeze_duration > 0.0:
		enemy.apply_freeze(spell.freeze_duration)
		_spawn_ring_fx(enemy.global_position, spell.secondary_color, radius, spell.area_radius if spell.area_radius > 0.0 else 56.0, 0.28)
		# Small frost splash chills nearby enemies too
		if spell.area_radius > 0.0 and enemies_root != null:
			for node in enemies_root.get_children():
				if node is Enemy and is_instance_valid(node) and node != enemy:
					var other: Enemy = node as Enemy
					if not other.is_dead() and other.global_position.distance_to(enemy.global_position) <= spell.area_radius:
						other.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.knockback > 0.0:
		enemy.apply_knockback(direction * spell.knockback)

	_spawn_ring_fx(global_position, spell.color, radius * 0.8, radius * 2.6, 0.2)

	# Water bounce behavior
	if bounces_left > 0:
		var next_target: Enemy = _find_next_bounce_target(enemy.global_position)
		if next_target != null:
			bounces_left -= 1
			_spawn_line_fx(enemy.global_position, next_target.global_position, spell.secondary_color, 0.16)
			direction = (next_target.global_position - global_position).normalized()
			_elapsed = maxf(0.0, _elapsed - 0.35)
			return
		queue_free()
		return

	# Pierce behavior (Wind, Ice shard, Rolling Rock)
	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()


func _explode_aoe() -> void:
	var blast_r: float = spell.area_radius if spell.area_radius > 0.0 else 96.0
	_spawn_ring_fx(global_position, spell.color, 12.0, blast_r, 0.30)
	_spawn_ring_fx(global_position, spell.secondary_color, 6.0, blast_r * 0.72, 0.22)
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d <= blast_r + enemy.radius:
			enemy.take_damage(spell.damage)
			if spell.burn_duration > 0.0:
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)
			var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = direction
			enemy.apply_knockback(push_dir * spell.knockback)


func _find_next_bounce_target(from_pos: Vector2) -> Enemy:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return null
	var best: Enemy = null
	var best_dist: float = 340.0
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead() or _hit_ids.has(enemy.get_instance_id()):
			continue
		var d: float = from_pos.distance_to(enemy.global_position)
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
			var r: float = radius
			var rect := Rect2(-r, -r, r * 2.0, r * 2.0)
			draw_rect(rect, spell.color, true)
			draw_rect(rect, spell.secondary_color, false, 3.0)
			draw_rect(Rect2(-r * 0.42, -r * 0.42, r * 0.84, r * 0.84), Color(0.45, 0.31, 0.16), true)

		"chevron":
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

		"fireball":
			draw_line(Vector2.ZERO, Vector2(-radius * 2.6, 0), Color(spell.color.r, spell.color.g, spell.color.b, 0.48), radius * 1.45, true)
			draw_circle(Vector2.ZERO, radius + 4.0, Color(1.0, 0.28, 0.06, 0.4))
			draw_circle(Vector2.ZERO, radius, spell.color)
			draw_circle(Vector2(radius * 0.16, 0), radius * 0.58, spell.secondary_color)
			draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 20, Color(1.0, 0.85, 0.35, 0.85), 2.5, true)

		"crystal":
			var pts := PackedVector2Array([
				Vector2(radius * 1.8, 0),
				Vector2(0, -radius * 0.85),
				Vector2(-radius * 1.35, 0),
				Vector2(0, radius * 0.85),
			])
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, spell.secondary_color, 2.5, true)
			draw_line(Vector2(-radius * 0.8, 0), Vector2(radius * 1.2, 0), Color(1.0, 1.0, 1.0, 0.8), 2.0, true)

		"boulder":
			var pts := PackedVector2Array()
			for i in range(8):
				var a: float = (TAU / 8.0) * i
				var rr: float = radius * (0.9 if i % 2 == 0 else 1.04)
				pts.append(Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, spell.secondary_color, 3.5, true)
			draw_circle(Vector2(-radius * 0.25, -radius * 0.18), radius * 0.26, Color(0.42, 0.32, 0.2))

		_:
			draw_line(Vector2.ZERO, Vector2(-radius * 2.0, 0), Color(spell.color.r, spell.color.g, spell.color.b, 0.5), radius * 1.1, true)
			draw_circle(Vector2.ZERO, radius, spell.color)
			draw_circle(Vector2(radius * 0.12, 0), radius * 0.55, spell.secondary_color)
			draw_arc(Vector2.ZERO, radius + 2.0, 0.0, TAU, 16, Color(1.0, 0.7, 0.2, 0.5), 2.0, true)
