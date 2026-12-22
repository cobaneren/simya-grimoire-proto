extends Node2D

## Main game & 10-layer pixel-art rendering controller:
## - Dedicated 480x270 low-resolution WorldViewport integer-scaled 3x (1440x810).
## - Y-sorted world plane containing handcrafted 3/4 props, Wizard, 4 Enemy
##   families (WEAK, FAST, TANK, ELITE), and faceted XP crystals.
## - Object-pooled PixelParticleSystem, GroundFX layer, Foreground canopy layer,
##   and retro-fantasy HUD with live elemental slot cooldown indicators.

const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")

const ARENA_HALF_SIZE := Vector2(352.0, 224.0) # 22x14 tiles of 32x32 in 480x270 space
const BASE_WEAK_ENEMIES := 7
const BASE_FAST_ENEMIES := 2
const TARGET_TANK_ENEMIES := 1
const TARGET_ELITE_ENEMIES := 1

const WEAK_RESPAWN_DELAY := 1.15
const FAST_RESPAWN_DELAY := 1.80
const TANK_RESPAWN_DELAY := 4.50
const ELITE_RESPAWN_DELAY := 7.50

@onready var world_viewport: SubViewport = $WorldCanvas/WorldViewportContainer/WorldViewport
@onready var arena_bg: ArenaBackground = $WorldCanvas/WorldViewportContainer/WorldViewport/ArenaBg
@onready var ground_fx_root: Node2D = $WorldCanvas/WorldViewportContainer/WorldViewport/GroundFX
@onready var y_sorted_world: Node2D = $WorldCanvas/WorldViewportContainer/WorldViewport/YSortedWorld
@onready var player: Player = $WorldCanvas/WorldViewportContainer/WorldViewport/YSortedWorld/Player
@onready var camera: Camera2D = $WorldCanvas/WorldViewportContainer/WorldViewport/YSortedWorld/Player/Camera2D
@onready var particle_pool: PixelParticleSystem = $WorldCanvas/WorldViewportContainer/WorldViewport/CombatEffects/ParticlePool
@onready var projectiles_root: Node2D = $WorldCanvas/WorldViewportContainer/WorldViewport/CombatEffects/Projectiles
@onready var fx_root: Node2D = $WorldCanvas/WorldViewportContainer/WorldViewport/CombatEffects/FX
@onready var foreground_root: Node2D = $WorldCanvas/WorldViewportContainer/WorldViewport/ForegroundEnv
@onready var spell_caster: SpellCaster = $SpellCaster
@onready var atmosphere: AtmosphereLayer = $Atmosphere

@onready var hp_icon: TextureRect = $HUD/TopLeft/VBox/HPRow/HPIcon
@onready var hp_bar: ProgressBar = $HUD/TopLeft/VBox/HPRow/HPBar
@onready var hp_label: Label = $HUD/TopLeft/VBox/HPRow/HPBar/HPLabel
@onready var xp_icon: TextureRect = $HUD/TopLeft/VBox/XPRow/XPIcon
@onready var xp_bar: ProgressBar = $HUD/TopLeft/VBox/XPRow/XPBar
@onready var xp_label: Label = $HUD/TopLeft/VBox/XPRow/XPBar/XPLabel
@onready var orb_icon: TextureRect = $HUD/TopLeft/VBox/StatusRow/OrbIcon
@onready var info_label: Label = $HUD/TopLeft/VBox/StatusRow/InfoLabel
@onready var active_slots_row: HBoxContainer = $HUD/TopLeft/VBox/ActiveSlotsRow
@onready var active_slots_label: Label = $HUD/TopLeft/VBox/ActiveSlotsLabel

@onready var grimoire_btn: Button = $HUD/TopRight/GrimoireButton
@onready var debug_toggle_btn: Button = $HUD/TopRight/DebugToggleButton
@onready var debug_pts_btn: Button = $HUD/TopRight/DebugBonusPtsButton
@onready var debug_level_btn: Button = $HUD/TopRight/DebugLevelButton
@onready var toast_label: Label = $HUD/ToastLabel
@onready var joystick: TouchJoystick = $HUD/VirtualJoystick

