extends Node
class_name SpellCaster

## Automatically casts every equipped active spell slot at the nearest enemy
## in native 480x270 virtual pixel space, and exposes real-time slot cooldown
## ratios for the HUD elemental slot cooldown indicators.

var player: Player = null
var enemies_root: Node2D = null
var projectiles_root: Node2D = null
var fx_root: Node2D = null
var ground_fx_root: Node2D = null

var _cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _max_cooldowns: Array[float] = [1.0, 1.0, 1.0, 1.0]
var _orbit_nodes: Dictionary = {} # slot_index -> SpellEffect


func setup(p: Player, enemies: Node2D, projectiles: Node2D, fx: Node2D, ground_fx: Node2D = null) -> void:
	player = p
	enemies_root = enemies
	projectiles_root = projectiles
	fx_root = fx
	ground_fx_root = ground_fx if ground_fx != null else projectiles
	reset_cooldowns()


func reset_cooldowns() -> void:
	_cooldowns = [0.0, 0.0, 0.0, 0.0]
	_max_cooldowns = [1.0, 1.0, 1.0, 1.0]
	for key in _orbit_nodes.keys():
		var node: Variant = _orbit_nodes[key]
		if node != null and is_instance_valid(node):
			(node as Node).queue_free()
	_orbit_nodes.clear()


## Returns [0.0 .. 1.0] remaining cooldown ratio for HUD slot overlay,
## or -1.0 when the slot holds a persistent active orbiting/following spell.
func get_slot_cooldown_ratio(slot_idx: int) -> float:
	if slot_idx < 0 or slot_idx >= GameState.MAX_ACTIVE_SLOTS:
		return 0.0
	var spell_id: String = GameState.active_slots[slot_idx]
	if spell_id == "":
		return 0.0
	if _orbit_nodes.has(slot_idx) and is_instance_valid(_orbit_nodes[slot_idx]):
		return -1.0
	var cd: float = _cooldowns[slot_idx]
	if cd <= 0.0:
		return 0.0
	return clampf(cd / maxf(0.05, _max_cooldowns[slot_idx]), 0.0, 1.0)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if enemies_root == null or projectiles_root == null:
		return

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)

		var spell_id: String = GameState.active_slots[i]
		var spell: SpellData = SpellRegistry.get_spell(spell_id)

		var is_persistent: bool = (
			spell != null and (
				spell.behavior_type == "sandstorm_orbit"
				or spell.behavior_type == "sun_orbit"
				or spell.behavior_type == "storm_cloud"
			)
		)
		if is_persistent:
			if not _orbit_nodes.has(i) or not is_instance_valid(_orbit_nodes[i]):
				var orbit := SpellEffect.new()
				orbit.setup_orbit(spell, player, i, enemies_root, fx_root)
				projectiles_root.add_child(orbit)
				_orbit_nodes[i] = orbit
			continue
		elif _orbit_nodes.has(i):
			var old_orbit: Variant = _orbit_nodes[i]
			if old_orbit != null and is_instance_valid(old_orbit):
				(old_orbit as Node).queue_free()
			_orbit_nodes.erase(i)

		if spell == null or _cooldowns[i] > 0.0:
			continue

		var target: Enemy = _find_nearest_enemy(PixelPipeline.vpx(spell.range_limit))
		if target == null:
			continue

		_cast_spell(spell, target)
		_max_cooldowns[i] = maxf(0.08, spell.cooldown)
		_cooldowns[i] = spell.cooldown


func _find_nearest_enemy(max_range_vpx: float) -> Enemy:
	var best: Enemy = null
	var best_dist: float = max_range_vpx
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_dead():
			continue
		var d: float = player.global_position.distance_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func _cast_spell(spell: SpellData, target: Enemy) -> void:
	var dir: Vector2 = (target.global_position - player.global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = player.facing
	player.trigger_cast_recoil(dir)

	var cast_origin: Vector2 = player.global_position + Vector2(0.0, -8.0) + dir * (player.radius + 4.0)
	var pool_parent: Node2D = ground_fx_root if ground_fx_root != null else projectiles_root

	match spell.behavior_type:
		"cyclone", "fire_tornado":
			var eff := SpellEffect.new()
			eff.setup_area(spell, cast_origin, dir, enemies_root, fx_root)
			projectiles_root.add_child(eff)

		"ice_spikes":
			var mid_pos: Vector2 = player.global_position.lerp(target.global_position, 0.55)
			var eff := SpellEffect.new()
			eff.setup_area(spell, mid_pos, dir, enemies_root, fx_root)
			projectiles_root.add_child(eff)

		"lava_pool", "mud_pool", "swamp_pool":
			var eff := SpellEffect.new()
			eff.setup_area(spell, target.global_position, Vector2.ZERO, enemies_root, fx_root)
			pool_parent.add_child(eff)

		"steam_cloud", "meteor", "volcano":
			var eff := SpellEffect.new()
			eff.setup_area(spell, target.global_position, Vector2.ZERO, enemies_root, fx_root)
			projectiles_root.add_child(eff)

		"flame_wave", "cold_breeze":
			var eff := SpellEffect.new()
			eff.setup_cone(spell, player.global_position + Vector2(0.0, -7.0), dir, enemies_root, fx_root)
			projectiles_root.add_child(eff)

		"lightning_chain":
			var eff := SpellEffect.new()
			eff.setup_lightning(spell, cast_origin, target, enemies_root, fx_root)
			projectiles_root.add_child(eff)

		_:
			var proj := SpellProjectile.new()
			proj.setup(spell, cast_origin, dir, enemies_root, fx_root)
			projectiles_root.add_child(proj)

			if fx_root != null and is_instance_valid(fx_root):
				var burst := SpellBurst.new()
				burst.setup_ring(cast_origin, spell.secondary_color, 2.0, 7.0, 0.13, spell.level >= 2)
				fx_root.add_child(burst)
