extends Node2D
class_name ArenaBackground

## Handcrafted multi-layer Eastward-inspired Sanctuary Ruins environment builder.
## Coordinates:
## - Layer 1 (BackgroundEnvironment, z=-60): Outer forest & sunken ruin silhouettes
## - Layer 2 (GroundBase, z=-50): Normal-mapped 32x32 multi-material tile composition
## - Layer 3 (GroundDecorations, z=-40): Stone plaza inlay, leaves, pebbles, pages,
##   and subtle 2-frame wind-swaying grass weeds
## - Layer 5 (YSortedWorld props): Perimeter 3/4 ruined walls + 4 intentional
##   environmental storytelling landmarks (NW Forgotten Magical Laboratory,
##   NE Ancient Library & Rune Shrine, SW Abandoned Campsite, SE Overgrown Grove)
## - Layer 7 (ForegroundEnvironment, z=30): Elevated overhanging corner canopy boughs
## - Layer 8 (World Ambient): Cool midnight-blue CanvasModulate + restrained central fill

const TS: int = PixelPipeline.TILE_SIZE # 32 virtual px

@export var half_size: Vector2 = Vector2(352.0, 224.0) # 22x14 playable tiles (704x448 vpx)

var _bg_layer: Node2D = null
var _ground_layer: Node2D = null
var _decor_layer: _GroundDecorLayer = null
var _ambient_modulate: CanvasModulate = null
var _center_fill_light: PointLight2D = null
var _wind_time: float = 0.0
var _wind_frame: int = 0
var _fg_boughs: Array[Sprite2D] = []
var _fg_base_pos: Array[Vector2] = []


class _OuterAbyssLayer extends Node2D:
	var arena_half: Vector2 = Vector2(352.0, 224.0)

	func _draw() -> void:
		var ext := Vector2(320.0, 220.0)
		var outer := Rect2(-arena_half - ext, (arena_half + ext) * 2.0)
		draw_rect(outer, Color("#0d1318"), true)

		# Layered dark pine/canopy & sunken masonry silhouettes framing outside walls
		var rng := RandomNumberGenerator.new()
		rng.seed = 77213
		var silhouette_dark := Color("#121a20")
		var silhouette_mid := Color("#162126")
		for i in range(64):
			var side: int = i % 4
			var p := Vector2.ZERO
			match side:
				0: p = Vector2(rng.randf_range(-arena_half.x - 140.0, arena_half.x + 140.0), -arena_half.y - rng.randf_range(26.0, 110.0))
				1: p = Vector2(rng.randf_range(-arena_half.x - 140.0, arena_half.x + 140.0), arena_half.y + rng.randf_range(24.0, 110.0))
				2: p = Vector2(-arena_half.x - rng.randf_range(24.0, 130.0), rng.randf_range(-arena_half.y - 80.0, arena_half.y + 80.0))
				_: p = Vector2(arena_half.x + rng.randf_range(24.0, 130.0), rng.randf_range(-arena_half.y - 80.0, arena_half.y + 80.0))
			var rx: int = rng.randi_range(16, 30)
			var ry: int = rng.randi_range(12, 22)
			draw_rect(Rect2(roundf(p.x - rx), roundf(p.y - ry), float(rx * 2), float(ry * 2)), silhouette_dark if (i % 2 == 0) else silhouette_mid, true)