@onready var start_picker_panel: PanelContainer = $HUD/StartPickerPanel
@onready var start_picker_title: Label = $HUD/StartPickerPanel/Margin/VBox/Title
@onready var start_picker_sub: Label = $HUD/StartPickerPanel/Margin/VBox/Subtitle
@onready var pick_fire_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickFireBtn
@onready var pick_water_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWaterBtn
@onready var pick_earth_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickEarthBtn
@onready var pick_wind_btn: Button = $HUD/StartPickerPanel/Margin/VBox/ElementsRow/PickWindBtn
@onready var level_up_ui: LevelUpUI = $HUD/LevelUpUI
@onready var game_over_panel: PanelContainer = $HUD/GameOverPanel
@onready var game_over_title: Label = $HUD/GameOverPanel/VBox/Title
@onready var restart_button: Button = $HUD/GameOverPanel/VBox/RestartButton

var _weak_respawn_queue: Array[float] = []
var _fast_respawn_queue: Array[float] = []
var _tank_respawn_queue: Array[float] = []
var _elite_respawn_queue: Array[float] = []

var _toast_timer: float = 0.0
var _shake_strength: float = 0.0
var _last_hp: float = 100.0
var _debug_open: bool = false
var _hitstop_active: bool = false
var _ui_pulse: float = 0.0

var _hud_slot_panels: Array[PanelContainer] = []
var _hud_slot_icons: Array[TextureRect] = []
var _hud_slot_badges: Array[Label] = []
var _hud_slot_cd_veils: Array[ColorRect] = []
var _hud_slot_cd_bars: Array[ColorRect] = []
var _hud_reserve_badge: Label = null
var _hud_reserve_pips: Array[ColorRect] = []


func _ready() -> void:
	randomize()
	arena_bg.half_size = ARENA_HALF_SIZE
	arena_bg.rebuild_all(y_sorted_world, foreground_root)

	_build_hud_spell_slots()
	_apply_dark_fantasy_theme()

	player.arena_half_size = ARENA_HALF_SIZE
	player.joystick = joystick
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(_on_player_died)

	spell_caster.setup(player, y_sorted_world, projectiles_root, fx_root, ground_fx_root)

	camera.limit_left = int(-ARENA_HALF_SIZE.x - 40.0)
	camera.limit_right = int(ARENA_HALF_SIZE.x + 40.0)
	camera.limit_top = int(-ARENA_HALF_SIZE.y - 36.0)
	camera.limit_bottom = int(ARENA_HALF_SIZE.y + 36.0)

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


