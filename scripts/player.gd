extends CharacterBody2D
class_name Player

## Procedurally drawn & animated Chibi Wizard rendered directly in Canvas
## with crisp dark ink outlines (#0d0f14), high-saturation elemental patchwork cloak,
## oversized floppy bright blue pointed hat with gold band, glowing eyes, and crystal orb staff.
## Walking only (no dash). Uses WASD/Arrows on PC and virtual joystick on mobile.

signal hp_changed(current_hp: float, max_hp: float)
signal died

# Palette constants
const INK := Color("#0d0f14")
const HAT_BLUE := Color("#2b7cff")
const HAT_BLUE_SHADE := Color("#1c58c2")
const HAT_BLUE_HI := Color("#66a6ff")
const GOLD := Color("#ffb703")
const GOLD_HI := Color("#ffe066")
const CRIMSON := Color("#e63946")
const CRIMSON_SHADE := Color("#b52330")
const TEAL := Color("#2ec4b6")
const TEAL_SHADE := Color("#1c9186")
const MUSTARD_SHADE := Color("#cc8f00")
const BOOT_BROWN := Color("#6b4226")
const BOOT_SHADE := Color("#472a16")
const STAFF_WOOD := Color("#7a4b2a")
const STAFF_WOOD_HI := Color("#a86e44")
const ORB_CYAN := Color("#5ef2ff")
const ORB_CORE := Color("#f5ffff")
const EYE_GLOW := Color("#fff275")
const FACE_SHADOW := Color("#10121b")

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
var _walk_time: float = 0.0
var _idle_time: float = 0.0
var _blink_timer: float = 2.8
var _is_moving: bool = false
var _move_vec: Vector2 = Vector2.ZERO
var _facing_sign: float = 1.0 # +1 right, -1 left

# Locomotion squash/stretch & tilt
var _body_tilt: float = 0.0
var _bounce_y: float = 0.0
var _squash_x: float = 1.0
var _squash_y: float = 1.0

# Secondary spring physics (hat tip & cloak hem sway opposite to movement)
var _hat_sway: Vector2 = Vector2.ZERO
var _hat_sway_vel: Vector2 = Vector2.ZERO
var _hem_sway: float = 0.0
var _hem_sway_vel: float = 0.0
var _prev_velocity: Vector2 = Vector2.ZERO

# Cast animation (brief staff thrust + recoil + orb flare)
var _cast_timer: float = 0.0
const CAST_DURATION: float = 0.22
var _cast_dir: Vector2 = Vector2.RIGHT

var _orb_light: PointLight2D = null


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")
	z_index = 2

	# Subtle focal PointLight2D anchored to the staff's glowing crystal orb
	_orb_light = PointLight2D.new()
	_orb_light.texture = VfxTex.glow_tex()
	_orb_light.texture_scale = 2.3
	_orb_light.color = Color(0.55, 0.92, 1.0)
	_orb_light.energy = 0.65
	_orb_light.position = Vector2(22.0, -24.0)
	add_child(_orb_light)

	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func trigger_cast_recoil(dir: Vector2) -> void:
	_cast_timer = CAST_DURATION
	_cast_dir = dir.normalized() if dir.length_squared() > 0.001 else facing
	# Kick hat and hem slightly backward on cast impulse
	_hat_sway_vel += Vector2(-_cast_dir.x * 55.0, -24.0)
	_hem_sway_vel -= _cast_dir.x * 42.0


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _cast_timer > 0.0:
		_cast_timer = maxf(0.0, _cast_timer - delta)

	_move_vec = _read_input_vector()
	_is_moving = _move_vec.length_squared() > 0.001
	if _is_moving:
		facing = _move_vec.normalized()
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

	_update_procedural_anim(delta)
	_prev_velocity = velocity
	queue_redraw()


