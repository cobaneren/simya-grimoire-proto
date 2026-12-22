extends Node2D
class_name SpellProjectile

## Pixel-art projectile handler for Level 1 & Level 2 projectile spells.
## - Dynamic PointLight2D + soft additive HDR bloom halo illuminating dark ground & enemies.
## - Crisp nearest-neighbor pixel shapes & flickering pixel trails (no blurry vector blobs):
##   * Fire/Fireball: golden-white core, orange-terracotta flickering embers, expanding pixel ring.
##   * Water/Wind/Ice: crisp cyan-teal streaks & swirling pixel arcs.
##   * Earth/Rock: warm amber-ochre jagged pixel shards & dust puffs.
##   * Merged (Lv 2+): vivid violet/gold dual-tone pixel bursts on impact.

const PIXEL_SCALE: int = 4
const INK := Color("#18141c")
const MERGED_VIOLET := Color("#b56cff")
const MERGED_GOLD := Color("#ffd166")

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
var _trail_timer: float = 0.0
var _glow: Sprite2D = null
var _light: PointLight2D = null
var _trail_dots: Array[Dictionary] = []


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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var light_col: Color = _get_element_light_color()

	# Soft HDR-style additive bloom halo (linear filter strictly for soft bloom)
	_glow = Sprite2D.new()
	_glow.texture = VfxTex.glow_tex()
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.material = VfxTex.additive_mat()
	_glow.modulate = Color(light_col.r, light_col.g, light_col.b, 0.80)
	var g_scale: float = maxf(0.42, (radius * 4.4) / 128.0)
	_glow.scale = Vector2(g_scale, g_scale)
	add_child(_glow)

	# Dynamic radial PointLight2D punching light through the midnight ambient darkness
	_light = PointLight2D.new()
	_light.texture = VfxTex.glow_tex()
	_light.texture_scale = 2.4 if data.behavior_type == "fireball" else 1.75
	_light.color = light_col
	_light.energy = 1.25 if data.behavior_type == "fireball" else 0.88
	_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_light)

	queue_redraw()


func _get_element_light_color() -> Color:
	if spell == null:
		return Color.WHITE
	match spell.shape:
		"drop", "chevron", "crystal":
			return Color("#5ef2ff")
		"square", "boulder":
			return Color("#f0be59")
		"fireball":
			return Color("#ff9838")
		_:
			return Color("#ffb042")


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

	# Spawn crisp pixel trail particles in world space
	_trail_timer += delta
	if _trail_timer >= 0.032:
		_trail_timer = 0.0
		_spawn_trail_pixel()

	# Slight flicker on fire/merged bloom & light
	if _glow != null and (spell.shape == "circle" or spell.shape == "fireball"):
		var flick: float = 0.90 + 0.16 * sin(_elapsed * 34.0)
		_glow.modulate.a = 0.72 * flick
		if _light != null:
			_light.energy = (1.25 if spell.behavior_type == "fireball" else 0.88) * flick

	_check_collisions()
	queue_redraw()


