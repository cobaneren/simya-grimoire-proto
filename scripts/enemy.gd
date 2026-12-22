extends CharacterBody2D
class_name Enemy

## Unified retro pixel-art enemy entity rendered procedurally on the exact same
## virtual pixel grid (PIXEL_SCALE = 4) and dark charcoal outline (#18141c) as the wizard.
## Desaturated earthy/dark tones (muted olive, deep charcoal, weathered bone, dull plum)
## with small glowing pixel eyes so the vibrant wizard pops clearly against the swarm.
##
## WEAK = small mossy/ink ground monster (4-frame waddle/hop + squash impact)
## FAST = hooded shadow crow (4-frame wing-flap loop + vertical hover sine wave)
## TANK = horned skull-faced brute (4-frame slow stomping sway + heavy footstep bob)

enum EnemyKind { WEAK, FAST, TANK }

signal died(enemy: Enemy)

const PIXEL_SCALE: int = 4

# Desaturated dark-fantasy enemy palette matching the Step 1 & Step 2 world
const PALETTE: Dictionary = {
	".": Color(0.0, 0.0, 0.0, 0.0),
	"O": Color("#18141c"), # crisp dark charcoal outline (shared with wizard)
	"M": Color("#4a5941"), # muted olive moss mid
	"m": Color("#333f2d"), # muted olive moss shadow
	"L": Color("#647658"), # muted olive highlight
	"C": Color("#2c3038"), # deep charcoal body/feathers
	"c": Color("#1f2229"), # deep charcoal shadow / ink
	"S": Color("#434955"), # charcoal highlight
	"P": Color("#573c52"), # dull plum cloak/cloth
	"p": Color("#3c2839"), # dull plum shadow
	"U": Color("#70516a"), # dull plum highlight
	"B": Color("#cfc7b2"), # weathered bone
	"b": Color("#99917e"), # weathered bone shadow
	"W": Color("#e8e2d0"), # bone highlight
	"A": Color("#594637"), # gnarled antler/bark
	"a": Color("#3c2e24"), # bark shadow
	"E": Color("#f5e37d"), # small glowing pale-yellow eye
	"e": Color("#fffbe0"), # eye glint pixel
}

# Statically cached keyframes per EnemyKind so every spawned enemy reuses them with zero allocation
static var _frames_cache: Dictionary = {} # EnemyKind -> Array[ImageTexture]
static var _flash_cache: Dictionary = {}  # EnemyKind -> Array[ImageTexture]
static var _grid_sizes: Dictionary = {
	EnemyKind.WEAK: Vector2i(18, 18),
	EnemyKind.FAST: Vector2i(22, 20),
	EnemyKind.TANK: Vector2i(34, 34),
}

@export var kind: EnemyKind = EnemyKind.WEAK

var max_hp: float = 30.0
var current_hp: float = 30.0
var base_move_speed: float = 68.0
var contact_damage: float = 8.0
var radius: float = 16.0
var knockback_resist: float = 1.0
var xp_reward: int = 10
var arena_half_size: Vector2 = Vector2(900.0, 550.0)
var fx_root: Node2D = null

var _target: Node2D = null
var _hit_flash: float = 0.0
var _dead: bool = false
var _facing_sign: float = 1.0
var _anim_index: int = 0
var _anim_timer: float = 0.0
var _visual_time: float = 0.0

# Status effects
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_accum: float = 0.0

var _slow_timer: float = 0.0
var _slow_factor: float = 1.0

var _freeze_timer: float = 0.0
var _confuse_timer: float = 0.0
var _confuse_angle: float = 0.0
var _pin_timer: float = 0.0

var _knockback_vel: Vector2 = Vector2.ZERO


