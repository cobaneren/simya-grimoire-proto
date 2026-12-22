extends CharacterBody2D
class_name Player

## Simple, colorful Eastward-inspired retro pixel-art wizard rendered via offscreen
## pixel-art matrices at the exact same virtual pixel density as Step 1 (PIXEL_SCALE = 4).
## Grounded 1:2 head-to-body retro-RPG proportions (~24x32 virtual pixels),
## crisp dark charcoal outlines (#18141c), minimal 2-pixel vertical eyes under the hat brim,
## and pixel-snapped keyframe animations (Idle 4f, Walk 4f, Cast 5f).
## Walking only (no dash). Uses WASD/Arrows on PC and virtual joystick on mobile.

signal hp_changed(current_hp: float, max_hp: float)
signal died

const PIXEL_SCALE: int = 4
const GRID_W: int = 28
const GRID_H: int = 32

# Palette (crisp dark charcoal outline, vibrant focal colors)
const PALETTE: Dictionary = {
	".": Color(0.0, 0.0, 0.0, 0.0),
	"O": Color("#18141c"), # crisp dark charcoal outline (never #000000)
	"B": Color("#2e6bd9"), # cobalt/slate blue hat main
	"b": Color("#1f4da6"), # cobalt hat shadow
	"H": Color("#5c96f2"), # cobalt hat highlight
	"G": Color("#c9a24b"), # muted gold hat band
	"g": Color("#8f6f2d"), # gold band shadow
	"Y": Color("#e9c46a"), # mustard ochre coat / buckle highlight
	"y": Color("#bfa04b"), # mustard ochre shadow
	"R": Color("#d94e41"), # terracotta red tunic/coat
	"r": Color("#a3352b"), # terracotta shadow
	"T": Color("#2a9d8f"), # vibrant teal patchwork/scarf
	"t": Color("#1d7066"), # teal shadow
	"S": Color("#e0be99"), # warm skin cheek under brim
	"s": Color("#b38e6d"), # skin shadow directly under brim
	"D": Color("#2b2d3b"), # dark trousers
	"d": Color("#1e202b"), # trousers shadow
	"K": Color("#6e4730"), # brown boots
	"k": Color("#4a2e1e"), # boot shadow
	"W": Color("#7d5233"), # straight wooden staff
	"w": Color("#a8744c"), # wood highlight
	"E": Color("#ff9f1c"), # glowing ember crystal mid
	"e": Color("#ffd166"), # glowing ember crystal bright
	"C": Color("#fff7cc"), # glowing ember core
	"M": Color("#5ef2ff"), # arcane cast flare cyan
}

@export var move_speed: float = 240.0
@export var max_hp: float = 100.0
@export var radius: float = 20.0
@export var invuln_duration: float = 0.55

var current_hp: float = 100.0
var facing: Vector2 = Vector2.RIGHT
var arena_half_size: Vector2 = Vector2(900.0, 550.0)
var joystick: TouchJoystick = null

var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0
var _is_moving: bool = false
var _move_vec: Vector2 = Vector2.ZERO
var _facing_sign: float = 1.0 # +1 right, -1 left

# Keyframe animation state
var _idle_frames: Array[ImageTexture] = []
var _walk_frames: Array[ImageTexture] = []
var _cast_frames: Array[ImageTexture] = []

var _anim_state: String = "idle" # "idle", "walk", "cast"
var _anim_timer: float = 0.0
var _anim_index: int = 0
var _cast_timer: float = 0.0
const CAST_TOTAL_DURATION: float = 0.30 # 5 snappy frames @ 0.06s each