class _GroundDecorLayer extends Node2D:
	var arena_half: Vector2 = Vector2(352.0, 224.0)
	var wind_step: int = 0
	var _leaves: Array[Dictionary] = []
	var _pebbles: Array[Dictionary] = []
	var _pages: Array[Vector2] = []
	var _weeds: Array[Vector2] = []
	var _stains: Array[Dictionary] = []

	func build_details() -> void:
		_leaves.clear()
		_pebbles.clear()
		_pages.clear()
		_weeds.clear()
		_stains.clear()

		var rng := RandomNumberGenerator.new()
		rng.seed = 33918

		# Scattered parchment pages near NW Laboratory & NE Library Shrine
		_pages = [
			Vector2(-202, -106), Vector2(-186, -118), Vector2(-248, -96),
			Vector2(194, -108), Vector2(214, -98),
		]

		# Subtle environmental dark moisture/alchemical stains
		_stains = [
			{"pos": Vector2(-216, -124), "w": 12, "h": 7, "col": Color(0.08, 0.06, 0.07, 0.35)},
			{"pos": Vector2(-224, 128), "w": 16, "h": 9, "col": Color(0.07, 0.06, 0.06, 0.38)},
			{"pos": Vector2(218, 120), "w": 14, "h": 8, "col": Color(0.07, 0.10, 0.08, 0.34)},
			{"pos": Vector2(18, -14), "w": 10, "h": 6, "col": Color(0.08, 0.10, 0.12, 0.26)},
		]

		# Wind-drifted fallen leaf clusters around edges, camp & grove
		for _i in range(44):
			var lx: float = roundf(rng.randf_range(-arena_half.x + 20.0, arena_half.x - 20.0))
			var ly: float = roundf(rng.randf_range(-arena_half.y + 20.0, arena_half.y - 20.0))
			if Vector2(lx, ly).length() < 64.0:
				continue
			_leaves.append({
				"pos": Vector2(lx, ly),
				"col": PixelPipeline.LEAF_OCHRE if rng.randf() > 0.48 else PixelPipeline.LEAF_RUST,
				"wide": rng.randf() > 0.4,
			})

		# Small flat pebbles & masonry chips
		for _i in range(48):
			var px: float = roundf(rng.randf_range(-arena_half.x + 18.0, arena_half.x - 18.0))
			var py: float = roundf(rng.randf_range(-arena_half.y + 18.0, arena_half.y - 18.0))
			_pebbles.append({
				"pos": Vector2(px, py),
				"hi": rng.randf() > 0.5,
			})

		# Animated swaying grass/weed tufts in mossy zones
		for _i in range(38):
			var wx: float = roundf(rng.randf_range(-arena_half.x + 26.0, arena_half.x - 26.0))
			var wy: float = roundf(rng.randf_range(-arena_half.y + 26.0, arena_half.y - 26.0))
			# Keep wooden lab floor & central stone ring clear of weeds
			if Vector2(wx, wy).length() < 78.0:
				continue
			if wx < -150.0 and wy < -80.0:
				continue
			_weeds.append(Vector2(wx, wy))

	func _draw() -> void:
		# 1. Subtle ground stains
		for st in _stains:
			var p: Vector2 = st["pos"]
			var w: float = float(st["w"])
			var h: float = float(st["h"])
			draw_rect(Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), st["col"], true)

		# 2. Central Sanctuary Stone Astrolabe / Courtyard Inlay (pixel-stepped masonry ring)
		_draw_pixel_circle_ring(Vector2.ZERO, 46, PixelPipeline.MORTAR_DARK)
		_draw_pixel_circle_ring(Vector2.ZERO, 45, PixelPipeline.STONE_LIGHT)
		_draw_pixel_circle_ring(Vector2.ZERO, 38, PixelPipeline.MORTAR_DARK)
		_draw_pixel_circle_ring(Vector2.ZERO, 37, PixelPipeline.STONE_DARK)
		_draw_pixel_circle_ring(Vector2.ZERO, 16, PixelPipeline.MORTAR_DARK)
		_draw_pixel_circle_ring(Vector2.ZERO, 15, PixelPipeline.STONE_LIGHT)
		# 4 cardinal stone keystones
		for dir in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var kp: Vector2 = (dir * 41.0).round()
			draw_rect(Rect2(kp.x - 3.0, kp.y - 3.0, 6.0, 6.0), PixelPipeline.STONE_LIGHT, true)
			draw_rect(Rect2(kp.x - 2.0, kp.y - 2.0, 4.0, 4.0), PixelPipeline.STONE_BASE, true)

		# 3. Perimeter canopy ground shadow skirt inside walls
		var sh := Color(0.03, 0.05, 0.09, 0.30)
		draw_rect(Rect2(-arena_half.x, -arena_half.y, arena_half.x * 2.0, 16.0), sh, true)
		draw_rect(Rect2(-arena_half.x, arena_half.y - 12.0, arena_half.x * 2.0, 12.0), sh, true)
		draw_rect(Rect2(-arena_half.x, -arena_half.y, 14.0, arena_half.y * 2.0), sh, true)
		draw_rect(Rect2(arena_half.x - 14.0, -arena_half.y, 14.0, arena_half.y * 2.0), sh, true)

		# 4. Pebbles
		for pb in _pebbles:
			var p: Vector2 = pb["pos"]
			draw_rect(Rect2(p.x, p.y + 1.0, 2.0, 1.0), PixelPipeline.MORTAR_DARK, true)
			draw_rect(Rect2(p.x, p.y, 2.0, 1.0), PixelPipeline.STONE_LIGHT if bool(pb["hi"]) else PixelPipeline.STONE_BASE, true)

		# 5. Fallen leaves
		for lf in _leaves:
			var p: Vector2 = lf["pos"]
			var c: Color = lf["col"]
			draw_rect(Rect2(p.x, p.y + 1.0, 2.0, 1.0), PixelPipeline.SOIL_DEEP, true)
			draw_rect(Rect2(p.x, p.y, 3.0 if bool(lf["wide"]) else 2.0, 1.0), c, true)
			draw_rect(Rect2(p.x + 1.0, p.y - 1.0, 1.0, 1.0), c.lightened(0.15), true)

		# 6. Forgotten loose parchment pages on floor
		for pg in _pages:
			draw_rect(Rect2(pg.x, pg.y + 1.0, 5.0, 4.0), PixelPipeline.WOOD_SHADOW, true)
			draw_rect(Rect2(pg.x, pg.y, 5.0, 4.0), PixelPipeline.BONE_LIGHT, true)
			draw_rect(Rect2(pg.x + 1.0, pg.y + 1.0, 3.0, 1.0), PixelPipeline.BONE_SHADOW, true)
			draw_rect(Rect2(pg.x + 1.0, pg.y + 2.0, 2.0, 1.0), PixelPipeline.BONE_SHADOW, true)

		# 7. Subtle 2-frame wind-swaying grass blades
		var lean: float = float(wind_step)
		for wp in _weeds:
			draw_rect(Rect2(wp.x - 1.0, wp.y + 1.0, 4.0, 1.0), PixelPipeline.MOSS_DEEP, true)
			draw_rect(Rect2(wp.x - 1.0, wp.y, 1.0, 1.0), PixelPipeline.MOSS_MID, true)
			draw_rect(Rect2(wp.x - 2.0 + lean, wp.y - 1.0, 1.0, 1.0), PixelPipeline.MOSS_LIGHT, true)
			draw_rect(Rect2(wp.x + 1.0, wp.y, 1.0, 1.0), PixelPipeline.MOSS_MID, true)
			draw_rect(Rect2(wp.x + 1.0 + lean, wp.y - 2.0, 1.0, 2.0), PixelPipeline.MOSS_LIGHT, true)
			draw_rect(Rect2(wp.x + lean, wp.y - 2.0, 1.0, 1.0), PixelPipeline.MOSS_TIP, true)

	func _draw_pixel_circle_ring(center: Vector2, radius: int, col: Color) -> void:
		var steps: int = maxi(24, radius * 4)
		for i in range(steps):
			var a: float = (TAU / float(steps)) * float(i)
			var px: float = roundf(center.x + cos(a) * float(radius))
			var py: float = roundf(center.y + sin(a) * float(radius) * 0.78)
			draw_rect(Rect2(px, py, 1.0, 1.0), col, true)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rebuild_ground_layers()
	_setup_world_lighting()


