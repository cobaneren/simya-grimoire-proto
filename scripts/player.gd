extends CharacterBody2D
class_name Player

## Handcrafted Eastward-inspired retro-RPG Wizard rendered at native 1:1
## virtual pixel resolution (32x36 frame inside 480x270 WorldViewport).
## Design adherence:
## - Compact, grounded 1:2 head-to-body human RPG proportions (no oversized chibi head).
## - Plain blue pointed cloth wizard hat (NO stars, moons, bands, buckles, or runes).
## - Layered cloak & tunic in terracotta red, deep teal, muted ochre, and dark brown.
## - Dark slate trousers, small brown leather boots, two readable dark pixel eyes.
## - Straight plain wooden staff (NO glowing gem, ferrule, or ornamentation).
## - Sprite-aligned keyframe animations with normal-mapped CanvasTextures:
##   Idle (4f), Walking (6f), Casting (6f), Hurt (4f), Death (5f).

signal hp_changed(current_hp: float, max_hp: float)
signal died

const GRID_W: int = 32
const GRID_H: int = 36
const PIVOT_X: int = 15
const PIVOT_Y: int = 33

const PALETTE: Dictionary = {
	".": Color(0, 0, 0, 0),
	"O": Color("#17131d"), # crisp dark warm-charcoal outline
	# Plain blue cloth pointed wizard hat (4-shade fabric ramp, zero ornaments)
	"h": Color("#182f63"), # deep brim underside
	"b": Color("#214794"), # cobalt shadow fold
	"B": Color("#3268c9"), # cobalt main cloth
	"H": Color("#5d93eb"), # soft top-left cloth highlight
	# Face
	"s": Color("#b08868"), # brim shadow on brow
	"S": Color("#dfb995"), # warm skin
	# Layered cloak & tunic: terracotta red, teal, muted ochre, dark brown
	"r": Color("#8f2f24"), # terracotta shadow
	"R": Color("#c94a38"), # terracotta red tunic
	"E": Color("#e06b53"), # terracotta highlight
	"t": Color("#1b5e59"), # deep teal shadow
	"T": Color("#2b8f84"), # teal shoulder mantle / cloak
	"L": Color("#4ab0a2"), # teal cloth highlight
	"y": Color("#997235"), # muted ochre shadow
	"Y": Color("#cfa355"), # muted ochre hem / trim
	"m": Color("#362217"), # dark brown leather shadow
	"M": Color("#523626"), # dark brown belt / strap
	# Dark trousers & small brown boots
	"d": Color("#1b1e29"), # dark trousers shadow
	"D": Color("#282c3b"), # dark trousers
	"k": Color("#3d2518"), # boot shadow
	"K": Color("#613d28"), # small brown boots
	"c": Color("#7d5238"), # boot toe highlight
	# Plain straight wooden staff (ash/oak grain, zero gems or ferrules)
	"w": Color("#422818"), # wood dark edge
	"W": Color("#69432a"), # wood mid shaft
	"v": Color("#916341"), # wood highlight grain
}

@export var move_speed: float = 90.0 # 240 * 0.375 -> identical screen traversal speed in 480x270
@export var max_hp: float = 100.0
@export var radius: float = 7.5
@export var invuln_duration: float = 0.55

var current_hp: float = 100.0
var facing: Vector2 = Vector2.RIGHT
var arena_half_size: Vector2 = Vector2(352.0, 224.0)
var joystick: TouchJoystick = null

var _invuln_timer: float = 0.0
var _flash_timer: float = 0.0
var _is_moving: bool = false
var _move_vec: Vector2 = Vector2.ZERO
var _facing_sign: float = 1.0

# Keyframe banks: state_name -> Array[CanvasTexture]
static var _anims: Dictionary = {}

var _anim_state: String = "idle" # "idle"(4), "walk"(6), "cast"(6), "hurt"(4), "death"(5)
var _anim_timer: float = 0.0
var _anim_index: int = 0
var _cast_timer: float = 0.0
var _hurt_timer: float = 0.0
var _dying: bool = false
var _death_elapsed: float = 0.0

const CAST_DURATION: float = 0.33 # 6 frames @ 0.055s
const HURT_DURATION: float = 0.24 # 4 frames @ 0.060s
const DEATH_DURATION: float = 0.45 # 5 frames @ 0.090s

