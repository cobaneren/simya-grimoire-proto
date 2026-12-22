extends Node2D

## Main prototype scene controller with dark-fantasy HUD styling,
## collapsible debug controls, XP gem drops, escalating waves,
## micro screen-shake, and brief hitstop on heavy kills.

const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")

const ARENA_HALF_SIZE := Vector2(900.0, 550.0)
const BASE_WEAK_ENEMIES := 7
const BASE_FAST_ENEMIES := 2
const TARGET_TANK_ENEMIES := 1
const WEAK_RESPAWN_DELAY := 1.15
const FAST_RESPAWN_DELAY := 1.8
const TANK_RESPAWN_DELAY := 4.5

@onready var arena_bg: ArenaBackground = $ArenaBg
@onready var pickups_root: Node2D = $Pickups
@onready var enemies_root: Node2D = $Enemies
@onready var projectiles_root: Node2D = $Projectiles
@onready var fx_root: Node2D = $FX
@onready var player: Player = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var spell_caster: SpellCaster = $SpellCaster
@onready var atmosphere: AtmosphereLayer = $Atmosphere

@onready var hp_bar: ProgressBar = $HUD/TopLeft/VBox/HPBar
@onready var hp_label: Label = $HUD/TopLeft/VBox/HPBar/HPLabel
@onready var xp_bar: ProgressBar = $HUD/TopLeft/VBox/XPBar
@onready var xp_label: Label = $HUD/TopLeft/VBox/XPBar/XPLabel
@onready var info_label: Label = $HUD/TopLeft/VBox/InfoLabel
@onready var active_slots_label: Label = $HUD/TopLeft/VBox/ActiveSlotsLabel
@onready var grimoire_btn: Button = $HUD/TopRight/GrimoireButton
@onready var debug_toggle_btn: Button = $HUD/TopRight/DebugToggleButton
@onready var debug_pts_btn: Button = $HUD/TopRight/DebugBonusPtsButton
@onready var debug_level_btn: Button = $HUD/TopRight/DebugLevelButton
@onready var toast_label: Label = $HUD/ToastLabel
@onready var joystick: TouchJoystick = $HUD/VirtualJoystick
@onready var start_picker_panel: PanelContainer = $HUD/StartPickerPanel
@onready var pick_fire_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickFireBtn
@onready var pick_water_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWaterBtn
@onready var pick_earth_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickEarthBtn
@onready var pick_wind_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWindBtn
@onready var level_up_ui: LevelUpUI = $HUD/LevelUpUI
@onready var game_over_panel: PanelContainer = $HUD/GameOverPanel
@onready var restart_button: Button = $HUD/GameOverPanel/VBox/RestartButton

var _weak_respawn_queue: Array[float] = []
var _fast_respawn_queue: Array[float] = []
var _tank_respawn_queue: Array[float] = []
var _toast_timer: float = 0.0
var _shake_strength: float = 0.0
var _last_hp: float = 100.0
var _debug_open: bool = false
var _hitstop_active: bool = false