func _update_procedural_anim(delta: float) -> void:
	_idle_time += delta

	# Occasional quick blink
	_blink_timer -= delta
	if _blink_timer <= -0.11:
		_blink_timer = randf_range(2.4, 4.6)

	var accel_vec: Vector2 = (velocity - _prev_velocity) / maxf(0.001, delta)

	# 1. Idle breathing vs rhythmic walking bounce & squash/stretch
	if _is_moving:
		_walk_time += delta * 13.5
		var step_wave: float = absf(sin(_walk_time))
		_bounce_y = -step_wave * 8.5
		# Squash at foot contact, stretch at apex
		var target_sx: float = 1.0 + (0.11 if step_wave < 0.28 else -0.06)
		var target_sy: float = 1.0 + (step_wave * 0.12 - 0.07)
		_squash_x = lerpf(_squash_x, target_sx, clampf(delta * 18.0, 0.0, 1.0))
		_squash_y = lerpf(_squash_y, target_sy, clampf(delta * 18.0, 0.0, 1.0))
	else:
		var breath: float = sin(_idle_time * 3.2)
		_bounce_y = lerpf(_bounce_y, breath * 1.6, clampf(delta * 10.0, 0.0, 1.0))
		var target_sx: float = 1.0 - breath * 0.032
		var target_sy: float = 1.0 + breath * 0.042
		_squash_x = lerpf(_squash_x, target_sx, clampf(delta * 10.0, 0.0, 1.0))
		_squash_y = lerpf(_squash_y, target_sy, clampf(delta * 10.0, 0.0, 1.0))

	# 2. Slight body tilt in the movement direction
	var target_tilt: float = _move_vec.x * 0.14
	if _is_moving:
		target_tilt += sin(_walk_time) * 0.045
	_body_tilt = lerpf(_body_tilt, target_tilt, clampf(delta * 14.0, 0.0, 1.0))

	# 3. Secondary spring physics: floppy hat tip sways opposite to movement
	var hat_target := Vector2(-_move_vec.x * 11.0, -_move_vec.y * 4.5)
	if _is_moving:
		hat_target.y += sin(_walk_time * 2.0 - 0.6) * 2.5
	else:
		hat_target.x += sin(_idle_time * 2.1) * 1.6
	hat_target -= accel_vec * 0.004
	hat_target.x = clampf(hat_target.x, -15.0, 15.0)
	hat_target.y = clampf(hat_target.y, -9.0, 9.0)

	var hat_force: Vector2 = (hat_target - _hat_sway) * 135.0 - _hat_sway_vel * 10.5
	_hat_sway_vel += hat_force * delta
	_hat_sway += _hat_sway_vel * delta

	# Secondary spring physics: cloak hem sways opposite to horizontal movement
	var hem_target: float = -_move_vec.x * 7.5 - clampf(accel_vec.x * 0.0025, -4.0, 4.0)
	var hem_force: float = (hem_target - _hem_sway) * 150.0 - _hem_sway_vel * 11.5
	_hem_sway_vel += hem_force * delta
	_hem_sway += _hem_sway_vel * delta

	# 4. Update orb PointLight2D position & cast flare energy
	if _orb_light != null:
		var cast_flare: float = _get_cast_orb_flare()
		var orb_local: Vector2 = _compute_orb_position()
		_orb_light.position = orb_local
		_orb_light.energy = 0.62 + 0.12 * sin(_idle_time * 4.5) + cast_flare * 0.95
		_orb_light.texture_scale = 2.25 + cast_flare * 0.95


func _get_cast_thrust_and_recoil() -> float:
	# Returns +1.0 during brief forward thrust, dips to -0.45 during recoil, then settles to 0.0
	if _cast_timer <= 0.0:
		return 0.0
	var p: float = 1.0 - (_cast_timer / CAST_DURATION)
	if p < 0.30:
		return sin((p / 0.30) * PI * 0.5)
	elif p < 0.65:
		var t: float = (p - 0.30) / 0.35
		return lerpf(1.0, -0.45, t)
	else:
		var t: float = (p - 0.65) / 0.35
		return lerpf(-0.45, 0.0, t)


func _get_cast_orb_flare() -> float:
	if _cast_timer <= 0.0:
		return 0.0
	return clampf(_cast_timer / CAST_DURATION, 0.0, 1.0)