var _shadow_sprite: Sprite2D = null
var _body_sprite: Sprite2D = null
var _subtle_aura_light: PointLight2D = null


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_keyframes_built()

	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.texture = PixelPipeline.get_shadow_tex(8, 3)
	_shadow_sprite.position = Vector2(0.0, 1.0)
	_shadow_sprite.z_index = -1
	add_child(_shadow_sprite)

	_body_sprite = Sprite2D.new()
	_body_sprite.centered = false
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_body_sprite)

	# Very restrained cool-warm presence light so hero silhouette stays legible in deep corners
	_subtle_aura_light = PointLight2D.new()
	_subtle_aura_light.texture = PixelPipeline.get_light_tex(72)
	_subtle_aura_light.position = Vector2(0.0, -10.0)
	_subtle_aura_light.color = Color("#dce8ff")
	_subtle_aura_light.energy = 0.20
	_subtle_aura_light.height = 16.0
	_subtle_aura_light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(_subtle_aura_light)

	_sync_sprite()
	hp_changed.emit(current_hp, max_hp)


func get_anim_state() -> String:
	return _anim_state


static func get_state_frame_count(state_name: String) -> int:
	_ensure_keyframes_built()
	if _anims.has(state_name):
		return (_anims[state_name] as Array).size()
	return 0


func trigger_cast_recoil(dir: Vector2) -> void:
	if _dying:
		return
	if dir.length_squared() > 0.001:
		if dir.x < -0.1:
			_facing_sign = -1.0
		elif dir.x > 0.1:
			_facing_sign = 1.0
	if _hurt_timer <= 0.0:
		_cast_timer = CAST_DURATION
		_anim_state = "cast"
		_anim_index = 0
		_sync_sprite()


func _physics_process(delta: float) -> void:
	if _dying:
		_death_elapsed += delta
		var f: int = clampi(int((_death_elapsed / DEATH_DURATION) * 5.0), 0, 4)
		_anim_state = "death"
		_anim_index = f
		_sync_sprite()
		if _death_elapsed >= DEATH_DURATION:
			_dying = false
			died.emit()
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)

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

	# Keep Camera2D snapped to exact integer virtual pixels so tiles never shimmer
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.position = PixelPipeline.snap_pos(global_position) - global_position

	_update_keyframe_anim(delta)
	_sync_sprite()


func _update_keyframe_anim(delta: float) -> void:
	if _hurt_timer > 0.0:
		_anim_state = "hurt"
		var p: float = 1.0 - (_hurt_timer / HURT_DURATION)
		_anim_index = clampi(int(p * 4.0), 0, 3)
	elif _cast_timer > 0.0:
		_cast_timer = maxf(0.0, _cast_timer - delta)
		_anim_state = "cast"
		var p: float = 1.0 - (_cast_timer / CAST_DURATION)
		_anim_index = clampi(int(p * 6.0), 0, 5)
	elif _is_moving:
		if _anim_state != "walk":
			_anim_state = "walk"
			_anim_timer = 0.0
			_anim_index = 0
		_anim_timer += delta
		var dur: float = 0.085 # smooth 6-frame RPG walk cycle (~11.8 FPS)
		if _anim_timer >= dur:
			_anim_timer -= dur
			_anim_index = (_anim_index + 1) % 6
	else:
		if _anim_state != "idle":
			_anim_state = "idle"
			_anim_timer = 0.0
			_anim_index = 0
		_anim_timer += delta
		var dur: float = 0.26 # calm 4-frame idle breath
		if _anim_timer >= dur:
			_anim_timer -= dur
			_anim_index = (_anim_index + 1) % 4


func _sync_sprite() -> void:
	if _body_sprite == null:
		return
	var bank: Array = _anims.get(_anim_state, _anims.get("idle", []))
	if bank.is_empty():
		return
	var tex: CanvasTexture = bank[clampi(_anim_index, 0, bank.size() - 1)]
	_body_sprite.texture = tex
	var flip: bool = (_facing_sign < 0.0)
	_body_sprite.flip_h = flip
	var ox: int = (GRID_W - PIVOT_X) if flip else PIVOT_X
	# Snap visual sprite position strictly to the virtual pixel grid even while physics moves smoothly
	var snap_delta: Vector2 = PixelPipeline.snap_pos(global_position) - global_position
	_body_sprite.position = Vector2(float(-ox), float(-PIVOT_Y)) + snap_delta
	if _shadow_sprite != null:
		var lift: bool = (_anim_state == "walk" and (_anim_index == 2 or _anim_index == 5))
		_shadow_sprite.texture = PixelPipeline.get_shadow_tex(7 if lift else 8, 3)
		_shadow_sprite.position = Vector2(0.0, 1.0) + snap_delta

	if _flash_timer > 0.0:
		_body_sprite.modulate = Color(2.2, 1.85, 1.75, 1.0)
	else:
		_body_sprite.modulate = Color.WHITE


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
	if _dying or _invuln_timer > 0.0 or current_hp <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_invuln_timer = invuln_duration
	_flash_timer = 0.11
	_hurt_timer = HURT_DURATION
	_anim_state = "hurt"
	_anim_index = 0
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		_dying = true
		_death_elapsed = 0.0
		_anim_state = "death"
		_anim_index = 0
	_sync_sprite()


