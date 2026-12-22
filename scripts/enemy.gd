extends CharacterBody2D
class_name Enemy

## Handcrafted Eastward-inspired pixel-art Enemy families rendered at native
## 1:1 virtual pixel density inside the 480x270 WorldViewport with normal-mapped
## CanvasTextures, grounded pixel shadows, and 2-frame pure white hit flashes.
##
## 4 Distinct Enemy Families (distinct anatomy, silhouette, materials, animation):
## - WEAK  (Mire Mossling, 22x20): Organic rounded mossy/mire ground creature, 4f hop/waddle
## - FAST  (Gloamwing Dread-Crow, 28x24): Dark plum & blue-charcoal corvid, 4f wingbeat
## - TANK  (Ossuary Bonehorn Hulker, 40x40): Basalt stone, moss & weathered bone brute, 4f stomp
## - ELITE (Runebound Arch-Warden, 44x46): Tall occult sentinel with violet/gold runes & broken halo, 4f surge

enum EnemyKind { WEAK, FAST, TANK, ELITE }

signal died(enemy: Enemy)

const PALETTE: Dictionary = {
	".": Color(0, 0, 0, 0),
	"O": Color("#17131d"), # shared warm-charcoal silhouette outline
	# Muted olive & bog moss
	"m": Color("#283424"),
	"M": Color("#3f5238"),
	"L": Color("#5c734f"),
	"l": Color("#799166"),
	# Earthy mire & dark basalt stone
	"e": Color("#211a17"),
	"E": Color("#362a24"),
	"c": Color("#1c222b"),
	"C": Color("#2c3542"),
	"S": Color("#414e5e"),
	"s": Color("#5a697a"),
	# Dark plum & nocturnal feathers
	"p": Color("#2e1e2e"),
	"P": Color("#4a314a"),
	"U": Color("#664766"),
	# Royal violet & tarnished gold (ELITE markings & vestments)
	"v": Color("#3f2659"),
	"V": Color("#683f91"),
	"Z": Color("#9d6be0"),
	"g": Color("#8f6b29"),
	"G": Color("#cfa146"),
	"K": Color("#ffe07d"),
	# Weathered bone & gnarled horn/wood
	"b": Color("#877e6c"),
	"B": Color("#bab09b"),
	"W": Color("#dfd7c3"),
	"a": Color("#382920"),
	"A": Color("#574133"),
	# Glowing eyes
	"Y": Color("#f2dc72"),
	"y": Color("#fff9d2"),
}

static var _frames_cache: Dictionary = {} # EnemyKind -> Array[CanvasTexture]
static var _flash_cache: Dictionary = {}  # EnemyKind -> Array[ImageTexture]
static var _grid_sizes: Dictionary = {
	EnemyKind.WEAK: Vector2i(22, 20),
	EnemyKind.FAST: Vector2i(28, 24),
	EnemyKind.TANK: Vector2i(40, 40),
	EnemyKind.ELITE: Vector2i(44, 46),
}

@export var kind: EnemyKind = EnemyKind.WEAK

var max_hp: float = 30.0
var current_hp: float = 30.0
var base_move_speed: float = 25.0
var contact_damage: float = 8.0
var radius: float = 7.0
var knockback_resist: float = 1.0
var xp_reward: int = 10
var arena_half_size: Vector2 = Vector2(352.0, 224.0)
var fx_root: Node2D = null

var _target: Node2D = null
var _hit_flash: float = 0.0
var _dead: bool = false
var _facing_sign: float = 1.0
var _anim_index: int = 0
var _anim_timer: float = 0.0
var _visual_time: float = 0.0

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

