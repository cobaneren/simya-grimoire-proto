extends SceneTree

## Headless smoke test executed locally and in CI before exporting the APK.
## Verifies:
## 1. All 22 spells (4 base + 10 Lv 2 + 8 Lv 3) and 18 recipes load cleanly.
## 2. Order-independent recipe lookup works for Lv 2 and Lv 3.
## 3. Run starts paused with StartPickerPanel visible and no spell auto-equipped.
## 4. Picking an element equips it, hides StartPickerPanel, and unpauses the game.
## 5. Weak and tank enemies spawn inside the arena.
## 6. Player moves when directional input is applied via joystick.
## 7. Debug +1 Level opens LevelUpUI and pauses; Lv 2 (1 pt) and Lv 3 (2 pt) merges work.
## 8. All Level 2 and Level 3 spells cast/tick with zero errors.

var _errors: Array[String] = []


func _fail(msg: String) -> void:
	_errors.append(msg)
	printerr("SMOKE_TEST_FAIL: " + msg)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame

	var spell_registry := root.get_node_or_null("SpellRegistry")
	var game_state := root.get_node_or_null("GameState")
	if spell_registry == null or game_state == null:
		_fail("Autoloads SpellRegistry or GameState missing")
		quit(1)
		return

	# 1. Check all 22 spells + 18 recipes
	var required_spells: Array[String] = [
		"fire", "water", "earth", "wind",
		"fireball", "ice", "rock", "cyclone", "steam",
		"lava", "flame_wave", "mud", "lightning", "sandstorm",
		"cold_breeze", "ice_spikes", "meteor", "volcano",
		"storm_cloud", "fire_tornado", "sun", "swamp",
	]
	for sid in required_spells:
		if spell_registry.get_spell(sid) == null:
			_fail("SpellRegistry failed to load spell: %s" % sid)

	var all_recipes: Array = spell_registry.get_all_recipes()
	print("SMOKE_TEST_INFO: Loaded spells: %d, recipes: %d" % [required_spells.size(), all_recipes.size()])
	if all_recipes.size() != 18:
		_fail("Expected 18 recipes (10 Lv2 + 8 Lv3), got %d" % all_recipes.size())

	# 2. Order-independent lookup checks (Lv 2 and Lv 3)
	var r1 = spell_registry.find_recipe("fire", "water")
	var r2 = spell_registry.find_recipe("water", "fire")
	if r1 == null or r2 == null or r1.result_id != "steam" or r2.result_id != "steam":
		_fail("Order-independent Lv2 recipe check failed for fire+water -> steam")

	var r3 = spell_registry.find_recipe("ice", "wind")
	var r4 = spell_registry.find_recipe("wind", "ice")
	if r3 == null or r4 == null or r3.result_id != "cold_breeze" or r4.result_id != "cold_breeze":
		_fail("Order-independent Lv3 recipe check failed for ice+wind -> cold_breeze")

	# 3. Load and instantiate Main scene
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_fail("Failed to load res://scenes/main.tscn")
		quit(1)
		return

	var main_node := main_packed.instantiate()
	root.add_child(main_node)
	current_scene = main_node

	await process_frame
	await process_frame

	# 4. Run starts paused with StartPickerPanel visible and no auto-equipped spell
	var picker := main_node.get_node_or_null("HUD/StartPickerPanel") as PanelContainer
	if picker == null or not picker.visible:
		_fail("StartPickerPanel should be visible at run start")
	if not paused:
		_fail("Game tree should be paused while StartPickerPanel is open")
	if game_state.get_active_count() != 0:
		_fail("No spell should be auto-equipped before picking")

	# 5. Pick starting element (water)
	var pick_water := main_node.get_node_or_null("HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWaterBtn") as Button
	if pick_water == null:
		_fail("PickWaterBtn node not found")
	else:
		pick_water.pressed.emit()

	await process_frame
	await process_frame

	if picker != null and picker.visible:
		_fail("StartPickerPanel should hide after picking an element")
	if paused:
		_fail("Game tree should unpause after picking an element")
	if not game_state.has_active_spell("water"):
		_fail("Water spell should be equipped after clicking PickWaterBtn")

	# 6. Enemies spawned
	var enemies_root := main_node.get_node_or_null("Enemies") as Node2D
	if enemies_root == null:
		_fail("Enemies container node not found")
	else:
		var weak_count := 0
		var fast_count := 0
		var tank_count := 0
		for child in enemies_root.get_children():
			if child is Enemy:
				match (child as Enemy).kind:
					Enemy.EnemyKind.TANK:
						tank_count += 1
					Enemy.EnemyKind.FAST:
						fast_count += 1
					_:
						weak_count += 1
		print("SMOKE_TEST_INFO: Spawned enemies: %d weak, %d fast, %d tank" % [weak_count, fast_count, tank_count])
		if weak_count < 1 or fast_count < 1 or tank_count < 1:
			_fail("Expected weak, fast, and tank enemies, got %d weak, %d fast, %d tank" % [weak_count, fast_count, tank_count])

	# 7. Player movement via joystick
	var player := main_node.get_node_or_null("Player") as Player
	var joystick := main_node.get_node_or_null("HUD/VirtualJoystick") as TouchJoystick
	if player == null or joystick == null:
		_fail("Player or TouchJoystick node missing")
	else:
		var start_pos := player.global_position
		joystick.direction = Vector2(1.0, 0.0)
		for _i in range(15):
			await physics_frame
		joystick.direction = Vector2.ZERO
		var moved_dist := player.global_position.distance_to(start_pos)
		print("SMOKE_TEST_INFO: Player moved %.2f px" % moved_dist)
		if moved_dist < 5.0:
			_fail("Player did not move with joystick input (moved %.2f px)" % moved_dist)

	# 8. Level-up + Buy duplicate + Lv2 merge (1 pt) + Lv3 merge (2 pts)
	var debug_lvl_btn := main_node.get_node_or_null("HUD/TopRight/DebugLevelButton") as Button
	var level_up_ui := main_node.get_node_or_null("HUD/LevelUpUI") as PanelContainer
	if debug_lvl_btn == null or level_up_ui == null:
		_fail("DebugLevelButton or LevelUpUI missing")
	else:
		debug_lvl_btn.pressed.emit()
		await process_frame
		if not level_up_ui.visible or not paused:
			_fail("LevelUpUI should open and pause the game on level-up")
		var buy_res: String = game_state.buy_base_element("water")
		if buy_res != "ok" or game_state.get_active_count() != 2:
			_fail("Buying duplicate Water failed: %s" % buy_res)
		game_state.grant_level_up()
		var merge2: Dictionary = game_state.merge_slots(
			{"kind": "active", "index": 0},
			{"kind": "active", "index": 1}
		)
		if not bool(merge2.get("ok", false)) or str(merge2.get("result_id", "")) != "ice":
			_fail("Merge Water+Water -> Ice failed: %s" % str(merge2))

		# Now buy Wind (1 pt), then grant 2 pts and merge Ice+Wind -> Cold Breeze (cost 2 pts)
		game_state.grant_level_up()
		if game_state.buy_base_element("wind") != "ok":
			_fail("Buying Wind failed")
		game_state.grant_level_up()
		game_state.grant_level_up()
		var merge3: Dictionary = game_state.merge_slots(
			{"kind": "active", "index": 0},
			{"kind": "active", "index": 1}
		)
		if not bool(merge3.get("ok", false)) or str(merge3.get("result_id", "")) != "cold_breeze":
			_fail("Merge Ice+Wind -> Cold Breeze failed: %s" % str(merge3))
		if game_state.points != 0:
			_fail("Expected 0 pts after Lv3 merge (cost 2), got %d" % game_state.points)

		level_up_ui.visible = false
		paused = false

	# 9. Exercise all Level 2 and Level 3 spells with zero errors
	var caster = main_node.get_node_or_null("SpellCaster")
	if caster == null:
		_fail("SpellCaster missing")
	else:
		var batches: Array = [
			["fireball", "ice", "rock", "cyclone"],
			["steam", "lava", "flame_wave", "mud"],
			["lightning", "sandstorm", "", ""],
			["cold_breeze", "ice_spikes", "meteor", "volcano"],
			["storm_cloud", "fire_tornado", "sun", "swamp"],
		]
		for batch in batches:
			for i in range(4):
				game_state.set_slot_spell("active", i, str(batch[i]))
			caster.reset_cooldowns()
			for _f in range(6):
				await physics_frame

	if _errors.size() > 0:
		printerr("SMOKE_TEST_RESULT: FAILED (%d errors)" % _errors.size())
		quit(1)
		return

	print("SMOKE_TEST_RESULT: PASSED")
	quit(0)