func setup(enemy_kind: EnemyKind, target: Node2D, half_size: Vector2, wave: int = 1, fx: Node2D = null) -> void:
	kind = enemy_kind
	_target = target
	arena_half_size = half_size
	fx_root = fx
	_visual_time = randf() * TAU
	_anim_index = randi() % 4
	_anim_timer = randf_range(0.0, 0.14)

	var hp_mult: float = 1.0 + float(maxi(0, wave - 1)) * 0.14
	var spd_mult: float = 1.0 + minf(0.45, float(maxi(0, wave - 1)) * 0.05)

	match kind:
		EnemyKind.TANK:
			max_hp = 340.0 * hp_mult
			base_move_speed = 42.0 * spd_mult
			contact_damage = 16.0
			radius = 32.0
			knockback_resist = 0.40
			xp_reward = 45
		EnemyKind.FAST:
			max_hp = 18.0 * hp_mult
			base_move_speed = randf_range(118.0, 136.0) * spd_mult
			contact_damage = 6.0
			radius = 14.0
			knockback_resist = 1.25
			xp_reward = 16
		_:
			max_hp = 30.0 * hp_mult
			base_move_speed = randf_range(58.0, 76.0) * spd_mult
			contact_damage = 8.0
			radius = 16.0
			knockback_resist = 1.0
			xp_reward = 10

	current_hp = max_hp
	_dead = false

	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		var circle := CircleShape2D.new()
		circle.radius = radius
		col.shape = circle

	_ensure_frames_built()
	queue_redraw()


func _ready() -> void:
	add_to_group("enemies")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_frames_built()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_visual_time += delta

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_accum += delta
		if _burn_tick_accum >= 0.35:
			var dmg: float = _burn_dps * _burn_tick_accum
			_burn_tick_accum = 0.0
			take_damage(dmg, false, Color(1.0, 0.56, 0.18))
			if _dead:
				return

	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_factor = 1.0

	if _freeze_timer > 0.0:
		_freeze_timer = maxf(0.0, _freeze_timer - delta)

	if _confuse_timer > 0.0:
		_confuse_timer = maxf(0.0, _confuse_timer - delta)
		_confuse_angle += delta * 2.8

	if _pin_timer > 0.0:
		_pin_timer = maxf(0.0, _pin_timer - delta)

	if _knockback_vel.length_squared() > 4.0:
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
	else:
		_knockback_vel = Vector2.ZERO

	var move_vel := Vector2.ZERO
	if _freeze_timer <= 0.0 and _pin_timer <= 0.0 and _target != null and is_instance_valid(_target):
		var to_player: Vector2 = _target.global_position - global_position
		var dist: float = to_player.length()
		var speed: float = base_move_speed * _slow_factor
		if _confuse_timer > 0.0:
			move_vel = Vector2(cos(_confuse_angle), sin(_confuse_angle)) * speed
		elif dist > 1.0:
			move_vel = to_player.normalized() * speed

		if dist <= radius + 22.0 and _target is Player:
			(_target as Player).take_damage(contact_damage)

	if move_vel.x < -2.0:
		_facing_sign = -1.0
	elif move_vel.x > 2.0:
		_facing_sign = 1.0

	velocity = move_vel + _knockback_vel
	move_and_slide()

	var limit_x: float = arena_half_size.x - radius - 4.0
	var limit_y: float = arena_half_size.y - radius - 4.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)

	# Engine-driven 4-frame animation timing (pauses when frozen, slows when chilled)
	if _freeze_timer <= 0.0:
		var frame_dur: float = 0.16
		match kind:
			EnemyKind.FAST:
				frame_dur = 0.10 # snappy 4-frame wing-flap loop
			EnemyKind.TANK:
				frame_dur = 0.24 # heavy slow stomping sway
			_:
				frame_dur = 0.15 # bouncy waddle/hop cycle
		if _slow_timer > 0.0:
			frame_dur *= 1.65
		_anim_timer += delta
		if _anim_timer >= frame_dur:
			_anim_timer -= frame_dur
			_anim_index = (_anim_index + 1) % 4

	queue_redraw()


func take_damage(amount: float, flash: bool = true, num_color: Color = Color(1.0, 0.96, 0.82)) -> void:
	if _dead or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	if flash:
		_hit_flash = 0.085 # crisp 2-3 frame white pixel silhouette flash

	if fx_root != null and is_instance_valid(fx_root) and amount >= 1.5:
		var dn := DamageNumber.new()
		dn.setup(global_position, amount, num_color, amount >= 26.0)
		fx_root.add_child(dn)

	queue_redraw()
	if current_hp <= 0.0:
		_dead = true
		_spawn_death_fx()
		died.emit(self)
		queue_free()