func _spawn_trail_pixel() -> void:
	if fx_root == null or not is_instance_valid(fx_root) or spell == null:
		return
	var col_a: Color = Color("#fff4c2")
	var col_b: Color = Color("#d94e41")
	var use_add: bool = true
	var use_shard: bool = false

	match spell.shape:
		"drop", "chevron", "crystal":
			col_a = Color("#d8ffff")
			col_b = Color("#2ec4b6")
		"square", "boulder":
			col_a = Color("#e9c46a")
			col_b = Color("#7d5c34")
			use_add = false
			use_shard = true
		_:
			col_a = Color("#ffd166")
			col_b = Color("#d94e41")

	if spell.level >= 2 and randf() < 0.35:
		col_a = MERGED_GOLD
		col_b = MERGED_VIOLET
		use_add = true

	var jitter := Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
	VfxTex.spawn_pixel_burst(fx_root, global_position + jitter, col_a, col_b, 2, 14.0, 42.0, 0.22, use_add, use_shard)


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
		_spawn_ring_fx(enemy.global_position, Color("#7ef4ff"), radius, spell.area_radius if spell.area_radius > 0.0 else 56.0, 0.28, spell.level >= 2)
		if spell.area_radius > 0.0 and enemies_root != null:
			for node in enemies_root.get_children():
				if node is Enemy and is_instance_valid(node) and node != enemy:
					var other: Enemy = node as Enemy
					if not other.is_dead() and other.global_position.distance_to(enemy.global_position) <= spell.area_radius:
						other.apply_slow(spell.slow_factor, spell.slow_duration)
	if spell.knockback > 0.0:
		enemy.apply_knockback(direction * spell.knockback)
		if spell.knockback >= 220.0:
			GameState.request_screen_shake(3.2)

	_spawn_elemental_impact_vfx(global_position)

	if bounces_left > 0:
		var next_target: Enemy = _find_next_bounce_target(enemy.global_position)
		if next_target != null:
			bounces_left -= 1
			_spawn_line_fx(enemy.global_position, next_target.global_position, Color("#5ef2ff"), 0.16)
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
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#e0ffff"), Color("#2ec4b6"), 8, 60.0, 175.0, 0.28, true, true)
		"square", "boulder":
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#e9c46a"), Color("#8c6230"), 10, 50.0, 165.0, 0.34, false, true)
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#bfa57e"), Color("#4d4238"), 6, 25.0, 80.0, 0.38, false, false)
		_:
			VfxTex.spawn_pixel_burst(fx_root, pos, Color("#fff4c2"), Color("#d94e41"), 9, 65.0, 170.0, 0.30, true, false)

	# Vivid violet/gold dual-tone pixel burst for synthesized spells
	if is_merged:
		VfxTex.spawn_pixel_burst(fx_root, pos, MERGED_GOLD, MERGED_VIOLET, 10, 75.0, 210.0, 0.36, true, false)