func _build_hud_spell_slots() -> void:
	for child in active_slots_row.get_children():
		child.queue_free()
	_hud_slot_panels.clear()
	_hud_slot_icons.clear()
	_hud_slot_badges.clear()
	_hud_slot_cd_veils.clear()
	_hud_slot_cd_bars.clear()
	_hud_reserve_pips.clear()

	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(62, 62)
		slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot.add_theme_stylebox_override("panel", UiTheme.pixel_box(UiTheme.PANEL_DARK, Color("#4a4338"), 6, 6, false, false))

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(50, 50)
		holder.clip_contents = true
		slot.add_child(holder)

		var icon := TextureRect.new()
		icon.texture = SpellIcons.get_icon("empty", PixelPipeline.UI_PIXEL_SCALE)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(icon)

		# Pixel-stepped dark cooldown sweep veil (shrinks downward as spell recharges)
		var cd_veil := ColorRect.new()
		cd_veil.color = Color(0.05, 0.06, 0.09, 0.68)
		cd_veil.position = Vector2.ZERO
		cd_veil.size = Vector2(50, 0)
		cd_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cd_veil)

		# Crisp 3px bottom elemental charge / readiness bar
		var cd_bar := ColorRect.new()
		cd_bar.color = Color("#b08d57")
		cd_bar.position = Vector2(1, 46)
		cd_bar.size = Vector2(0, 3)
		cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cd_bar)

		var lvl_lbl := Label.new()
		lvl_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		lvl_lbl.offset_left = -26
		lvl_lbl.offset_top = -1
		lvl_lbl.offset_right = -1
		lvl_lbl.offset_bottom = 14
		lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiTheme.style_heading(lvl_lbl, 10, UiTheme.TEXT_GOLD)
		holder.add_child(lvl_lbl)

		active_slots_row.add_child(slot)
		_hud_slot_panels.append(slot)
		_hud_slot_icons.append(icon)
		_hud_slot_badges.append(lvl_lbl)
		_hud_slot_cd_veils.append(cd_veil)
		_hud_slot_cd_bars.append(cd_bar)

	# Reserve resource indicator pill beside the 4 active slots
	var res_panel := PanelContainer.new()
	res_panel.custom_minimum_size = Vector2(66, 62)
	res_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	res_panel.add_theme_stylebox_override("panel", UiTheme.pixel_box(UiTheme.PANEL_DARK, Color("#6e5a3c"), 6, 6, false, false))
	var res_vb := VBoxContainer.new()
	res_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	res_vb.add_theme_constant_override("separation", 6)
	res_panel.add_child(res_vb)

	_hud_reserve_badge = Label.new()
	_hud_reserve_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_reserve_badge.text = "RES 0"
	UiTheme.style_heading(_hud_reserve_badge, 11, UiTheme.TEXT_MUTED)
	res_vb.add_child(_hud_reserve_badge)

	var pip_row := HBoxContainer.new()
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_row.add_theme_constant_override("separation", 5)
	res_vb.add_child(pip_row)
	for _p in range(GameState.MAX_RESERVE_SLOTS):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(9, 9)
		pip.color = Color("#2a2e3b")
		pip_row.add_child(pip)
		_hud_reserve_pips.append(pip)

	active_slots_row.add_child(res_panel)


func _apply_dark_fantasy_theme() -> void:
	hp_icon.texture = SpellIcons.get_icon("heart", PixelPipeline.UI_PIXEL_SCALE)
	hp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	xp_icon.texture = SpellIcons.get_icon("xp_crystal", PixelPipeline.UI_PIXEL_SCALE)
	xp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	orb_icon.texture = SpellIcons.get_icon("alchemy_orb", PixelPipeline.UI_PIXEL_SCALE)
	orb_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	UiTheme.apply_bar(hp_bar, Color("#c83e37"), UiTheme.BORDER_BRONZE)
	UiTheme.apply_bar(xp_bar, Color("#3aa6b8"), UiTheme.BORDER_BRONZE)
	UiTheme.style_label(hp_label, 12, UiTheme.TEXT_CREAM)
	UiTheme.style_label(xp_label, 11, Color("#e4f6fa"))
	UiTheme.style_label(info_label, 13, UiTheme.TEXT_CREAM)

	toast_label.add_theme_stylebox_override("normal", UiTheme.toast_box())
	UiTheme.style_heading(toast_label, 15, UiTheme.TEXT_GOLD)

	start_picker_panel.add_theme_stylebox_override("panel", UiTheme.panel_box())
	level_up_ui.add_theme_stylebox_override("panel", UiTheme.panel_box())
	game_over_panel.add_theme_stylebox_override("panel", UiTheme.panel_box())

	UiTheme.style_heading(start_picker_title, 22, UiTheme.TEXT_GOLD)
	UiTheme.style_label(start_picker_sub, 13, UiTheme.TEXT_MUTED)
	UiTheme.style_heading(game_over_title, 22, Color("#e66a5c"))

	UiTheme.apply_button(grimoire_btn, UiTheme.BORDER_BRONZE, 10, 6, 13, true)
	grimoire_btn.icon = SpellIcons.get_icon("grimoire", 2)

	UiTheme.apply_button(debug_toggle_btn, Color("#6e6454"), 4, 4, 11, true)
	debug_toggle_btn.icon = SpellIcons.get_icon("debug", 2)

	UiTheme.apply_button(debug_pts_btn, Color("#8f7852"), 8, 5, 12, true)
	UiTheme.apply_button(debug_level_btn, Color("#8f7852"), 8, 5, 12, true)
	UiTheme.apply_button(restart_button, UiTheme.BORDER_BRONZE, 14, 8, 15, true)

	_style_start_element_btn(pick_fire_btn, "fire")
	_style_start_element_btn(pick_water_btn, "water")
	_style_start_element_btn(pick_earth_btn, "earth")
	_style_start_element_btn(pick_wind_btn, "wind")


