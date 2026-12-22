extends SceneTree

## Headless smoke test executed locally and in CI before exporting the APK.
## Verifies:
## 1. All 4 base spell .tres resources load cleanly via SpellRegistry.
## 2. Main scene loads with no missing scripts.
## 3. Run starts paused with StartPickerPanel visible and no spell auto-equipped.
## 4. Picking an element equips it, hides StartPickerPanel, and unpauses the game.
## 5. Weak and tank enemies spawn inside the arena.
## 6. Player moves when directional input is applied via joystick.

var _errors: Array[String] = []


func _fail(msg: String) -> void:
	_errors.append(msg)
	printerr("SMOKE_TEST_FAIL: " + msg)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Wait one frame for autoloads to initialize
	await process_frame

	var spell_registry := root.get_node_or_null("SpellRegistry")
	var game_state := root.get_node_or_null("GameState")
	if spell_registry == null or game_state == null:
		_fail("Autoloads SpellRegistry or GameState missing")
		quit(1)
		return

	# 1. Check all 4 base spells loaded
	for sid in ["fire", "water", "earth", "wind"]:
		var spell = spell_registry.get_spell(sid)
		if spell == null:
			_fail("SpellRegistry failed to load base spell: %s" % sid)

	# 2. Load and instantiate Main scene
	var main_packed := load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_fail("Failed to load res://scenes/main.tscn")
		quit(1)
		return

	var main_node := main_packed.instantiate()
	root.add_child(main_node)
	current_scene = main_node

	# Wait 2 frames for _ready() to run
	await process_frame
	await process_frame

	# 3. Verify run starts paused with StartPickerPanel visible and no auto-equipped spell
	var picker := main_node.get_node_or_null("HUD/StartPickerPanel") as PanelContainer
	if picker == null:
		_fail("StartPickerPanel node not found")
	elif not picker.visible:
		_fail("StartPickerPanel should be visible at run start")

	if not paused:
		_fail("Game tree should be paused while StartPickerPanel is open")

	if game_state.get_active_count() != 0:
		_fail("No spell should be auto-equipped before picking (found %d)" % game_state.get_active_count())

	# 4. Pick starting element (water) via button signal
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

	# 5. Verify enemies spawned (weak + tank)
	var enemies_root := main_node.get_node_or_null("Enemies") as Node2D
	if enemies_root == null:
		_fail("Enemies container node not found")
	else:
		var weak_count := 0
		var tank_count := 0
		for child in enemies_root.get_children():
			if child is Enemy:
				if (child as Enemy).kind == Enemy.EnemyKind.TANK:
					tank_count += 1
				else:
					weak_count += 1
		print("SMOKE_TEST_INFO: Spawned enemies: %d weak, %d tank" % [weak_count, tank_count])
		if weak_count < 1:
			_fail("Expected at least 1 weak enemy spawned, got %d" % weak_count)
		if tank_count < 1:
			_fail("Expected at least 1 tank enemy spawned, got %d" % tank_count)

	# 6. Verify player movement works via joystick
	var player := main_node.get_node_or_null("Player") as Player
	var joystick := main_node.get_node_or_null("HUD/VirtualJoystick") as TouchJoystick
	if player == null:
		_fail("Player node not found")
	elif joystick == null:
		_fail("VirtualJoystick node not found or wrong script class")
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

	if _errors.size() > 0:
		printerr("SMOKE_TEST_RESULT: FAILED (%d errors)" % _errors.size())
		quit(1)
		return

	print("SMOKE_TEST_RESULT: PASSED")
	quit(0)