var _shadow_sprite: Sprite2D = null
var _body_sprite: Sprite2D = null
var _elite_light: PointLight2D = null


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

	# Speeds & radii are in native 480x270 virtual pixels (0.375x of old 720p units)
	match kind:
		EnemyKind.TANK:
			max_hp = 340.0 * hp_mult
			base_move_speed = 16.0 * spd_mult
			contact_damage = 16.0
			radius = 13.0
			knockback_resist = 0.40
			xp_reward = 45
		EnemyKind.ELITE:
			max_hp = 195.0 * hp_mult
			base_move_speed = 25.5 * spd_mult
			contact_damage = 13.0
			radius = 12.0
			knockback_resist = 0.62
			xp_reward = 36
		EnemyKind.FAST:
			max_hp = 18.0 * hp_mult
			base_move_speed = randf_range(44.0, 51.0) * spd_mult
			contact_damage = 6.0
			radius = 6.0
			knockback_resist = 1.25
			xp_reward = 16
		_:
			max_hp = 30.0 * hp_mult
			base_move_speed = randf_range(22.0, 28.5) * spd_mult
			contact_damage = 8.0
			radius = 7.0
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
	_ensure_child_nodes()
	_sync_visuals()
	queue_redraw()


func _ready() -> void:
	add_to_group("enemies")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_frames_built()
	_ensure_child_nodes()
	_sync_visuals()


func _ensure_child_nodes() -> void:
	if _shadow_sprite == null:
		_shadow_sprite = Sprite2D.new()
		_shadow_sprite.z_index = -1
		add_child(_shadow_sprite)
	if _body_sprite == null:
		_body_sprite = Sprite2D.new()
		_body_sprite.centered = false
		_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_body_sprite)

	if kind == EnemyKind.ELITE and _elite_light == null:
		_elite_light = PointLight2D.new()
		_elite_light.texture = PixelPipeline.get_light_tex(84)
		_elite_light.position = Vector2(0.0, -18.0)
		_elite_light.color = PixelPipeline.LIGHT_MERGED
		_elite_light.energy = 0.58
		_elite_light.height = 18.0
		_elite_light.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(_elite_light)
	elif kind != EnemyKind.ELITE and _elite_light != null:
		_elite_light.queue_free()
		_elite_light = null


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

	if _knockback_vel.length_squared() > 1.0:
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 345.0 * delta)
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

		if dist <= radius + 8.5 and _target is Player:
			(_target as Player).take_damage(contact_damage)

	if move_vel.x < -1.0:
		_facing_sign = -1.0
	elif move_vel.x > 1.0:
		_facing_sign = 1.0

	velocity = move_vel + _knockback_vel
	move_and_slide()

	var limit_x: float = arena_half_size.x - radius - 3.0
	var limit_y: float = arena_half_size.y - radius - 3.0
	global_position.x = clampf(global_position.x, -limit_x, limit_x)
	global_position.y = clampf(global_position.y, -limit_y, limit_y)

	if _freeze_timer <= 0.0:
		var frame_dur: float = 0.15
		match kind:
			EnemyKind.FAST: frame_dur = 0.095
			EnemyKind.TANK: frame_dur = 0.24
			EnemyKind.ELITE: frame_dur = 0.17
			_: frame_dur = 0.15
		if _slow_timer > 0.0:
			frame_dur *= 1.65
		_anim_timer += delta
		if _anim_timer >= frame_dur:
			_anim_timer -= frame_dur
			_anim_index = (_anim_index + 1) % 4

	_sync_visuals()
	queue_redraw()


func _sync_visuals() -> void:
	if _body_sprite == null or _shadow_sprite == null:
		return
	var gsize: Vector2i = _grid_sizes[kind]
	var tex: Texture2D
	if _hit_flash > 0.0:
		tex = (_flash_cache[kind] as Array)[clampi(_anim_index, 0, 3)]
	else:
		tex = (_frames_cache[kind] as Array)[clampi(_anim_index, 0, 3)]

	_body_sprite.texture = tex
	_body_sprite.flip_h = (_facing_sign < 0.0)

	var hover_y: float = 0.0
	var sh_rx: int = 7
	var sh_ry: int = 3
	match kind:
		EnemyKind.TANK:
			var stomp: bool = (_anim_index == 0 or _anim_index == 2)
			sh_rx = 16 if stomp else 14
			sh_ry = 5
		EnemyKind.ELITE:
			hover_y = roundf(sin(_visual_time * 3.8) * 1.5) - 2.0
			sh_rx = 14
			sh_ry = 5
			if _elite_light != null:
				_elite_light.energy = 0.54 + 0.12 * sin(_visual_time * 4.5)
		EnemyKind.FAST:
			var hs: float = sin(_visual_time * 6.5) if _freeze_timer <= 0.0 else 0.0
			hover_y = roundf(hs * 1.5) - 5.0
			sh_rx = 6 if hs > 0.2 else 7
			sh_ry = 2
		_:
			sh_rx = 8 if (_anim_index == 0) else (6 if _anim_index == 2 else 7)
			sh_ry = 3

	var snap_delta: Vector2 = PixelPipeline.snap_pos(global_position) - global_position
	_shadow_sprite.texture = PixelPipeline.get_shadow_tex(sh_rx, sh_ry)
	_shadow_sprite.position = Vector2(1.0, 1.0) + snap_delta

	var mod_col := Color.WHITE
	if _hit_flash <= 0.0:
		if _freeze_timer > 0.0:
			mod_col = Color(0.68, 1.08, 1.38, 1.0)
		elif _slow_timer > 0.0:
			mod_col = Color(0.74, 0.92, 1.22, 1.0)
	_body_sprite.modulate = mod_col
	_body_sprite.position = Vector2(-float(gsize.x / 2), -float(gsize.y - 2) + hover_y) + snap_delta


