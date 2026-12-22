extends RefCounted
class_name PropLibrary

## Reusable handcrafted 3/4 oblique pixel-art environmental prop library.
## Every prop is authored at native 1:1 virtual pixel resolution with:
## - Visible top surface + front-facing vertical plane (elevated 3/4 perspective)
## - Controlled Eastward-style pixel clusters & material-tinted outlines
## - Automatic tangent-space normal map (CanvasTexture) for 2D light interaction
## - Metadata for ground contact shadow, collision footprint, animation frames,
##   and localized light emission (lanterns, candles, rune monuments, campfires).

static var _spec_cache: Dictionary = {} # prop_id -> Dictionary


static func get_prop_spec(prop_id: String) -> Dictionary:
	if _spec_cache.has(prop_id):
		return _spec_cache[prop_id] as Dictionary
	var spec: Dictionary = _build_spec(prop_id)
	_spec_cache[prop_id] = spec
	return spec


static func _palette() -> Dictionary:
	return {
		".": Color(0, 0, 0, 0),
		"O": PixelPipeline.INK_DARK,
		"u": PixelPipeline.INK_SLATE,
		"n": PixelPipeline.INK_UMBER,
		# Stone ramp
		"1": PixelPipeline.STONE_SHADOW,
		"2": PixelPipeline.STONE_DARK,
		"3": PixelPipeline.STONE_BASE,
		"4": PixelPipeline.STONE_LIGHT,
		"5": PixelPipeline.STONE_RIM,
		# Moss & foliage ramp
		"m": PixelPipeline.MOSS_DEEP,
		"M": PixelPipeline.MOSS_BASE,
		"g": PixelPipeline.MOSS_MID,
		"G": PixelPipeline.MOSS_LIGHT,
		"l": PixelPipeline.MOSS_TIP,
		# Wood & brass ramp
		"w": PixelPipeline.WOOD_SHADOW,
		"W": PixelPipeline.WOOD_DARK,
		"t": PixelPipeline.WOOD_BASE,
		"T": PixelPipeline.WOOD_LIGHT,
		"r": PixelPipeline.WOOD_RIM,
		"b": PixelPipeline.BRASS_DARK,
		"B": PixelPipeline.BRASS_LIGHT,
		"Y": PixelPipeline.BRASS_GLEAM,
		# Bone, wax, parchment & books
		"p": PixelPipeline.BONE_SHADOW,
		"P": PixelPipeline.BONE_MID,
		"c": PixelPipeline.BONE_LIGHT,
		"C": PixelPipeline.BONE_HI,
		"R": Color("#a83e32"), # red tome / cloth
		"k": Color("#752822"),
		"A": Color("#2d7a78"), # teal tome / flask
		"a": Color("#1d4f52"),
		"V": Color("#6c4b82"), # plum tome
		# Emissive fire / arcane pixels
		"F": Color("#ff7930"),
		"f": Color("#ffb947"),
		"H": Color("#fff5c0"),
		"Q": Color("#4fcde8"),
		"q": Color("#bff8ff"),
	}


static func _make_grid(w: int, h: int) -> Array[String]:
	var g: Array[String] = []
	for _y in range(h):
		g.append(".".repeat(w))
	return g


static func _put(g: Array[String], x: int, y: int, ch: String) -> void:
	var h: int = g.size()
	var w: int = g[0].length()
	if x < 0 or x >= w or y < 0 or y >= h:
		return
	var row: String = g[y]
	g[y] = row.substr(0, x) + ch + row.substr(x + 1)


static func _rect(g: Array[String], x: int, y: int, rw: int, rh: int, ch: String) -> void:
	for dy in range(rh):
		for dx in range(rw):
			_put(g, x + dx, y + dy, ch)


static func _bake_frame(g: Array[String], auto_outline: bool = true, outline_ch: String = "O", bevel: float = 1.8) -> CanvasTexture:
	var h: int = g.size()
	var w: int = g[0].length()
	var pal: Dictionary = _palette()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var out_col: Color = pal.get(outline_ch, PixelPipeline.INK_DARK)

	if auto_outline:
		for y in range(h):
			for x in range(w):
				if g[y][x] != ".":
					continue
				var touches := false
				for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var nx: int = x + off.x
					var ny: int = y + off.y
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						var nch: String = g[ny][nx]
						if nch != "." and nch != "H" and nch != "q":
							touches = true
							break
				if touches:
					img.set_pixel(x, y, out_col)

	for y in range(h):
		for x in range(w):
			var ch: String = g[y][x]
			if ch != "." and pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)

	return PixelPipeline.make_canvas_tex(img, bevel, false)