func rebuild_all(y_sort_root: Node2D, fg_root: Node2D) -> void:
	_rebuild_ground_layers()
	populate_props(y_sort_root)
	populate_foreground(fg_root)


func _process(delta: float) -> void:
	_wind_time += delta
	var step: int = 1 if (sin(_wind_time * 1.65) > 0.25) else 0
	if step != _wind_frame:
		_wind_frame = step
		if _decor_layer != null:
			_decor_layer.wind_step = _wind_frame
			_decor_layer.queue_redraw()

	# Subtle gentle canopy sway on Layer 7 foreground overhang boughs
	for i in range(_fg_boughs.size()):
		var b: Sprite2D = _fg_boughs[i]
		if is_instance_valid(b):
			var sway_x: float = roundf(sin(_wind_time * 1.2 + float(i) * 1.7))
			b.position = _fg_base_pos[i] + Vector2(sway_x, 0.0)


func _setup_world_lighting() -> void:
	if _ambient_modulate == null:
		_ambient_modulate = CanvasModulate.new()
		_ambient_modulate.name = "AmbientIllumination"
		_ambient_modulate.color = PixelPipeline.AMBIENT_MIDNIGHT
		add_child(_ambient_modulate)

	# Restrained cool-warm skylight fill over central courtyard so hero starts clearly legible
	if _center_fill_light == null:
		_center_fill_light = PointLight2D.new()
		_center_fill_light.texture = PixelPipeline.get_light_tex(192)
		_center_fill_light.position = Vector2(0.0, -8.0)
		_center_fill_light.color = Color("#c8dcf5")
		_center_fill_light.energy = 0.28
		_center_fill_light.height = 28.0
		_center_fill_light.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(_center_fill_light)