func _style_start_element_btn(btn: Button, spell_id: String) -> void:
	var frame_col: Color = SpellIcons.get_frame_color(spell_id)
	UiTheme.apply_button(btn, frame_col, 8, 8, 13, true)
	btn.icon = SpellIcons.get_icon(spell_id, PixelPipeline.UI_PIXEL_SCALE)


func _on_debug_toggle_pressed() -> void:
	_debug_open = not _debug_open
	debug_pts_btn.visible = _debug_open
	debug_level_btn.visible = _debug_open
	UiTheme.apply_button(
		debug_toggle_btn,
		UiTheme.TEXT_GOLD if _debug_open else Color("#6e6454"),
		4, 4, 11, true
	)
	_update_stats_ui()


func _begin_new_run() -> void:
	GameState.reset_run()
	player.reset_for_run()
	_last_hp = player.max_hp
	spell_caster.reset_cooldowns()
	if particle_pool != null:
		particle_pool.clear_all()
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
	_ui_pulse += delta
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			toast_label.visible = false

	# Pixel-snapped virtual camera shake (never subpixel!)
	if _shake_strength > 0.15:
		camera.offset = Vector2(
			roundf(randf_range(-_shake_strength, _shake_strength)),
			roundf(randf_range(-_shake_strength, _shake_strength))
		)
		_shake_strength = maxf(0.0, _shake_strength - delta * 12.0)
	else:
		_shake_strength = 0.0
		camera.offset = Vector2.ZERO

	_update_hud_cooldowns()

	_tick_respawn_queue(_weak_respawn_queue, delta, Enemy.EnemyKind.WEAK)
	_tick_respawn_queue(_fast_respawn_queue, delta, Enemy.EnemyKind.FAST)
	_tick_respawn_queue(_tank_respawn_queue, delta, Enemy.EnemyKind.TANK)
	_tick_respawn_queue(_elite_respawn_queue, delta, Enemy.EnemyKind.ELITE)


func _update_hud_cooldowns() -> void:
	if spell_caster == null:
		return
	var step_px: float = float(PixelPipeline.UI_PIXEL_SCALE)
	for i in range(GameState.MAX_ACTIVE_SLOTS):
		if i >= _hud_slot_cd_veils.size():
			break
		var sid: String = GameState.active_slots[i]
		var veil: ColorRect = _hud_slot_cd_veils[i]
		var bar: ColorRect = _hud_slot_cd_bars[i]
		if sid == "":
			veil.visible = false
			bar.visible = false
			continue

		var ratio: float = spell_caster.get_slot_cooldown_ratio(i)
		var fcol: Color = SpellIcons.get_frame_color(sid)
		var is_merged: bool = SpellIcons.is_merged_spell(sid)
		bar.visible = true

		if ratio < 0.0:
			# Persistent orbiting / following spell active aura indicator
			veil.visible = false
			bar.size.x = 48.0
			var p: float = 0.5 + 0.5 * sin(_ui_pulse * 4.5 + float(i))
			bar.color = Color("#9b5cff").lerp(Color("#ffd25e"), p)
		elif ratio > 0.005:
			veil.visible = true
			var h: float = floor((46.0 * ratio) / step_px) * step_px
			veil.size = Vector2(50.0, clampf(h, step_px, 46.0))
			bar.size.x = floor((48.0 * (1.0 - ratio)) / step_px) * step_px
			bar.color = Color("#ffd25e") if is_merged else fcol
		else:
			veil.visible = false
			bar.size.x = 48.0
			bar.color = Color("#ffe68a") if is_merged else fcol.lightened(0.28)