func take_damage(amount: float, flash: bool = true, num_color: Color = Color(1.0, 0.96, 0.82)) -> void:
	if _dead or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	if flash:
		_hit_flash = 0.052 # 2-frame crisp pure white pixel flash
		_sync_visuals()

	if fx_root != null and is_instance_valid(fx_root) and amount >= 1.5:
		var dn := DamageNumber.new()
		dn.setup(global_position + Vector2(0, -radius - 6.0), amount, num_color, amount >= 26.0)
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
	var sc: float = 1.8 if kind == EnemyKind.TANK else (1.5 if kind == EnemyKind.ELITE else 1.0)
	var stain_col: Color = Color("#2a1d3b") if kind == EnemyKind.ELITE else Color("#17131d")
	decal.setup(global_position + Vector2(0, 1.0), sc, stain_col)
	fx_root.add_child(decal)

	var burst := PixelDeathBurst.new()
	var b_scale: float = 1.6 if kind == EnemyKind.TANK else (1.45 if kind == EnemyKind.ELITE else 1.0)
	burst.setup(global_position + Vector2(0, -radius * 0.6), b_scale)
	fx_root.add_child(burst)

	var p_col_a: Color = Color("#9d6be0") if kind == EnemyKind.ELITE else Color("#3c4654")
	var p_col_b: Color = Color("#ffd25e") if kind == EnemyKind.ELITE else Color("#17131d")
	VfxTex.spawn_pixel_burst(
		fx_root,
		global_position + Vector2(0, -radius * 0.5),
		p_col_a,
		p_col_b,
		14 if (kind in [EnemyKind.TANK, EnemyKind.ELITE]) else 7,
		18.0,
		62.0 if (kind in [EnemyKind.TANK, EnemyKind.ELITE]) else 44.0,
		0.36,
		kind == EnemyKind.ELITE,
		false,
		PixelParticleSystem.Shape.PUFF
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
	if to_center.length() > 1.5:
		global_position += to_center.normalized() * strength * knockback_resist * delta


func is_dead() -> bool:
	return _dead


func _draw() -> void:
	var snap_delta: Vector2 = PixelPipeline.snap_pos(global_position) - global_position
	var cy: float = -radius + snap_delta.y
	var cx: float = snap_delta.x

	# Pixel-crisp elemental status indicators (no smooth anti-aliased vector circles!)
	if _burn_timer > 0.0:
		var ex: float = roundf(cx + cos(_visual_time * 8.0) * (radius + 2.0))
		var ey: float = roundf(cy + sin(_visual_time * 8.0) * (radius * 0.7))
		draw_rect(Rect2(ex - 1.0, ey - 1.0, 2.0, 2.0), Color("#ff8330"), true)
		draw_rect(Rect2(ex, ey - 2.0, 1.0, 1.0), Color("#fff0a8"), true)

	if _slow_timer > 0.0 and _freeze_timer <= 0.0:
		for i in range(6):
			var a: float = _visual_time * 2.5 + float(i) * (TAU / 6.0)
			var sx: float = roundf(cx + cos(a) * (radius + 1.0))
			var sy: float = roundf(snap_delta.y + sin(a) * 3.0)
			draw_rect(Rect2(sx, sy, 1.0, 1.0), Color("#6be8ff"), true)

	if _freeze_timer > 0.0:
		var s: float = roundf(radius + 2.0)
		draw_rect(Rect2(cx - s, cy - 1.0, 2.0, 2.0), Color("#d6fbff"), true)
		draw_rect(Rect2(cx + s - 1.0, cy - 1.0, 2.0, 2.0), Color("#d6fbff"), true)
		draw_rect(Rect2(cx - 1.0, cy - s, 2.0, 2.0), Color("#ffffff"), true)
		draw_rect(Rect2(cx - 1.0, cy + s - 1.0, 2.0, 2.0), Color("#7ee8ff"), true)

	# Crisp pixel HP bar (always shown for TANK & ELITE, on damage for WEAK & FAST)
	if kind in [EnemyKind.TANK, EnemyKind.ELITE] or current_hp < max_hp:
		var gsize: Vector2i = _grid_sizes[kind]
		var bar_w: float = roundf(maxf(12.0, radius * 1.9))
		var bar_h: float = 3.0 if (kind in [EnemyKind.TANK, EnemyKind.ELITE]) else 2.0
		var top_y: float = roundf(-float(gsize.y) - 2.0 + snap_delta.y)
		var left_x: float = roundf(cx - bar_w * 0.5)
		var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
		var fill_c: Color = Color("#b86cff") if kind == EnemyKind.ELITE else Color("#d9483b")
		draw_rect(Rect2(left_x - 1.0, top_y - 1.0, bar_w + 2.0, bar_h + 2.0), Color("#101218"), true)
		draw_rect(Rect2(left_x, top_y, roundf(bar_w * ratio), bar_h), fill_c, true)


# ==============================================================================
# HANDCRAFTED PIXEL SPRITE GENERATORS FOR ALL 4 ENEMY FAMILIES
# ==============================================================================

static func _ensure_frames_built() -> void:
	if _frames_cache.size() == 4:
		return
	_build_mossling_frames()
	_build_gloamwing_frames()
	_build_bonehorn_frames()
	_build_archwarden_frames()


static func _make_grid(w: int, h: int) -> Array[String]:
	var g: Array[String] = []
	for _y in range(h):
		g.append(".".repeat(w))
	return g


static func _put(g: Array[String], x: int, y: int, ch: String) -> void:
	var h: int = g.size()
	var w: int = g[0].length()
	if x < 1 or x >= w - 1 or y < 1 or y >= h - 1:
		return
	var row: String = g[y]
	g[y] = row.substr(0, x) + ch + row.substr(x + 1)


static func _rect(g: Array[String], x: int, y: int, rw: int, rh: int, ch: String) -> void:
	for dy in range(rh):
		for dx in range(rw):
			_put(g, x + dx, y + dy, ch)


static func _bake_pair(g: Array[String]) -> Array:
	var h: int = g.size()
	var w: int = g[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var flash_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	flash_img.fill(Color(0, 0, 0, 0))
	var outline_col: Color = PALETTE["O"]

	for y in range(h):
		for x in range(w):
			if g[y][x] != ".":
				continue
			var touches := false
			for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and grid_has(g, nx, ny):
					touches = true
					break
			if touches:
				img.set_pixel(x, y, outline_col)
				flash_img.set_pixel(x, y, Color.WHITE)

	for y in range(h):
		for x in range(w):
			var ch: String = g[y][x]
			if ch != ".":
				img.set_pixel(x, y, PALETTE.get(ch, outline_col))
				flash_img.set_pixel(x, y, Color.WHITE)

	return [PixelPipeline.make_canvas_tex(img, 1.6, false), ImageTexture.create_from_image(flash_img)]


static func grid_has(g: Array[String], x: int, y: int) -> bool:
	return g[y][x] != "."


static func _build_mossling_frames() -> void:
	# Family 1 (WEAK): Mire Mossling (22x20) — organic rounded mossy bog creature
	var norms: Array[CanvasTexture] = []
	var flashes: Array[ImageTexture] = []
	var specs: Array[Dictionary] = [
		{"w": 15, "h": 9,  "lift": 0, "lean": 0,  "feet": 2}, # squash landing
		{"w": 13, "h": 11, "lift": 0, "lean": 1,  "feet": 1}, # waddle push
		{"w": 11, "h": 13, "lift": 2, "lean": 0,  "feet": 0}, # mid-hop stretch
		{"w": 13, "h": 10, "lift": 1, "lean": -1, "feet": 1}, # settle
	]
	for sp in specs:
		var g := _make_grid(22, 20)
		var bw: int = int(sp["w"])
		var bh: int = int(sp["h"])
		var bot_y: int = 17 - int(sp["lift"])
		var top_y: int = bot_y - bh + 1
		var cx: int = 11 + int(sp["lean"])
		var x0: int = cx - bw / 2

		# Stubby earthy root-pods underneath
		if int(sp["feet"]) > 0:
			_rect(g, cx - 4, bot_y, 2, 2, "E")
			_rect(g, cx + 2, bot_y, 2, 2, "e")

		# Rounded layered bog-moss dome
		_rect(g, x0 + 1, top_y + 2, bw - 2, bh - 2, "M")
		_rect(g, x0, top_y + 3, bw, bh - 4, "M")
		_rect(g, x0 + 2, top_y + 1, bw - 4, 2, "L")
		_rect(g, x0 + 3, top_y, maxi(2, bw - 7), 2, "l")
		# Dark damp mire underbelly & back shadow
		_rect(g, x0 + 1, bot_y - 1, bw - 2, 2, "E")
		_rect(g, x0, top_y + 3, 2, bh - 4, "m")
		_put(g, x0 + 2, bot_y, "e")
		# Sprouting curled rootlet & leaf sprout on crown
		_put(g, cx - 1, top_y - 1, "A")
		_put(g, cx - 2, top_y - 2, "L")
		_put(g, cx - 1, top_y - 2, "l")
		# Two small glowing amber pixel eyes peered under brow ridge
		var ey: int = top_y + bh / 2
		_rect(g, cx - 1, ey - 1, 5, 1, "m")
		_put(g, cx, ey, "Y")
		_put(g, cx + 3, ey, "y")

		var pair: Array = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])
	_frames_cache[EnemyKind.WEAK] = norms
	_flash_cache[EnemyKind.WEAK] = flashes


