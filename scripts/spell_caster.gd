extends Node
class_name SpellCaster

## Automatically casts every equipped active spell slot at the nearest enemy.

var player: Player = null
var enemies_root: Node2D = null
var projectiles_root: Node2D = null
var fx_root: Node2D = null

var _cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]


func setup(p: Player, enemies: Node2D, projectiles: Node2D, fx: Node2D) -> void:
	player = p
	enemies_root = enemies
	projectiles_root = projectiles
	fx_root = fx
	_cooldowns = [0.0, 0.0, 0.0, 0.0]


func reset_cooldowns() -> void:
	_cooldowns = [0.0, 0.0, 0.0, 0.0]


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if enemies_root == null or projectiles_root == null:
		return

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)

		var spell_id := GameState.active_slots[i]
		if spell_id == "":
			continue

		if _cooldowns[i] > 0.0:
			continue

		var spell := SpellRegistry.get_spell(spell_id)
		if spell == null:
			continue

		var target := _find_nearest_enemy(spell.range_limit)
		if target == null:
			continue

		_cast_spell(spell, target)
		_cooldowns[i] = spell.cooldown


func _find_nearest_enemy(max_range: float) -> Enemy:
	var best: Enemy = null
	var best_dist := max_range
	for node in enemies_root.get_children():
		if not (node is Enemy) or not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy.is_dead():
			continue
		var d := player.global_position.distance_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func _cast_spell(spell: SpellData, target: Enemy) -> void:
	var dir := (target.global_position - player.global_position).normalized()
	if dir.length_squared() < 0.01:
		dir = player.facing
	var spawn_pos := player.global_position + dir * (player.radius + 8.0)

	var proj := SpellProjectile.new()
	proj.setup(spell, spawn_pos, dir, enemies_root, fx_root)
	projectiles_root.add_child(proj)

	# Tiny cast ring feedback
	if fx_root != null and is_instance_valid(fx_root):
		var burst := SpellBurst.new()
		burst.setup_ring(spawn_pos, spell.secondary_color, 3.0, 14.0, 0.14)
		fx_root.add_child(burst)