func _explode_aoe() -> void:
	var blast_r: float = spell.area_radius if spell.area_radius > 0.0 else 96.0
	_spawn_ring_fx(global_position, Color("#ff7b29"), 14.0, blast_r, 0.32, true)
	_spawn_ring_fx(global_position, Color("#fff4c2"), 8.0, blast_r * 0.68, 0.22, false)
	VfxTex.spawn_pixel_burst(fx_root, global_position, Color("#fff4c2"), Color("#d94e41"), 16, 80.0, 240.0, 0.40, true, false)
	VfxTex.spawn_pixel_burst(fx_root, global_position, MERGED_GOLD, MERGED_VIOLET, 12, 95.0, 260.0, 0.42, true, false)
	GameState.request_screen_shake(4.8)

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

	var ps: float = float(PIXEL_SCALE)

	match spell.shape:
		"drop":
			# Crisp cyan-teal pixel water dart with bright core
			draw_rect(Rect2(-ps * 2.5, -ps * 1.0, ps * 4.5, ps * 2.0), Color("#2ec4b6"), true)
			draw_rect(Rect2(-ps * 1.0, -ps * 1.5, ps * 2.5, ps * 3.0), Color("#5ef2ff"), true)
			draw_rect(Rect2(ps * 1.0, -ps * 0.5, ps * 2.0, ps * 1.0), Color("#e6ffff"), true)
			draw_rect(Rect2(-ps * 0.5, -ps * 0.5, ps * 1.5, ps * 1.0), Color.WHITE, true)

		"chevron":
			# Crisp cyan-teal pixel wind crescent streak
			draw_rect(Rect2(ps * 0.5, -ps * 0.5, ps * 2.0, ps * 1.0), Color("#e6ffff"), true)
			draw_rect(Rect2(-ps * 0.5, -ps * 1.5, ps * 1.5, ps * 3.0), Color("#5ef2ff"), true)
			draw_rect(Rect2(-ps * 1.5, -ps * 2.5, ps * 1.5, ps * 1.5), Color("#2ec4b6"), true)
			draw_rect(Rect2(-ps * 1.5, ps * 1.0, ps * 1.5, ps * 1.5), Color("#2ec4b6"), true)
			draw_rect(Rect2(-ps * 3.0, -ps * 0.5, ps * 2.0, ps * 1.0), Color(0.37, 0.95, 1.0, 0.65), true)

		"crystal":
			# Sharp pixel ice spear + violet-gold glint
			draw_rect(Rect2(-ps * 2.5, -ps * 1.0, ps * 5.0, ps * 2.0), Color("#5ef2ff"), true)
			draw_rect(Rect2(-ps * 1.0, -ps * 2.0, ps * 2.5, ps * 4.0), Color("#a8f9ff"), true)
			draw_rect(Rect2(ps * 2.0, -ps * 0.5, ps * 1.5, ps * 1.0), Color.WHITE, true)
			draw_rect(Rect2(-ps * 0.5, -ps * 0.5, ps * 1.5, ps * 1.0), Color.WHITE, true)

		"square":
			# Warm amber-ochre jagged pixel earth shard with crisp dark outline
			draw_rect(Rect2(-ps * 2.5, -ps * 2.5, ps * 5.0, ps * 5.0), INK, true)
			draw_rect(Rect2(-ps * 2.0, -ps * 2.0, ps * 4.0, ps * 4.0), Color("#b8843b"), true)
			draw_rect(Rect2(-ps * 1.5, -ps * 1.5, ps * 2.5, ps * 2.0), Color("#e9c46a"), true)
			draw_rect(Rect2(ps * 0.5, ps * 0.5, ps * 1.5, ps * 1.5), Color("#6e4e2c"), true)

		"boulder":
			# Chunky pixel rolling rock with amber-ochre highlights & charcoal outline
			draw_rect(Rect2(-ps * 3.5, -ps * 3.5, ps * 7.0, ps * 7.0), INK, true)
			draw_rect(Rect2(-ps * 3.0, -ps * 2.5, ps * 6.0, ps * 5.0), Color("#9e753c"), true)
			draw_rect(Rect2(-ps * 2.5, -ps * 3.0, ps * 5.0, ps * 6.0), Color("#b8843b"), true)
			draw_rect(Rect2(-ps * 2.0, -ps * 2.0, ps * 3.0, ps * 2.0), Color("#e9c46a"), true)
			draw_rect(Rect2(ps * 0.5, ps * 0.5, ps * 2.0, ps * 2.0), Color("#614424"), true)

		"fireball":
			# Fiery orange-terracotta pixel orb with warm golden-white core & violet-gold sparks
			var flick: float = ps * 0.5 if int(_elapsed * 20.0) % 2 == 0 else 0.0
			draw_rect(Rect2(-ps * 3.5 - flick, -ps * 1.5, ps * 2.5, ps * 3.0), Color("#d94e41"), true)
			draw_rect(Rect2(-ps * 2.5, -ps * 2.5, ps * 5.0, ps * 5.0), Color("#ff7b29"), true)
			draw_rect(Rect2(-ps * 1.5, -ps * 1.5, ps * 3.5, ps * 3.0), Color("#ffd166"), true)
			draw_rect(Rect2(-ps * 0.5, -ps * 0.5, ps * 2.0, ps * 1.5), Color("#fffbe0"), true)
			draw_rect(Rect2(-ps * 2.0, -ps * 3.0, ps, ps), MERGED_VIOLET, true)
			draw_rect(Rect2(-ps * 1.5, ps * 2.0, ps, ps), MERGED_GOLD, true)

		_:
			# Base Fire bolt: warm golden-white core + orange-terracotta flickering pixels
			var flick: float = ps * 0.5 if int(_elapsed * 24.0) % 2 == 0 else 0.0
			draw_rect(Rect2(-ps * 3.0 - flick, -ps * 0.5, ps * 2.0, ps * 1.0), Color("#d94e41"), true)
			draw_rect(Rect2(-ps * 1.5, -ps * 1.5, ps * 3.0, ps * 3.0), Color("#ff7b29"), true)
			draw_rect(Rect2(-ps * 0.5, -ps * 0.5, ps * 2.0, ps * 1.5), Color("#fff4c2"), true)