static func _build_gloamwing_frames() -> void:
	# Family 2 (FAST): Gloamwing Dread-Crow (28x24) — dark plum & blue-charcoal winged nocturnal beast
	var norms: Array[CanvasTexture] = []
	var flashes: Array[ImageTexture] = []
	for f in range(4):
		var g := _make_grid(28, 24)
		var by: int = 1 if f == 0 else (-1 if f == 2 else 0)

		# Sweeping back wing silhouette (unmistakable 4-phase wingbeat)
		match f:
			0: # High arched upstroke
				_rect(g, 4, 2 + by, 6, 3, "s")
				_rect(g, 6, 4 + by, 6, 4, "S")
				_rect(g, 8, 7 + by, 5, 3, "C")
			1: # Wide outstretched glide
				_rect(g, 2, 9 + by, 10, 2, "s")
				_rect(g, 3, 11 + by, 9, 2, "C")
				_rect(g, 5, 13 + by, 6, 1, "c")
			2: # Deep sweeping downstroke
				_rect(g, 6, 12 + by, 6, 4, "C")
				_rect(g, 4, 15 + by, 5, 4, "S")
				_rect(g, 3, 18 + by, 3, 2, "s")
			_: # Tucked recovery stroke
				_rect(g, 5, 7 + by, 7, 3, "S")
				_rect(g, 7, 9 + by, 5, 3, "c")

		# Plum-cowled corvid torso & fanned blue-charcoal tail feathers
		_rect(g, 6, 12 + by, 5, 3, "c")
		_put(g, 5, 13 + by, "C")
		_rect(g, 10, 9 + by, 9, 7, "P")
		_rect(g, 10, 13 + by, 8, 3, "p")
		_rect(g, 12, 8 + by, 6, 3, "U")
		# Shadowed cowl & two glowing eyes + hooked bone beak
		_rect(g, 15, 9 + by, 4, 4, "O")
		_put(g, 16, 10 + by, "Y")
		_put(g, 18, 10 + by, "y")
		_rect(g, 19, 10 + by, 4, 2, "B")
		_put(g, 20, 10 + by, "W")
		_put(g, 23, 11 + by, "b")

		# Near wing overlapping flank
		match f:
			0:
				_rect(g, 11, 3 + by, 5, 6, "C")
				_rect(g, 11, 3 + by, 4, 2, "S")
			1:
				_rect(g, 10, 11 + by, 7, 3, "C")
				_rect(g, 11, 11 + by, 5, 1, "S")
			2:
				_rect(g, 11, 13 + by, 5, 6, "C")
				_rect(g, 12, 18 + by, 3, 2, "S")
			_:
				_rect(g, 11, 9 + by, 5, 4, "C")
				_put(g, 12, 9 + by, "S")

		# Tucked bone talons
		_put(g, 14, 16 + by, "b")
		_put(g, 15, 17 + by, "B")
		_put(g, 17, 16 + by, "b")

		var pair: Array = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])
	_frames_cache[EnemyKind.FAST] = norms
	_flash_cache[EnemyKind.FAST] = flashes