var _orb_light: PointLight2D = null


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_build_all_keyframes()

	# Warm glowing ember PointLight2D anchored to the staff tip
	_orb_light = PointLight2D.new()
	_orb_light.texture = VfxTex.glow_tex()
	_orb_light.texture_scale = 2.1
	_orb_light.color = Color("#ffcf75")
	_orb_light.energy = 0.58
	_orb_light.position = Vector2(28.0, -34.0)
	add_child(_orb_light)

	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func trigger_cast_recoil(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		if dir.x < -0.1:
			_facing_sign = -1.0
		elif dir.x > 0.1:
			_facing_sign = 1.0
	_cast_timer = CAST_TOTAL_DURATION
	_anim_state = "cast"
	_anim_index = 0
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)

	_move_vec = _read_input_vector()
	_is_moving = _move_vec.length_squared() > 0.001
	if _is_moving:
		facing = _move_vec.normalized()
		if _cast_timer <= 0.0:
			if _move_vec.x < -0.05:
				_facing_sign = -1.0
			elif _move_vec.x > 0.05:
				_facing_sign = 1.0

	velocity = _move_vec * move_speed
	move_and_slide()

	var limit_x: float = arena_half_size.x - radius - 4.0
	var limit_y: float = arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)

	_update_keyframe_anim(delta)
	queue_redraw()


func _update_keyframe_anim(delta: float) -> void:
	if _cast_timer > 0.0:
		_cast_timer = maxf(0.0, _cast_timer - delta)
		_anim_state = "cast"
		var progress: float = 1.0 - (_cast_timer / CAST_TOTAL_DURATION)
		_anim_index = clampi(int(progress * float(_cast_frames.size())), 0, _cast_frames.size() - 1)
	elif _is_moving:
		if _anim_state != "walk":
			_anim_state = "walk"
			_anim_timer = 0.0
			_anim_index = 0
		_anim_timer += delta
		var frame_dur: float = 0.11 # snappy 4-frame retro RPG stride (~9 FPS)
		if _anim_timer >= frame_dur:
			_anim_timer -= frame_dur
			_anim_index = (_anim_index + 1) % _walk_frames.size()
	else:
		if _anim_state != "idle":
			_anim_state = "idle"
			_anim_timer = 0.0
			_anim_index = 0
		_anim_timer += delta
		var frame_dur: float = 0.28 # calm 4-frame idle breath & crystal pulse
		if _anim_timer >= frame_dur:
			_anim_timer -= frame_dur
			_anim_index = (_anim_index + 1) % _idle_frames.size()

	# Update staff tip PointLight2D to follow current keyframe
	if _orb_light != null:
		var tip_px := Vector2(8.0, -9.0) # virtual pixels from foot pivot
		var energy: float = 0.56
		if _anim_state == "cast":
			match _anim_index:
				0:
					tip_px = Vector2(4.0, -10.0)
					energy = 0.72
				1:
					tip_px = Vector2(5.0, -11.0)
					energy = 0.95
				2:
					tip_px = Vector2(13.0, -10.0)
					energy = 1.35
				3:
					tip_px = Vector2(11.0, -9.0)
					energy = 0.95
				_:
					tip_px = Vector2(9.0, -9.0)
					energy = 0.68
		elif _anim_state == "idle":
			energy = 0.68 if (_anim_index == 1 or _anim_index == 2) else 0.52
		_orb_light.position = Vector2(tip_px.x * _facing_sign * float(PIXEL_SCALE), tip_px.y * float(PIXEL_SCALE))
		_orb_light.energy = energy


func _read_input_vector() -> Vector2:
	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var joy := Vector2.ZERO
	if joystick != null:
		joy = joystick.direction
	var combined: Vector2 = kb + joy
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func take_damage(amount: float) -> void:
	if _invuln_timer > 0.0 or current_hp <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_invuln_timer = invuln_duration
	_flash_timer = 0.14
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		died.emit()