func _compute_orb_position() -> Vector2:
	var thrust: float = _get_cast_thrust_and_recoil()
	var staff_x: float = _facing_sign * (21.0 + thrust * 9.5)
	var staff_y: float = -24.0 + _bounce_y - thrust * 3.0
	return Vector2(staff_x, staff_y)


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
	_flash_timer = 0.16
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		died.emit()


func reset_for_run() -> void:
	global_position = Vector2.ZERO
	velocity = Vector2.ZERO
	_prev_velocity = Vector2.ZERO
	current_hp = max_hp
	_invuln_timer = 0.0
	_flash_timer = 0.0
	_walk_time = 0.0
	_idle_time = 0.0
	_body_tilt = 0.0
	_bounce_y = 0.0
	_squash_x = 1.0
	_squash_y = 1.0
	_hat_sway = Vector2.ZERO
	_hat_sway_vel = Vector2.ZERO
	_hem_sway = 0.0
	_hem_sway_vel = 0.0
	_cast_timer = 0.0
	_facing_sign = 1.0
	facing = Vector2.RIGHT
	hp_changed.emit(current_hp, max_hp)
	queue_redraw()


func _tint(col: Color) -> Color:
	if _flash_timer > 0.0:
		var f: float = clampf(_flash_timer / 0.14, 0.0, 1.0)
		return col.lerp(Color(1.0, 0.96, 0.88), f * 0.85)
	return col


func _draw_poly_inked(pts: PackedVector2Array, fill: Color, outline_w: float = 2.8) -> void:
	draw_colored_polygon(pts, _tint(fill))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, INK, outline_w, true)


func _draw_ellipse_inked(center: Vector2, rx: float, ry: float, fill: Color, outline_w: float = 2.6, segs: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a: float = (TAU / float(segs)) * i
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	_draw_poly_inked(pts, fill, outline_w)


func _draw() -> void:
	# 1. Grounded soft dark elliptical blob shadow directly under the feet
	var shadow_scale: float = clampf(1.0 + _bounce_y * 0.018, 0.72, 1.04)
	_draw_soft_shadow(Vector2(0.0, 16.5), 21.0 * shadow_scale, 8.2 * shadow_scale)

	# Transform character body around ground pivot (0, 16) with bounce, squash/stretch, tilt, and horizontal flip
	var pivot := Vector2(0.0, 16.0 + _bounce_y)
	var xform := Transform2D(0.0, pivot)
	xform = xform * Transform2D(_body_tilt, Vector2.ZERO)
	xform = xform * Transform2D(0.0, Vector2(_squash_x * _facing_sign, _squash_y), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(xform)

	# Convert world-space sways into flipped local character space
	var local_hat_sway := Vector2(_hat_sway.x * _facing_sign, _hat_sway.y)
	var local_hem_sway: float = _hem_sway * _facing_sign
	var thrust: float = _get_cast_thrust_and_recoil()
	var cast_flare: float = _get_cast_orb_flare()

	# 2. Tiny stepping feet (drawn in local space relative to ground pivot y = 0)
	_draw_feet()

	# 3. Back arm sleeve
	_draw_back_sleeve()

	# 4. Colorful patchwork cloak (crimson, teal, mustard gold) with swaying hem & stitch seams
	_draw_patchwork_cloak(local_hem_sway)

	# 5. Shadowed head & glowing bright eyes under hat brim
	_draw_head_and_eyes()

	# 6. Oversized floppy bright blue pointed hat with gold band & spring-swaying tip
	_draw_floppy_hat(local_hat_sway)

	# 7. Front hand & wooden staff with glowing crystal orb (thrust + recoil on cast)
	_draw_staff_and_hand(thrust, cast_flare)

	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_soft_shadow(center: Vector2, rx: float, ry: float) -> void:
	# Layered radial ellipses create a smooth soft-edged blob shadow directly in Canvas
	var layers: Array[Array] = [
		[1.18, 0.14],
		[0.98, 0.24],
		[0.74, 0.34],
	]
	for layer in layers:
		var m: float = float(layer[0])
		var a: float = float(layer[1])
		var pts := PackedVector2Array()
		for i in range(24):
			var ang: float = (TAU / 24.0) * i
			pts.append(center + Vector2(cos(ang) * rx * m, sin(ang) * ry * m))
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, a))


