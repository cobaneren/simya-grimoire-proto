extends Node2D
class_name SpellEffect

## Native 1:1 virtual-pixel visual & combat effect handler for all Level 2 & Level 3
## synthesized spells inside the 480x270 WorldViewport.
## - Spatial radii & speeds scaled by PixelPipeline.vpx() (0.375x) for identical gameplay coverage.
## - All visuals rendered with crisp pixel-stepped clusters, dithered ground pools,
##   faceted pixel crystal spires, jagged pixel lightning arcs, and violet/gold merged accents
##   (zero smooth anti-aliased vector circles or blurry white Sprite2D blobs).

const MERGED_VIOLET := PixelPipeline.ELEM_MERGED_VIOLET
const MERGED_GOLD := PixelPipeline.ELEM_MERGED_GOLD

var spell: SpellData
var player: Player = null
var enemies_root: Node2D = null
var fx_root: Node2D = null

var _mode: String = ""
var _elapsed: float = 0.0
var _duration: float = 1.0
var _tick_accum: float = 0.0
var _radius: float = 30.0
var _dir: Vector2 = Vector2.RIGHT
var _move_speed: float = 0.0
var _spin: float = 0.0
var _orbit_angle: float = 0.0
var _lightning_points: PackedVector2Array = PackedVector2Array()
var _hit_once_ids: Dictionary = {}
var _slot_index: int = -1
var _impact_done: bool = false
var _wander_timer: float = 0.0
var _light: PointLight2D = null


func _attach_light(col: Color, energy: float, diameter: int) -> void:
	_light = PointLight2D.new()
	_light.texture = PixelPipeline.get_light_tex(diameter)
	_light.color = col
	_light.energy = energy
	_light.height = 18.0
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)


