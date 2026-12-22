extends Node2D
class_name SpellProjectile

## Native 1:1 virtual-pixel projectile renderer & combat handler.
## - Spatial speeds/radii scaled via PixelPipeline.vpx() so screen pacing matches 100%.
## - Restrained normal-aware PointLight2D illuminates ground tiles, props & enemies
##   without blurry white Sprite2D blobs.
## - Handcrafted pixel cluster projectiles + zero-allocation pooled pixel trails.

const INK := PixelPipeline.INK_DARK
const MERGED_VIOLET := PixelPipeline.ELEM_MERGED_VIOLET
const MERGED_GOLD := PixelPipeline.ELEM_MERGED_GOLD

var spell: SpellData
var direction: Vector2 = Vector2.RIGHT
var speed: float = 135.0
var radius: float = 4.0
var lifetime: float = 2.0
var bounces_left: int = 0
var pierce_left: int = 0
var enemies_root: Node2D = null
var fx_root: Node2D = null

var _hit_ids: Dictionary = {}
var _elapsed: float = 0.0
var _trail_timer: float = 0.0
var _light: PointLight2D = null
var _base_energy: float = 0.75


func setup(data: SpellData, origin: Vector2, dir: Vector2, enemies: Node2D, fx: Node2D) -> void:
	spell = data
	global_position = origin
	direction = dir.normalized()
	speed = PixelPipeline.vpx(data.projectile_speed)
	radius = maxf(3.0, PixelPipeline.vpx(data.projectile_radius))
	lifetime = data.projectile_lifetime
	bounces_left = data.bounces
	pierce_left = data.pierce
	enemies_root = enemies
	fx_root = fx
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var light_col: Color = _get_element_light_color()
	_light = PointLight2D.new()
	var is_big: bool = (data.behavior_type == "fireball" or data.shape == "boulder")
	_light.texture = PixelPipeline.get_light_tex(96 if is_big else 64)
	_light.color = light_col
	_base_energy = 1.05 if data.behavior_type == "fireball" else (0.52 if data.shape in ["square", "boulder"] else 0.78)
	_light.energy = _base_energy
	_light.height = 14.0
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


func _get_element_light_color() -> Color:
	if spell == null:
		return Color.WHITE
	match spell.shape:
		"drop", "chevron", "crystal":
			return PixelPipeline.ELEM_WATER_HI
		"square", "boulder":
			return PixelPipeline.ELEM_EARTH_HI
		"fireball":
			return Color("#ff9838")
		_:
			return Color("#ffb24a")


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		if spell != null and spell.behavior_type == "fireball":
			_explode_aoe()
		queue_free()
		return

	global_position += direction * speed * delta

	_trail_timer += delta
	if _trail_timer >= 0.030:
		_trail_timer = 0.0
		_spawn_trail_pixel()

	if _light != null and (spell.shape == "circle" or spell.shape == "fireball"):
		_light.energy = _base_energy * (0.90 + 0.14 * sin(_elapsed * 32.0))

	_check_collisions()
	queue_redraw()


func _spawn_trail_pixel() -> void:
	var pool: PixelParticleSystem = PixelParticleSystem.instance
	if pool == null or spell == null:
		return
	var col_a := Color("#fff4c2")
	var col_b := PixelPipeline.ELEM_FIRE
	var use_add := true
	var sh: int = PixelParticleSystem.Shape.DOT

	match spell.shape:
		"drop":
			col_a = Color("#dffbff")
			col_b = PixelPipeline.ELEM_WATER
			sh = PixelParticleSystem.Shape.STREAK
		"chevron":
			col_a = Color("#e0fff5")
			col_b = PixelPipeline.ELEM_WIND
			sh = PixelParticleSystem.Shape.STREAK
		"crystal":
			col_a = Color("#ffffff")
			col_b = PixelPipeline.ELEM_WATER_HI
			sh = PixelParticleSystem.Shape.CROSS
		"square", "boulder":
			col_a = PixelPipeline.ELEM_EARTH_HI
			col_b = Color("#6e4d29")
			use_add = false
			sh = PixelParticleSystem.Shape.SHARD
		"fireball":
			col_a = Color("#fff2b2")
			col_b = PixelPipeline.ELEM_FIRE
			sh = PixelParticleSystem.Shape.SQUARE
		_:
			col_a = PixelPipeline.ELEM_FIRE_HI
			col_b = PixelPipeline.ELEM_FIRE
			sh = PixelParticleSystem.Shape.DOT

	if spell.level >= 2 and randf() < 0.36:
		col_a = MERGED_GOLD
		col_b = MERGED_VIOLET
		use_add = true

	var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	pool.emit_particle(
		global_position - direction * 3.0 + jitter,
		-direction * randf_range(8.0, 22.0) + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
		col_a,
		col_b,
		0.22,
		sh,
		use_add
	)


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
		var freeze_r: float = PixelPipeline.vpx(spell.area_radius) if spell.area_radius > 0.0 else 22.0
		_spawn_ring_fx(enemy.global_position, Color("#7ef4ff"), radius, freeze_r, 0.26, spell.level >= 2)
		if spell.area_radius > 0.0 and enemies_root != null:
			for node in enemies_root.get_children():
				if node is Enemy and is_instance_valid(node) and node != enemy:
					var other: Enemy = node as Enemy
					if not other.is_dead() and other.global_position.distance_to(enemy.global_position) <= freeze_r:
						other.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.knockback > 0.0:
		enemy.apply_knockback(direction * PixelPipeline.vpx(spell.knockback))
		if spell.knockback >= 220.0:
			GameState.request_screen_shake(1.6)

	_spawn_elemental_impact_vfx(global_position)

	if bounces_left > 0:
		var next_target: Enemy = _find_next_bounce_target(enemy.global_position)
		if next_target != null:
			bounces_left -= 1
			_spawn_line_fx(enemy.global_position, next_target.global_position, Color("#6be8ff"), 0.16)
			direction = (next_target.global_position - global_position).normalized()
			_elapsed = maxf(0.0, _elapsed - 0.35)
			return
		queue_free()
		return

	if pierce_left > 0:
		pierce_left -= 1
		return

	queue_free()


