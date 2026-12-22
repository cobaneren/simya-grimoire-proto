extends Node2D

## Main prototype scene controller (Step 2 fix: TouchJoystick rename, typed vars, start element picker).

const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")

const ARENA_HALF_SIZE := Vector2(900.0, 550.0)
const TARGET_WEAK_ENEMIES := 8
const TARGET_TANK_ENEMIES := 1
const WEAK_RESPAWN_DELAY := 1.2
const TANK_RESPAWN_DELAY := 4.0

@onready var arena_bg: ArenaBackground = $ArenaBg
@onready var enemies_root: Node2D = $Enemies
@onready var projectiles_root: Node2D = $Projectiles
@onready var fx_root: Node2D = $FX
@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var spell_caster: SpellCaster = $SpellCaster

@onready var hp_bar: ProgressBar = $HUD/TopLeft/VBox/HPBar
@onready var hp_label: Label = $HUD/TopLeft/VBox/HPBar/HPLabel
@onready var info_label: Label = $HUD/TopLeft/VBox/InfoLabel
@onready var active_slots_label: Label = $HUD/TopLeft/VBox/ActiveSlotsLabel
@onready var debug_level_btn: Button = $HUD/TopRight/DebugLevelButton
@onready var toast_label: Label = $HUD/ToastLabel
@onready var joystick: TouchJoystick = $HUD/VirtualJoystick
@onready var start_picker_panel: PanelContainer = $HUD/StartPickerPanel
@onready var pick_fire_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickFireBtn
@onready var pick_water_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWaterBtn
@onready var pick_earth_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickEarthBtn
@onready var pick_wind_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWindBtn
@onready var game_over_panel: PanelContainer = $HUD/GameOverPanel
@onready var restart_button: Button = $HUD/GameOverPanel/VBox/RestartButton

@onready var fire_btn: Button = $HUD/DebugEquipBar/Buttons/FireBtn
@onready var water_btn: Button = $HUD/DebugEquipBar/Buttons/WaterBtn
@onready var earth_btn: Button = $HUD/DebugEquipBar/Buttons/EarthBtn
@onready var wind_btn: Button = $HUD/DebugEquipBar/Buttons/WindBtn

var _weak_respawn_queue: Array[float] = []
var _tank_respawn_queue: Array[float] = []
var _toast_timer: float = 0.0
var _debug_buttons: Dictionary = {}


