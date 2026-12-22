extends Node2D
class_name SpellProjectile

## Layered emissive projectile handler for Level 1 & Level 2 projectile spells.
## Uses additive glow halos, dynamic PointLight2D bounce light, and ribbon trails.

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
var _glow: Sprite2D = null
var _light: PointLight2D = null
var _trail_points: Array[Vector2] = []
var _trail_node: Line2D = null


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
	z_index = 8

	# Additive glow halo
	_glow = Sprite2D.new()
	_glow.texture = VfxTex.glow_tex()
	_glow.material = VfxTex.additive_mat()
	_glow.modulate = Color(data.color.r, data.color.g, data.color.b, 0.72)
	var g_scale: float = maxf(0.32, (radius * 3.8) / 128.0)
	_glow.scale = Vector2(g_scale, g_scale)
	add_child(_glow)

	# Dynamic local point light casting colored bounce light onto the dark ground
	_light = PointLight2D.new()
	_light.texture = VfxTex.glow_tex()
	_light.texture_scale = 1.65 if data.behavior_type == "fireball" else 1.1
	_light.color = data.color.lerp(data.secondary_color, 0.35)
	_light.energy = 0.95 if data.behavior_type == "fireball" else 0.58
	add_child(_light)

	# Ribbon trail (added to fx_root so it trails smoothly in world space)
	if fx_root != null and is_instance_valid(fx_root):
		_trail_node = Line2D.new()
		_trail_node.material = VfxTex.additive_mat()
		_trail_node.width = radius * 1.15
		_trail_node.default_color = Color(data.color.r, data.color.g, data.color.b, 0.65)
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.08))
		curve.add_point(Vector2(1.0, 1.0))
		_trail_node.width_curve = curve
		var grad := Gradient.new()
		grad.set_color(0, Color(data.color.r, data.color.g, data.color.b, 0.0))
		grad.set_color(1, Color(data.secondary_color.r, data.secondary_color.g, data.secondary_color.b, 0.78))
		_trail_node.gradient = grad
		_trail_node.z_index = 5
		fx_root.add_child(_trail_node)

	_trail_points.append(global_position)
	queue_redraw()


func _exit_tree() -> void:
	if _trail_node != null and is_instance_valid(_trail_node):
		_trail_node.queue_free()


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

	# Update world-space ribbon trail
	_trail_points.append(global_position)
	var max_pts: int = 10 if spell.behavior_type == "fireball" else 7
	while _trail_points.size() > max_pts:
		_trail_points.pop_front()
	if _trail_node != null and is_instance_valid(_trail_node):
		_trail_node.points = PackedVector2Array(_trail_points)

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

	if spell.behavior_type == "fireball":
		_explode_aoe()
		queue_free()
		return

	enemy.take_damage(spell.damage, true, spell.secondary_color)

	if spell.burn_duration > 0.0 and spell.burn_dps > 0.0:
		enemy.apply_burn(spell.burn_dps, spell.burn_duration)
	if spell.slow_duration > 0.0 and spell.slow_factor < 1.0:
		enemy.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.freeze_duration > 0.0:
		enemy.apply_freeze(spell.freeze_duration)
		_spawn_ring_fx(enemy.global_position, spell.secondary_color, radius, spell.area_radius if spell.area_radius > 0.0 else 56.0, 0.28)
		if spell.area_radius > 0.0 and enemies_root != null:
			for node in enemies_root.get_children():
				if node is Enemy and is_instance_valid(node) and node != enemy:
					var other: Enemy = node as Enemy
					if not other.is_dead() and other.global_position.distance_to(enemy.global_position) <= spell.area_radius:
						other.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.knockback > 0.0:
		enemy.apply_knockback(direction * spell.knockback)

	_spawn_ring_fx(global_position, spell.color, radius * 0.8, radius * 2.8, 0.22)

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

	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()


func _explode_aoe() -> void:
	var blast_r: float = spell.area_radius if spell.area_radius > 0.0 else 96.0
	_spawn_ring_fx(global_position, spell.color, 12.0, blast_r, 0.34)
	_spawn_ring_fx(global_position, spell.secondary_color, 6.0, blast_r * 0.72, 0.24)
	_spawn_spark_burst(global_position, spell.color, 14)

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
			enemy.take_damage(spell.damage, true, spell.secondary_color)
			if spell.burn_duration > 0.0:
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)
			var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = direction
			enemy.apply_knockback(push_dir * spell.knockback)


func _spawn_spark_burst(pos: Vector2, color: Color, count: int) -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return
	var p := CPUParticles2D.new()
	p.texture = VfxTex.glow_tex()
	p.material = VfxTex.additive_mat()
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 0.94
	p.amount = count
	p.lifetime = 0.42
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 190.0
	p.damping_min = 180.0
	p.damping_max = 260.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.20
	p.color = color.lerp(Color.WHITE, 0.3)
	p.emitting = true
	fx_root.add_child(p)
	var t := get_tree().create_timer(0.6)
	t.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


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
				Vector2(radius * 1.5, 0),
				Vector2(0, -radius * 0.85),
				Vector2(-radius * 1.05, 0),
				Vector2(0, radius * 0.85),
			])
			draw_colored_polygon(pts, spell.color)
			draw_circle(Vector2(radius * 0.15, 0), radius * 0.42, Color(1.0, 1.0, 1.0, 0.85))

		"square":
			var r: float = radius
			var rect := Rect2(-r, -r, r * 2.0, r * 2.0)
			draw_rect(rect, spell.color, true)
			draw_rect(rect, Color(0.12, 0.09, 0.06), false, 2.8)
			draw_rect(Rect2(-r * 0.42, -r * 0.42, r * 0.84, r * 0.84), spell.secondary_color, true)

		"chevron":
			var pts := PackedVector2Array([
				Vector2(radius * 1.65, 0),
				Vector2(-radius * 0.65, -radius * 1.2),
				Vector2(-radius * 0.05, 0),
				Vector2(-radius * 0.65, radius * 1.2),
			])
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.9), 2.2, true)

		"fireball":
			draw_circle(Vector2.ZERO, radius + 3.0, Color(1.0, 0.25, 0.06, 0.72))
			draw_circle(Vector2.ZERO, radius, spell.color)
			draw_circle(Vector2(radius * 0.16, 0), radius * 0.56, Color(1.0, 0.96, 0.72))
			draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 20, Color(1.0, 0.82, 0.28, 0.88), 2.4, true)

		"crystal":
			var pts := PackedVector2Array([
				Vector2(radius * 1.9, 0),
				Vector2(0, -radius * 0.88),
				Vector2(-radius * 1.35, 0),
				Vector2(0, radius * 0.88),
			])
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(1.0, 1.0, 1.0, 0.95), 2.5, true)

		"boulder":
			var pts := PackedVector2Array()
			for i in range(8):
				var a: float = (TAU / 8.0) * i
				var rr: float = radius * (0.9 if i % 2 == 0 else 1.05)
				pts.append(Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, spell.color)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, Color(0.14, 0.10, 0.07), 3.4, true)
			draw_circle(Vector2(-radius * 0.25, -radius * 0.18), radius * 0.24, spell.secondary_color)

		_:
			draw_circle(Vector2.ZERO, radius + 2.0, Color(spell.color.r, spell.color.g, spell.color.b, 0.65))
			draw_circle(Vector2.ZERO, radius, spell.color)
			draw_circle(Vector2(radius * 0.12, 0), radius * 0.54, Color(1.0, 0.96, 0.78))