func _spawn_elemental_impact_vfx(pos: Vector2) -> void:
	var is_merged: bool = (spell.level >= 2)
	_spawn_ring_fx(pos, spell.color, radius * 0.8, radius * 3.0, 0.22, is_merged)

	match spell.shape:
		"drop", "chevron", "crystal":
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#e0ffff"), PixelPipeline.ELEM_WIND_HI, 8, 22.0, 66.0, 0.26, true, false, PixelParticleSystem.Shape.STREAK)
		"square", "boulder":
			VfxTex.spawn_pixel_burst(fx_root, pos, PixelPipeline.ELEM_EARTH_HI, Color("#8c6230"), 10, 18.0, 62.0, 0.32, false, true)
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#bfa57e"), Color("#4d4238"), 6, 10.0, 32.0, 0.36, false, false, PixelParticleSystem.Shape.PUFF)
		_:
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#fff4c2"), PixelPipeline.ELEM_FIRE, 9, 24.0, 64.0, 0.28, true, false)

	if is_merged:
		VfxTex.spawn_pixel_burst(fx_root, pos, MERGED_GOLD, MERGED_VIOLET, 10, 28.0, 78.0, 0.34, true, false, PixelParticleSystem.Shape.CROSS)


func _explode_aoe() -> void:
	var blast_r: float = PixelPipeline.vpx(spell.area_radius) if spell.area_radius > 0.0 else 36.0
	_spawn_ring_fx(global_position, Color("#ff7b29"), 5.0, blast_r, 0.32, true)
	_spawn_ring_fx(global_position, Color("#fff4c2"), 3.0, blast_r * 0.65, 0.22, false)
	VfxTex.spawn_pixel_burst(fx_root, global_position, Color("#fff4c2"), PixelPipeline.ELEM_FIRE, 16, 28.0, 88.0, 0.38, true, false)
	VfxTex.spawn_pixel_burst(fx_root, global_position, MERGED_GOLD, MERGED_VIOLET, 12, 34.0, 96.0, 0.40, true, false, PixelParticleSystem.Shape.CROSS)
	GameState.request_screen_shake(2.2)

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
			enemy.apply_knockback(push_dir * PixelPipeline.vpx(spell.knockback))


func _find_next_bounce_target(from_pos: Vector2) -> Enemy:
	if enemies_root == null or not is_instance_valid(enemies_root):
		return null
	var best: Enemy = null
	var best_dist: float = PixelPipeline.vpx(340.0)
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