func reset_for_run() -> void:
	global_position = Vector2.ZERO
	velocity = Vector2.ZERO
	current_hp = max_hp
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_anim_state = "idle"
	_anim_timer = 0.0
	_anim_index = 0
	_cast_timer = 0.0
	_facing_sign = 1.0
	facing = Vector2.RIGHT
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _draw() -> void:
	var tex: ImageTexture = _get_current_frame()
	if tex == null:
		return

	# Grounded soft dark elliptical blob shadow directly beneath the boots
	var is_passing_bounce: bool = (_anim_state == "walk" and (_anim_index == 1 or _anim_index == 3))
	var shadow_rx: float = 19.0 if is_passing_bounce else 22.0
	var shadow_ry: float = 7.2 if is_passing_bounce else 8.4
	_draw_grounded_shadow(Vector2(0.0, 17.0), shadow_rx, shadow_ry)

	# Pixel-snapped draw at exact PIXEL_SCALE = 4, mirrored horizontally for left/right
	var world_w: float = float(GRID_W * PIXEL_SCALE)
	var world_h: float = float(GRID_H * PIXEL_SCALE)

	# Anchor boots (virtual y = 30) to local y = +18, character center at virtual x = 12
	var anchor_x: float = 12.0 * float(PIXEL_SCALE)
	var anchor_y: float = 30.0 * float(PIXEL_SCALE)
	var pivot := Vector2(0.0, 18.0)

	var mod_col: Color = Color(2.1, 1.95, 1.85, 1.0) if _flash_timer > 0.0 else Color.WHITE

	var xform := Transform2D(0.0, pivot)
	xform = xform * Transform2D(0.0, Vector2(_facing_sign, 1.0), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(xform)
	draw_texture_rect(tex, Rect2(-anchor_x, -anchor_y, world_w, world_h), false, mod_col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_grounded_shadow(center: Vector2, rx: float, ry: float) -> void:
	var layers: Array[Array] = [
		[1.16, 0.14],
		[0.95, 0.25],
		[0.70, 0.34],
	]
	for layer in layers:
		var m: float = float(layer[0])
		var a: float = float(layer[1])
		var pts := PackedVector2Array()
		for i in range(20):
			var ang: float = (TAU / 20.0) * i
			pts.append(center + Vector2(cos(ang) * rx * m, sin(ang) * ry * m))
		draw_colored_polygon(pts, Color(0.04, 0.05, 0.08, a))


func _get_current_frame() -> ImageTexture:
	match _anim_state:
		"cast":
			if _cast_frames.size() > 0:
				return _cast_frames[clampi(_anim_index, 0, _cast_frames.size() - 1)]
		"walk":
			if _walk_frames.size() > 0:
				return _walk_frames[clampi(_anim_index, 0, _walk_frames.size() - 1)]
		_:
			if _idle_frames.size() > 0:
				return _idle_frames[clampi(_anim_index, 0, _idle_frames.size() - 1)]
	return null


func _build_all_keyframes() -> void:
	_idle_frames.clear()
	_walk_frames.clear()
	_cast_frames.clear()

	# 4 Idle frames: subtle breathing bob (dy=0,0,1,0) & crystal ember pulse (0,1,2,1)
	_idle_frames.append(_render_wizard_frame(0, 0, 0, 0, 0, 0, 0))
	_idle_frames.append(_render_wizard_frame(0, 0, 0, 0, 0, 1, 0))
	_idle_frames.append(_render_wizard_frame(1, 0, 0, 0, 0, 2, 0))
	_idle_frames.append(_render_wizard_frame(0, 0, 0, 0, 0, 1, 0))

	# 4 Walk frames:
	# 0 = stride A (front foot fwd, back foot back, slight lean)
	# 1 = passing bounce (+1px upward)
	# 2 = stride B (feet swapped, slight lean)
	# 3 = passing bounce (+1px upward)
	_walk_frames.append(_render_wizard_frame(0, 1, 1, 0, 0, 1, 1))
	_walk_frames.append(_render_wizard_frame(-1, 0, 2, 0, 0, 0, 0))
	_walk_frames.append(_render_wizard_frame(0, 1, 3, 0, 0, 1, -1))
	_walk_frames.append(_render_wizard_frame(-1, 0, 2, 0, 0, 0, 0))

	# 5 Cast / Attack frames:
	# 0 = anticipation pull-back
	# 1 = wind-up peak + bright charge
	# 2 = crisp forward staff thrust + arcane flare
	# 3 = thrust hold / recoil
	# 4 = recovery back to ready
	_cast_frames.append(_render_wizard_frame(0, -1, 0, -3, -1, 2, -1))
	_cast_frames.append(_render_wizard_frame(1, -1, 0, -2, -2, 3, -1))
	_cast_frames.append(_render_wizard_frame(0, 1, 1, 4, -1, 4, 1))
	_cast_frames.append(_render_wizard_frame(0, 1, 0, 2, 0, 3, 0))
	_cast_frames.append(_render_wizard_frame(0, 0, 0, 1, 0, 1, 0))


func _render_wizard_frame(
	body_dy: int,
	lean_x: int,
	walk_pose: int,
	staff_dx: int,
	staff_dy: int,
	orb_stage: int,
	arm_swing: int
) -> ImageTexture:
	# Offscreen 28x32 pixel grid (character body centered around x=12, boots bottom at y=30)
	var grid: Array[String] = []
	for _y in range(GRID_H):
		grid.append(".".repeat(GRID_W))

	var bx: int = 12 + lean_x
	var by: int = body_dy

	# 1. Grounded dark trousers & distinct stepping boots (rows 23..30)
	match walk_pose:
		1:
			# Stride A: back boot trailing left (lifted 1px), front boot stepping forward right
			_put_rect(grid, bx - 5, 24, 3, 2, "d")
			_put_rect(grid, bx - 6, 26, 4, 3, "k")
			_put_rect(grid, bx + 1, 24, 3, 3, "D")
			_put_rect(grid, bx + 2, 27, 4, 3, "K")
		2:
			# Passing frame: legs crossing near center, lifted 1px for crisp upward bounce
			_put_rect(grid, bx - 2, 23, 2, 3, "d")
			_put_rect(grid, bx - 2, 26, 3, 3, "k")
			_put_rect(grid, bx + 0, 23, 3, 3, "D")
			_put_rect(grid, bx + 0, 26, 4, 3, "K")
		3:
			# Stride B: back boot stepping forward right, front boot trailing left (lifted 1px)
			_put_rect(grid, bx + 1, 24, 3, 3, "d")
			_put_rect(grid, bx + 2, 27, 4, 3, "k")
			_put_rect(grid, bx - 4, 24, 3, 2, "D")
			_put_rect(grid, bx - 5, 26, 4, 3, "K")
		_:
			# Standing grounded stance (clear dark trousers + two sturdy brown boots)
			_put_rect(grid, bx - 3, 24, 3, 3, "d")
			_put_rect(grid, bx - 4, 27, 4, 3, "k")
			_put_rect(grid, bx + 1, 24, 3, 3, "D")
			_put_rect(grid, bx + 1, 27, 4, 3, "K")

	# 2. Back sleeve swinging slightly
	var back_arm_x: int = bx - 6 - arm_swing
	_put_rect(grid, back_arm_x, 18 + by, 2, 4, "r")
	_put_rect(grid, back_arm_x, 22 + by, 2, 2, "S")

	# 3. Tapered sturdy coat / tunic (rows 16..24, 1:2 head-to-body ratio, visible trouser split)
	# Upper shoulders (7px wide) -> waist (9px) -> flared coat flaps (11px) with dark trouser peek
	_put_rect(grid, bx - 3, 16 + by, 7, 2, "T") # vibrant teal collar/scarf
	_put_rect(grid, bx - 3, 16 + by, 2, 2, "t")

	# Main terracotta red tunic torso
	_put_rect(grid, bx - 4, 18 + by, 9, 4, "R")
	_put_rect(grid, bx - 4, 18 + by, 2, 4, "r")
	# Flared coat hem flaps (leaving dark trousers visible at center-bottom!)
	_put_rect(grid, bx - 5, 21 + by, 5, 3, "R")
	_put_rect(grid, bx - 5, 21 + by, 2, 3, "r")
	_put_rect(grid, bx + 1, 21 + by, 5, 3, "T")
	_put_rect(grid, bx + 1, 21 + by, 1, 3, "t")
	# Center trouser strip peeking cleanly between coat flaps
	_put_rect(grid, bx + 0, 22 + by, 1, 3, "D")

	# Mustard ochre belt/sash + warm patchwork pocket panel
	_put_rect(grid, bx - 4, 20 + by, 9, 1, "g")
	_put_rect(grid, bx - 1, 20 + by, 3, 1, "Y")
	_put_rect(grid, bx - 4, 21 + by, 3, 3, "Y")
	_put_rect(grid, bx - 4, 21 + by, 1, 3, "y")
	_put_rect(grid, bx + 2, 18 + by, 3, 2, "T")

	# 4. Minimal charming face under hat brim (rows 12..15 = 4-5px tall -> grounded 1:2 ratio)
	_put_rect(grid, bx - 3, 12 + by, 7, 4, "S")
	# Shadow strip directly beneath the hat brim
	_put_rect(grid, bx - 3, 12 + by, 7, 1, "s")
	_put_rect(grid, bx - 3, 12 + by, 1, 4, "s")
	# Two simple dark vertical pixel eyes peeking from the brim shadow (1x2 each)
	_put_px(grid, bx - 1, 13 + by, "O")
	_put_px(grid, bx - 1, 14 + by, "O")
	_put_px(grid, bx + 2, 13 + by, "O")
	_put_px(grid, bx + 2, 14 + by, "O")

	# 5. Slate/cobalt blue pointed hat (#2e6bd9) with muted gold band (rows 3..11)
	# Slightly curved brim (row 10..11)
	_put_rect(grid, bx - 7, 11 + by, 15, 1, "b")
	_put_rect(grid, bx - 6, 10 + by, 13, 1, "B")
	_put_rect(grid, bx + 2, 10 + by, 4, 1, "H")
	# Muted gold band (row 9) + bright buckle
	_put_rect(grid, bx - 4, 9 + by, 9, 1, "G")
	_put_rect(grid, bx - 4, 9 + by, 2, 1, "g")
	_put_px(grid, bx + 1, 9 + by, "Y")
	_put_px(grid, bx + 2, 9 + by, "Y")
	# Tapered pointed crown (rows 3..8) with gentle back-bent tip
	_put_rect(grid, bx - 4, 8 + by, 9, 1, "B")
	_put_rect(grid, bx - 4, 8 + by, 2, 1, "b")
	_put_px(grid, bx + 3, 8 + by, "H")

	_put_rect(grid, bx - 3, 7 + by, 7, 1, "B")
	_put_rect(grid, bx - 3, 7 + by, 2, 1, "b")
	_put_px(grid, bx + 2, 7 + by, "H")

	_put_rect(grid, bx - 3, 6 + by, 6, 1, "B")
	_put_rect(grid, bx - 3, 6 + by, 2, 1, "b")
	_put_px(grid, bx + 1, 6 + by, "H")

	_put_rect(grid, bx - 4, 5 + by, 6, 1, "B")
	_put_rect(grid, bx - 4, 5 + by, 2, 1, "b")

	_put_rect(grid, bx - 5, 4 + by, 5, 1, "B")
	_put_rect(grid, bx - 5, 4 + by, 2, 1, "b")

	_put_rect(grid, bx - 6, 3 + by, 3, 1, "b")
	_put_px(grid, bx - 4, 3 + by, "B")

	# 6. Front sleeve & hand gripping straight wooden staff
	var staff_x: int = bx + 7 + staff_dx + (arm_swing if staff_dx == 0 else 0)
	var staff_top_y: int = 11 + by + staff_dy
	var staff_bot_y: int = 29 + staff_dy
	var hand_x: int = clampi(staff_x - 1, bx + 3, GRID_W - 4)
	var hand_y: int = 20 + by + staff_dy

	# Front sleeve connecting shoulder to hand
	_put_rect(grid, bx + 3, 18 + by, maxi(2, hand_x - (bx + 3) + 1), 3, "R")
	_put_rect(grid, hand_x, hand_y, 2, 2, "S")

	# Straight wooden staff (2px wide: wood + highlight edge) + gold ferrule ring at top
	for sy in range(staff_top_y, mini(GRID_H - 1, staff_bot_y + 1)):
		_put_px(grid, staff_x, sy, "W")
		_put_px(grid, staff_x + 1, sy, "w")
	_put_px(grid, staff_x, staff_top_y, "g")
	_put_px(grid, staff_x + 1, staff_top_y, "G")

	# Small glowing ember/crystal tip perched above ferrule
	var orb_y: int = staff_top_y - 1
	_put_rect(grid, staff_x, orb_y - 1, 2, 2, "E")
	if orb_stage == 1:
		_put_px(grid, staff_x + 1, orb_y - 1, "e")
	elif orb_stage == 2:
		_put_px(grid, staff_x, orb_y - 1, "e")
		_put_px(grid, staff_x + 1, orb_y - 1, "C")
	elif orb_stage == 3:
		_put_rect(grid, staff_x - 1, orb_y - 2, 4, 3, "e")
		_put_rect(grid, staff_x, orb_y - 1, 2, 2, "C")
	elif orb_stage >= 4:
		# Crisp cast thrust flare
		_put_rect(grid, staff_x - 1, orb_y - 2, 4, 4, "M")
		_put_rect(grid, staff_x, orb_y - 1, 2, 2, "C")
		_put_px(grid, staff_x + 3, orb_y - 1, "e")
		_put_px(grid, staff_x + 1, orb_y - 3, "e")
		_put_px(grid, staff_x - 2, orb_y, "e")

	# Bake pixel matrix into RGBA8 Image with automatic 1px crisp dark charcoal outline (#18141c)
	return _bake_outlined_texture(grid, orb_stage >= 3)


func _put_px(grid: Array[String], x: int, y: int, ch: String) -> void:
	if x < 1 or x >= GRID_W - 1 or y < 1 or y >= GRID_H - 1:
		return
	var row: String = grid[y]
	grid[y] = row.substr(0, x) + ch + row.substr(x + 1)


func _put_rect(grid: Array[String], x: int, y: int, w: int, h: int, ch: String) -> void:
	for dy in range(h):
		for dx in range(w):
			_put_px(grid, x + dx, y + dy, ch)


func _bake_outlined_texture(grid: Array[String], glow_halo: bool) -> ImageTexture:
	var img := Image.create(GRID_W, GRID_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var outline_col: Color = PALETTE["O"]

	# Pass 1: 4-connected crisp 1px dark charcoal outline around all solid pixels
	# (skip outlining pure flare pixels M so magic glow stays luminous)
	for y in range(GRID_H):
		for x in range(GRID_W):
			if grid[y][x] != ".":
				continue
			var touches_solid: bool = false
			for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + offset.x
				var ny: int = y + offset.y
				if nx >= 0 and nx < GRID_W and ny >= 0 and ny < GRID_H:
					var nch: String = grid[ny][nx]
					if nch != "." and nch != "M":
						touches_solid = true
						break
			if touches_solid:
				img.set_pixel(x, y, outline_col)

	# Pass 2: Paint interior pixels from palette
	for y in range(GRID_H):
		for x in range(GRID_W):
			var ch: String = grid[y][x]
			if ch == ".":
				continue
			var col: Color = PALETTE.get(ch, outline_col)
			if glow_halo and ch == "M":
				col.a = 0.85
			img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)
