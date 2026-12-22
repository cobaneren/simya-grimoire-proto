extends Node2D
class_name SpellEffect

## Modular non-projectile visual & combat effect handler for Level 2 and Level 3 spells:
## Level 2: cyclone, steam_cloud, lava_pool, mud_pool, flame_wave, lightning_chain, sandstorm_orbit
## Level 3: cold_breeze, ice_spikes, meteor, volcano, storm_cloud, fire_tornado, sun_orbit, swamp_pool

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
var _impact_done: bool = false
var _wander_timer: float = 0.0


const PIXEL_SCALE: int = 4
const MERGED_VIOLET := Color("#b56cff")
const MERGED_GOLD := Color("#ffd166")


func _attach_light(col: Color, energy: float, tex_scale: float) -> void:
	var light := PointLight2D.new()
	light.texture = VfxTex.glow_tex()
	light.color = col
	light.energy = energy
	light.texture_scale = tex_scale
	light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(light)

	var halo := Sprite2D.new()
	halo.texture = VfxTex.glow_tex()
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	halo.material = VfxTex.additive_mat()
	halo.modulate = Color(col.r, col.g, col.b, 0.34)
	halo.scale = Vector2(tex_scale * 0.45, tex_scale * 0.45)
	add_child(halo)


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
	if _mode == "ice_spikes":
		rotation = _dir.angle() + PI * 0.5
		_attach_light(Color("#6ef2ff"), 0.85, 2.4)
		VfxTex.spawn_pixel_burst(fx_root, pos, MERGED_GOLD, MERGED_VIOLET, 10, 60.0, 175.0, 0.35, true, true)
	elif _mode in ["lava_pool", "meteor", "volcano", "fire_tornado"]:
		_attach_light(data.color.lerp(Color("#ffd166"), 0.38), 1.35, 3.2)
		if _mode == "fire_tornado":
			material = VfxTex.additive_mat()
	elif _mode in ["cyclone", "steam_cloud"]:
		_attach_light(Color("#5ef2ff"), 0.72, 2.4)
	elif _mode in ["mud_pool", "swamp_pool"]:
		_attach_light(Color("#a88b52"), 0.55, 2.2)
	queue_redraw()