func _spawn_death_fx() -> void:
	if fx_root == null or not is_instance_valid(fx_root):
		return

	var decal := InkDecal.new()
	var sc: float = 1.9 if kind == EnemyKind.TANK else (1.05 if kind == EnemyKind.FAST else 1.2)
	decal.setup(global_position + Vector2(0, 10), sc)
	fx_root.add_child(decal)

	var p := CPUParticles2D.new()
	p.texture = VfxTex.ink_tex()
	p.global_position = global_position
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 18 if kind == EnemyKind.TANK else 10
	p.lifetime = 0.55
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 155.0 if kind == EnemyKind.TANK else 115.0
	p.damping_min = 120.0
	p.damping_max = 220.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.35 if kind == EnemyKind.TANK else 0.9
	p.color = Color(0.08, 0.10, 0.11, 0.9)
	p.emitting = true
	fx_root.add_child(p)
	var timer := get_tree().create_timer(0.8)
	timer.timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)
	queue_redraw()


func apply_slow(factor: float, duration: float) -> void:
	_slow_factor = minf(_slow_factor, clampf(factor, 0.15, 1.0))
	_slow_timer = maxf(_slow_timer, duration)
	queue_redraw()


func apply_freeze(duration: float) -> void:
	_freeze_timer = maxf(_freeze_timer, duration)
	queue_redraw()


func apply_confuse(duration: float) -> void:
	_confuse_timer = maxf(_confuse_timer, duration)
	_confuse_angle = randf() * TAU
	queue_redraw()


func apply_pin(duration: float) -> void:
	_pin_timer = maxf(_pin_timer, duration)
	queue_redraw()


func apply_knockback(impulse: Vector2) -> void:
	_knockback_vel += impulse * knockback_resist


func apply_pull(center: Vector2, strength: float, delta: float) -> void:
	var to_center: Vector2 = center - global_position
	var dist: float = to_center.length()
	if dist > 4.0:
		global_position += to_center.normalized() * strength * knockback_resist * delta


func is_dead() -> bool:
	return _dead