func _tick_respawn_queue(queue: Array[float], delta: float, kind: Enemy.EnemyKind) -> void:
	for i in range(queue.size() - 1, -1, -1):
		queue[i] -= delta
		if queue[i] <= 0.0:
			queue.remove_at(i)
			_spawn_enemy(kind)
			_update_stats_ui()


func _spawn_initial_enemies() -> void:
	for child in y_sorted_world.get_children():
		if child is Enemy or child is XpGem:
			child.queue_free()
	for child in ground_fx_root.get_children():
		child.queue_free()
	for child in projectiles_root.get_children():
		child.queue_free()
	for child in fx_root.get_children():
		child.queue_free()

	_weak_respawn_queue.clear()
	_fast_respawn_queue.clear()
	_tank_respawn_queue.clear()
	_elite_respawn_queue.clear()

	for _i in range(BASE_WEAK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.WEAK)
	for _i in range(BASE_FAST_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.FAST)
	for _i in range(TARGET_TANK_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.TANK)
	for _i in range(TARGET_ELITE_ENEMIES):
		_spawn_enemy(Enemy.EnemyKind.ELITE)
	_update_stats_ui()


func _spawn_enemy(kind: Enemy.EnemyKind) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.setup(kind, player, ARENA_HALF_SIZE, GameState.wave, fx_root)
	enemy.global_position = _pick_spawn_position(kind)
	enemy.died.connect(_on_enemy_died)
	y_sorted_world.add_child(enemy)


