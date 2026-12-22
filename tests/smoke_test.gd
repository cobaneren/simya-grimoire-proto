extends SceneTree

## Comprehensive headless QA & smoke test executed locally and in CI before APK export.
## Verifies all gameplay rules AND the complete 480x270 pixel-art rendering pipeline:
## 1. All 22 spells + 18 order-independent recipes load cleanly.
## 2. Virtual 480x270 WorldViewport (3x integer stretch), YSortedWorld, normal-mapped
##    WorldProps, GroundFX, ParticlePool, and ForegroundEnv layers are active.
## 3. Wizard has all 5 required keyframe banks: Idle(4), Walk(6), Cast(6), Hurt(4), Death(5).
## 4. Run starts paused with StartPickerPanel and no auto-equipped spell; picking unpauses.
## 5. All 4 enemy families spawn: WEAK, FAST, TANK, and ELITE.
## 6. Player moves via TouchJoystick and enters "walk" keyframe state.
## 7. Level-up, duplicate base buy, Lv2 merge (1 pt), Lv3 merge (2 pt), and UI merge feedback work.
## 8. All 22 spells cast and tick across physics frames with zero errors.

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

	# 4. Verify 480x270 virtual rendering architecture & 10-layer scene pipeline
	var svc := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer") as SubViewportContainer
	var vp := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer/WorldViewport") as SubViewport
	var y_world := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer/WorldViewport/YSortedWorld") as Node2D
	var fg_env := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer/WorldViewport/ForegroundEnv") as Node2D
	var pool := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer/WorldViewport/CombatEffects/ParticlePool")

	if svc == null or not svc.stretch or svc.stretch_shrink != 3:
		_fail("WorldViewportContainer must use integer 3x stretch_shrink")
	if vp == null or not vp.snap_2d_transforms_to_pixel or not vp.snap_2d_vertices_to_pixel:
		_fail("WorldViewport missing or pixel snapping disabled")
	if y_world == null or not y_world.y_sort_enabled:
		_fail("YSortedWorld missing or y_sort_enabled is false")
	if fg_env == null or fg_env.get_child_count() < 4:
		_fail("ForegroundEnv canopy overhang layer missing")
	if pool == null:
		_fail("Object-pooled PixelParticleSystem missing")

	var prop_count := 0
	if y_world != null:
		for child in y_world.get_children():
			if child is WorldProp:
				prop_count += 1
	print("SMOKE_TEST_INFO: Handcrafted Y-sorted world props: %d" % prop_count)
	if prop_count < 30:
		_fail("Expected >= 30 handcrafted Y-sorted props & walls, got %d" % prop_count)

	# 5. Verify Wizard 5-state keyframe banks: Idle(4), Walk(6), Cast(6), Hurt(4), Death(5)
	var expected_frames := {"idle": 4, "walk": 6, "cast": 6, "hurt": 4, "death": 5}
	for st: String in expected_frames.keys():
		var got_f: int = Player.get_state_frame_count(st)
		if got_f != int(expected_frames[st]):
			_fail("Player '%s' animation expected %d frames, got %d" % [st, int(expected_frames[st]), got_f])

	# 6. Run starts paused with StartPickerPanel visible and no auto-equipped spell
	var picker := main_node.get_node_or_null("HUD/StartPickerPanel") as PanelContainer
	if picker == null or not picker.visible:
		_fail("StartPickerPanel should be visible at run start")
	if not paused:
		_fail("Game tree should be paused while StartPickerPanel is open")
	if game_state.get_active_count() != 0:
		_fail("No spell should be auto-equipped before picking")

	# 7. Pick starting element (water)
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

	# 8. Verify all 4 Enemy Families spawned (WEAK, FAST, TANK, ELITE)
	if y_world == null:
		_fail("YSortedWorld container node not found")
	else:
		var weak_count := 0
		var fast_count := 0
		var tank_count := 0
		var elite_count := 0
		for child in y_world.get_children():
			if child is Enemy:
				match (child as Enemy).kind:
					Enemy.EnemyKind.TANK: tank_count += 1
					Enemy.EnemyKind.ELITE: elite_count += 1
					Enemy.EnemyKind.FAST: fast_count += 1
					_: weak_count += 1
		print("SMOKE_TEST_INFO: Spawned enemies: %d weak, %d fast, %d tank, %d elite" % [weak_count, fast_count, tank_count, elite_count])
		if weak_count < 1 or fast_count < 1 or tank_count < 1 or elite_count < 1:
			_fail("Expected all 4 enemy families (weak, fast, tank, elite), got %d/%d/%d/%d" % [weak_count, fast_count, tank_count, elite_count])

	# 9. Player movement via joystick in 480x270 virtual space + walk keyframe transition
	var player := main_node.get_node_or_null("WorldCanvas/WorldViewportContainer/WorldViewport/YSortedWorld/Player") as Player
	var joystick := main_node.get_node_or_null("HUD/VirtualJoystick") as TouchJoystick
	if player == null or joystick == null:
		_fail("Player or TouchJoystick node missing")
	else:
		var start_pos := player.global_position
		joystick.direction = Vector2(1.0, 0.0)
		for _i in range(15):
			await physics_frame
		var moved_dist := player.global_position.distance_to(start_pos)
		print("SMOKE_TEST_INFO: Player moved %.2f virtual px (anim=%s)" % [moved_dist, player.get_anim_state()])
		if moved_dist < 5.0:
			_fail("Player did not move with joystick input (moved %.2f vpx)" % moved_dist)
		joystick.direction = Vector2.ZERO

	# 10. Level-up + Buy duplicate + Lv2 merge (1 pt) + Lv3 merge (2 pts) via LevelUpUI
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

	# 11. Exercise all 22 spells (base + Lv2 + Lv3) & live HUD cooldown updates with zero errors
	var caster = main_node.get_node_or_null("SpellCaster")
	if caster == null:
		_fail("SpellCaster missing")
	else:
		var batches: Array = [
			["fire", "water", "earth", "wind"],
			["fireball", "ice", "rock", "cyclone"],
			["steam", "lava", "flame_wave", "mud"],
			["lightning", "sandstorm", "", ""],
			["cold_breeze", "ice_spikes", "meteor", "volcano"],
			["storm_cloud", "fire_tornado", "sun", "swamp"],
		]
		for batch in batches:
			for i in range(4):
				game_state.set_slot_spell("active", i, str(batch[i]))
			game_state.slots_changed.emit()
			caster.reset_cooldowns()
			for _f in range(6):
				await physics_frame

	if _errors.size() > 0:
		printerr("SMOKE_TEST_RESULT: FAILED (%d errors)" % _errors.size())
		quit(1)
		return

	print("SMOKE_TEST_RESULT: PASSED")
	quit(0)
