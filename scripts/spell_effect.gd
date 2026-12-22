extends Node2D
class_name SpellEffect

## Modular non-projectile visual & combat effect handler for Level 2 (and future Level 3) spells:
## cyclone, steam_cloud, lava_pool, mud_pool, flame_wave, lightning_chain, sandstorm_orbit.

var spell: SpellData
var player: Player = null
var enemies_root: Node2D = null
var fx_root: Node2D = null

var _mode: String = ""
var _elapsed: float = 0.0
var _duration: float = 1.0
var _tick_accum: float = 0.0
var _radius: float = 80.0
var _dir: Vector2 = Vector2.RIGHT
var _move_speed: float = 0.0
var _spin: float = 0.0
var _orbit_angle: float = 0.0
var _lightning_points: PackedVector2Array = PackedVector2Array()
var _hit_once_ids: Dictionary = {}
var _slot_index: int = -1


func setup_area(data: SpellData, pos: Vector2, move_dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	global_position = pos
	_dir = move_dir.normalized() if move_dir.length_squared() > 0.001 else Vector2.RIGHT
	_move_speed = data.projectile_speed
	_radius = data.area_radius if data.area_radius > 0.0 else 80.0
	_duration = data.area_duration if data.area_duration > 0.0 else 3.0
	enemies_root = enemies
	fx_root = fx
	queue_redraw()


func setup_cone(data: SpellData, origin: Vector2, dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = "flame_wave"
	global_position = origin
	_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	rotation = _dir.angle()
	_radius = data.area_radius if data.area_radius > 0.0 else 210.0
	_duration = data.area_duration if data.area_duration > 0.0 else 0.38
	enemies_root = enemies
	fx_root = fx
	_apply_cone_hits(deg_to_rad(68.0))
	queue_redraw()


func setup_lightning(data: SpellData, origin: Vector2, first_target: Enemy, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = "lightning_chain"
	global_position = origin
	_duration = data.area_duration if data.area_duration > 0.0 else 0.24
	enemies_root = enemies
	fx_root = fx
	_build_lightning_chain(first_target, maxi(1, data.bounces))
	queue_redraw()


func setup_orbit(data: SpellData, p: Player, slot_idx: int, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = "sandstorm_orbit"
	player = p
	_slot_index = slot_idx
	_radius = data.area_radius if data.area_radius > 0.0 else 96.0
	_duration = 0.0 # Persistent while equipped
	enemies_root = enemies
	fx_root = fx
	if player != null:
		global_position = player.global_position
	queue_redraw()


func get_slot_index() -> int:
	return _slot_index


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_spin += delta * 6.5

	if _mode == "sandstorm_orbit":
		if player == null or not is_instance_valid(player):
			queue_free()
			return
		global_position = player.global_position
		_orbit_angle += delta * 4.6
		_tick_accum += delta
		if _tick_accum >= 0.22:
			_tick_accum = 0.0
			_tick_sandstorm_hits()
		queue_redraw()
		return

	if _duration > 0.0 and _elapsed >= _duration:
		queue_free()
		return

	if _mode == "cyclone":
		global_position += _dir * _move_speed * delta
		_apply_cyclone_pull(delta)
		_tick_accum += delta
		if _tick_accum >= 0.35:
			_tick_accum = 0.0
			_tick_area_damage(spell.damage, false, true, false, false)
	elif _mode == "steam_cloud":
		_tick_accum += delta
		if _tick_accum >= 0.4:
			_tick_accum = 0.0
			_tick_area_damage(spell.damage, false, true, true, false)
	elif _mode == "lava_pool":
		_tick_accum += delta
		if _tick_accum >= 0.4:
			_tick_accum = 0.0
			_tick_area_damage(spell.damage, true, true, false, false)
	elif _mode == "mud_pool":
		_tick_accum += delta
		if _tick_accum >= 0.45:
			_tick_accum = 0.0
			_tick_area_damage(spell.damage, false, true, false, false)

	queue_redraw()


func _apply_cyclone_pull(delta: float) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
			enemy.apply_pull(global_position, 145.0, delta)


func _tick_area_damage(dmg: float, do_burn: bool, do_slow: bool, do_confuse: bool, do_pin: bool) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
			enemy.take_damage(dmg)
			if do_burn and spell.burn_duration > 0.0:
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)
			if do_slow and spell.slow_duration > 0.0:
				enemy.apply_slow(spell.slow_factor, spell.slow_duration)
			if do_confuse and spell.confuse_duration > 0.0:
				enemy.apply_confuse(spell.confuse_duration)
			if do_pin:
				enemy.apply_pin(0.6)


func _tick_sandstorm_hits() -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	var band_min: float = _radius - 28.0
	var band_max: float = _radius + 28.0
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d >= band_min - enemy.radius and d <= band_max + enemy.radius:
			enemy.take_damage(spell.damage)
			var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = Vector2.RIGHT
			enemy.apply_knockback(push_dir * spell.knockback)
			enemy.apply_slow(spell.slow_factor, spell.slow_duration)


func _apply_cone_hits(half_angle: float) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var to_enemy: Vector2 = enemy.global_position - global_position
		var dist: float = to_enemy.length()
		if dist > _radius + enemy.radius:
			continue
		if dist > 4.0:
			var angle_diff: float = absf(_dir.angle_to(to_enemy.normalized()))
			if angle_diff > half_angle:
				continue
		enemy.take_damage(spell.damage)
		if spell.burn_duration > 0.0:
			enemy.apply_burn(spell.burn_dps, spell.burn_duration)
		if spell.knockback > 0.0 and dist > 1.0:
			enemy.apply_knockback(to_enemy.normalized() * spell.knockback)


func _build_lightning_chain(first_target: Enemy, max_jumps: int) -> void:
	_lightning_points.clear()
	_hit_once_ids.clear()
	_lightning_points.append(Vector2.ZERO)

	var current_target: Enemy = first_target
	var last_world: Vector2 = global_position
	var jump_range: float = spell.area_radius if spell.area_radius > 0.0 else 260.0

	for _i in range(max_jumps):
		if current_target == null or not is_instance_valid(current_target) or current_target.is_dead():
			break
		_hit_once_ids[current_target.get_instance_id()] = true
		var target_world: Vector2 = current_target.global_position

		# Add 2 jagged midpoint segments for crisp lightning feel
		var seg_vec: Vector2 = target_world - last_world
		var perp: Vector2 = Vector2(-seg_vec.y, seg_vec.x).normalized()
		var p1: Vector2 = last_world + seg_vec * 0.35 + perp * randf_range(-16.0, 16.0)
		var p2: Vector2 = last_world + seg_vec * 0.70 + perp * randf_range(-16.0, 16.0)
		_lightning_points.append(p1 - global_position)
		_lightning_points.append(p2 - global_position)
		_lightning_points.append(target_world - global_position)

		current_target.take_damage(spell.damage)
		current_target.apply_slow(spell.slow_factor, spell.slow_duration)
		if fx_root != null and is_instance_valid(fx_root):
			var burst := SpellBurst.new()
			burst.setup_ring(target_world, spell.color, 6.0, 30.0, 0.2)
			fx_root.add_child(burst)

		last_world = target_world
		current_target = _find_next_chain_enemy(last_world, jump_range)


func _find_next_chain_enemy(from_pos: Vector2, max_dist: float) -> Enemy:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return null
	var best: Enemy = null
	var best_d: float = max_dist
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead() or _hit_once_ids.has(enemy.get_instance_id()):
			continue
		var d: float = from_pos.distance_to(enemy.global_position)
		if d < best_d:
			best_d = d
			best = enemy
	return best


func _draw() -> void:
	if spell == null:
		return

	var fade: float = 1.0
	if _duration > 0.0:
		var remain: float = maxf(0.0, _duration - _elapsed)
		if remain < 0.5 and _duration > 0.6:
			fade = remain / 0.5
		elif _duration <= 0.6:
			fade = clampf(remain / _duration, 0.0, 1.0)

	match _mode:
		"cyclone":
			var c: Color = spell.color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.14 * fade))
			for ring_idx in range(3):
				var rr: float = _radius * (0.35 + ring_idx * 0.28)
				var start_a: float = _spin * (1.0 + ring_idx * 0.3) + ring_idx * 1.4
				draw_arc(Vector2.ZERO, rr, start_a, start_a + PI * 1.35, 24, Color(c.r, c.g, c.b, (0.85 - ring_idx * 0.18) * fade), 4.0, true)

		"steam_cloud":
			var c: Color = spell.color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.26 * fade))
			for i in range(5):
				var a: float = _spin * 0.25 + i * (TAU / 5.0)
				var puff_pos: Vector2 = Vector2(cos(a), sin(a)) * (_radius * 0.42)
				draw_circle(puff_pos, _radius * 0.45, Color(1.0, 1.0, 1.0, 0.18 * fade))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 36, Color(0.92, 0.95, 1.0, 0.5 * fade), 2.5, true)

		"lava_pool":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.34 * fade))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 36, Color(sc.r, sc.g, sc.b, 0.85 * fade), 4.0, true)
			var pulse: float = 0.72 + 0.2 * sin(_elapsed * 7.0)
			draw_circle(Vector2.ZERO, _radius * pulse * 0.65, Color(sc.r, sc.g, sc.b, 0.28 * fade))
			for i in range(4):
				var a: float = i * (TAU / 4.0) + _elapsed * 0.5
				var bp: Vector2 = Vector2(cos(a), sin(a)) * (_radius * 0.5)
				draw_circle(bp, 6.0 + 3.0 * sin(_elapsed * 6.0 + i), Color(1.0, 0.82, 0.25, 0.75 * fade))

		"mud_pool":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.44 * fade))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 40, Color(sc.r, sc.g, sc.b, 0.75 * fade), 4.0, true)
			for i in range(6):
				var a: float = i * (TAU / 6.0)
				var bp: Vector2 = Vector2(cos(a), sin(a)) * (_radius * 0.58)
				draw_circle(bp, 10.0, Color(0.32, 0.24, 0.15, 0.4 * fade))

		"flame_wave":
			var half_ang: float = deg_to_rad(68.0)
			var progress: float = clampf(_elapsed / maxf(0.05, _duration), 0.0, 1.0)
			var reach: float = _radius * (0.45 + 0.55 * progress)
			var pts := PackedVector2Array([Vector2.ZERO])
			var steps: int = 16
			for i in range(steps + 1):
				var a: float = lerpf(-half_ang, half_ang, float(i) / float(steps))
				pts.append(Vector2(cos(a), sin(a)) * reach)
			draw_colored_polygon(pts, Color(spell.color.r, spell.color.g, spell.color.b, 0.42 * fade))
			var outer_pts := PackedVector2Array()
			for i in range(steps + 1):
				var a: float = lerpf(-half_ang, half_ang, float(i) / float(steps))
				outer_pts.append(Vector2(cos(a), sin(a)) * reach)
			draw_polyline(outer_pts, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.9 * fade), 6.0, true)

		"lightning_chain":
			if _lightning_points.size() >= 2:
				draw_polyline(_lightning_points, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.55 * fade), 9.0, true)
				draw_polyline(_lightning_points, Color(spell.color.r, spell.color.g, spell.color.b, 0.98 * fade), 4.0, true)

		"sandstorm_orbit":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(c.r, c.g, c.b, 0.35), 14.0, true)
			draw_arc(Vector2.ZERO, _radius, _orbit_angle, _orbit_angle + PI * 0.9, 24, Color(sc.r, sc.g, sc.b, 0.8), 4.0, true)
			draw_arc(Vector2.ZERO, _radius, _orbit_angle + PI, _orbit_angle + PI * 1.9, 24, Color(sc.r, sc.g, sc.b, 0.8), 4.0, true)
			for i in range(4):
				var a: float = _orbit_angle + i * (TAU / 4.0)
				var blade_pos: Vector2 = Vector2(cos(a), sin(a)) * _radius
				var tangent: Vector2 = Vector2(-sin(a), cos(a))
				var p1: Vector2 = blade_pos + tangent * 18.0
				var p2: Vector2 = blade_pos - tangent * 12.0 + blade_pos.normalized() * 10.0
				var p3: Vector2 = blade_pos - tangent * 12.0 - blade_pos.normalized() * 10.0
				draw_colored_polygon(PackedVector2Array([p1, p2, p3]), c)