func _rebuild_ground_layers() -> void:
	if _bg_layer != null:
		_bg_layer.queue_free()
	if _ground_layer != null:
		_ground_layer.queue_free()
	if _decor_layer != null:
		_decor_layer.queue_free()

	# Layer 1: Background environment outside perimeter walls
	var abyss := _OuterAbyssLayer.new()
	abyss.name = "BackgroundEnvironment"
	abyss.arena_half = half_size
	abyss.z_index = -60
	add_child(abyss)
	_bg_layer = abyss

	# Layer 2: Handcrafted multi-material 32x32 normal-mapped tileset composition
	_ground_layer = Node2D.new()
	_ground_layer.name = "GroundBase"
	_ground_layer.z_index = -50
	_ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ground_layer)

	var cols_min: int = int(floor((-half_size.x - 96.0) / float(TS)))
	var cols_max: int = int(ceil((half_size.x + 96.0) / float(TS)))
	var rows_min: int = int(floor((-half_size.y - 96.0) / float(TS)))
	var rows_max: int = int(ceil((half_size.y + 96.0) / float(TS)))

	for ty in range(rows_min, rows_max):
		for tx in range(cols_min, cols_max):
			var mat: int = _choose_tile_material(tx, ty)
			var variant: int = _hash_variant(tx, ty)
			var sp := Sprite2D.new()
			sp.centered = false
			sp.texture = WorldTileset.get_tile(mat, variant)
			sp.position = Vector2(float(tx * TS), float(ty * TS))
			_ground_layer.add_child(sp)

	# Layer 3: Flat walkable storytelling ground decorations & swaying grass
	_decor_layer = _GroundDecorLayer.new()
	_decor_layer.name = "GroundDecorations"
	_decor_layer.arena_half = half_size
	_decor_layer.z_index = -40
	_decor_layer.build_details()
	add_child(_decor_layer)


func _hash_variant(tx: int, ty: int) -> int:
	return absi(tx * 73856093 ^ ty * 19349663) % 17