func _ready() -> void:
	randomize()
	arena_bg.half_size = ARENA_HALF_SIZE
	arena_bg.queue_redraw()

	player.arena_half_size = ARENA_HALF_SIZE
	player.joystick = joystick
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(_on_player_died)

	spell_caster.setup(player, enemies_root, projectiles_root, fx_root)

	camera.limit_left = int(-ARENA_HALF_SIZE.x - 80.0)
	camera.limit_right = int(ARENA_HALF_SIZE.x + 80.0)
	camera.limit_top = int(-ARENA_HALF_SIZE.y - 80.0)
	camera.limit_bottom = int(ARENA_HALF_SIZE.y + 80.0)

	debug_level_btn.pressed.connect(_on_debug_level_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	game_over_panel.visible = false
	toast_label.visible = false

	pick_fire_btn.pressed.connect(_on_start_element_picked.bind("fire"))
	pick_water_btn.pressed.connect(_on_start_element_picked.bind("water"))
	pick_earth_btn.pressed.connect(_on_start_element_picked.bind("earth"))
	pick_wind_btn.pressed.connect(_on_start_element_picked.bind("wind"))

	_debug_buttons = {
		"fire": fire_btn,
		"water": water_btn,
		"earth": earth_btn,
		"wind": wind_btn,
	}
	for raw_id in _debug_buttons.keys():
		var spell_id: String = str(raw_id)
		var btn: Button = _debug_buttons[spell_id]
		btn.pressed.connect(_on_debug_equip_pressed.bind(spell_id))

	GameState.slots_changed.connect(_update_slots_ui)
	GameState.stats_changed.connect(_update_info_label)

	_begin_new_run()


func _begin_new_run() -> void:
	GameState.reset_run()
	player.reset_for_run()
	spell_caster.reset_cooldowns()
	game_over_panel.visible = false
	_on_player_hp_changed(player.current_hp, player.max_hp)
	_spawn_initial_enemies()
	_update_info_label()
	_update_slots_ui()

	# Pause until the player picks their starting element
	start_picker_panel.visible = true
	get_tree().paused = true


func _on_start_element_picked(spell_id: String) -> void:
	GameState.equip_or_toggle_debug_spell(spell_id)
	start_picker_panel.visible = false
	get_tree().paused = false
	var spell: SpellData = SpellRegistry.get_spell(spell_id)
	var label: String = spell.display_name if spell != null else spell_id
	_show_toast("Started with %s" % label)
	_update_slots_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			toast_label.visible = false

	_tick_respawn_queue(_weak_respawn_queue, delta, Enemy.EnemyKind.WEAK)
	_tick_respawn_queue(_tank_respawn_queue, delta, Enemy.EnemyKind.TANK)


func _tick_respawn_queue(queue: Array[float], delta: float, kind: Enemy.EnemyKind) -> void:
	for i in range(queue.size() - 1, -1, -1):
		queue[i] -= delta
		if queue[i] <= 0.0:
			queue.remove_at(i)
			_spawn_enemy(kind)
			_update_info_label()


func _spawn_initial_enemies() -> void:
	for child in enemies_root.get_children():
		child.queue_free()
	for child in projectiles_root.get_children():
		child.queue_free()
	for child in fx_root.get_children():
		child.queue_free()
	_weak_respawn_queue.clear()
	_tank_respawn_queue.clear()

	for i in range(TARGET_WEAK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.WEAK)
	for i in range(TARGET_TANK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.TANK)
	_update_info_label()


func _spawn_enemy(kind: Enemy.EnemyKind) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.setup(kind, player, ARENA_HALF_SIZE)
	enemy.global_position = _pick_spawn_position(kind)
	enemy.died.connect(_on_enemy_died)
	enemies_root.add_child(enemy)


func _pick_spawn_position(kind: Enemy.EnemyKind) -> Vector2:
	var min_dist := 340.0 if kind == Enemy.EnemyKind.TANK else 240.0
	var pad := 48.0
	for _attempt in range(24):
		var pos := Vector2(
			randf_range(-ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
			randf_range(-ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
		)
		if pos.distance_to(player.global_position) >= min_dist:
			return pos
	var dir := -player.global_position.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	return Vector2(
		clampf(dir.x * 520.0, -ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
		clampf(dir.y * 360.0, -ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
	)


func _on_enemy_died(enemy: Enemy) -> void:
	if enemy.kind == Enemy.EnemyKind.TANK:
		_tank_respawn_queue.append(TANK_RESPAWN_DELAY)
	else:
		_weak_respawn_queue.append(WEAK_RESPAWN_DELAY)
	_update_info_label()


func _on_player_hp_changed(current_hp: float, max_hp: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = current_hp
	hp_label.text = "HP  %d / %d" % [int(ceil(current_hp)), int(max_hp)]


func _on_player_died() -> void:
	get_tree().paused = true
	game_over_panel.visible = true


func _on_debug_level_pressed() -> void:
	GameState.grant_level_up()
	_show_toast("Level %d  (Level-Up UI arrives in Step 3)" % GameState.level)


func _on_debug_equip_pressed(spell_id: String) -> void:
	var result: String = GameState.equip_or_toggle_debug_spell(spell_id)
	var spell: SpellData = SpellRegistry.get_spell(spell_id)
	var label: String = spell.display_name if spell != null else spell_id
	if result == "equipped":
		_show_toast("Equipped %s" % label)
	elif result == "removed":
		_show_toast("Removed %s" % label)
	else:
		_show_toast("All 4 active slots are full")


func _on_restart_pressed() -> void:
	_begin_new_run()


func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_label.visible = true
	_toast_timer = 1.8


func _update_info_label() -> void:
	var weak_count := 0
	var tank_count := 0
	for node in enemies_root.get_children():
		if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
			if (node as Enemy).kind == Enemy.EnemyKind.TANK:
				tank_count += 1
			else:
				weak_count += 1
	info_label.text = "Level: %d   |   Enemies: %d weak, %d tank" % [GameState.level, weak_count, tank_count]


func _update_slots_ui() -> void:
	var parts: Array[String] = []
	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var sid: String = GameState.active_slots[i]
		if sid == "":
			parts.append("[ - ]")
		else:
			var s: SpellData = SpellRegistry.get_spell(sid)
			parts.append("[ %s ]" % (s.display_name if s != null else sid))
	active_slots_label.text = "Active: " + " ".join(parts)

	for raw_id in _debug_buttons.keys():
		var sid: String = str(raw_id)
		var btn: Button = _debug_buttons[sid]
		var s: SpellData = SpellRegistry.get_spell(sid)
		var name_text: String = s.display_name if s != null else sid
		if GameState.has_active_spell(sid):
			btn.text = "✓ " + name_text
		else:
			btn.text = name_text