func _spawn_ring_fx(pos: Vector2, color: Color, r0: float, r1: float, dur: float, dual_merged: bool = false) -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return
	var burst := SpellBurst.new()
	burst.setup_ring(pos, color, r0, r1, dur, dual_merged)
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
	# Snap projectile pixel clusters to native virtual grid without subpixel rotation blur
	var sd: Vector2 = PixelPipeline.snap_pos(global_position) - global_position
	var fwd: Vector2 = direction
	var back: Vector2 = (-fwd * 3.0).round()
	var tip: Vector2 = (fwd * 2.0).round()

	match spell.shape:
		"drop":
			# Handcrafted cyan-blue water bolt cluster
			draw_rect(Rect2(sd.x + back.x - 1.0, sd.y + back.y - 1.0, 2.0, 2.0), Color("#1f6a9c"), true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 4.0, 4.0), Color("#3898d4"), true)
			draw_rect(Rect2(sd.x - 1.0, sd.y - 1.0, 3.0, 2.0), Color("#7ee8ff"), true)
			draw_rect(Rect2(sd.x + tip.x, sd.y + tip.y, 1.0, 1.0), Color("#ffffff"), true)

		"chevron":
			# Layered teal/mint wind crescent arc
			var perp := Vector2(-fwd.y, fwd.x)
			for k in range(-3, 4):
				var p: Vector2 = (fwd * (2.0 - absf(float(k)) * 0.6) + perp * float(k)).round() + sd
				var col: Color = Color("#e8fff8") if absi(k) <= 1 else Color("#4ad4b8")
				draw_rect(Rect2(p.x, p.y, 1.0, 1.0), col, true)
				if absi(k) <= 2:
					var p2: Vector2 = (p - fwd.round())
					draw_rect(Rect2(p2.x, p2.y, 1.0, 1.0), Color("#268f7d"), true)

		"crystal":
			# Faceted ice lance + merged violet/gold glint
			draw_rect(Rect2(sd.x + back.x - 1.0, sd.y + back.y - 1.0, 3.0, 2.0), MERGED_VIOLET, true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 5.0, 4.0), Color("#58ccf0"), true)
			draw_rect(Rect2(sd.x - 1.0, sd.y - 1.0, 3.0, 2.0), Color("#d9fcff"), true)
			draw_rect(Rect2(sd.x + tip.x, sd.y + tip.y, 2.0, 1.0), Color.WHITE, true)

		"square":
			# Jagged amber-ochre stone shard
			draw_rect(Rect2(sd.x - 3.0, sd.y - 3.0, 6.0, 6.0), INK, true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 4.0, 4.0), Color("#b8843b"), true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 2.0, 2.0), Color("#f0c96e"), true)
			draw_rect(Rect2(sd.x, sd.y, 2.0, 2.0), Color("#6b4a26"), true)

		"boulder":
			# Rolling faceted 3/4 crag boulder
			var phase: int = int(_elapsed * 10.0) % 4
			draw_rect(Rect2(sd.x - 4.0, sd.y - 4.0, 8.0, 8.0), INK, true)
			draw_rect(Rect2(sd.x - 3.0, sd.y - 3.0, 6.0, 6.0), Color("#8f6736"), true)
			draw_rect(Rect2(sd.x - 3.0 + float(phase % 2), sd.y - 3.0, 3.0, 2.0), Color("#f0c96e"), true)
			draw_rect(Rect2(sd.x - 1.0, sd.y + 1.0, 3.0, 2.0), Color("#52391d"), true)
			draw_rect(Rect2(sd.x + 2.0, sd.y - 2.0, 1.0, 1.0), MERGED_GOLD, true)

		"fireball":
			# Dense flaming comet with golden-white core, terracotta crest & violet/gold sparks
			var flick: float = 1.0 if (int(_elapsed * 22.0) % 2 == 0) else 0.0
			draw_rect(Rect2(sd.x + back.x - 2.0, sd.y + back.y - 2.0, 4.0, 4.0), Color("#c93e2b"), true)
			draw_rect(Rect2(sd.x - 3.0, sd.y - 3.0, 6.0, 6.0), Color("#f27929"), true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 4.0, 4.0), Color("#ffd25e"), true)
			draw_rect(Rect2(sd.x - 1.0, sd.y - 1.0, 2.0, 2.0), Color("#fff9d6"), true)
			draw_rect(Rect2(sd.x + back.x - flick, sd.y - 3.0, 1.0, 1.0), MERGED_VIOLET, true)
			draw_rect(Rect2(sd.x + back.x, sd.y + 2.0, 1.0, 1.0), MERGED_GOLD, true)

		_:
			# Base Fire bolt: bright golden core + orange-terracotta flame cluster
			var flick: float = 1.0 if (int(_elapsed * 24.0) % 2 == 0) else 0.0
			draw_rect(Rect2(sd.x + back.x - flick, sd.y + back.y, 2.0, 2.0), Color("#c9412a"), true)
			draw_rect(Rect2(sd.x - 2.0, sd.y - 2.0, 4.0, 4.0), Color("#f27d2c"), true)
			draw_rect(Rect2(sd.x - 1.0, sd.y - 1.0, 2.0, 2.0), Color("#fff6cc"), true)