static func _build_spec(prop_id: String) -> Dictionary:
	match prop_id:
		"ruin_wall_h_a", "ruin_wall_h_b":
			var alt: bool = (prop_id == "ruin_wall_h_b")
			var g := _make_grid(32, 26)
			# 3/4 Top stone coping cap (rows 2..9)
			_rect(g, 0, 2, 32, 8, "4")
			_rect(g, 0, 2, 32, 2, "5")
			_rect(g, 0, 9, 32, 1, "2")
			_rect(g, 15, 2, 1, 8, "1")
			if alt:
				# Crumbling missing notch + mossy cap
				_rect(g, 10, 2, 5, 3, ".")
				_rect(g, 4, 3, 6, 4, "g")
				_rect(g, 5, 3, 3, 2, "G")
			else:
				_rect(g, 20, 4, 7, 4, "g")
				_rect(g, 21, 4, 4, 2, "G")
			# Front-facing coursed masonry face (rows 10..24)
			_rect(g, 0, 10, 32, 15, "3")
			_rect(g, 0, 10, 32, 2, "1") # overhang shadow under cap
			_rect(g, 0, 17, 32, 1, "1") # horizontal mortar course
			_rect(g, 0, 23, 32, 2, "1") # dark base footing
			for sx in [8, 22]:
				_rect(g, sx, 11, 1, 6, "1")
				_put(g, sx + 1, 12, "4")
			for sx in [4, 15, 27]:
				_rect(g, sx, 18, 1, 5, "1")
				_put(g, sx + 1, 19, "4")
			# Moss creeping up base
			_rect(g, 2 if alt else 17, 22, 6, 3, "M")
			_rect(g, 3 if alt else 18, 21, 4, 2, "g")
			return {
				"frames": [_bake_frame(g, false, "u", 2.1)],
				"pivot": Vector2(16, 25),
				"shadow": Vector2i(16, 4),
				"collider_r": 0.0,
			}

		"ruin_wall_v":
			var g := _make_grid(16, 32)
			# 3/4 vertical side wall: top coping (x=2..13) + side masonry face
			_rect(g, 2, 0, 12, 32, "1")
			_rect(g, 3, 0, 10, 32, "4")
			_rect(g, 3, 0, 2, 32, "5")
			_rect(g, 11, 0, 2, 32, "2")
			for sy in [7, 16, 24]:
				_rect(g, 3, sy, 10, 1, "1")
				_rect(g, 4, sy + 1, 7, 1, "5")
			_rect(g, 4, 10, 5, 4, "g")
			_put(g, 5, 10, "G")
			return {
				"frames": [_bake_frame(g, false, "u", 2.0)],
				"pivot": Vector2(8, 31),
				"shadow": Vector2i(8, 4),
				"collider_r": 0.0,
			}

		"broken_pillar_tall":
			var g := _make_grid(24, 44)
			# Square stone plinth base (rows 33..41)
			_rect(g, 3, 33, 18, 3, "4")
			_rect(g, 4, 33, 16, 1, "5")
			_rect(g, 3, 36, 18, 6, "2")
			_rect(g, 4, 36, 5, 5, "3")
			_rect(g, 3, 41, 18, 1, "1")
			# Fluted cylindrical column shaft (rows 11..33)
			_rect(g, 6, 11, 12, 23, "3")
			_rect(g, 6, 12, 2, 21, "4")
			_rect(g, 8, 13, 1, 20, "5")
			_rect(g, 11, 14, 1, 19, "2")
			_rect(g, 14, 13, 1, 20, "2")
			_rect(g, 16, 12, 2, 21, "1")
			# Jagged broken 3/4 top cross-section (rows 6..12)
			_rect(g, 7, 7, 9, 4, "4")
			_rect(g, 8, 6, 6, 2, "5")
			_rect(g, 13, 9, 4, 3, "2")
			# Draped moss cluster
			_rect(g, 6, 11, 5, 4, "g")
			_rect(g, 7, 10, 3, 2, "G")
			_rect(g, 4, 39, 6, 3, "M")
			_put(g, 5, 39, "g")
			return {
				"frames": [_bake_frame(g, true, "u", 2.1)],
				"pivot": Vector2(12, 42),
				"shadow": Vector2i(11, 4),
				"collider_r": 7.5,
			}

		"broken_pillar_stump":
			var g := _make_grid(22, 26)
			_rect(g, 3, 16, 16, 3, "4")
			_rect(g, 3, 19, 16, 5, "2")
			_rect(g, 4, 19, 5, 4, "3")
			_rect(g, 5, 8, 12, 9, "3")
			_rect(g, 5, 9, 3, 8, "4")
			_rect(g, 14, 9, 3, 8, "1")
			# Visible elliptical stone top face
			_rect(g, 6, 5, 10, 4, "4")
			_rect(g, 7, 5, 7, 2, "5")
			_rect(g, 11, 7, 4, 2, "3")
			_rect(g, 5, 8, 4, 3, "g")
			_put(g, 6, 8, "G")
			return {
				"frames": [_bake_frame(g, true, "u", 2.0)],
				"pivot": Vector2(11, 24),
				"shadow": Vector2i(10, 4),
				"collider_r": 6.5,
			}

		"ancient_monument":
			# 2-frame subtly pulsing rune obelisk
			var frames: Array[CanvasTexture] = []
			for f in range(2):
				var g := _make_grid(32, 52)
				# Stepped stone altar base (rows 39..49)
				_rect(g, 3, 43, 26, 3, "4")
				_rect(g, 3, 46, 26, 4, "2")
				_rect(g, 6, 38, 20, 3, "4")
				_rect(g, 6, 41, 20, 3, "3")
				# Tapered monolith body (rows 8..38)
				_rect(g, 9, 12, 14, 27, "3")
				_rect(g, 9, 12, 3, 27, "4")
				_rect(g, 10, 12, 1, 26, "5")
				_rect(g, 20, 12, 3, 27, "2")
				_rect(g, 22, 13, 1, 26, "1")
				# Pyramidal bevel apex (rows 4..11)
				_rect(g, 10, 9, 12, 3, "4")
				_rect(g, 11, 6, 10, 3, "4")
				_rect(g, 13, 4, 6, 2, "5")
				_rect(g, 18, 7, 3, 5, "2")
				# Glowing carved arcane rune glyph down front face
				var r_hi: String = "q" if f == 0 else "Q"
				var r_lo: String = "Q"
				_rect(g, 15, 16, 2, 14, r_lo)
				_rect(g, 13, 19, 6, 1, r_lo)
				_rect(g, 14, 24, 4, 1, r_lo)
				_put(g, 15, 19, r_hi)
				_put(g, 16, 24, r_hi)
				# Moss drapes
				_rect(g, 9, 13, 4, 4, "g")
				_put(g, 10, 12, "G")
				_rect(g, 5, 45, 7, 4, "M")
				_rect(g, 6, 44, 4, 2, "g")
				frames.append(_bake_frame(g, true, "u", 2.2))
			return {
				"frames": frames,
				"frame_dur": 0.75,
				"pivot": Vector2(16, 50),
				"shadow": Vector2i(15, 5),
				"collider_r": 10.0,
				"light": {
					"offset": Vector2(0, -24),
					"color": PixelPipeline.LIGHT_ARCANE,
					"energy": 0.72,
					"diameter": 112,
					"flicker": 0.08,
				},
			}

		"wooden_crate_a", "wooden_crate_b":
			var tarp: bool = (prop_id == "wooden_crate_b")
			var g := _make_grid(20, 22)
			# 3/4 Top plank lid (rows 2..8)
			_rect(g, 2, 2, 16, 6, "T")
			_rect(g, 2, 2, 16, 1, "r")
			_rect(g, 2, 5, 16, 1, "t")
			_rect(g, 2, 8, 16, 1, "w")
			# Front timber crate face with frame & diagonal slat (rows 9..19)
			_rect(g, 2, 9, 16, 11, "t")
			_rect(g, 2, 9, 16, 2, "W")
			_rect(g, 2, 18, 16, 2, "W")
			_rect(g, 2, 9, 2, 11, "T")
			_rect(g, 16, 9, 2, 11, "w")
			for d in range(8):
				_put(g, 5 + d, 11 + (d * 6) / 8, "T")
				_put(g, 5 + d, 12 + (d * 6) / 8, "W")
			# Brass corner studs
			_put(g, 3, 10, "B")
			_put(g, 16, 10, "b")
			_put(g, 3, 18, "b")
			if tarp:
				# Folded teal alchemist cloth draped over top-right corner
				_rect(g, 8, 2, 10, 6, "A")
				_rect(g, 9, 2, 7, 2, "Q")
				_rect(g, 11, 8, 7, 5, "a")
			return {
				"frames": [_bake_frame(g, true, "n", 1.85)],
				"pivot": Vector2(10, 20),
				"shadow": Vector2i(10, 4),
				"collider_r": 6.5,
			}

		"wooden_barrel_a", "wooden_barrel_b":
			var mossy: bool = (prop_id == "wooden_barrel_b")
			var g := _make_grid(18, 24)
			# Rounded coopered barrel silhouette
			_rect(g, 4, 3, 10, 4, "T")  # elliptical top lid
			_rect(g, 5, 3, 8, 2, "r")
			_rect(g, 5, 5, 8, 2, "W")   # inset rim shadow
			_rect(g, 3, 7, 12, 14, "t")
			_rect(g, 4, 21, 10, 1, "w")
			# Vertical stave shading (light left, dark right)
			_rect(g, 3, 7, 3, 13, "T")
			_rect(g, 7, 7, 1, 14, "W")
			_rect(g, 11, 7, 1, 14, "W")
			_rect(g, 13, 7, 2, 13, "w")
			# Dark iron / brass hoops
			_rect(g, 3, 9, 12, 2, "1")
			_put(g, 5, 9, "4")
			_rect(g, 3, 17, 12, 2, "1")
			_put(g, 5, 17, "4")
			if mossy:
				_rect(g, 4, 18, 5, 3, "M")
				_put(g, 5, 18, "g")
			return {
				"frames": [_bake_frame(g, true, "n", 1.9)],
				"pivot": Vector2(9, 22),
				"shadow": Vector2i(8, 3),
				"collider_r": 6.0,
			}

		"alchemist_shelf":
			# Dense Eastward-style stocked wooden bookcase / potion rack
			var g := _make_grid(36, 40)
			# Top cornice & 3/4 top plank
			_rect(g, 2, 3, 32, 4, "T")
			_rect(g, 2, 3, 32, 1, "r")
			_rect(g, 3, 7, 30, 31, "w") # deep shadowed shelf interior
			# Side uprights & 3 horizontal shelves
			_rect(g, 3, 7, 3, 31, "t")
			_rect(g, 3, 7, 1, 31, "T")
			_rect(g, 30, 7, 3, 31, "W")
			for sy in [16, 26, 36]:
				_rect(g, 3, sy, 30, 2, "T")
				_rect(g, 3, sy + 1, 30, 1, "W")
			# Top shelf: glowing cyan flask, amber jar, stacked scroll & red books
			_rect(g, 8, 11, 3, 5, "A")
			_put(g, 9, 12, "q")
			_put(g, 8, 10, "c")
			_rect(g, 13, 12, 3, 4, "B")
			_put(g, 14, 12, "Y")
			_rect(g, 19, 10, 2, 6, "R")
			_rect(g, 21, 11, 2, 5, "V")
			_rect(g, 23, 10, 3, 6, "B")
			_rect(g, 26, 12, 2, 4, "c")
			# Middle shelf: tightly packed colorful grimoire spines
			_rect(g, 7, 19, 2, 7, "R")
			_rect(g, 9, 20, 2, 6, "k")
			_rect(g, 11, 19, 3, 7, "A")
			_rect(g, 14, 21, 2, 5, "c")
			_rect(g, 18, 19, 2, 7, "V")
			_rect(g, 20, 20, 3, 6, "B")
			_rect(g, 23, 19, 2, 7, "R")
			_rect(g, 26, 22, 3, 4, "P")
			# Bottom shelf: small crate, rolled parchment scrolls, mossy corner
			_rect(g, 7, 29, 7, 7, "t")
			_rect(g, 7, 29, 7, 1, "T")
			_put(g, 10, 32, "B")
			_rect(g, 17, 32, 5, 4, "c")
			_rect(g, 23, 31, 5, 5, "k")
			_rect(g, 29, 34, 4, 4, "M")
			_put(g, 30, 34, "g")
			return {
				"frames": [_bake_frame(g, true, "n", 2.0)],
				"pivot": Vector2(18, 38),
				"shadow": Vector2i(17, 4),
				"collider_r": 10.5,
			}

		"alchemy_table":
			# 3-frame candle-lit 3/4 study table with open grimoire & flask
			var frames: Array[CanvasTexture] = []
			for f in range(3):
				var g := _make_grid(34, 26)
				# Table legs
				_rect(g, 4, 15, 3, 9, "W")
				_rect(g, 27, 15, 3, 9, "w")
				_rect(g, 7, 16, 2, 6, "w")
				_rect(g, 25, 16, 2, 6, "w")
				# 3/4 Wooden tabletop (rows 8..15)
				_rect(g, 2, 8, 30, 6, "T")
				_rect(g, 2, 8, 30, 1, "r")
				_rect(g, 2, 11, 30, 1, "t")
				_rect(g, 2, 14, 30, 3, "W")
				# Open parchment grimoire on left-center
				_rect(g, 6, 6, 11, 5, "k")
				_rect(g, 7, 6, 4, 4, "C")
				_rect(g, 12, 6, 4, 4, "c")
				_put(g, 8, 8, "1")
				_put(g, 13, 8, "R")
				# Teal glass potion flask on right
				_rect(g, 20, 6, 4, 4, "A")
				_put(g, 21, 5, "c")
				_put(g, 21, 7, "q")
				# Wax candle + flickering pixel flame on top-right
				_rect(g, 26, 5, 2, 5, "C")
				var fx_off: int = -1 if f == 1 else (1 if f == 2 else 0)
				_put(g, 26, 3, "F")
				_put(g, 26 + fx_off, 2, "f")
				_put(g, 26, 4, "H")
				frames.append(_bake_frame(g, true, "n", 1.9))
			return {
				"frames": frames,
				"frame_dur": 0.16,
				"pivot": Vector2(17, 24),
				"shadow": Vector2i(16, 4),
				"collider_r": 9.5,
				"light": {
					"offset": Vector2(9, -20),
					"color": PixelPipeline.LIGHT_CANDLE,
					"energy": 0.86,
					"diameter": 116,
					"flicker": 0.12,
				},
			}

		"forgotten_books_pile":
			var g := _make_grid(18, 15)
			# Bottom large tome (plum)
			_rect(g, 3, 9, 12, 4, "V")
			_rect(g, 4, 11, 10, 2, "c")
			# Middle angled tome (terracotta red)
			_rect(g, 4, 6, 10, 3, "R")
			_rect(g, 5, 8, 8, 1, "C")
			_put(g, 8, 6, "B")
			# Top small teal notebook
			_rect(g, 5, 3, 7, 3, "A")
			_put(g, 8, 4, "Y")
			return {
				"frames": [_bake_frame(g, true, "n", 1.6)],
				"pivot": Vector2(9, 13),
				"shadow": Vector2i(8, 3),
				"collider_r": 0.0,
			}

		"lantern_post":
			# 3-frame warm flickering brass lantern hanging from crooked timber & iron post
			var frames: Array[CanvasTexture] = []
			for f in range(3):
				var g := _make_grid(20, 42)
				# Stone footing & tall wooden post (x=5..7)
				_rect(g, 3, 36, 7, 4, "3")
				_rect(g, 4, 36, 5, 1, "4")
				_rect(g, 5, 7, 3, 30, "W")
				_rect(g, 5, 7, 1, 29, "T")
				# Top horizontal cross-arm & diagonal brace
				_rect(g, 4, 6, 12, 2, "T")
				_rect(g, 4, 7, 12, 1, "W")
				_put(g, 8, 9, "W")
				_put(g, 9, 8, "T")
				# Hanging iron chain & brass lantern housing (x=12..16, y=9..18)
				_put(g, 14, 8, "1")
				_rect(g, 12, 10, 5, 2, "b")
				_put(g, 14, 9, "B")
				_rect(g, 12, 12, 5, 5, "F")
				_rect(g, 13, 12, 3, 4, "f")
				_put(g, 14, 13 + (1 if f == 2 else 0), "H")
				if f == 1:
					_put(g, 13, 13, "H")
				_rect(g, 12, 17, 5, 1, "b")
				frames.append(_bake_frame(g, true, "n", 1.85))
			return {
				"frames": frames,
				"frame_dur": 0.15,
				"pivot": Vector2(6, 40),
				"shadow": Vector2i(8, 3),
				"collider_r": 4.5,
				"embers": Vector2(8, -27),
				"light": {
					"offset": Vector2(8, -26),
					"color": PixelPipeline.LIGHT_LANTERN,
					"energy": 1.05,
					"diameter": 152,
					"flicker": 0.10,
				},
			}

		"candle_cluster":
			var frames: Array[CanvasTexture] = []
			for f in range(3):
				var g := _make_grid(14, 16)
				# Small mossy stone plinth
				_rect(g, 2, 11, 10, 3, "3")
				_rect(g, 3, 11, 8, 1, "4")
				# 3 melted wax candles of staggered heights
				_rect(g, 3, 7, 2, 5, "c")
				_rect(g, 6, 5, 3, 7, "C")
				_rect(g, 10, 8, 2, 4, "c")
				# Animated warm pixel flames
				var shift: int = 1 if f == 1 else 0
				_put(g, 4, 5, "F")
				_put(g, 4, 6, "H")
				_put(g, 7 + shift, 2, "f")
				_put(g, 7, 3, "F")
				_put(g, 7, 4, "H")
				_put(g, 10, 6 + (1 if f == 2 else 0), "f")
				_put(g, 10, 7, "H")
				frames.append(_bake_frame(g, true, "u", 1.5))
			return {
				"frames": frames,
				"frame_dur": 0.14,
				"pivot": Vector2(7, 14),
				"shadow": Vector2i(6, 2),
				"collider_r": 0.0,
				"light": {
					"offset": Vector2(0, -9),
					"color": PixelPipeline.LIGHT_CANDLE,
					"energy": 0.68,
					"diameter": 88,
					"flicker": 0.13,
				},
			}

		"campfire_remnant":
			var frames: Array[CanvasTexture] = []
			for f in range(3):
				var g := _make_grid(26, 18)
				# Ring of soot-stained river stones
				_rect(g, 3, 9, 20, 6, "1")
				for st in [Vector2i(3, 10), Vector2i(7, 12), Vector2i(13, 13), Vector2i(18, 12), Vector2i(20, 9), Vector2i(6, 8), Vector2i(15, 8)]:
					_rect(g, st.x, st.y, 3, 2, "3")
					_put(g, st.x, st.y, "4")
				# Crossed charred logs & glowing ember bed
				_rect(g, 8, 9, 10, 3, "w")
				_rect(g, 10, 7, 6, 3, "W")
				_rect(g, 10, 9, 6, 3, "F")
				_put(g, 12 + (f % 2), 9, "f")
				_put(g, 13, 10, "H" if f != 2 else "f")
				if f == 1:
					_put(g, 11, 6, "f")
				frames.append(_bake_frame(g, true, "u", 1.6))
			return {
				"frames": frames,
				"frame_dur": 0.20,
				"pivot": Vector2(13, 15),
				"shadow": Vector2i(12, 4),
				"collider_r": 7.0,
				"embers": Vector2(0, -6),
				"light": {
					"offset": Vector2(0, -6),
					"color": PixelPipeline.LIGHT_EMBER,
					"energy": 0.88,
					"diameter": 124,
					"flicker": 0.14,
				},
			}

		"dead_tree":
			var g := _make_grid(40, 54)
			# Spreading gnarled roots gripping soil (rows 42..50)
			_rect(g, 10, 46, 7, 3, "W")
			_rect(g, 7, 48, 5, 2, "w")
			_rect(g, 22, 46, 8, 3, "w")
			_rect(g, 27, 48, 5, 2, "w")
			_rect(g, 16, 47, 7, 4, "W")
			# Twisted hollow trunk (rows 18..47)
			_rect(g, 15, 20, 10, 27, "t")
			_rect(g, 15, 20, 3, 26, "T")
			_rect(g, 22, 20, 3, 27, "w")
			_rect(g, 18, 31, 4, 7, "O") # dark hollow knot
			_rect(g, 18, 22, 1, 8, "W")
			# Bare crooked upper boughs (rows 4..22)
			_rect(g, 11, 14, 6, 4, "t")
			_rect(g, 6, 9, 6, 4, "T")
			_rect(g, 3, 6, 4, 3, "T")
			_rect(g, 23, 13, 6, 4, "W")
			_rect(g, 28, 8, 6, 4, "t")
			_rect(g, 32, 5, 4, 3, "W")
			_rect(g, 17, 10, 5, 10, "t")
			_rect(g, 19, 4, 4, 7, "T")
			# Clinging moss patches at root base & fork
			_rect(g, 14, 44, 5, 3, "M")
			_put(g, 15, 44, "g")
			_rect(g, 15, 18, 4, 2, "g")
			return {
				"frames": [_bake_frame(g, true, "n", 2.0)],
				"pivot": Vector2(20, 50),
				"shadow": Vector2i(15, 5),
				"collider_r": 8.5,
			}

		"moss_rock_a", "moss_rock_b":
			var large: bool = (prop_id == "moss_rock_a")
			var g := _make_grid(26 if large else 18, 20 if large else 15)
			if large:
				_rect(g, 4, 7, 18, 10, "3")
				_rect(g, 3, 10, 20, 6, "2")
				_rect(g, 5, 15, 16, 2, "1")
				_rect(g, 6, 5, 13, 4, "4")
				# Lush olive moss blanket on top-left plane
				_rect(g, 6, 4, 11, 5, "g")
				_rect(g, 7, 4, 7, 2, "G")
				_put(g, 9, 3, "l")
				_rect(g, 5, 8, 6, 3, "M")
			else:
				_rect(g, 3, 5, 12, 7, "3")
				_rect(g, 4, 9, 11, 3, "2")
				_rect(g, 5, 4, 8, 3, "g")
				_rect(g, 6, 4, 5, 1, "G")
			return {
				"frames": [_bake_frame(g, true, "u", 2.0)],
				"pivot": Vector2(13, 18) if large else Vector2(9, 13),
				"shadow": Vector2i(11, 4) if large else Vector2i(7, 3),
				"collider_r": 7.5 if large else 0.0,
			}

		"mushroom_cluster":
			var g := _make_grid(16, 15)
			# Pale bone stems
			_rect(g, 5, 8, 2, 5, "c")
			_rect(g, 10, 10, 2, 3, "P")
			_put(g, 3, 11, "P")
			# Softly luminescent teal-blue caps
			_rect(g, 3, 5, 6, 3, "A")
			_rect(g, 4, 4, 4, 2, "Q")
			_put(g, 5, 5, "q")
			_rect(g, 9, 8, 4, 2, "A")
			_put(g, 10, 8, "Q")
			_rect(g, 2, 9, 3, 2, "a")
			_put(g, 3, 9, "Q")
			return {
				"frames": [_bake_frame(g, true, "u", 1.5)],
				"pivot": Vector2(8, 13),
				"shadow": Vector2i(6, 2),
				"collider_r": 0.0,
				"light": {
					"offset": Vector2(0, -6),
					"color": PixelPipeline.LIGHT_ARCANE,
					"energy": 0.36,
					"diameter": 56,
					"flicker": 0.05,
				},
			}

		_: # "fern_bush" (2-frame gentle wind sway)
			var frames: Array[CanvasTexture] = []
			for f in range(2):
				var sx: int = f
				var g := _make_grid(18, 15)
				_rect(g, 5, 9, 8, 4, "m")
				_rect(g, 3 + sx, 7, 12, 4, "M")
				_rect(g, 4 + sx, 5, 10, 4, "g")
				_rect(g, 2 + sx, 6, 4, 2, "G")
				_rect(g, 12 + sx, 6, 4, 2, "G")
				_rect(g, 6 + sx, 3, 6, 3, "G")
				_put(g, 8 + sx, 3, "l")
				_put(g, 10 + sx, 4, "l")
				frames.append(_bake_frame(g, true, "u", 1.4))
			return {
				"frames": frames,
				"frame_dur": 0.72,
				"pivot": Vector2(9, 13),
				"shadow": Vector2i(7, 2),
				"collider_r": 0.0,
			}