func _draw_feet() -> void:
	var stride_back: float = 0.0
	var lift_back: float = 0.0
	var stride_front: float = 0.0
	var lift_front: float = 0.0

	if _is_moving:
		var s: float = sin(_walk_time)
		stride_front = s * 6.5
		lift_front = maxf(0.0, cos(_walk_time)) * 4.5
		stride_back = -s * 6.5
		lift_back = maxf(0.0, -cos(_walk_time)) * 4.5

	# Back boot
	_draw_ellipse_inked(Vector2(-5.5 + stride_back, -3.0 - lift_back), 5.6, 3.6, BOOT_SHADE, 2.5, 14)
	# Front boot
	_draw_ellipse_inked(Vector2(5.5 + stride_front, -2.5 - lift_front), 5.8, 3.8, BOOT_BROWN, 2.6, 14)


func _draw_back_sleeve() -> void:
	var swing: float = sin(_walk_time) * 3.0 if _is_moving else 0.0
	var pts := PackedVector2Array([
		Vector2(-9.0, -24.0),
		Vector2(-17.5 - swing * 0.4, -13.0),
		Vector2(-12.5 - swing * 0.4, -8.5),
		Vector2(-6.5, -15.0),
	])
	_draw_poly_inked(pts, CRIMSON_SHADE, 2.6)
	# Tiny sleeve cuff
	_draw_ellipse_inked(Vector2(-15.0 - swing * 0.4, -10.5), 3.2, 2.6, GOLD, 2.2, 12)


func _draw_patchwork_cloak(hem_sway: float) -> void:
	var sw: float = clampf(hem_sway, -8.0, 8.0)

	# Full outer cloak silhouette (crimson base)
	var cloak := PackedVector2Array([
		Vector2(-10.5, -26.0),
		Vector2(10.5, -26.0),
		Vector2(15.5 + sw * 0.55, -14.0),
		Vector2(17.5 + sw, -4.5),
		Vector2(5.0 + sw * 0.85, -3.0),
		Vector2(-6.5 + sw * 0.85, -3.5),
		Vector2(-16.5 + sw, -5.5),
		Vector2(-14.5 + sw * 0.55, -15.0),
	])
	draw_colored_polygon(cloak, _tint(CRIMSON))

	# Cel-shaded left side of crimson cloak
	var left_shade := PackedVector2Array([
		Vector2(-10.5, -26.0),
		Vector2(-3.5, -26.0),
		Vector2(-5.5 + sw * 0.65, -4.0),
		Vector2(-16.5 + sw, -5.5),
		Vector2(-14.5 + sw * 0.55, -15.0),
	])
	draw_colored_polygon(left_shade, _tint(CRIMSON_SHADE))

	# Patch 1: Vibrant Teal lower-right panel
	var teal_patch := PackedVector2Array([
		Vector2(0.0 + sw * 0.35, -18.5),
		Vector2(14.8 + sw * 0.55, -16.5),
		Vector2(17.2 + sw, -4.8),
		Vector2(3.5 + sw * 0.85, -3.2),
		Vector2(-1.0 + sw * 0.65, -10.5),
	])
	draw_colored_polygon(teal_patch, _tint(TEAL))
	# Teal inner shadow fold
	var teal_fold := PackedVector2Array([
		Vector2(0.0 + sw * 0.35, -18.5),
		Vector2(4.2 + sw * 0.45, -18.0),
		Vector2(3.5 + sw * 0.85, -3.2),
		Vector2(-1.0 + sw * 0.65, -10.5),
	])
	draw_colored_polygon(teal_fold, _tint(TEAL_SHADE))

	# Patch 2: Mustard Gold front-left square patch
	var gold_patch := PackedVector2Array([
		Vector2(-13.5 + sw * 0.5, -15.5),
		Vector2(-2.2 + sw * 0.4, -14.5),
		Vector2(-3.2 + sw * 0.85, -4.0),
		Vector2(-15.5 + sw, -5.8),
	])
	draw_colored_polygon(gold_patch, _tint(GOLD))
	var gold_shade := PackedVector2Array([
		Vector2(-13.5 + sw * 0.5, -15.5),
		Vector2(-9.2 + sw * 0.55, -15.0),
		Vector2(-10.5 + sw * 0.9, -4.8),
		Vector2(-15.5 + sw, -5.8),
	])
	draw_colored_polygon(gold_shade, _tint(MUSTARD_SHADE))

	# Patch 3: Mustard Gold upper chest collar/scarf accent
	var collar := PackedVector2Array([
		Vector2(-10.8, -26.5),
		Vector2(11.0, -26.5),
		Vector2(12.2, -20.8),
		Vector2(2.0, -18.2),
		Vector2(-11.2, -21.0),
	])
	_draw_poly_inked(collar, TEAL, 2.4)

	# Small crimson shoulder scarf accent over collar
	var scarf_flap := PackedVector2Array([
		Vector2(-4.0, -22.5),
		Vector2(6.0, -22.2),
		Vector2(4.5 + sw * 0.35, -13.5),
		Vector2(-2.5 + sw * 0.35, -14.8),
	])
	_draw_poly_inked(scarf_flap, GOLD, 2.2)

	# Hand-stitched seam lines between patches
	draw_line(Vector2(-2.2 + sw * 0.4, -14.5), Vector2(-3.2 + sw * 0.85, -4.0), INK, 1.8, true)
	draw_line(Vector2(-13.5 + sw * 0.5, -15.5), Vector2(-2.2 + sw * 0.4, -14.5), INK, 1.8, true)
	draw_line(Vector2(0.0 + sw * 0.35, -18.5), Vector2(14.8 + sw * 0.55, -16.5), INK, 1.8, true)
	draw_line(Vector2(0.0 + sw * 0.35, -18.5), Vector2(-1.0 + sw * 0.65, -10.5), INK, 1.8, true)

	# Tiny cross-stitches for storybook patchwork feel
	draw_line(Vector2(-4.5 + sw * 0.65, -9.5), Vector2(-0.5 + sw * 0.65, -9.2), INK, 1.5, true)
	draw_line(Vector2(5.5 + sw * 0.5, -18.2), Vector2(6.0 + sw * 0.5, -14.8), INK, 1.5, true)
	draw_line(Vector2(10.0 + sw * 0.55, -17.8), Vector2(10.4 + sw * 0.55, -14.4), INK, 1.5, true)

	# Crisp outer ink outline around entire cloak
	var closed := cloak.duplicate()
	closed.append(cloak[0])
	draw_polyline(closed, INK, 3.0, true)