func setup_cone(data: SpellData, origin: Vector2, dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	global_position = origin
	_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	rotation = _dir.angle()
	_radius = data.area_radius if data.area_radius > 0.0 else 210.0
	_duration = data.area_duration if data.area_duration > 0.0 else 0.38
	enemies_root = enemies
	fx_root = fx
	material = VfxTex.additive_mat()
	var lcol: Color = Color("#6ef2ff") if _mode == "cold_breeze" else Color("#ff9838")
	_attach_light(lcol, 1.45, 3.4)
	VfxTex.spawn_pixel_burst(fx_root, origin + _dir * 45.0, MERGED_GOLD, MERGED_VIOLET, 10, 80.0, 220.0, 0.32, true, false)
	var half_ang: float = deg_to_rad(72.0 if _mode == "cold_breeze" else 68.0)
	_apply_cone_hits(half_ang, _mode == "cold_breeze")
	queue_redraw()


func setup_lightning(data: SpellData, origin: Vector2, first_target: Enemy, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = "lightning_chain"
	global_position = origin
	_duration = data.area_duration if data.area_duration > 0.0 else 0.24
	enemies_root = enemies
	fx_root = fx
	material = VfxTex.additive_mat()
	_attach_light(Color("#8ef7ff"), 1.5, 3.2)
	_build_lightning_chain(first_target, maxi(1, data.bounces))
	queue_redraw()


func setup_orbit(data: SpellData, p: Player, slot_idx: int, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	player = p
	_slot_index = slot_idx
	_radius = data.area_radius if data.area_radius > 0.0 else 96.0
	_duration = 0.0 # Persistent while equipped
	enemies_root = enemies
	fx_root = fx
	if _mode == "sun_orbit":
		material = VfxTex.additive_mat()
		_attach_light(Color("#ffbe42"), 1.35, 3.4)
	elif _mode == "storm_cloud":
		_attach_light(Color("#70e6ff"), 0.85, 2.5)
	elif _mode == "sandstorm_orbit":
		_attach_light(Color("#e9c46a"), 0.65, 2.3)
	if player != null:
		global_position = player.global_position + (Vector2(0, -56) if _mode == "storm_cloud" else Vector2.ZERO)
	queue_redraw()


func get_slot_index() -> int:
	return _slot_index


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_spin += delta * 6.5

	# Persistent player-following spells
	if _mode == "sandstorm_orbit" or _mode == "sun_orbit":
		if player == null or not is_instance_valid(player):
			queue_free()
			return
		global_position = player.global_position
		_orbit_angle += delta * (3.2 if _mode == "sun_orbit" else 4.6)
		_tick_accum += delta
		var interval: float = 0.28 if _mode == "sun_orbit" else 0.22
		if _tick_accum >= interval:
			_tick_accum = 0.0
			if _mode == "sun_orbit":
				_tick_sun_hits()
			else:
				_tick_sandstorm_hits()
		queue_redraw()
		return

	if _mode == "storm_cloud":
		if player == null or not is_instance_valid(player):
			queue_free()
			return
		var target_pos: Vector2 = player.global_position + Vector2(cos(_elapsed * 1.1) * 44.0, -58.0 + sin(_elapsed * 1.7) * 10.0)
		global_position = global_position.lerp(target_pos, clampf(delta * 4.5, 0.0, 1.0))
		_tick_accum += delta
		if _tick_accum >= spell.cooldown:
			_tick_accum = 0.0
			_fire_storm_cloud_bolt()
		queue_redraw()
		return

	if _duration > 0.0 and _elapsed >= _duration:
		queue_free()
		return

	match _mode:
		"cyclone":
			global_position += _dir * _move_speed * delta
			_apply_pull_in_radius(delta, 145.0)
			_tick_accum += delta
			if _tick_accum >= 0.35:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, false, true, false, false)

		"fire_tornado":
			_wander_timer += delta
			if _wander_timer >= 0.7:
				_wander_timer = 0.0
				_dir = _dir.rotated(randf_range(-0.95, 0.95)).normalized()
			global_position += _dir * _move_speed * delta
			_apply_pull_in_radius(delta, 185.0)
			_tick_accum += delta
			if _tick_accum >= 0.3:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, true, true, false, false)

		"steam_cloud":
			_tick_accum += delta
			if _tick_accum >= 0.4:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, false, true, true, false)

		"lava_pool":
			_tick_accum += delta
			if _tick_accum >= 0.4:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, true, true, false, false)

		"mud_pool":
			_tick_accum += delta
			if _tick_accum >= 0.45:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, false, true, false, false)

		"swamp_pool":
			_apply_pull_in_radius(delta, 110.0)
			_tick_accum += delta
			if _tick_accum >= 0.38:
				_tick_accum = 0.0
				_tick_area_damage(spell.damage, false, true, false, true)

		"ice_spikes":
			_tick_accum += delta
			if _tick_accum >= 0.25:
				_tick_accum = 0.0
				_tick_ice_spikes_wall()

		"meteor":
			if not _impact_done and _elapsed >= 0.55:
				_impact_done = true
				_trigger_meteor_impact()
			elif _impact_done:
				_tick_accum += delta
				if _tick_accum >= 0.42:
					_tick_accum = 0.0
					_tick_area_damage(spell.damage * 0.28, true, false, false, false)

		"volcano":
			_tick_accum += delta
			if _tick_accum >= 0.65:
				_tick_accum = 0.0
				_spew_volcano_lava()

	queue_redraw()


func _apply_pull_in_radius(delta: float, strength: float) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
			enemy.apply_pull(global_position, strength, delta)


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
				enemy.apply_pin(0.75)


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


func _tick_sun_hits() -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
			enemy.take_damage(spell.damage)
			enemy.apply_burn(spell.burn_dps, spell.burn_duration)


func _fire_storm_cloud_bolt() -> void:
	var first: Enemy = _find_next_chain_enemy(global_position, _radius)
	if first == null:
		return
	var bolt := SpellEffect.new()
	bolt.setup_lightning(spell, global_position, first, enemies_root, fx_root)
	get_parent().add_child(bolt)