func _draw() -> void:
	_ensure_frames_built()
	var frames: Array = _flash_cache[kind] if _hit_flash > 0.0 else _frames_cache[kind]
	var tex: ImageTexture = frames[clampi(_anim_index, 0, frames.size() - 1)]
	var gsize: Vector2i = _grid_sizes[kind]
	var world_w: float = float(gsize.x * PIXEL_SCALE)
	var world_h: float = float(gsize.y * PIXEL_SCALE)

	# 1. Grounded soft elliptical drop shadow directly below enemy (offset downward for 3/4 depth)
	var hover_y: float = 0.0
	var shadow_y: float = 15.0
	var shadow_rx: float = 18.0
	var shadow_ry: float = 7.2

	match kind:
		EnemyKind.TANK:
			shadow_y = 26.0
			var is_stomp: bool = (_anim_index == 0 or _anim_index == 2)
			shadow_rx = 42.0 if is_stomp else 38.0
			shadow_ry = 15.0 if is_stomp else 13.5
		EnemyKind.FAST:
			shadow_y = 20.0
			var hover_sine: float = sin(_visual_time * 6.5) if _freeze_timer <= 0.0 else 0.0
			hover_y = roundf(hover_sine * 1.5) * float(PIXEL_SCALE) - 8.0
			var air_scale: float = clampf(0.86 - hover_sine * 0.1, 0.72, 0.96)
			shadow_rx = 18.0 * air_scale
			shadow_ry = 6.8 * air_scale
		_:
			shadow_y = 14.0
			var is_squash: bool = (_anim_index == 0)
			var is_air: bool = (_anim_index == 2)
			shadow_rx = 22.0 if is_squash else (15.0 if is_air else 18.5)
			shadow_ry = 8.4 if is_squash else (6.0 if is_air else 7.2)

	_draw_grounded_shadow(Vector2(0.0, shadow_y), shadow_rx, shadow_ry)

	# 2. Pixel-snapped character draw mirrored horizontally for left/right
	var mod_col := Color.WHITE
	if _hit_flash <= 0.0:
		if _freeze_timer > 0.0:
			mod_col = Color(0.68, 1.08, 1.38, 1.0)
		elif _slow_timer > 0.0:
			mod_col = Color(0.72, 0.92, 1.22, 1.0)

	var foot_y: float = shadow_y + 1.0
	var pivot := Vector2(0.0, foot_y + hover_y)
	var xform := Transform2D(0.0, pivot)
	xform = xform * Transform2D(0.0, Vector2(_facing_sign, 1.0), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(xform)
	draw_texture_rect(
		tex,
		Rect2(-world_w * 0.5, -world_h + float(PIXEL_SCALE), world_w, world_h),
		false,
		mod_col
	)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# 3. Status overlays (burn ring, slow ring, freeze crystal)
	if _burn_timer > 0.0:
		var pulse: float = 0.85 + 0.15 * sin(_visual_time * 16.0)
		draw_arc(Vector2(0, -6), radius + 5.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.12, 0.85 * pulse), 2.5, true)
		var ember_pos := Vector2(cos(_visual_time * 8.0), sin(_visual_time * 8.0) - 0.25) * (radius + 6.0)
		draw_circle(ember_pos, 3.8, Color(1.0, 0.82, 0.25))

	if _slow_timer > 0.0 and _freeze_timer <= 0.0:
		draw_arc(Vector2(0, shadow_y - 2.0), radius + 2.5, 0.0, TAU, 20, Color(0.4, 0.85, 1.0, 0.65), 2.0, true)

	if _freeze_timer > 0.0:
		var s: float = radius + 4.0
		var cy: float = -8.0
		var box := PackedVector2Array([
			Vector2(0, cy - s), Vector2(s, cy), Vector2(0, cy + s), Vector2(-s, cy), Vector2(0, cy - s)
		])
		draw_polyline(box, Color(0.88, 0.98, 1.0, 0.92), 2.5, true)

	# 4. Crisp minimal HP bar (always for TANK, on damage for others)
	if kind == EnemyKind.TANK or current_hp < max_hp:
		var bar_w: float = radius * 1.9
		var bar_h: float = 6.0 if kind == EnemyKind.TANK else 4.0
		var top_y: float = -radius - 52.0 if kind == EnemyKind.TANK else -radius - 28.0
		var bar_pos := Vector2(-bar_w * 0.5, top_y)
		var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.05, 0.06, 0.08, 0.88), true)
		draw_rect(Rect2(bar_pos + Vector2(1, 1), Vector2((bar_w - 2.0) * ratio, bar_h - 2.0)), Color(0.86, 0.28, 0.24), true)


func _draw_grounded_shadow(center: Vector2, rx: float, ry: float) -> void:
	var layers: Array[Array] = [
		[1.16, 0.13],
		[0.95, 0.24],
		[0.70, 0.32],
	]
	for layer in layers:
		var m: float = float(layer[0])
		var a: float = float(layer[1])
		var pts := PackedVector2Array()
		for i in range(20):
			var ang: float = (TAU / 20.0) * i
			pts.append(center + Vector2(cos(ang) * rx * m, sin(ang) * ry * m))
		draw_colored_polygon(pts, Color(0.04, 0.05, 0.08, a))


# ==============================================================================
# PROCEDURAL PIXEL-ART MATRIX GENERATORS (Cached Once Per Archetype)
# ==============================================================================

static func _ensure_frames_built() -> void:
	if _frames_cache.size() == 3:
		return
	_build_slime_frames()
	_build_crow_frames()
	_build_brute_frames()


static func _make_grid(w: int, h: int) -> Array[String]:
	var g: Array[String] = []
	for _y in range(h):
		g.append(".".repeat(w))
	return g


static func _put_px(grid: Array[String], x: int, y: int, ch: String) -> void:
	var h: int = grid.size()
	var w: int = grid[0].length()
	if x < 1 or x >= w - 1 or y < 1 or y >= h - 1:
		return
	var row: String = grid[y]
	grid[y] = row.substr(0, x) + ch + row.substr(x + 1)


static func _put_rect(grid: Array[String], x: int, y: int, rw: int, rh: int, ch: String) -> void:
	for dy in range(rh):
		for dx in range(rw):
			_put_px(grid, x + dx, y + dy, ch)