func _pick_spawn_position(kind: Enemy.EnemyKind) -> Vector2:
	var min_dist: float = 135.0 if (kind in [Enemy.EnemyKind.TANK, Enemy.EnemyKind.ELITE]) else 92.0
	var pad: float = 20.0
	for _attempt in range(28):
		var pos := Vector2(
			randf_range(-ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
			randf_range(-ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
		)
		if pos.distance_to(player.global_position) >= min_dist:
			return PixelPipeline.snap_pos(pos)
	var dir: Vector2 = -player.global_position.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	return PixelPipeline.snap_pos(Vector2(
		clampf(dir.x * 190.0, -ARENA_HALF_SIZE.x + pad, ARENA_HALF_SIZE.x - pad),
		clampf(dir.y * 140.0, -ARENA_HALF_SIZE.y + pad, ARENA_HALF_SIZE.y - pad)
	))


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
	var gem_color := Color(0.32, 0.88, 1.0)
	var gem_r: float = 7.0
	if enemy.kind == Enemy.EnemyKind.TANK:
		gem_color = Color("#b86cff")
		gem_r = 11.0
		_shake_strength = maxf(_shake_strength, 3.0)
		_trigger_hitstop(0.035)
	elif enemy.kind == Enemy.EnemyKind.ELITE:
		gem_color = Color("#ffd25e")
		gem_r = 11.0
		_shake_strength = maxf(_shake_strength, 2.5)
		_trigger_hitstop(0.030)
	elif enemy.kind == Enemy.EnemyKind.FAST:
		gem_color = Color(1.0, 0.78, 0.25)
		gem_r = 8.0
	gem.setup(enemy.global_position, enemy.xp_reward, player, gem_color, gem_r)
	gem.collected.connect(_on_xp_collected)
	y_sorted_world.add_child(gem)

	var wave_up: bool = GameState.record_kill()
	if wave_up:
		_show_toast("WAVE %d" % GameState.wave)
		if GameState.wave <= 6:
			_weak_respawn_queue.append(0.8)
			_fast_respawn_queue.append(1.2)

	match enemy.kind:
		Enemy.EnemyKind.TANK:
			_tank_respawn_queue.append(TANK_RESPAWN_DELAY)
		Enemy.EnemyKind.ELITE:
			_elite_respawn_queue.append(ELITE_RESPAWN_DELAY)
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
		_shake_strength = maxf(_shake_strength, 2.5)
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
	_show_toast("+5 SYNTHESIS PTS")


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

	if GameState.points > 0:
		grimoire_btn.text = "GRIMOIRE (%d)" % GameState.points
		UiTheme.apply_button(grimoire_btn, UiTheme.TEXT_GOLD, 10, 6, 13, true)
	else:
		grimoire_btn.text = "GRIMOIRE"
		UiTheme.apply_button(grimoire_btn, UiTheme.BORDER_BRONZE, 10, 6, 13, true)

	if _debug_open:
		var weak_count := 0
		var fast_count := 0
		var tank_count := 0
		var elite_count := 0
		for node in y_sorted_world.get_children():
			if node is Enemy and is_instance_valid(node) and not (node as Enemy).is_dead():
				match (node as Enemy).kind:
					Enemy.EnemyKind.TANK: tank_count += 1
					Enemy.EnemyKind.ELITE: elite_count += 1
					Enemy.EnemyKind.FAST: fast_count += 1
					_: weak_count += 1
		info_label.text = "LV %d  •  WAVE %d  •  KILLS %d  •  PTS %d  (%dW %dF %dT %dE)" % [
			GameState.level, GameState.wave, GameState.kills, GameState.points,
			weak_count, fast_count, tank_count, elite_count
		]
	else:
		info_label.text = "LV %d  •  WAVE %d  •  PTS %d" % [
			GameState.level, GameState.wave, GameState.points
		]


func _update_slots_ui() -> void:
	var parts: Array[String] = []
	for i in range(GameState.MAX_ACTIVE_SLOTS):
		var sid: String = GameState.active_slots[i]
		if sid == "":
			parts.append("[ - ]")
			if i < _hud_slot_panels.size():
				_hud_slot_panels[i].add_theme_stylebox_override(
					"panel", UiTheme.pixel_box(UiTheme.PANEL_DARK, Color("#4a4338"), 6, 6, false, false)
				)
				_hud_slot_icons[i].texture = SpellIcons.get_icon("empty", PixelPipeline.UI_PIXEL_SCALE)
				_hud_slot_badges[i].text = ""
				_hud_slot_panels[i].tooltip_text = "Empty Active Slot"
		else:
			var sname: String = GameState.get_spell_display_name(sid)
			var slvl: int = GameState.get_spell_level(sid)
			var is_merged: bool = SpellIcons.is_merged_spell(sid)
			parts.append("[ %s ]" % sname)
			if i < _hud_slot_panels.size():
				var fcol: Color = SpellIcons.get_frame_color(sid)
				var scol: Color = SpellIcons.get_frame_stud_color(sid) if is_merged else Color(0, 0, 0, 0)
				var bg: Color = Color("#211b2b") if is_merged else UiTheme.PANEL_BG
				_hud_slot_panels[i].add_theme_stylebox_override(
					"panel", UiTheme.pixel_box(bg, fcol, 6, 6, true, is_merged, UiTheme.INNER_SHADOW, scol)
				)
				_hud_slot_icons[i].texture = SpellIcons.get_icon(sid, PixelPipeline.UI_PIXEL_SCALE)
				_hud_slot_badges[i].text = "L%d" % slvl
				_hud_slot_badges[i].add_theme_color_override(
					"font_color",
					UiTheme.TEXT_GOLD if slvl >= 2 else UiTheme.TEXT_CREAM
				)
				_hud_slot_panels[i].tooltip_text = "%s (Lv %d)" % [sname, slvl]

	var res_count: int = GameState.get_reserve_count()
	for p in range(_hud_reserve_pips.size()):
		_hud_reserve_pips[p].color = Color("#e9c46a") if p < res_count else Color("#2a2e3b")
	if _hud_reserve_badge != null:
		_hud_reserve_badge.text = "RES %d" % res_count

	active_slots_label.text = "%s   •   Res %d/%d" % [
		" ".join(parts), res_count, GameState.MAX_RESERVE_SLOTS
	]