func reset_for_run() -> void:
	global_position = Vector2.ZERO
	velocity = Vector2.ZERO
	current_hp = max_hp
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_hurt_timer = 0.0
	_cast_timer = 0.0
	_dying = false
	_death_elapsed = 0.0
	_anim_state = "idle"
	_anim_timer = 0.0
	_anim_index = 0
	_facing_sign = 1.0
	facing = Vector2.RIGHT
	_sync_sprite()
	hp_changed.emit(current_hp, max_hp)


# ==============================================================================
# HANDCRAFTED KEYFRAME BUILDER (Idle 4f, Walk 6f, Cast 6f, Hurt 4f, Death 5f)
# ==============================================================================

static func _ensure_keyframes_built() -> void:
	if _anims.size() == 5:
		return
	_anims.clear()

	# 1. Idle (4 frames): grounded breathing & soft cloak/hat-tip settle
	_anims["idle"] = [
		_render_pose(0, 0, 0, 0, 0, 0, 0, false),
		_render_pose(0, 0, 0, 0, -1, 0, 1, false),
		_render_pose(1, 0, 0, 0, 0, 0, 1, false),
		_render_pose(0, 0, 0, 0, 0, 0, 0, false),
	]

	# 2. Walking (6 frames): full 6-phase retro RPG stride cycle
	# pose 1=contact A, 2=recoil A, 3=passing lift A, 4=contact B, 5=recoil B, 6=passing lift B
	_anims["walk"] = [
		_render_pose(0, 1, 1, 0, 0, 1, 1, false),
		_render_pose(1, 1, 2, 0, 1, 1, 0, false),
		_render_pose(-1, 0, 3, 0, -1, 0, 1, false),
		_render_pose(0, 1, 4, 0, 0, -1, -1, false),
		_render_pose(1, 1, 5, 0, 1, -1, 0, false),
		_render_pose(-1, 0, 6, 0, -1, 0, -1, false),
	]

	# 3. Casting (6 frames): draw back -> coil -> thrust -> hold -> recoil -> settle
	_anims["cast"] = [
		_render_pose(0, -1, 0, -2, -1, -1, -1, false),
		_render_pose(1, -1, 0, -3, -2, -1, -1, false),
		_render_pose(0, 1, 1, 4, -1, 1, 1, false),
		_render_pose(0, 1, 1, 3, -1, 1, 1, false),
		_render_pose(0, 0, 0, 2, 0, 0, 0, false),
		_render_pose(0, 0, 0, 1, 0, 0, 0, false),
	]

	# 4. Hurt (4 frames): flinch back -> crouch recoil -> brace -> recover
	_anims["hurt"] = [
		_render_pose(0, -2, 7, -2, -2, -1, -1, true),
		_render_pose(1, -2, 7, -1, -1, -1, -1, true),
		_render_pose(1, -1, 0, -1, 0, 0, 0, false),
		_render_pose(0, 0, 0, 0, 0, 0, 0, false),
	]

	# 5. Death (5 frames): stagger -> drop to knees -> staff falls -> collapse -> prone
	_anims["death"] = [
		_render_death_frame(0),
		_render_death_frame(1),
		_render_death_frame(2),
		_render_death_frame(3),
		_render_death_frame(4),
	]


static func _make_grid() -> Array[String]:
	var g: Array[String] = []
	for _y in range(GRID_H):
		g.append(".".repeat(GRID_W))
	return g


static func _put(g: Array[String], x: int, y: int, ch: String) -> void:
	if x < 1 or x >= GRID_W - 1 or y < 1 or y >= GRID_H - 1:
		return
	var row: String = g[y]
	g[y] = row.substr(0, x) + ch + row.substr(x + 1)