func _tick_ice_spikes_wall() -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	var half_len: float = _radius * 0.6
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var local_p: Vector2 = to_local(enemy.global_position)
		if absf(local_p.x) <= half_len + enemy.radius and absf(local_p.y) <= 26.0 + enemy.radius:
			enemy.take_damage(spell.damage)
			enemy.apply_slow(spell.slow_factor, spell.slow_duration)
			enemy.apply_pin(0.45)
			# Gently push enemies out of the wall perpendicular to the barrier
			var sign_y: float = 1.0 if local_p.y >= 0.0 else -1.0
			var world_push: Vector2 = global_transform.basis_xform(Vector2(0, sign_y)).normalized()
			enemy.apply_knockback(world_push * spell.knockback)


func _trigger_meteor_impact() -> void:
	GameState.request_screen_shake(6.2)
	if fx_root != null and is_instance_valid(fx_root):
		var b1 := SpellBurst.new()
		b1.setup_ring(global_position, spell.color, 18.0, _radius * 1.15, 0.36, true)
		fx_root.add_child(b1)
		var b2 := SpellBurst.new()
		b2.setup_ring(global_position, spell.secondary_color, 10.0, _radius * 0.85, 0.25, false)
		fx_root.add_child(b2)
		VfxTex.spawn_pixel_burst(fx_root, global_position, Color("#fff4c2"), Color("#d94e41"), 18, 85.0, 250.0, 0.44, true, false)
		VfxTex.spawn_pixel_burst(fx_root, global_position, MERGED_GOLD, MERGED_VIOLET, 14, 95.0, 270.0, 0.46, true, true)
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var d: float = global_position.distance_to(enemy.global_position)
		if d <= _radius + enemy.radius:
			enemy.take_damage(spell.damage)
			enemy.apply_burn(spell.burn_dps, spell.burn_duration)
			var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = Vector2.RIGHT
			enemy.apply_knockback(push_dir * spell.knockback)


func _spew_volcano_lava() -> void:
	var target_dir: Vector2 = Vector2(cos(randf() * TAU), sin(randf() * TAU))
	var splash_pos: Vector2 = global_position + target_dir * randf_range(55.0, _radius)
	if fx_root != null and is_instance_valid(fx_root):
		var line := SpellBurst.new()
		line.setup_line(global_position, splash_pos, spell.secondary_color, 0.22)
		fx_root.add_child(line)
		var ring := SpellBurst.new()
		ring.setup_ring(splash_pos, spell.color, 8.0, 56.0, 0.32, true)
		fx_root.add_child(ring)
		VfxTex.spawn_pixel_burst(fx_root, splash_pos, MERGED_GOLD, Color("#d94e41"), 9, 45.0, 145.0, 0.34, true, false)
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		if enemy.global_position.distance_to(splash_pos) <= 58.0 + enemy.radius:
			enemy.take_damage(spell.damage)
			enemy.apply_burn(spell.burn_dps, spell.burn_duration)