func _draw_head_and_eyes() -> void:
	# Dark shadowed chibi head tucked beneath the hat brim
	_draw_ellipse_inked(Vector2(0.5, -31.5), 11.8, 9.8, FACE_SHADOW, 2.8, 22)

	# Glowing bright pale-yellow eyes looking slightly toward facing/movement
	var look_x: float = 2.6
	var look_y: float = clampf(_move_vec.y * 1.6, -1.5, 1.8)
	var eye_scale_y: float = 0.18 if _blink_timer < 0.0 else 1.0

	var left_eye := Vector2(-2.6 + look_x, -30.5 + look_y)
	var right_eye := Vector2(4.8 + look_x, -30.5 + look_y)

	# Soft warm eye glow aura
	draw_circle(left_eye, 4.6, Color(EYE_GLOW.r, EYE_GLOW.g, EYE_GLOW.b, 0.28))
	draw_circle(right_eye, 4.6, Color(EYE_GLOW.r, EYE_GLOW.g, EYE_GLOW.b, 0.28))

	# Crisp glowing oval eyes
	_draw_eye_oval(left_eye, 2.4, 3.1 * eye_scale_y, EYE_GLOW)
	_draw_eye_oval(right_eye, 2.4, 3.1 * eye_scale_y, EYE_GLOW)
	if eye_scale_y > 0.5:
		draw_circle(left_eye + Vector2(0.5, -0.8), 0.9, Color.WHITE)
		draw_circle(right_eye + Vector2(0.5, -0.8), 0.9, Color.WHITE)