static func _rect(g: Array[String], x: int, y: int, w: int, h: int, ch: String) -> void:
	for dy in range(h):
		for dx in range(w):
			_put(g, x + dx, y + dy, ch)


static func _render_pose(
	body_dy: int,
	lean_x: int,
	leg_pose: int,
	staff_dx: int,
	staff_dy: int,
	arm_swing: int,
	cloak_sway: int,
	squint_eyes: bool
) -> CanvasTexture:
	var g: Array[String] = _make_grid()
	var bx: int = PIVOT_X + lean_x
	var by: int = body_dy

	# 1. Grounded dark slate trousers & small brown boots (rows 25..32)
	match leg_pose:
		1: # Contact A (right leg forward, left leg back)
			_rect(g, bx - 5, 26, 3, 3, "d")
			_rect(g, bx - 6, 29, 4, 3, "k")
			_rect(g, bx + 2, 26, 3, 4, "D")
			_rect(g, bx + 2, 30, 4, 3, "K")
			_put(g, bx + 5, 31, "c")
		2: # Down/recoil A
			_rect(g, bx - 4, 27, 3, 3, "d")
			_rect(g, bx - 5, 30, 4, 3, "k")
			_rect(g, bx + 1, 27, 3, 3, "D")
			_rect(g, bx + 2, 30, 4, 3, "K")
			_put(g, bx + 5, 31, "c")
		3: # Passing lift A
			_rect(g, bx - 2, 25, 3, 4, "d")
			_rect(g, bx - 2, 29, 3, 3, "k")
			_rect(g, bx + 0, 26, 3, 4, "D")
			_rect(g, bx + 0, 30, 4, 3, "K")
			_put(g, bx + 3, 31, "c")
		4: # Contact B (left leg forward, right leg back)
			_rect(g, bx + 2, 26, 3, 4, "d")
			_rect(g, bx + 2, 30, 4, 3, "k")
			_rect(g, bx - 4, 26, 3, 3, "D")
			_rect(g, bx - 5, 29, 4, 3, "K")
			_put(g, bx - 2, 30, "c")
		5: # Down/recoil B
			_rect(g, bx + 1, 27, 3, 3, "d")
			_rect(g, bx + 1, 30, 4, 3, "k")
			_rect(g, bx - 3, 27, 3, 3, "D")
			_rect(g, bx - 4, 30, 4, 3, "K")
		6: # Passing lift B
			_rect(g, bx + 0, 26, 3, 4, "d")
			_rect(g, bx + 0, 30, 4, 3, "k")
			_rect(g, bx - 2, 25, 3, 4, "D")
			_rect(g, bx - 2, 29, 4, 3, "K")
			_put(g, bx + 1, 30, "c")
		7: # Hurt braced stance
			_rect(g, bx - 5, 27, 3, 3, "d")
			_rect(g, bx - 6, 30, 4, 3, "k")
			_rect(g, bx + 2, 27, 3, 3, "D")
			_rect(g, bx + 2, 30, 4, 3, "K")
		_: # Grounded idle stance
			_rect(g, bx - 3, 26, 3, 4, "d")
			_rect(g, bx - 4, 30, 4, 3, "k")
			_rect(g, bx + 1, 26, 3, 4, "D")
			_rect(g, bx + 1, 30, 4, 3, "K")
			_put(g, bx + 4, 31, "c")

	# 2. Trailing teal cloak back hem & swinging back arm
	_rect(g, bx - 6 - cloak_sway, 21 + by, 3, 5, "t")
	var back_arm_x: int = bx - 6 - arm_swing
	_rect(g, back_arm_x, 19 + by, 2, 4, "r")
	_rect(g, back_arm_x, 23 + by, 2, 2, "S")

	# 3. Layered Tunic & Travel Cloak (rows 17..26 — grounded 1:2 ratio)
	# Terracotta tunic body
	_rect(g, bx - 4, 19 + by, 9, 6, "R")
	_rect(g, bx - 4, 19 + by, 2, 6, "r")
	_rect(g, bx + 2, 19 + by, 2, 3, "E")
	# Muted ochre layered lower tunic trim & split front flaps
	_rect(g, bx - 5, 24 + by, 5, 3, "Y")
	_rect(g, bx - 5, 24 + by, 2, 3, "y")
	_rect(g, bx + 1, 24 + by, 5, 3, "T")
	_put(g, bx + 1, 24 + by, "t")
	_rect(g, bx + 2, 26 + by, 4, 1, "Y")
	_put(g, bx, 25 + by, "D") # trouser peek between coat flaps

	# Dark brown leather belt & diagonal satchel strap
	_rect(g, bx - 4, 22 + by, 9, 2, "M")
	_rect(g, bx - 4, 23 + by, 9, 1, "m")
	_put(g, bx + 1, 22 + by, "Y")
	_put(g, bx - 1, 20 + by, "M")
	_put(g, bx, 21 + by, "M")

	# Layered deep-teal shoulder cape / mantle wrapping collar (rows 17..20)
	_rect(g, bx - 4, 17 + by, 9, 3, "T")
	_rect(g, bx - 4, 17 + by, 2, 3, "t")
	_rect(g, bx - 2, 17 + by, 4, 1, "L")
	_put(g, bx - 1, 20 + by, "T")
	_put(g, bx + 1, 20 + by, "T")

	# 4. Minimal expressive RPG face beneath hat brim (rows 13..16)
	_rect(g, bx - 3, 13 + by, 7, 4, "S")
	_rect(g, bx - 3, 13 + by, 7, 1, "s")
	_rect(g, bx - 3, 13 + by, 1, 4, "s")
	if squint_eyes:
		_put(g, bx - 1, 15 + by, "O")
		_put(g, bx, 14 + by, "O")
		_put(g, bx + 2, 14 + by, "O")
		_put(g, bx + 3, 15 + by, "O")
	else:
		# Two readable dark vertical pixel eyes
		_put(g, bx - 1, 14 + by, "O")
		_put(g, bx - 1, 15 + by, "O")
		_put(g, bx + 2, 14 + by, "O")
		_put(g, bx + 2, 15 + by, "O")

	# 5. Plain Blue Pointed Wizard Hat (rows 4..12 — NO bands, stars, moons, or buckles!)
	# Curved cloth brim (rows 11..12)
	_rect(g, bx - 7, 12 + by, 15, 1, "h")
	_rect(g, bx - 6, 11 + by, 13, 1, "B")
	_rect(g, bx - 6, 11 + by, 3, 1, "b")
	_rect(g, bx + 1, 11 + by, 5, 1, "H")
	# Natural cloth crease fold above brim (row 10 — pure blue cloth shadow, no band!)
	_rect(g, bx - 4, 10 + by, 9, 1, "b")
	_rect(g, bx - 1, 10 + by, 4, 1, "B")
	# Tapered cloth cone curving gently backward at tip (rows 4..9)
	_rect(g, bx - 4, 9 + by, 9, 1, "B")
	_rect(g, bx - 4, 9 + by, 2, 1, "b")
	_rect(g, bx + 2, 9 + by, 2, 1, "H")

	_rect(g, bx - 3, 8 + by, 7, 1, "B")
	_rect(g, bx - 3, 8 + by, 2, 1, "b")
	_put(g, bx + 2, 8 + by, "H")

	_rect(g, bx - 3, 7 + by, 6, 1, "B")
	_rect(g, bx - 3, 7 + by, 2, 1, "b")
	_put(g, bx + 1, 7 + by, "H")

	_rect(g, bx - 4, 6 + by, 5, 1, "B")
	_rect(g, bx - 4, 6 + by, 2, 1, "b")
	_put(g, bx, 6 + by, "H")

	_rect(g, bx - 5, 5 + by, 4, 1, "B")
	_rect(g, bx - 5, 5 + by, 2, 1, "b")

	_rect(g, bx - 6 + clampi(cloak_sway, -1, 1), 4 + by, 3, 1, "b")
	_put(g, bx - 5 + clampi(cloak_sway, -1, 1), 4 + by, "B")

	# 6. Front sleeve, hand, and Plain Straight Wooden Staff (NO gem or ornamentation!)
	var staff_x: int = clampi(bx + 7 + staff_dx + (arm_swing if staff_dx == 0 else 0), bx + 4, GRID_W - 4)
	var staff_top_y: int = 9 + by + staff_dy
	var staff_bot_y: int = 32 + mini(0, staff_dy)
	var hand_x: int = clampi(staff_x - 1, bx + 3, GRID_W - 5)
	var hand_y: int = 21 + by + staff_dy

	_rect(g, bx + 3, 19 + by, maxi(2, hand_x - (bx + 3) + 1), 3, "R")
	_put(g, bx + 3, 19 + by, "E")
	_rect(g, hand_x, hand_y, 2, 2, "S")

	# Plain straight hand-carved wooden staff (2px wide: highlight grain + dark wood edge)
	for sy in range(maxi(2, staff_top_y), mini(GRID_H - 2, staff_bot_y + 1)):
		if sy == hand_y or sy == hand_y + 1:
			continue
		_put(g, staff_x, sy, "v" if sy < staff_top_y + 6 else "W")
		_put(g, staff_x + 1, sy, "w")
	# Clean flat carved wood top bevel
	_put(g, staff_x, maxi(2, staff_top_y), "v")
	_put(g, staff_x + 1, maxi(2, staff_top_y), "W")

	return _bake_character_tex(g)