func _choose_tile_material(tx: int, ty: int) -> int:
	var cx: float = (float(tx) + 0.5) * float(TS)
	var cy: float = (float(ty) + 0.5) * float(TS)

	# Outside playable walls: deep mossy forest floor
	if absf(cx) > half_size.x + 16.0 or absf(cy) > half_size.y + 16.0:
		return WorldTileset.Mat.MOSS_SLATE

	# Zone 1: Central Sanctuary Courtyard (cracked stone slabs)
	var center_dist: float = Vector2(cx, cy * 1.18).length()
	if center_dist < 82.0:
		return WorldTileset.Mat.CRACKED_STONE

	# Zone 2 (NW): Forgotten Magical Laboratory weathered wooden plank platform
	if tx >= -10 and tx <= -5 and ty >= -6 and ty <= -3:
		return WorldTileset.Mat.WOOD_FLOOR

	# Zone 3 (NE): Ancient Library & Rune Shrine stone dais
	if tx >= 5 and tx <= 9 and ty >= -6 and ty <= -3:
		if (tx == 5 and ty == -3) or (tx == 9 and ty == -3):
			return WorldTileset.Mat.BROKEN_MASONRY
		return WorldTileset.Mat.CRACKED_STONE

	# Zone 4 (SW): Abandoned Expedition Campsite packed earth & wet mud
	if tx >= -10 and tx <= -5 and ty >= 2 and ty <= 5:
		if (tx == -9 and ty == 4) or (tx == -6 and ty == 5):
			return WorldTileset.Mat.MUD_PATCH
		return WorldTileset.Mat.DAMP_SOIL

	# Zone 5 (SE): Overgrown Ossuary & Ruined Colonnade
	if tx >= 5 and tx <= 9 and ty >= 2 and ty <= 5:
		if (tx == 7 and ty == 4):
			return WorldTileset.Mat.MUD_PATCH
		if (tx == 6 and ty == 3) or (tx == 8 and ty == 2):
			return WorldTileset.Mat.BROKEN_MASONRY
		return WorldTileset.Mat.MOSS_SLATE

	# Diagonal & cardinal ruined stone cobble pathways connecting center to all 4 landmarks
	var on_nw_path: bool = absf(cy - (cx * 0.56)) < 24.0 and cx < -55.0 and cx > -195.0
	var on_ne_path: bool = absf(cy - (-cx * 0.56)) < 24.0 and cx > 55.0 and cx < 195.0
	var on_sw_path: bool = absf(cy - (-cx * 0.52)) < 23.0 and cx < -55.0 and cx > -195.0
	var on_se_path: bool = absf(cy - (cx * 0.52)) < 23.0 and cx > 55.0 and cx < 195.0
	var on_ns_spine: bool = (tx == 0 or tx == -1) and absi(ty) <= 5
	if on_nw_path or on_ne_path or on_sw_path or on_se_path or on_ns_spine:
		return WorldTileset.Mat.STONE_PATH

	# Organic soil & broken masonry pockets breaking up mossy slate
	var h: int = _hash_variant(tx, ty)
	if h <= 2:
		return WorldTileset.Mat.DAMP_SOIL
	elif h == 3 and absi(tx) >= 3:
		return WorldTileset.Mat.BROKEN_MASONRY
	return WorldTileset.Mat.MOSS_SLATE