static func _bake_pair(grid: Array[String]) -> Array[ImageTexture]:
	var h: int = grid.size()
	var w: int = grid[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var flash_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	flash_img.fill(Color(0, 0, 0, 0))

	var outline_col: Color = PALETTE["O"]
	var flash_col := Color("#fff7eb")

	# Pass 1: 4-connected 1px dark charcoal outline (#18141c)
	for y in range(h):
		for x in range(w):
			if grid[y][x] != ".":
				continue
			var touches: bool = false
			for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and grid[ny][nx] != ".":
					touches = true
					break
			if touches:
				img.set_pixel(x, y, outline_col)
				flash_img.set_pixel(x, y, flash_col)

	# Pass 2: Interior pixels
	for y in range(h):
		for x in range(w):
			var ch: String = grid[y][x]
			if ch == ".":
				continue
			img.set_pixel(x, y, PALETTE.get(ch, outline_col))
			flash_img.set_pixel(x, y, flash_col)

	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(flash_img)]


static func _build_slime_frames() -> void:
	# 1. Small ground monster (mossy/ink horned one-eyed creature, 18x18)
	# Frame 0: Squash impact (wide & low)
	# Frame 1: Waddle lean right
	# Frame 2: Mid-hop stretch (tall & lifted 2px)
	# Frame 3: Descending settle (lifted 1px)
	var norms: Array[ImageTexture] = []
	var flashes: Array[ImageTexture] = []

	var specs: Array[Dictionary] = [
		{"w": 13, "h": 7, "lift": 0, "lean": 0, "puddle": true},   # 0: squash impact
		{"w": 10, "h": 9, "lift": 0, "lean": 1, "puddle": false},  # 1: waddle push
		{"w": 8,  "h": 11, "lift": 2, "lean": 0, "puddle": false}, # 2: mid-hop stretch
		{"w": 11, "h": 8, "lift": 1, "lean": -1, "puddle": false}, # 3: landing settle
	]

	for sp in specs:
		var g: Array[String] = _make_grid(18, 18)
		var bw: int = int(sp["w"])
		var bh: int = int(sp["h"])
		var lift: int = int(sp["lift"])
		var lean: int = int(sp["lean"])
		var bot_y: int = 16 - lift
		var top_y: int = bot_y - bh + 1
		var cx: int = 9 + lean
		var x0: int = cx - bw / 2

		# Main mossy olive & ink slime dome
		_put_rect(g, x0, top_y + 2, bw, bh - 2, "M")
		_put_rect(g, x0 + 1, top_y + 1, bw - 2, bh - 1, "M")
		_put_rect(g, x0 + 2, top_y, bw - 4, 2, "L")

		# Deep charcoal ink belly & dripping bottom rim
		_put_rect(g, x0, bot_y - 1, bw, 2, "c")
		_put_rect(g, x0, top_y + 2, 2, bh - 3, "m")
		_put_px(g, x0 + 2, bot_y - 2, "m")
		_put_px(g, x0 + bw - 2, bot_y - 2, "c")
		if bool(sp["puddle"]):
			_put_px(g, x0 - 1, bot_y, "c")
			_put_px(g, x0 + bw, bot_y, "c")

		# Two tiny weathered-bone curved horns on top
		_put_px(g, x0 + 1, top_y, "b")
		_put_px(g, x0 + 1, top_y - 1, "B")
		_put_px(g, x0 + bw - 2, top_y, "b")
		_put_px(g, x0 + bw - 2, top_y - 1, "W")

		# Small glowing pale-yellow cyclops eye with 1px dark slit (shifted slightly right)
		var eye_x: int = cx
		var eye_y: int = top_y + bh / 2 - 1
		_put_rect(g, eye_x - 1, eye_y, 3, 2, "E")
		_put_px(g, eye_x + 1, eye_y, "e")
		_put_px(g, eye_x, eye_y, "O")
		_put_px(g, eye_x, eye_y + 1, "O")

		var pair: Array[ImageTexture] = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])

	_frames_cache[EnemyKind.WEAK] = norms
	_flash_cache[EnemyKind.WEAK] = flashes