static func _render_death_frame(stage: int) -> CanvasTexture:
	if stage == 0:
		return _render_pose(2, -2, 7, -1, 1, -1, -1, true)
	var g: Array[String] = _make_grid()
	var bx: int = PIVOT_X
	if stage == 1:
		# Dropping to knees, head bowed
		_rect(g, bx - 4, 29, 8, 4, "d")
		_rect(g, bx - 5, 31, 4, 2, "k")
		_rect(g, bx + 2, 31, 4, 2, "K")
		_rect(g, bx - 4, 22, 9, 7, "R")
		_rect(g, bx - 4, 20, 9, 3, "T")
		_rect(g, bx - 4, 26, 9, 2, "Y")
		_rect(g, bx - 3, 17, 6, 3, "s")
		_rect(g, bx - 6, 15, 13, 2, "B")
		_rect(g, bx - 4, 11, 7, 4, "B")
		_rect(g, bx - 5, 9, 4, 2, "b")
		# Tilted wooden staff
		for i in range(14):
			_put(g, bx + 5 + i / 3, 18 + i, "W")
			_put(g, bx + 6 + i / 3, 18 + i, "w")
	elif stage == 2:
		# Pitching forward onto hands & knees, staff falling flat
		_rect(g, bx - 6, 29, 11, 4, "d")
		_rect(g, bx - 5, 24, 11, 6, "R")
		_rect(g, bx - 3, 23, 9, 3, "T")
		_rect(g, bx - 5, 28, 5, 2, "Y")
		_rect(g, bx + 2, 20, 9, 2, "B")
		_rect(g, bx + 1, 17, 7, 3, "B")
		_rect(g, bx - 1, 15, 4, 2, "b")
		_rect(g, bx + 3, 31, 13, 2, "W")
	elif stage == 3:
		# Collapsing prone in cloak
		_rect(g, bx - 8, 28, 15, 5, "T")
		_rect(g, bx - 7, 29, 12, 4, "R")
		_rect(g, bx - 8, 31, 4, 2, "k")
		_rect(g, bx + 4, 26, 8, 5, "B")
		_rect(g, bx + 5, 25, 6, 2, "H")
		_rect(g, bx + 2, 32, 14, 1, "W")
		_rect(g, bx + 2, 33, 14, 1, "w")
	else:
		# Resting fallen wizard & plain wooden staff on ground
		_rect(g, bx - 9, 29, 15, 4, "T")
		_rect(g, bx - 8, 30, 12, 3, "R")
		_rect(g, bx - 6, 31, 5, 2, "Y")
		_rect(g, bx - 10, 31, 3, 2, "k")
		_rect(g, bx + 4, 28, 9, 4, "B")
		_rect(g, bx + 5, 27, 6, 2, "H")
		_rect(g, bx + 1, 32, 15, 1, "v")
		_rect(g, bx + 1, 33, 15, 1, "w")
	return _bake_character_tex(g)


static func _bake_character_tex(grid: Array[String]) -> CanvasTexture:
	var img := Image.create(GRID_W, GRID_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline_col: Color = PALETTE["O"]

	for y in range(GRID_H):
		for x in range(GRID_W):
			if grid[y][x] != ".":
				continue
			var touches := false
			for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and nx < GRID_W and ny >= 0 and ny < GRID_H and grid[ny][nx] != ".":
					touches = true
					break
			if touches:
				img.set_pixel(x, y, outline_col)

	for y in range(GRID_H):
		for x in range(GRID_W):
			var ch: String = grid[y][x]
			if ch != ".":
				img.set_pixel(x, y, PALETTE.get(ch, outline_col))

	return PixelPipeline.make_canvas_tex(img, 1.55, false)