## Populates Layer 5 (YSortedWorld) with perimeter 3/4 ruined walls and 4
## distinct environmental storytelling compositions.
func populate_props(y_sort_root: Node2D) -> void:
	if y_sort_root == null:
		return
	for child in y_sort_root.get_children():
		if child is WorldProp:
			child.queue_free()

	# 1. Perimeter 3/4 Ruined Sanctuary Stone Walls (North, South, East, West)
	var nx_count: int = int((half_size.x * 2.0) / 32.0)
	for i in range(nx_count):
		var wx: float = -half_size.x + 16.0 + float(i) * 32.0
		var wall_id: String = "ruin_wall_h_b" if (i % 3 == 1) else "ruin_wall_h_a"
		# North wall (wizard walks in front of it)
		_add_prop(y_sort_root, wall_id, Vector2(wx, -half_size.y + 4.0), (i % 2 == 1), false)
		# South wall (overlaps lower feet when wizard hugs bottom edge — authentic 3/4 depth!)
		if i != nx_count / 2: # ruined southern gate gap flanked by pillars
			_add_prop(y_sort_root, wall_id, Vector2(wx, half_size.y + 12.0), (i % 2 == 0), false)

	var ny_count: int = int((half_size.y * 2.0) / 32.0)
	for j in range(ny_count):
		var wy: float = -half_size.y + 24.0 + float(j) * 32.0
		_add_prop(y_sort_root, "ruin_wall_v", Vector2(-half_size.x - 4.0, wy), false, false)
		_add_prop(y_sort_root, "ruin_wall_v", Vector2(half_size.x + 4.0, wy), true, false)

	# Southern ruined gateway flanking broken pillars
	_add_prop(y_sort_root, "broken_pillar_stump", Vector2(-22.0, half_size.y + 8.0), false, false)
	_add_prop(y_sort_root, "broken_pillar_stump", Vector2(22.0, half_size.y + 8.0), true, false)

	# 2. Central Plaza corner ritual candles (non-blocking warm light accents)
	_add_prop(y_sort_root, "candle_cluster", Vector2(-68.0, -44.0), false, false)
	_add_prop(y_sort_root, "candle_cluster", Vector2(68.0, -44.0), true, false)
	_add_prop(y_sort_root, "candle_cluster", Vector2(-68.0, 46.0), true, false)
	_add_prop(y_sort_root, "candle_cluster", Vector2(68.0, 46.0), false, false)

	# 3. Zone 2 (NW): Forgotten Magical Laboratory / Open-Air Study
	_add_prop(y_sort_root, "alchemist_shelf", Vector2(-244.0, -166.0), false, true)
	_add_prop(y_sort_root, "alchemy_table", Vector2(-206.0, -132.0), false, true)
	_add_prop(y_sort_root, "lantern_post", Vector2(-162.0, -148.0), false, true)
	_add_prop(y_sort_root, "wooden_crate_b", Vector2(-286.0, -146.0), false, true)
	_add_prop(y_sort_root, "wooden_barrel_a", Vector2(-278.0, -118.0), false, true)
	_add_prop(y_sort_root, "forgotten_books_pile", Vector2(-232.0, -108.0), false, false)

	# 4. Zone 3 (NE): Sunken Library & Ancient Rune Shrine
	_add_prop(y_sort_root, "ancient_monument", Vector2(236.0, -146.0), false, true)
	_add_prop(y_sort_root, "broken_pillar_tall", Vector2(188.0, -152.0), false, true)
	_add_prop(y_sort_root, "broken_pillar_stump", Vector2(282.0, -134.0), true, true)
	_add_prop(y_sort_root, "candle_cluster", Vector2(214.0, -124.0), false, false)
	_add_prop(y_sort_root, "forgotten_books_pile", Vector2(256.0, -116.0), true, false)
	_add_prop(y_sort_root, "mushroom_cluster", Vector2(296.0, -164.0), false, false)

	# 5. Zone 4 (SW): Abandoned Expedition Campsite
	_add_prop(y_sort_root, "campfire_remnant", Vector2(-232.0, 124.0), false, true)
	_add_prop(y_sort_root, "lantern_post", Vector2(-176.0, 102.0), true, true)
	_add_prop(y_sort_root, "wooden_crate_a", Vector2(-276.0, 114.0), false, true)
	_add_prop(y_sort_root, "wooden_barrel_b", Vector2(-264.0, 144.0), true, true)
	_add_prop(y_sort_root, "moss_rock_b", Vector2(-202.0, 158.0), false, false)
	_add_prop(y_sort_root, "fern_bush", Vector2(-306.0, 168.0), false, false)

	# 6. Zone 5 (SE): Overgrown Forest Ruins & Ossuary Grove
	_add_prop(y_sort_root, "dead_tree", Vector2(254.0, 134.0), false, true)
	_add_prop(y_sort_root, "broken_pillar_tall", Vector2(194.0, 118.0), true, true)
	_add_prop(y_sort_root, "moss_rock_a", Vector2(284.0, 158.0), false, true)
	_add_prop(y_sort_root, "mushroom_cluster", Vector2(232.0, 148.0), false, false)
	_add_prop(y_sort_root, "fern_bush", Vector2(214.0, 162.0), true, false)
	_add_prop(y_sort_root, "candle_cluster", Vector2(174.0, 126.0), false, false)

	# 7. Perimeter framing dead trees & mossy rocks at extreme corners
	_add_prop(y_sort_root, "dead_tree", Vector2(-322.0, -176.0), true, true)
	_add_prop(y_sort_root, "dead_tree", Vector2(322.0, -174.0), false, true)
	_add_prop(y_sort_root, "moss_rock_a", Vector2(-318.0, 188.0), true, true)
	_add_prop(y_sort_root, "fern_bush", Vector2(-118.0, -196.0), false, false)
	_add_prop(y_sort_root, "fern_bush", Vector2(124.0, -196.0), true, false)
	_add_prop(y_sort_root, "mushroom_cluster", Vector2(-318.0, -42.0), false, false)
	_add_prop(y_sort_root, "mushroom_cluster", Vector2(316.0, 36.0), true, false)