func _draw_eye_oval(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(12):
		var a: float = (TAU / 12.0) * i
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_floppy_hat(hat_sway: Vector2) -> void:
	var hx: float = clampf(hat_sway.x, -12.0, 12.0)
	var hy: float = clampf(hat_sway.y, -8.0, 8.0)

	# 1. Underside shadow of oversized wide brim (strictly convex 6-gon)
	var brim_under := PackedVector2Array([
		Vector2(-28.0 + hx * 0.14, -36.5 + hy * 0.1),
		Vector2(-14.0, -32.2),
		Vector2(14.0, -32.2),
		Vector2(29.0 + hx * 0.14, -37.0 + hy * 0.1),
		Vector2(18.0 + hx * 0.08, -41.5),
		Vector2(-18.0 + hx * 0.08, -41.5),
	])
	_draw_poly_inked(brim_under, HAT_BLUE_SHADE, 2.8)

	# 2. Top rim of the oversized brim (strictly convex 6-gon)
	var brim_top := PackedVector2Array([
		Vector2(-28.5 + hx * 0.16, -37.2 + hy * 0.1),
		Vector2(-15.0, -43.5),
		Vector2(15.0, -43.5),
		Vector2(29.5 + hx * 0.16, -37.6 + hy * 0.1),
		Vector2(15.0, -35.0),
		Vector2(-15.0, -35.0),
	])
	_draw_poly_inked(brim_top, HAT_BLUE, 2.8)

	# 3. Pointed floppy hat crown built from two guaranteed-convex pieces (cone + floppy tip)
	var base_l := Vector2(-15.2, -40.2)
	var base_r := Vector2(14.8, -40.5)
	var bend_l := Vector2(-9.2 + hx * 0.36, -54.5 + hy * 0.28)
	var bend_r := Vector2(7.0 + hx * 0.36, -55.2 + hy * 0.28)
	var crest := Vector2(-3.2 + hx * 0.62, -62.5 + hy * 0.52)
	var tip_pos := bend_l + Vector2(-14.2 + hx * 0.45, 3.0 + hy * 0.45)

	# Main cone fill
	var cone_poly := PackedVector2Array([base_l, bend_l, bend_r, base_r])
	draw_colored_polygon(cone_poly, _tint(HAT_BLUE))

	# Floppy drooping tip fill
	var tip_poly := PackedVector2Array([bend_l, tip_pos, crest, bend_r])
	draw_colored_polygon(tip_poly, _tint(HAT_BLUE))

	# Cel-shading shadow on left/back fold of cone & underside of floppy tip
	var cone_shade := PackedVector2Array([
		base_l,
		bend_l,
		Vector2(-1.5 + hx * 0.28, -54.8 + hy * 0.28),
		Vector2(-4.5, -40.3),
	])
	draw_colored_polygon(cone_shade, _tint(HAT_BLUE_SHADE))

	var tip_shade := PackedVector2Array([
		bend_l,
		tip_pos,
		Vector2(-11.0 + hx * 0.55, -57.5 + hy * 0.45),
		Vector2(-1.5 + hx * 0.28, -54.8 + hy * 0.28),
	])
	draw_colored_polygon(tip_shade, _tint(HAT_BLUE_SHADE))

	# Bright highlight stripe along front-right ridge of hat
	var hi_pts := PackedVector2Array([
		Vector2(2.2 + hx * 0.34, -54.5 + hy * 0.28),
		Vector2(11.0, -43.6),
		Vector2(7.2, -43.4),
		Vector2(-0.4 + hx * 0.34, -53.8 + hy * 0.28),
	])
	draw_colored_polygon(hi_pts, _tint(HAT_BLUE_HI))

	# Unified crisp ink outline around the whole crown + tip
	var outer_outline := PackedVector2Array([
		base_l,
		bend_l,
		tip_pos,
		crest,
		bend_r,
		base_r,
		base_l,
	])
	draw_polyline(outer_outline, INK, 3.0, true)

	# Fold crease ink line on floppy crown
	draw_line(bend_l + Vector2(2.0, 2.5), bend_r + Vector2(-3.5, 3.5), INK, 2.0, true)

	# 4. Vibrant Gold Hat Band + buckle
	var band := PackedVector2Array([
		Vector2(-15.2, -39.2),
		Vector2(14.8, -39.5),
		Vector2(14.0, -44.2),
		Vector2(-14.2, -44.0),
	])
	_draw_poly_inked(band, GOLD, 2.4)

	# Gold buckle on front of hat band
	var buckle := Rect2(2.5, -44.8, 6.2, 5.8)
	draw_rect(buckle, _tint(GOLD_HI), true)
	draw_rect(buckle, INK, false, 2.2)
	draw_rect(Rect2(4.3, -43.0, 2.6, 2.2), INK, true)


func _draw_staff_and_hand(thrust: float, cast_flare: float) -> void:
	var walk_bob: float = sin(_walk_time) * 2.2 if _is_moving else sin(_idle_time * 3.2) * 0.9
	var hand_pos := Vector2(14.5 + thrust * 9.5, -14.5 + walk_bob - thrust * 2.0)

	# Staff shaft tilts slightly forward during cast thrust
	var staff_angle: float = 0.08 + thrust * 0.28
	var axis := Vector2(sin(staff_angle), -cos(staff_angle))
	var staff_bottom: Vector2 = hand_pos - axis * 15.0
	var staff_top: Vector2 = hand_pos + axis * 25.0

	# Wooden shaft (thick ink outline + warm wood core + highlight)
	draw_line(staff_bottom, staff_top, INK, 8.2, true)
	draw_line(staff_bottom, staff_top, _tint(STAFF_WOOD), 4.4, true)
	draw_line(staff_bottom + Vector2(0.8, 0), staff_top + Vector2(0.8, 0), _tint(STAFF_WOOD_HI), 1.4, true)

	# Crooked prong cradle holding the glowing crystal orb
	var perp := Vector2(-axis.y, axis.x)
	var orb_center: Vector2 = staff_top + axis * 4.5
	var left_prong := PackedVector2Array([
		staff_top - perp * 2.0,
		orb_center - perp * 8.5,
		orb_center - perp * 6.5 + axis * 5.5,
	])
	var right_prong := PackedVector2Array([
		staff_top + perp * 2.0,
		orb_center + perp * 8.5,
		orb_center + perp * 6.5 + axis * 5.5,
	])
	draw_polyline(left_prong, INK, 5.4, true)
	draw_polyline(left_prong, _tint(STAFF_WOOD), 2.4, true)
	draw_polyline(right_prong, INK, 5.4, true)
	draw_polyline(right_prong, _tint(STAFF_WOOD), 2.4, true)

	# Glowing crystal orb with pulsing aura + cast flare burst
	var pulse: float = 1.0 + 0.12 * sin(_idle_time * 5.5) + cast_flare * 0.55
	draw_circle(orb_center, 13.5 * pulse, Color(ORB_CYAN.r, ORB_CYAN.g, ORB_CYAN.b, 0.24 + cast_flare * 0.35))
	draw_circle(orb_center, 8.8 * pulse, Color(ORB_CYAN.r, ORB_CYAN.g, ORB_CYAN.b, 0.48 + cast_flare * 0.35))
	if cast_flare > 0.05:
		var ring_r: float = lerpf(8.0, 26.0, 1.0 - cast_flare)
		draw_arc(orb_center, ring_r, 0.0, TAU, 24, Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, cast_flare * 0.85), 2.4, true)

	# Solid crisp orb with ink outline & bright core highlight
	draw_circle(orb_center, 6.2 * (1.0 + cast_flare * 0.2), INK)
	draw_circle(orb_center, 4.6 * (1.0 + cast_flare * 0.2), ORB_CYAN)
	draw_circle(orb_center + Vector2(-1.2, -1.4), 2.0, ORB_CORE)

	# Front sleeve & tiny gloved hand gripping the staff
	var sleeve := PackedVector2Array([
		Vector2(6.0, -21.0),
		hand_pos + Vector2(-3.0, -4.5),
		hand_pos + Vector2(-2.0, 4.0),
		Vector2(5.5, -13.5),
	])
	_draw_poly_inked(sleeve, TEAL, 2.5)
	_draw_ellipse_inked(hand_pos, 3.8, 3.4, GOLD_HI, 2.4, 12)