func _apply_cone_hits(half_angle: float, do_freeze: bool) -> void:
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
		if do_freeze and spell.freeze_duration > 0.0:
			enemy.apply_freeze(spell.freeze_duration)
			enemy.apply_slow(spell.slow_factor, spell.slow_duration)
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

		"fire_tornado":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.20 * fade))
			for ring_idx in range(4):
				var rr: float = _radius * (0.28 + ring_idx * 0.22)
				var start_a: float = _spin * (1.35 + ring_idx * 0.25) + ring_idx * 1.1
				var col: Color = sc if ring_idx % 2 == 0 else c
				draw_arc(Vector2.ZERO, rr, start_a, start_a + PI * 1.4, 24, Color(col.r, col.g, col.b, (0.95 - ring_idx * 0.15) * fade), 5.5, true)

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

		"mud_pool":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.44 * fade))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 40, Color(sc.r, sc.g, sc.b, 0.75 * fade), 4.0, true)

		"swamp_pool":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			draw_circle(Vector2.ZERO, _radius, Color(c.r, c.g, c.b, 0.52 * fade))
			draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 44, Color(sc.r, sc.g, sc.b, 0.82 * fade), 5.0, true)
			draw_circle(Vector2.ZERO, _radius * 0.38, Color(0.14, 0.24, 0.14, 0.58 * fade))
			for i in range(6):
				var a: float = i * (TAU / 6.0) + _elapsed * 0.4
				var bp: Vector2 = Vector2(cos(a), sin(a)) * (_radius * 0.58)
				draw_circle(bp, 7.0 + 3.0 * sin(_elapsed * 5.0 + i), Color(sc.r, sc.g, sc.b, 0.65 * fade))

		"flame_wave", "cold_breeze":
			var half_ang: float = deg_to_rad(72.0 if _mode == "cold_breeze" else 68.0)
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
			draw_polyline(outer_pts, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.92 * fade), 6.0, true)

		"ice_spikes":
			var half_len: float = _radius * 0.6
			var count: int = 5
			for i in range(count):
				var x: float = lerpf(-half_len, half_len, float(i) / float(count - 1))
				var h: float = 28.0 if i % 2 == 0 else 22.0
				var tri := PackedVector2Array([
					Vector2(x - 14.0, 12.0),
					Vector2(x, -h),
					Vector2(x + 14.0, 12.0),
				])
				draw_colored_polygon(tri, Color(spell.color.r, spell.color.g, spell.color.b, 0.92 * fade))
				var outline := tri.duplicate()
				outline.append(tri[0])
				draw_polyline(outline, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.95 * fade), 2.5, true)

		"meteor":
			if not _impact_done:
				var t: float = clampf(_elapsed / 0.55, 0.0, 1.0)
				draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 36, Color(spell.color.r, spell.color.g, spell.color.b, 0.75), 3.0, true)
				draw_circle(Vector2.ZERO, _radius * t, Color(spell.color.r, spell.color.g, spell.color.b, 0.16))
				var rock_pos: Vector2 = Vector2(0, -260.0 * (1.0 - t))
				draw_circle(rock_pos, 26.0, spell.color)
				draw_circle(rock_pos + Vector2(-4, -4), 13.0, spell.secondary_color)
			else:
				# Burning crater
				draw_circle(Vector2.ZERO, _radius * 0.78, Color(0.24, 0.12, 0.08, 0.55 * fade))
				draw_circle(Vector2.ZERO, _radius * 0.56, Color(spell.color.r, spell.color.g, spell.color.b, 0.35 * fade))
				draw_arc(Vector2.ZERO, _radius * 0.78, 0.0, TAU, 36, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.8 * fade), 4.0, true)

		"volcano":
			var outer := PackedVector2Array([
				Vector2(-32, 24), Vector2(-18, -22), Vector2(18, -22), Vector2(32, 24)
			])
			draw_colored_polygon(outer, Color(0.32, 0.22, 0.18, 0.95 * fade))
			var outline := outer.duplicate()
			outline.append(outer[0])
			draw_polyline(outline, Color(0.62, 0.44, 0.34, 0.9 * fade), 3.0, true)
			draw_circle(Vector2(0, -20), 14.0, Color(spell.color.r, spell.color.g, spell.color.b, 0.95 * fade))
			draw_circle(Vector2(0, -20), 7.5, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.95 * fade))

		"storm_cloud":
			draw_circle(Vector2(-18, 0), 22.0, Color(0.32, 0.40, 0.62, 0.92))
			draw_circle(Vector2(18, 2), 20.0, Color(0.36, 0.44, 0.68, 0.92))
			draw_circle(Vector2(0, -8), 26.0, Color(0.46, 0.58, 0.86, 0.95))
			draw_arc(Vector2(0, -4), 28.0, 0.0, TAU, 24, Color(spell.secondary_color.r, spell.secondary_color.g, spell.secondary_color.b, 0.45), 2.5, true)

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

		"sun_orbit":
			var c: Color = spell.color
			var sc: Color = spell.secondary_color
			var pulse: float = 0.92 + 0.08 * sin(_elapsed * 9.0)
			draw_circle(Vector2.ZERO, _radius * pulse, Color(sc.r, sc.g, sc.b, 0.16))
			draw_arc(Vector2.ZERO, _radius * pulse, 0.0, TAU, 48, Color(c.r, c.g, c.b, 0.52), 3.0, true)
			var sun_pos: Vector2 = Vector2(cos(_orbit_angle), sin(_orbit_angle)) * (_radius * 0.72)
			draw_circle(sun_pos, 24.0, Color(sc.r, sc.g, sc.b, 0.85))
			draw_circle(sun_pos, 17.0, c)
			draw_circle(sun_pos, 9.0, Color(1.0, 0.98, 0.85))