static func _build_crow_frames() -> void:
	# 2. Flying enemy (hooded shadow crow, 22x20)
	# 4-frame wing-flap loop: 0=upstroke high, 1=level glide, 2=downstroke low, 3=folding recovery
	var norms: Array[ImageTexture] = []
	var flashes: Array[ImageTexture] = []

	for f in range(4):
		var g: Array[String] = _make_grid(22, 20)
		var by: int = 1 if (f == 0) else (-1 if f == 2 else 0)

		# Back wing (drawn behind hooded torso with crisp sweeping silhouette)
		match f:
			0: # Wings swept HIGH up
				_put_rect(g, 2, 2 + by, 5, 3, "S")
				_put_rect(g, 4, 4 + by, 5, 3, "C")
				_put_rect(g, 6, 6 + by, 4, 2, "c")
			1: # Wings outstretched wide & level
				_put_rect(g, 1, 7 + by, 8, 2, "S")
				_put_rect(g, 2, 9 + by, 7, 2, "C")
				_put_rect(g, 3, 11 + by, 5, 1, "c")
			2: # Wings swept LOW below belly
				_put_rect(g, 4, 11 + by, 5, 4, "C")
				_put_rect(g, 2, 13 + by, 4, 3, "S")
				_put_rect(g, 6, 10 + by, 4, 3, "c")
			_: # Wings mid-upstroke folding
				_put_rect(g, 3, 5 + by, 6, 3, "C")
				_put_rect(g, 4, 7 + by, 5, 2, "c")
				_put_px(g, 4, 5 + by, "S")

		# Tattered dull-plum & charcoal hooded body
		_put_rect(g, 8, 7 + by, 7, 6, "P")
		_put_rect(g, 8, 10 + by, 6, 3, "p")
		_put_rect(g, 10, 6 + by, 5, 4, "P")
		_put_px(g, 11, 6 + by, "U")
		_put_px(g, 12, 6 + by, "U")
		# Tattered tail feathers & moss flecks
		_put_rect(g, 5, 11 + by, 4, 2, "c")
		_put_px(g, 9, 8 + by, "M")
		_put_px(g, 10, 12 + by, "m")

		# Dark hood opening + two tiny glowing pixel eyes
		_put_rect(g, 12, 7 + by, 3, 3, "O")
		_put_px(g, 13, 8 + by, "E")
		_put_px(g, 14, 8 + by, "e")

		# Weathered bone crow beak pointing right
		_put_rect(g, 15, 8 + by, 3, 2, "B")
		_put_px(g, 16, 8 + by, "W")
		_put_px(g, 18, 9 + by, "b")

		# Front wing overlapping side
		match f:
			0:
				_put_rect(g, 8, 3 + by, 4, 4, "C")
				_put_rect(g, 8, 3 + by, 3, 1, "S")
			1:
				_put_rect(g, 8, 9 + by, 5, 2, "C")
				_put_rect(g, 9, 9 + by, 3, 1, "S")
			2:
				_put_rect(g, 8, 12 + by, 4, 4, "C")
				_put_rect(g, 9, 15 + by, 3, 1, "S")
			_:
				_put_rect(g, 8, 7 + by, 4, 3, "C")
				_put_px(g, 9, 7 + by, "S")

		# Tiny tucked bone talons underneath
		_put_px(g, 11, 14 + by, "b")
		_put_px(g, 12, 15 + by, "B")
		_put_px(g, 14, 14 + by, "b")
		_put_px(g, 15, 15 + by, "B")

		var pair: Array[ImageTexture] = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])

	_frames_cache[EnemyKind.FAST] = norms
	_flash_cache[EnemyKind.FAST] = flashes