func _add_prop(parent: Node2D, id: String, pos: Vector2, flip_x: bool, collide: bool) -> WorldProp:
	var p := WorldProp.new()
	p.setup(id, pos, flip_x, collide)
	parent.add_child(p)
	return p


## Populates Layer 7 (ForegroundEnvironment, z=30) with elevated dark canopy
## overhang clusters at the 4 sanctuary corners for multi-plane depth.
func populate_foreground(fg_root: Node2D) -> void:
	if fg_root == null:
		return
	for child in fg_root.get_children():
		child.queue_free()
	_fg_boughs.clear()
	_fg_base_pos.clear()

	var bough_tex: ImageTexture = _build_canopy_bough_tex()
	var corners: Array[Dictionary] = [
		{"pos": Vector2(-half_size.x + 28.0, -half_size.y + 18.0), "flip_h": false, "flip_v": false},
		{"pos": Vector2(half_size.x - 28.0, -half_size.y + 18.0), "flip_h": true, "flip_v": false},
		{"pos": Vector2(-half_size.x + 28.0, half_size.y - 10.0), "flip_h": false, "flip_v": true},
		{"pos": Vector2(half_size.x - 28.0, half_size.y - 10.0), "flip_h": true, "flip_v": true},
	]
	for c in corners:
		var sp := Sprite2D.new()
		sp.texture = bough_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.flip_h = bool(c["flip_h"])
		sp.flip_v = bool(c["flip_v"])
		sp.position = c["pos"]
		sp.modulate = Color(1.0, 1.0, 1.0, 0.84)
		fg_root.add_child(sp)
		_fg_boughs.append(sp)
		_fg_base_pos.append(c["pos"])


func _build_canopy_bough_tex() -> ImageTexture:
	var w := 76
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var deep := Color("#0e1519")
	var mid := Color("#162324")
	var rim := Color("#213432")

	var blobs: Array = [
		Vector3(14, 12, 18), Vector3(34, 10, 16), Vector3(54, 8, 13),
		Vector3(12, 28, 15), Vector3(28, 22, 14), Vector3(8, 40, 10),
	]
	for b in blobs:
		var bv: Vector3 = b
		var r: int = int(bv.z)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var px: int = int(bv.x) + dx
				var py: int = int(bv.y) + dy
				if px < 0 or px >= w or py < 0 or py >= h:
					continue
				var d2: float = float(dx * dx + dy * dy) / float(r * r)
				if d2 <= 0.72:
					img.set_pixel(px, py, deep)
				elif d2 <= 1.0:
					img.set_pixel(px, py, rim if (dx + dy > r * 0.45) else mid)
	return ImageTexture.create_from_image(img)