static func _build_bonehorn_frames() -> void:
	# Family 3 (TANK): Ossuary Bonehorn Hulker (40x40) — basalt stone, moss & weathered bone brute
	var norms: Array[CanvasTexture] = []
	var flashes: Array[ImageTexture] = []
	for f in range(4):
		var g := _make_grid(40, 40)
		var bob: int = 1 if (f == 0 or f == 2) else 0
		var sway: int = 1 if f == 1 else (-1 if f == 3 else 0)

		var bl_y: int = 37 - (2 if f == 3 else 0)
		var fl_y: int = 37 - (2 if f == 1 else 0)
		var br_y: int = 37 - (2 if f == 1 else 0)
		var fr_y: int = 37 - (2 if f == 3 else 0)

		# Far dark-stone legs
		_rect(g, 9, 26 + bob, 4, bl_y - (26 + bob), "c")
		_rect(g, 23, 26 + bob, 4, fl_y - (26 + bob), "c")

		# Massive hunched basalt-stone & moss back torso
		_rect(g, 8 + sway, 15 + bob, 19, 12, "C")
		_rect(g, 10 + sway, 12 + bob, 15, 4, "S")
		_rect(g, 8 + sway, 22 + bob, 19, 5, "c")
		# Lush moss cap across hunched spine
		_rect(g, 11 + sway, 11 + bob, 11, 4, "M")
		_rect(g, 13 + sway, 11 + bob, 6, 2, "L")
		_put(g, 15 + sway, 10 + bob, "l")
		# Exposed weathered-bone ribcage cages along flank
		for rx in [12, 16, 20]:
			_rect(g, rx + sway, 18 + bob, 2, 6, "B")
			_put(g, rx + sway, 18 + bob, "W")
			_put(g, rx + sway, 23 + bob, "b")

		# Heavy near stone pillar-legs with bone knuckle plates
		_rect(g, 12, 25 + bob, 5, br_y - (25 + bob), "S")
		_rect(g, 12, br_y - 3, 5, 2, "B")
		_rect(g, 12, br_y - 1, 5, 2, "c")

		_rect(g, 25, 25 + bob, 5, fr_y - (25 + bob), "S")
		_rect(g, 25, fr_y - 3, 5, 2, "B")
		_rect(g, 25, fr_y - 1, 5, 2, "c")

		# Weathered-bone horned beast skull (right)
		var hx: int = 25 + sway
		var hy: int = 14 + bob
		_rect(g, hx, hy, 8, 8, "B")
		_rect(g, hx + 1, hy, 6, 2, "W")
		_rect(g, hx + 6, hy + 3, 5, 4, "B")
		_rect(g, hx + 6, hy + 6, 5, 2, "b")
		_rect(g, hx + 2, hy + 2, 3, 3, "O")
		_put(g, hx + 3, hy + 3, "Y")
		_put(g, hx + 4, hy + 3, "y")

		# Sweeping gnarled bone-and-timber horns
		_rect(g, hx - 2, hy - 5, 3, 6, "a")
		_rect(g, hx - 5, hy - 8, 3, 4, "A")
		_rect(g, hx + 2, hy - 6, 3, 6, "A")
		_rect(g, hx + 4, hy - 10, 3, 5, "B")
		_put(g, hx + 5, hy - 10, "W")
		_put(g, hx + 5, hy - 6, "M")

		var pair: Array = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])
	_frames_cache[EnemyKind.TANK] = norms
	_flash_cache[EnemyKind.TANK] = flashes