static func _build_brute_frames() -> void:
	# 3. Heavy brute (horned skull-faced deer beast, 34x34)
	# 4-frame slow stomping sway with heavy footstep bob:
	# 0 = heavy stomp down (+1px), 1 = left front leg lift & sway,
	# 2 = opposite heavy stomp down (+1px), 3 = right front leg lift & sway
	var norms: Array[ImageTexture] = []
	var flashes: Array[ImageTexture] = []

	for f in range(4):
		var g: Array[String] = _make_grid(34, 34)
		var bob: int = 1 if (f == 0 or f == 2) else 0
		var sway: int = 1 if (f == 1) else (-1 if f == 3 else 0)

		# 1. Four sturdy cloven legs & hooves (rows 23..31)
		var bl_y: int = 31 - (2 if f == 3 else 0)
		var fl_y: int = 31 - (2 if f == 1 else 0)
		var br_y: int = 31 - (2 if f == 1 else 0)
		var fr_y: int = 31 - (2 if f == 3 else 0)

		# Back-far leg
		_put_rect(g, 7, 23 + bob, 3, bl_y - (23 + bob), "a")
		_put_rect(g, 6, bl_y - 1, 4, 2, "c")
		# Front-far leg
		_put_rect(g, 19, 23 + bob, 3, fl_y - (23 + bob), "a")
		_put_rect(g, 19, fl_y - 1, 4, 2, "c")

		# 2. Hunched heavy torso (rounded monstrous back + tattered shroud + exposed bone ribs)
		_put_rect(g, 6 + sway, 14 + bob, 16, 10, "P")
		_put_rect(g, 8 + sway, 12 + bob, 13, 3, "P")
		_put_rect(g, 11 + sway, 11 + bob, 8, 2, "U")
		_put_rect(g, 6 + sway, 18 + bob, 16, 6, "p")
		_put_rect(g, 7 + sway, 14 + bob, 4, 8, "c")
		# Small tattered tail tuft on back rump
		_put_rect(g, 4 + sway, 15 + bob, 2, 2, "p")
		_put_px(g, 3 + sway, 16 + bob, "c")
		# Moss tufts draped on hunched back
		_put_rect(g, 9 + sway, 11 + bob, 5, 2, "M")
		_put_px(g, 11 + sway, 11 + bob, "L")
		_put_px(g, 14 + sway, 12 + bob, "m")
		# Exposed weathered-bone rib bars along flank
		for rx in [10, 13, 16]:
			_put_rect(g, rx + sway, 16 + bob, 2, 5, "B")
			_put_px(g, rx + sway, 20 + bob, "b")

		# Near legs (drawn in front of flank)
		_put_rect(g, 10, 22 + bob, 4, br_y - (22 + bob), "A")
		_put_rect(g, 10, br_y - 2, 4, 2, "B")
		_put_rect(g, 10, br_y - 1, 4, 2, "C")

		_put_rect(g, 21, 22 + bob, 4, fr_y - (22 + bob), "A")
		_put_rect(g, 21, fr_y - 2, 4, 2, "B")
		_put_rect(g, 21, fr_y - 1, 4, 2, "C")

		# 3. Prominent weathered-bone deer skull head (right side)
		var hx: int = 21 + sway
		var hy: int = 12 + bob
		_put_rect(g, hx, hy, 7, 7, "B")
		_put_rect(g, hx + 1, hy, 5, 2, "W")
		_put_rect(g, hx + 5, hy + 3, 4, 4, "B") # snout
		_put_rect(g, hx + 5, hy + 6, 4, 1, "b") # jaw shadow
		_put_px(g, hx + 8, hy + 4, "O") # nostril
		# Dark hollow skull eye socket + glowing pale-yellow pixel eye
		_put_rect(g, hx + 2, hy + 2, 3, 3, "O")
		_put_px(g, hx + 3, hy + 3, "E")
		_put_px(g, hx + 4, hy + 3, "e")
		# Dripping black ink tear from skull socket
		_put_px(g, hx + 2, hy + 5, "c")
		_put_px(g, hx + 2, hy + 6, "c")

		# 4. Heavy gnarled branching wooden antlers draped with tiny moss pixels (rows 3..11)
		# Back antler
		_put_rect(g, hx - 2, hy - 5, 2, 6, "a")
		_put_rect(g, hx - 5, hy - 8, 2, 4, "A")
		_put_rect(g, hx - 3, hy - 6, 2, 2, "A")
		_put_px(g, hx - 4, hy - 5, "M")
		# Front tall branching antler
		_put_rect(g, hx + 2, hy - 6, 2, 6, "A")
		_put_rect(g, hx + 4, hy - 9, 2, 4, "A")
		_put_rect(g, hx + 0, hy - 8, 2, 3, "A")
		_put_px(g, hx + 5, hy - 6, "M")
		_put_px(g, hx + 5, hy - 5, "m")

		var pair: Array[ImageTexture] = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])

	_frames_cache[EnemyKind.TANK] = norms
	_flash_cache[EnemyKind.TANK] = flashes