func _ready() -> void:
	randomize()
	arena_bg.half_size = ARENA_HALF_SIZE
	arena_bg.queue_redraw()

	_apply_dark_fantasy_theme()

	player.arena_half_size = ARENA_HALF_SIZE
	player.joystick = joystick
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(_on_player_died)

	spell_caster.setup(player, enemies_root, projectiles_root, fx_root)

	camera.limit_left = int(-ARENA_HALF_SIZE.x - 80.0)
	camera.limit_right = int(ARENA_HALF_SIZE.x + 80.0)
	camera.limit_top = int(-ARENA_HALF_SIZE.y - 80.0)
	camera.limit_bottom = int(ARENA_HALF_SIZE.y + 80.0)

	grimoire_btn.pressed.connect(_on_grimoire_pressed)
	debug_toggle_btn.pressed.connect(_on_debug_toggle_pressed)
	debug_pts_btn.pressed.connect(_on_debug_bonus_pts_pressed)
	debug_level_btn.pressed.connect(_on_debug_level_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	game_over_panel.visible = false
	toast_label.visible = false

	pick_fire_btn.pressed.connect(_on_start_element_picked.bind("fire"))
	pick_water_btn.pressed.connect(_on_start_element_picked.bind("water"))
	pick_earth_btn.pressed.connect(_on_start_element_picked.bind("earth"))
	pick_wind_btn.pressed.connect(_on_start_element_picked.bind("wind"))

	GameState.slots_changed.connect(_update_slots_ui)
	GameState.stats_changed.connect(_update_stats_ui)
	GameState.screen_shake_requested.connect(_on_screen_shake_requested)

	_begin_new_run()


func _apply_dark_fantasy_theme() -> void:
	UiTheme.apply_bar(hp_bar, Color(0.68, 0.20, 0.18, 0.95))
	UiTheme.apply_bar(xp_bar, Color(0.24, 0.68, 0.78, 0.95))

	start_picker_panel.add_theme_stylebox_override("panel", UiTheme.panel_box())
	level_up_ui.add_theme_stylebox_override("panel", UiTheme.panel_box())
	game_over_panel.add_theme_stylebox_override("panel", UiTheme.panel_box())

	UiTheme.apply_button(grimoire_btn)
	UiTheme.apply_button(debug_toggle_btn, Color(0.36, 0.36, 0.38, 0.65))
	UiTheme.apply_button(debug_pts_btn, Color(0.42, 0.38, 0.28, 0.72))
	UiTheme.apply_button(debug_level_btn, Color(0.42, 0.38, 0.28, 0.72))
	UiTheme.apply_button(restart_button)

	UiTheme.apply_button(pick_fire_btn, Color(0.86, 0.34, 0.18, 0.9))
	UiTheme.apply_button(pick_water_btn, Color(0.26, 0.64, 0.88, 0.9))
	UiTheme.apply_button(pick_earth_btn, Color(0.44, 0.68, 0.34, 0.9))
	UiTheme.apply_button(pick_wind_btn, Color(0.84, 0.76, 0.34, 0.9))


func _on_debug_toggle_pressed() -> void:
	_debug_open = not _debug_open
	debug_pts_btn.visible = _debug_open
	debug_level_btn.visible = _debug_open


func _begin_new_run() -> void:
	GameState.reset_run()
	player.reset_for_run()
	_last_hp = player.max_hp
	spell_caster.reset_cooldowns()
	game_over_panel.visible = false
	level_up_ui.visible = false
	_shake_strength = 0.0
	camera.offset = Vector2.ZERO
	_on_player_hp_changed(player.current_hp, player.max_hp)
	_spawn_initial_enemies()
	_update_stats_ui()
	_update_slots_ui()

	start_picker_panel.visible = true
	get_tree().paused = true


func _on_start_element_picked(spell_id: String) -> void:
	GameState.add_starting_spell(spell_id)
	start_picker_panel.visible = false
	get_tree().paused = false
	_show_toast("Started with %s" % GameState.get_spell_display_name(spell_id))
	_update_slots_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			toast_label.visible = false

	if _shake_strength > 0.1:
		camera.offset = Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
		_shake_strength = maxf(0.0, _shake_strength - delta * 28.0)
	else:
		_shake_strength = 0.0
		camera.offset = Vector2.ZERO

	_tick_respawn_queue(_weak_respawn_queue, delta, Enemy.EnemyKind.WEAK)
	_tick_respawn_queue(_fast_respawn_queue, delta, Enemy.EnemyKind.FAST)
	_tick_respawn_queue(_tank_respawn_queue, delta, Enemy.EnemyKind.TANK)


func _tick_respawn_queue(queue: Array[float], delta: float, kind: Enemy.EnemyKind) -> void:
	for i in range(queue.size() - 1, -1, -1):
		queue[i] -= delta
		if queue[i] <= 0.0:
			queue.remove_at(i)
			_spawn_enemy(kind)
			_update_stats_ui()


func _spawn_initial_enemies() -> void:
	for child in pickups_root.get_children():
		child.queue_free()
	for child in enemies_root.get_children():
		child.queue_free()
	for child in projectiles_root.get_children():
		child.queue_free()
	for child in fx_root.get_children():
		child.queue_free()
	_weak_respawn_queue.clear()
	_fast_respawn_queue.clear()
	_tank_respawn_queue.clear()

	for i in range(BASE_WEAK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.WEAK)
	for i in range(BASE_FAST_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.FAST)
	for i in range(TARGET_TANK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.TANK)
	_update_stats_ui()


func _spawn_enemy(kind: Enemy.EnemyKind) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.setup(kind, player, ARENA_HALF_SIZE, GameState.wave, fx_root)
	enemy.global_position = _pick_spawn_position(kind)
	enemy.died.connect(_on_enemy_died)
	enemies_root.add_child(enemy)


func _pick_spawn_position(kind: Enemy.EnemyKind) -> Vector2:
	var min_dist: float = 340.0 if kind == Enemy.EnemyKind.TANK else 240.0
	var pad: float = 48.0
	for _attempt in range(24):
		var pos := Vector2(
			randf_range(-ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
			randf_range(-ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
		)
		if pos.distance_to(player.global_position) >= min_dist:
			return pos
	var dir: Vector2 = -player.global_position.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	return Vector2(
		clampf(dir.x * 520.0, -ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
		clampf(dir.y * 360.0, -ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
	)


func _trigger_hitstop(duration: float) -> void:
	if _hitstop_active or get_tree().paused:
		return
	_hitstop_active = true
	Engine.time_scale = 0.05
	var t := get_tree().create_timer(duration, true, false, true)
	t.timeout.connect(func():
		Engine.time_scale = 1.0
		_hitstop_active = false
	)


func _on_enemy_died(enemy: Enemy) -> void:
	var gem := XpGem.new()
	var gem_color: Color = Color(0.32, 0.88, 1.0)
	var gem_r: float = 7.0
	if enemy.kind == Enemy.EnemyKind.TANK:
		gem_color = Color(0.84, 0.45, 1.0)
		gem_r = 11.0
		_shake_strength = maxf(_shake_strength, 8.0)
		_trigger_hitstop(0.035)
	elif enemy.kind == Enemy.EnemyKind.FAST:
		gem_color = Color(1.0, 0.78, 0.25)
		gem_r = 8.0
	gem.setup(enemy.global_position, enemy.xp_reward, player, gem_color, gem_r)
	gem.collected.connect(_on_xp_collected)
	pickups_root.add_child(gem)

	var wave_up: bool = GameState.record_kill()
	if wave_up:
		_show_toast("Wave %d" % GameState.wave)
		if GameState.wave <= 6:
			_weak_respawn_queue.append(0.8)
			_fast_respawn_queue.append(1.2)

	match enemy.kind:
		Enemy.EnemyKind.TANK:
			_tank_respawn_queue.append(TANK_RESPAWN_DELAY)
		Enemy.EnemyKind.FAST:
			_fast_respawn_queue.append(FAST_RESPAWN_DELAY)
		_:
			_weak_respawn_queue.append(WEAK_RESPAWN_DELAY)

	_update_stats_ui()


func _on_xp_collected(amount: int) -> void:
	var leveled: bool = GameState.add_xp(amount)
	if leveled and not start_picker_panel.visible and not game_over_panel.visible:
		level_up_ui.open_panel()


func _on_screen_shake_requested(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)


func _on_player_hp_changed(current_hp: float, max_hp: float) -> void:
	if current_hp < _last_hp:
		_shake_strength = maxf(_shake_strength, 6.5)
		if atmosphere != null:
			atmosphere.trigger_damage_flash()
	_last_hp = current_hp
	if atmosphere != null:
		atmosphere.set_hp_ratio(current_hp / maxf(1.0, max_hp))
	hp_bar.max_value = max_hp
	hp_bar.value = current_hp
	hp_label.text = "HP  %d / %d" % [int(ceil(current_hp)), int(max_hp)]


func _on_player_died() -> void:
	level_up_ui.visible = false
	get_tree().paused = true
	game_over_panel.visible = true


func _on_grimoire_pressed() -> void:
	if start_picker_panel.visible or game_over_panel.visible:
		return
	level_up_ui.open_panel()


func _on_debug_bonus_pts_pressed() -> void:
	if start_picker_panel.visible or game_over_panel.visible:
		return
	GameState.grant_bonus_points(5)
	_show_toast("+5 synthesis points")


func _on_debug_level_pressed() -> void:
	if start_picker_panel.visible or game_over_panel.visible:
		return
	GameState.grant_level_up()
	level_up_ui.open_panel()


func _on_restart_pressed() -> void:
	_begin_new_run()


func _show_toast(message: String) -> void:
	toast_label.text = message
	toast_label.visible = true
	_toast_timer = 1.8


func _update_stats_ui() -> void:
	xp_bar.max_value = maxf(1.0, float(GameState.xp_to_next))
	xp_bar.value = float(GameState.xp)
	xp_label.text = "XP  %d / %d" % [GameState.xp, GameState.xp_to_next]

	if _debug_open:
		var weak_count := 0
		var fast_count := 0
		var tank_count := 0
		for node in enemies_root.get_children():
			if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
				match (node as Enemy).kind:
					Enemy.EnemyKind.TANK:
						tank_count += 1
					Enemy.EnemyKind.FAST:
						fast_count += 1
					_:
						weak_count += 1
		info_label.text = "Lv %d  •  Wave %d  •  Kills %d  •  Pts %d  (%dw %df %dt)" % [
			GameState.level, GameState.wave, GameState.kills, GameState.points,
			weak_count, fast_count, tank_count
		]
	else:
		info_label.text = "Lv %d  •  Wave %d  •  Pts %d" % [
			GameState.level, GameState.wave, GameState.points
		]


func _update_slots_ui() -> void:
	var parts: Array[String] = []
	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var sid: String = GameState.active_slots[i]
		if sid == "":
			parts.append("[ - ]")
		else:
			parts.append("[ %s ]" % GameState.get_spell_display_name(sid))
	active_slots_label.text = "%s   •   Res %d/%d" % [
		" ".join(parts), GameState.get_reserve_count(), GameState.MAX_RESERVE_SLOTS
	]