func setup_area(data: SpellData, pos: Vector2, move_dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	global_position = PixelPipeline.snap_pos(pos)
	_dir = move_dir.normalized() if move_dir.length_squared() > 0.001 else Vector2.RIGHT
	_move_speed = PixelPipeline.vpx(data.projectile_speed)
	_radius = PixelPipeline.vpx(data.area_radius) if data.area_radius > 0.0 else 30.0
	_duration = data.area_duration if data.area_duration > 0.0 else 3.0
	enemies_root = enemies
	fx_root = fx
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if _mode == "ice_spikes":
		_attach_light(Color("#6ef2ff"), 0.78, 96)
		VfxTex.spawn_pixel_burst(fx_root, global_position, MERGED_GOLD, MERGED_VIOLET, 10, 22.0, 64.0, 0.34, true, true)
	elif _mode in ["lava_pool", "meteor", "volcano", "fire_tornado"]:
		_attach_light(data.color.lerp(Color("#ffd166"), 0.38), 1.05, 132)
		if _mode == "fire_tornado":
			material = PixelPipeline.additive_mat()
	elif _mode in ["cyclone", "steam_cloud"]:
		_attach_light(Color("#6be8ff"), 0.62, 96)
	elif _mode in ["mud_pool", "swamp_pool"]:
		_attach_light(Color("#a88b52"), 0.42, 88)
	queue_redraw()


func setup_cone(data: SpellData, origin: Vector2, dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	global_position = PixelPipeline.snap_pos(origin)
	_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	_radius = PixelPipeline.vpx(data.area_radius) if data.area_radius > 0.0 else 78.0
	_duration = data.area_duration if data.area_duration > 0.0 else 0.38
	enemies_root = enemies
	fx_root = fx
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = PixelPipeline.additive_mat()

	var lcol: Color = Color("#74f0ff") if _mode == "cold_breeze" else Color("#ff9838")
	_attach_light(lcol, 1.15, 140)
	VfxTex.spawn_pixel_burst(fx_root, global_position + _dir * 16.0, MERGED_GOLD, MERGED_VIOLET, 10, 30.0, 82.0, 0.30, true, false, PixelParticleSystem.Shape.CROSS)
	var half_ang: float = deg_to_rad(72.0 if _mode == "cold_breeze" else 68.0)
	_apply_cone_hits(half_ang, _mode == "cold_breeze")
	queue_redraw()


func setup_lightning(data: SpellData, origin: Vector2, first_target: Enemy, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = "lightning_chain"
	global_position = PixelPipeline.snap_pos(origin)
	_duration = data.area_duration if data.area_duration > 0.0 else 0.24
	enemies_root = enemies
	fx_root = fx
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = PixelPipeline.additive_mat()
	_attach_light(Color("#9ef7ff"), 1.25, 136)
	_build_lightning_chain(first_target, maxi(1, data.bounces))
	queue_redraw()


func setup_orbit(data: SpellData, p: Player, slot_idx: int, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	_mode = data.behavior_type
	player = p
	_slot_index = slot_idx
	_radius = PixelPipeline.vpx(data.area_radius) if data.area_radius > 0.0 else 36.0
	_duration = 0.0
	enemies_root = enemies
	fx_root = fx
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if _mode == "sun_orbit":
		material = PixelPipeline.additive_mat()
		_attach_light(Color("#ffbe42"), 1.10, 140)
	elif _mode == "storm_cloud":
		_attach_light(Color("#78e4ff"), 0.72, 104)
	elif _mode == "sandstorm_orbit":
		_attach_light(Color("#e9c46a"), 0.55, 96)
	if player != null:
		global_position = player.global_position + (Vector2(0, -24) if _mode == "storm_cloud" else Vector2.ZERO)
	queue_redraw()


func get_slot_index() -> int:
	return _slot_index


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_spin += delta * 6.5

	if _mode == "sandstorm_orbit" or _mode == "sun_orbit":
		if player == null or not is_instance_valid(player):
			queue_free()
			return
		global_position = PixelPipeline.snap_pos(player.global_position + Vector2(0, -6))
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
		var target_pos: Vector2 = player.global_position + Vector2(cos(_elapsed * 1.1) * 16.0, -24.0 + sin(_elapsed * 1.7) * 4.0)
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
			_apply_pull_in_radius(delta, PixelPipeline.vpx(145.0))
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
			_apply_pull_in_radius(delta, PixelPipeline.vpx(185.0))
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
			_apply_pull_in_radius(delta, PixelPipeline.vpx(110.0))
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
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
				enemy.apply_pull(global_position, strength, delta)


func _tick_area_damage(dmg: float, do_burn: bool, do_slow: bool, do_confuse: bool, do_pin: bool) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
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
	var band_min: float = _radius - 11.0
	var band_max: float = _radius + 11.0
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			var d: float = global_position.distance_to(enemy.global_position)
			if d >= band_min - enemy.radius and d <= band_max + enemy.radius:
				enemy.take_damage(spell.damage)
				var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
				if push_dir.length_squared() < 0.01:
					push_dir = Vector2.RIGHT
				enemy.apply_knockback(push_dir * PixelPipeline.vpx(spell.knockback))
				enemy.apply_slow(spell.slow_factor, spell.slow_duration)


func _tick_sun_hits() -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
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
	var perp := Vector2(-_dir.y, _dir.x)
	var half_len: float = _radius * 0.65
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			var rel: Vector2 = enemy.global_position - global_position
			var along: float = rel.dot(perp)
			var across: float = rel.dot(_dir)
			if absf(along) <= half_len + enemy.radius and absf(across) <= 10.0 + enemy.radius:
				enemy.take_damage(spell.damage)
				enemy.apply_slow(spell.slow_factor, spell.slow_duration)
				enemy.apply_pin(0.45)
				var push_sign: float = 1.0 if across >= 0.0 else -1.0
				enemy.apply_knockback(_dir * push_sign * PixelPipeline.vpx(spell.knockback))


func _trigger_meteor_impact() -> void:
	GameState.request_screen_shake(2.8)
	if fx_root != null and is_instance_valid(fx_root):
		var b1 := SpellBurst.new()
		b1.setup_ring(global_position, spell.color, 6.0, _radius * 1.15, 0.36, true)
		fx_root.add_child(b1)
		var b2 := SpellBurst.new()
		b2.setup_ring(global_position, spell.secondary_color, 4.0, _radius * 0.80, 0.25, false)
		fx_root.add_child(b2)
		VfxTex.spawn_pixel_burst(fx_root, global_position, Color("#fff4c2"), PixelPipeline.ELEM_FIRE, 18, 30.0, 92.0, 0.44, true, false)
		VfxTex.spawn_pixel_burst(fx_root, global_position, MERGED_GOLD, MERGED_VIOLET, 14, 34.0, 98.0, 0.46, true, true)
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			if global_position.distance_to(enemy.global_position) <= _radius + enemy.radius:
				enemy.take_damage(spell.damage)
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)
				var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
				if push_dir.length_squared() < 0.01:
					push_dir = Vector2.RIGHT
				enemy.apply_knockback(push_dir * PixelPipeline.vpx(spell.knockback))


func _spew_volcano_lava() -> void:
	var target_dir := Vector2(cos(randf() * TAU), sin(randf() * TAU))
	var splash_pos: Vector2 = global_position + target_dir * randf_range(18.0, _radius)
	if fx_root != null and is_instance_valid(fx_root):
		var line := SpellBurst.new()
		line.setup_line(global_position + Vector2(0, -8), splash_pos, spell.secondary_color, 0.22)
		fx_root.add_child(line)
		var ring := SpellBurst.new()
		ring.setup_ring(splash_pos, spell.color, 3.0, 21.0, 0.30, true)
		fx_root.add_child(ring)
		VfxTex.spawn_pixel_burst(fx_root, splash_pos, MERGED_GOLD, PixelPipeline.ELEM_FIRE, 9, 18.0, 56.0, 0.34, true, false)
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	var splash_r: float = PixelPipeline.vpx(58.0)
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			if enemy.global_position.distance_to(splash_pos) <= splash_r + enemy.radius:
				enemy.take_damage(spell.damage)
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)


func _apply_cone_hits(half_angle: float, do_freeze: bool) -> void:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			var enemy: Enemy = node as Enemy
			var to_enemy: Vector2 = enemy.global_position - global_position
			var dist: float = to_enemy.length()
			if dist > _radius + enemy.radius:
				continue
			if dist > 2.0 and absf(_dir.angle_to(to_enemy.normalized())) > half_angle:
				continue
			enemy.take_damage(spell.damage)
			if do_freeze and spell.freeze_duration > 0.0:
				enemy.apply_freeze(spell.freeze_duration)
				enemy.apply_slow(spell.slow_factor, spell.slow_duration)
			if spell.burn_duration > 0.0:
				enemy.apply_burn(spell.burn_dps, spell.burn_duration)
			if spell.knockback > 0.0 and dist > 1.0:
				enemy.apply_knockback(to_enemy.normalized() * PixelPipeline.vpx(spell.knockback))


func _build_lightning_chain(first_target: Enemy, max_jumps: int) -> void:
	_lightning_points.clear()
	_hit_once_ids.clear()
	_lightning_points.append(Vector2.ZERO)

	var current_target: Enemy = first_target
	var last_world: Vector2 = global_position
	var jump_range: float = _radius if _radius > 0.0 else PixelPipeline.vpx(260.0)
	if spell.area_radius > 0.0:
		jump_range = PixelPipeline.vpx(spell.area_radius)

	for _i in range(max_jumps):
		if current_target == null or not is_instance_valid(current_target) or current_target.is_dead():
			break
		_hit_once_ids[current_target.get_instance_id()] = true
		var target_world: Vector2 = current_target.global_position

		var seg_vec: Vector2 = target_world - last_world
		var perp := Vector2(-seg_vec.y, seg_vec.x).normalized()
		var p1: Vector2 = (last_world + seg_vec * 0.35 + perp * randf_range(-6.0, 6.0)).round()
		var p2: Vector2 = (last_world + seg_vec * 0.70 + perp * randf_range(-6.0, 6.0)).round()
		_lightning_points.append(p1 - global_position)
		_lightning_points.append(p2 - global_position)
		_lightning_points.append((target_world - global_position).round())

		current_target.take_damage(spell.damage)
		current_target.apply_slow(spell.slow_factor, spell.slow_duration)
		if fx_root != null and is_instance_valid(fx_root):
			var burst := SpellBurst.new()
			burst.setup_ring(target_world, spell.color, 2.0, 12.0, 0.20, true)
			fx_root.add_child(burst)

		last_world = target_world
		current_target = _find_next_chain_enemy(last_world, jump_range)


func _find_next_chain_enemy(from_pos: Vector2, max_dist: float) -> Enemy:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return null
	var best: Enemy = null
	var best_d: float = max_dist
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node):
			var enemy: Enemy = node as Enemy
			if enemy.is_dead() or _hit_once_ids.has(enemy.get_instance_id()):
				continue
			var d: float = from_pos.distance_to(enemy.global_position)
			if d < best_d:
				best_d = d
				best = enemy
	return best


# ==============================================================================
# PIXEL-CRAFTED EFFECT DRAWING (Native 1:1 Virtual Pixels, Zero Vector Blur)
# ==============================================================================

func _draw_pixel_ellipse_pool(rx: int, ry: int, fill_c: Color, rim_c: Color, core_c: Color, alpha: float) -> void:
	for y in range(-ry, ry + 1):
		var ny: float = float(y) / maxf(1.0, float(ry))
		for x in range(-rx, rx + 1):
			var nx: float = float(x) / maxf(1.0, float(rx))
			var d2: float = nx * nx + ny * ny
			if d2 > 1.0:
				continue
			if d2 >= 0.80:
				if (1.0 - d2) * 5.0 > PixelPipeline.bayer2(x, y) * 0.7:
					draw_rect(Rect2(x, y, 1, 1), Color(rim_c.r, rim_c.g, rim_c.b, alpha * 0.9), true)
			elif d2 <= 0.28:
				draw_rect(Rect2(x, y, 1, 1), Color(core_c.r, core_c.g, core_c.b, alpha * 0.85), true)
			else:
				draw_rect(Rect2(x, y, 1, 1), Color(fill_c.r, fill_c.g, fill_c.b, alpha * 0.75), true)


func _draw_pixel_arc(r: float, a0: float, a1: float, col: Color, squash_y: float = 0.78) -> void:
	var steps: int = maxi(8, int(absf(a1 - a0) * r * 0.9))
	for i in range(steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		var px: float = roundf(cos(a) * r)
		var py: float = roundf(sin(a) * r * squash_y)
		draw_rect(Rect2(px, py, 1.0, 1.0), col, true)


func _draw_pixel_line(p0: Vector2, p1: Vector2, col: Color, thick: bool = false) -> void:
	var dist: float = p0.distance_to(p1)
	var steps: int = maxi(1, int(ceil(dist)))
	for i in range(steps + 1):
		var p: Vector2 = p0.lerp(p1, float(i) / float(steps)).round()
		draw_rect(Rect2(p.x, p.y, 2.0 if thick else 1.0, 2.0 if thick else 1.0), col, true)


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

	var r_int: int = maxi(6, int(round(_radius)))

	match _mode:
		"cyclone":
			for ring_idx in range(3):
				var rr: float = _radius * (0.32 + float(ring_idx) * 0.30)
				var a0: float = _spin * (1.1 + float(ring_idx) * 0.3) + float(ring_idx) * 1.4
				var c: Color = Color("#bffcff") if ring_idx == 0 else (MERGED_GOLD if ring_idx == 2 else Color("#52d9c5"))
				c.a = (0.92 - float(ring_idx) * 0.16) * fade
				_draw_pixel_arc(rr, a0, a0 + PI * 1.35, c, 0.76)

		"fire_tornado":
			for ring_idx in range(4):
				var rr: float = _radius * (0.25 + float(ring_idx) * 0.24)
				var a0: float = _spin * (1.4 + float(ring_idx) * 0.25) + float(ring_idx) * 1.1
				var c: Color = Color("#fff2b2") if ring_idx == 0 else (MERGED_VIOLET if ring_idx == 3 else Color("#ff7b29"))
				c.a = (0.95 - float(ring_idx) * 0.14) * fade
				_draw_pixel_arc(rr, a0, a0 + PI * 1.45, c, 0.76)

		"steam_cloud":
			_draw_pixel_ellipse_pool(r_int, int(r_int * 0.76), Color("#8fa3ba"), Color("#dce8f5"), Color("#f0f6ff"), 0.44 * fade)
			for i in range(5):
				var a: float = _spin * 0.22 + float(i) * (TAU / 5.0)
				var pp: Vector2 = (Vector2(cos(a), sin(a) * 0.75) * (_radius * 0.45)).round()
				draw_rect(Rect2(pp.x - 2, pp.y - 1, 5, 3), Color(0.95, 0.98, 1.0, 0.42 * fade), true)

		"lava_pool":
			_draw_pixel_ellipse_pool(r_int, int(r_int * 0.74), Color("#b8321e"), Color("#4a1814"), Color("#ffb838"), 0.82 * fade)
			for i in range(4):
				var a: float = float(i) * 1.57 + _elapsed * 0.6
				var bp: Vector2 = (Vector2(cos(a), sin(a) * 0.7) * (_radius * 0.45)).round()
				var pop: bool = (int(_elapsed * 5.0 + float(i)) % 2 == 0)
				draw_rect(Rect2(bp.x - 1, bp.y - 1, 3 if pop else 2, 2), Color(1.0, 0.90, 0.45, 0.9 * fade), true)

		"mud_pool":
			_draw_pixel_ellipse_pool(r_int, int(r_int * 0.74), Color("#593f28"), Color("#362518"), Color("#785739"), 0.78 * fade)

		"swamp_pool":
			_draw_pixel_ellipse_pool(r_int, int(r_int * 0.74), Color("#365934"), Color("#1f3622"), Color("#639c4c"), 0.82 * fade)
			for i in range(5):
				var a: float = float(i) * (TAU / 5.0) + _elapsed * 0.4
				var bp: Vector2 = (Vector2(cos(a), sin(a) * 0.72) * (_radius * 0.55)).round()
				draw_rect(Rect2(bp.x - 1, bp.y - 1, 2, 2), Color(0.72, 0.95, 0.48, 0.8 * fade), true)

		"flame_wave", "cold_breeze":
			var half_ang: float = deg_to_rad(72.0 if _mode == "cold_breeze" else 68.0)
			var base_ang: float = _dir.angle()
			var progress: float = clampf(_elapsed / maxf(0.05, _duration), 0.0, 1.0)
			var reach: float = _radius * (0.42 + 0.58 * progress)
			var c_hi: Color = Color("#e8fdff") if _mode == "cold_breeze" else Color("#fff2b2")
			var c_mid: Color = Color("#5ce1ff") if _mode == "cold_breeze" else Color("#ff7b29")
			_draw_pixel_arc(reach, base_ang - half_ang, base_ang + half_ang, Color(c_hi.r, c_hi.g, c_hi.b, 0.95 * fade), 1.0)
			_draw_pixel_arc(reach - 2.0, base_ang - half_ang * 0.92, base_ang + half_ang * 0.92, Color(c_mid.r, c_mid.g, c_mid.b, 0.85 * fade), 1.0)
			_draw_pixel_arc(reach * 0.68, base_ang - half_ang * 0.75, base_ang + half_ang * 0.75, Color(MERGED_VIOLET.r, MERGED_VIOLET.g, MERGED_VIOLET.b, 0.75 * fade), 1.0)

		"ice_spikes":
			var perp := Vector2(-_dir.y, _dir.x)
			var half_len: float = _radius * 0.6
			for i in range(5):
				var sp: Vector2 = (perp * lerpf(-half_len, half_len, float(i) / 4.0)).round()
				var h: int = 11 if (i % 2 == 0) else 8
				# Handcrafted 3/4 faceted pixel crystal spire
				draw_rect(Rect2(sp.x - 4, sp.y - 1, 8, 3), Color(0.16, 0.36, 0.58, 0.9 * fade), true)
				for row in range(h):
					var w: int = maxi(1, 4 - (row * 3) / h)
					draw_rect(Rect2(sp.x - w, sp.y - row, w, 1), Color(0.84, 0.98, 1.0, 0.95 * fade), true)
					draw_rect(Rect2(sp.x, sp.y - row, w, 1), Color(0.35, 0.78, 0.95, 0.95 * fade), true)
				draw_rect(Rect2(sp.x, sp.y - h - 1, 1, 1), Color(1, 1, 1, fade), true)

		"meteor":
			if not _impact_done:
				var t: float = clampf(_elapsed / 0.55, 0.0, 1.0)
				_draw_pixel_arc(_radius, 0.0, TAU, Color(1.0, 0.42, 0.20, 0.8), 0.76)
				_draw_pixel_arc(_radius * t, 0.0, TAU, MERGED_GOLD, 0.76)
				var ry: float = roundf(-96.0 * (1.0 - t))
				var rx: float = roundf(24.0 * (1.0 - t))
				draw_rect(Rect2(rx - 5, ry - 5, 10, 10), Color("#4a2c20"), true)
				draw_rect(Rect2(rx - 4, ry - 4, 8, 8), Color("#d94826"), true)
				draw_rect(Rect2(rx - 2, ry - 2, 4, 4), Color("#fff2b2"), true)
			else:
				_draw_pixel_ellipse_pool(int(r_int * 0.78), int(r_int * 0.58), Color("#3b1d16"), Color("#1a1112"), Color("#ff8a2b"), 0.85 * fade)

		"volcano":
			# Handcrafted 3/4 pixel basalt volcano cone + bubbling magma caldera
			for row in range(10):
				var hw: int = 12 - (row * 5) / 10
				var y: int = 7 - row
				draw_rect(Rect2(-hw - 1, y, hw * 2 + 2, 1), PixelPipeline.INK_DARK, true)
				draw_rect(Rect2(-hw, y, hw, 1), Color("#594740"), true)
				draw_rect(Rect2(0, y, hw, 1), Color("#382b28"), true)
			draw_rect(Rect2(-5, -4, 10, 3), Color("#d9381e"), true)
			draw_rect(Rect2(-3, -4, 6, 2), Color("#ffd25e"), true)

		"storm_cloud":
			# Layered dark slate/indigo pixel nimbus cloud
			draw_rect(Rect2(-11, -3, 22, 6), PixelPipeline.INK_DARK, true)
			draw_rect(Rect2(-10, -2, 20, 4), Color("#3d4b69"), true)
			draw_rect(Rect2(-7, -6, 14, 5), Color("#5a6e96"), true)
			draw_rect(Rect2(-5, -7, 9, 3), Color("#8da6d6"), true)
			if int(_elapsed * 7.0) % 3 == 0:
				draw_rect(Rect2(-2, 0, 4, 2), Color("#ffe869"), true)

		"lightning_chain":
			if _lightning_points.size() >= 2:
				for i in range(_lightning_points.size() - 1):
					_draw_pixel_line(_lightning_points[i], _lightning_points[i + 1], Color(MERGED_VIOLET.r, MERGED_VIOLET.g, MERGED_VIOLET.b, 0.7 * fade), true)
					_draw_pixel_line(_lightning_points[i], _lightning_points[i + 1], Color(1.0, 0.98, 0.78, 0.98 * fade), false)

		"sandstorm_orbit":
			_draw_pixel_arc(_radius, _orbit_angle, _orbit_angle + PI * 0.85, Color(0.92, 0.78, 0.44, 0.85), 0.86)
			_draw_pixel_arc(_radius, _orbit_angle + PI, _orbit_angle + PI * 1.85, Color(0.92, 0.78, 0.44, 0.85), 0.86)
			for i in range(4):
				var a: float = _orbit_angle + float(i) * (TAU / 4.0)
				var bp: Vector2 = (Vector2(cos(a), sin(a) * 0.86) * _radius).round()
				draw_rect(Rect2(bp.x - 2, bp.y - 2, 5, 5), PixelPipeline.INK_DARK, true)
				draw_rect(Rect2(bp.x - 1, bp.y - 1, 3, 3), Color("#f0cf7a"), true)
				draw_rect(Rect2(bp.x, bp.y, 1, 1), MERGED_VIOLET, true)

		"sun_orbit":
			var pulse: float = 0.94 + 0.06 * sin(_elapsed * 9.0)
			_draw_pixel_arc(_radius * pulse, 0.0, TAU, Color(1.0, 0.76, 0.28, 0.55), 0.86)
			var sp: Vector2 = (Vector2(cos(_orbit_angle), sin(_orbit_angle) * 0.86) * (_radius * 0.74)).round()
			draw_rect(Rect2(sp.x - 5, sp.y - 5, 10, 10), Color("#f27924"), true)
			draw_rect(Rect2(sp.x - 4, sp.y - 4, 8, 8), Color("#ffd24d"), true)
			draw_rect(Rect2(sp.x - 2, sp.y - 2, 4, 4), Color("#fffbe0"), true)
			for ray in [Vector2(0, -7), Vector2(0, 6), Vector2(-7, 0), Vector2(6, 0)]:
				draw_rect(Rect2(sp.x + ray.x, sp.y + ray.y, 1, 1), MERGED_VIOLET, true)