static func _build_archwarden_frames() -> void:
	# Family 4 (ELITE): Runebound Arch-Warden (44x46) — towering occult sentinel with
	# royal-violet & tarnished-gold vestments, hovering stone pauldrons, broken crown-halo,
	# and pulsing runic tabard markings.
	var norms: Array[CanvasTexture] = []
	var flashes: Array[ImageTexture] = []
	for f in range(4):
		var g := _make_grid(44, 46)
		var surge_y: int = -1 if (f == 1 or f == 2) else 0
		var cape_flare: int = 1 if (f == 1 or f == 3) else 0
		var pauldron_dy: int = -1 if (f % 2 == 1) else 0

		# Tattered royal-violet outer mantle & trailing hem wisps (rows 18..42)
		_rect(g, 13 - cape_flare, 20 + surge_y, 18 + cape_flare * 2, 19, "v")
		_rect(g, 15, 19 + surge_y, 14, 18, "V")
		# Jagged floating hem tatters
		for tx in [13, 17, 22, 27, 30]:
			_rect(g, tx, 38 + surge_y + ((tx + f) % 2), 2, 4, "v")

		# Central tarnished-gold & violet ceremonial tabard with glowing rune sigils
		_rect(g, 19, 21 + surge_y, 6, 16, "g")
		_rect(g, 20, 21 + surge_y, 4, 15, "v")
		var rune_c: String = "K" if (f % 2 == 0) else "Z"
		_rect(g, 21, 23 + surge_y, 2, 3, rune_c)
		_rect(g, 20, 28 + surge_y, 4, 1, "K")
		_rect(g, 21, 30 + surge_y, 2, 4, "Z" if (f % 2 == 0) else "K")

		# Floating carved basalt-stone & gold-trimmed pauldrons flanking shoulders
		_rect(g, 8, 16 + surge_y + pauldron_dy, 6, 8, "C")
		_rect(g, 8, 16 + surge_y + pauldron_dy, 6, 2, "G")
		_put(g, 10, 20 + surge_y + pauldron_dy, "Z")

		_rect(g, 30, 16 + surge_y - pauldron_dy, 6, 8, "C")
		_rect(g, 30, 16 + surge_y - pauldron_dy, 6, 2, "G")
		_put(g, 33, 20 + surge_y - pauldron_dy, "Z")

		# Hooded bone-mask visage & three glowing eyes
		_rect(g, 17, 11 + surge_y, 10, 9, "V")
		_rect(g, 18, 12 + surge_y, 8, 7, "O")
		_rect(g, 19, 13 + surge_y, 6, 5, "W")
		_put(g, 20, 15 + surge_y, "O")
		_put(g, 23, 15 + surge_y, "O")
		_put(g, 20, 14 + surge_y, "y")
		_put(g, 23, 14 + surge_y, "y")
		_put(g, 21, 13 + surge_y, "Z") # third brow sigil

		# Broken hovering golden-stone crown halo crest above hood (rows 3..9)
		_rect(g, 14, 6 + surge_y, 3, 4, "G")
		_put(g, 15, 5 + surge_y, "K")
		_rect(g, 20, 3 + surge_y, 4, 5, "G")
		_rect(g, 21, 3 + surge_y, 2, 3, "K")
		_rect(g, 27, 6 + surge_y, 3, 4, "G")
		_put(g, 28, 5 + surge_y, "K")

		var pair: Array = _bake_pair(g)
		norms.append(pair[0])
		flashes.append(pair[1])
	_frames_cache[EnemyKind.ELITE] = norms
	_flash_cache[EnemyKind.ELITE] = flashes
