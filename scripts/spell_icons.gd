extends RefCounted
class_name SpellIcons

## Procedural 16x16 pixel-art spell & UI icons rendered on the shared dark
## charcoal outline (#18141c) palette. Nearest-neighbor upscaled and cached.

const OUTLINE := Color("#18141c")

static var _cache: Dictionary = {} # "id:scale" -> ImageTexture


static func get_icon(icon_id: String, pixel_scale: int = PixelPipeline.UI_PIXEL_SCALE) -> ImageTexture:
	var key := "%s:%d" % [icon_id, pixel_scale]
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var spec: Dictionary = _get_icon_spec(icon_id)
	var rows: Array = spec["rows"]
	var pal: Dictionary = spec["pal"]
	var tex: ImageTexture = _rasterize(rows, pal, pixel_scale)
	_cache[key] = tex
	return tex


static func is_merged_spell(spell_id: String) -> bool:
	return spell_id != "" and not (spell_id in ["fire", "water", "earth", "wind", "empty", "unknown"])


static func get_frame_color(spell_id: String) -> Color:
	# Section 10 explicit elemental & merged frame color identity:
	# Fire: Terracotta / orange | Water: Cyan / deep blue
	# Earth: Amber / ochre      | Wind: Teal / mint
	# Merged (Lv2 & Lv3): Violet / gold
	match spell_id:
		"fire": return Color("#e05834")
		"water": return Color("#2f89c9")
		"earth": return Color("#c48c38")
		"wind": return Color("#2fa88e")
	if is_merged_spell(spell_id):
		return Color("#9658eb")
	return Color("#b08d57")


static func get_frame_stud_color(spell_id: String) -> Color:
	if is_merged_spell(spell_id):
		return Color("#ffd25e")
	return get_frame_color(spell_id).lightened(0.36)


static func _rasterize(rows: Array, palette: Dictionary, pixel_scale: int) -> ImageTexture:
	var h: int = rows.size()
	var w: int = (rows[0] as String).length() if h > 0 else 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for y in range(h):
		var line: String = rows[y]
		for x in range(mini(w, line.length())):
			var ch: String = line.substr(x, 1)
			if ch == "." or ch == " ":
				continue
			if ch == "O":
				img.set_pixel(x, y, OUTLINE)
			elif palette.has(ch):
				img.set_pixel(x, y, palette[ch] as Color)

	if pixel_scale > 1:
		img.resize(w * pixel_scale, h * pixel_scale, Image.INTERPOLATE_NEAREST)

	return ImageTexture.create_from_image(img)


static func _get_icon_spec(icon_id: String) -> Dictionary:
	match icon_id:
		"fire":
			return {
				"pal": {
					"r": Color("#c93826"),
					"o": Color("#f07829"),
					"y": Color("#ffd452"),
					"w": Color("#fff5c2"),
				},
				"rows": [
					".......OO.......",
					"......OrO.......",
					"......OroO......",
					".....OrooO......",
					"....OroooO.O....",
					"...OrooyoOOrO...",
					"...OrooyooOrO...",
					"..OrooyyyooO....",
					"..OroyywyooO....",
					"..OroywwwyoO....",
					"..OroywwwyoO....",
					"...OoyyyyoO.....",
					"...OroyyyoO.....",
					"....OroooO......",
					".....OOOO.......",
					"................",
				],
			}
		"water":
			return {
				"pal": {
					"d": Color("#1d5f8f"),
					"b": Color("#3898d4"),
					"c": Color("#7cd8f7"),
					"w": Color("#e6fbff"),
				},
				"rows": [
					".......OO.......",
					"......ObbO......",
					".....ObcbO......",
					".....ObcbO......",
					"....ObccbbO.....",
					"....ObwccbO.....",
					"...ObwwccbbO....",
					"...ObwccbbbO....",
					"..ObbcccbbbbO...",
					"..ObbccbbbdbO...",
					"..ObbbbbbddbO...",
					"..ObbbbdddbbO...",
					"...ObddddbbO....",
					"....OddddbO.....",
					".....OOOOO......",
					"................",
				],
			}
		"earth":
			return {
				"pal": {
					"d": Color("#544332"),
					"m": Color("#8c7355"),
					"l": Color("#bfa47c"),
					"g": Color("#5c994a"),
					"h": Color("#8ac26b"),
				},
				"rows": [
					"................",
					".....OOOOO......",
					"....OghhgOO.....",
					"...OghglllmO....",
					"..OgglllmmmO....",
					"..OgllmmmmddO...",
					".OOllmmmmmddO...",
					".OllmmmdmmddO...",
					".OlmmddddmddO...",
					".OmmddddddddO...",
					"..OdddddddddO...",
					"..OdmddddddO....",
					"...OddddddO.....",
					"....OOOOOO......",
					"................",
					"................",
				],
			}
		"wind":
			return {
				"pal": {
					"t": Color("#3b9c8c"),
					"c": Color("#7ce0cc"),
					"w": Color("#e6fff7"),
				},
				"rows": [
					"................",
					"........OOOO....",
					".......OcwwcO...",
					"......OtcOOcO...",
					"..OOOOtcO..OO...",
					".OcwwwwcO.......",
					".OtttttOO..OOO..",
					"..OOOOO...OwwcO.",
					".OOOOOOO..OtOO..",
					"OcwwwwwwccOO....",
					"OttttttttO......",
					".OOOOOOOO.OOO...",
					"....OOOO.OcwcO..",
					"...OcwwcOOtcO...",
					"....OOOO.OOO....",
					"................",
				],
			}
		"fireball":
			return {
				"pal": {
					"r": Color("#bf2e21"),
					"o": Color("#f56e22"),
					"y": Color("#ffd047"),
					"w": Color("#fff8cc"),
				},
				"rows": [
					"..........OO....",
					".........OrO....",
					".....OOOOrooO...",
					"....OrooyoooO...",
					"...OrooyyyooO...",
					"..OroyywwyyoO...",
					"..OroywwwwyoO...",
					"..OroywwwwyoO...",
					"..OroyywwyyoO...",
					"...OrooyyyooO...",
					"..OrOOrooooO....",
					".OrO..OOOOO.....",
					".OO..OrO........",
					".....OO.........",
					"................",
					"................",
				],
			}
		"ice":
			return {
				"pal": {
					"d": Color("#347fb8"),
					"c": Color("#7adbf5"),
					"w": Color("#ebfdff"),
				},
				"rows": [
					".......OO.......",
					"......OcwO......",
					"...O..OcdO..O...",
					"..OcO.OcwO.OcO..",
					"...OcOOcwOOcO...",
					"....OcwwwwcO....",
					".OOO.OcwwcO.OOO.",
					"OcwcccwwwwcccwdO",
					"OddcccwwwwcccddO",
					".OOO.OcdwcO.OOO.",
					"....OcwddcO.....",
					"...OdOOcdOOdO...",
					"..OdO.OcdO.OdO..",
					"...O..OddO..O...",
					"......OddO......",
					".......OO.......",
				],
			}
		"rock":
			return {
				"pal": {
					"d": Color("#4c423a"),
					"m": Color("#827365"),
					"l": Color("#b8a894"),
					"h": Color("#ded1be"),
				},
				"rows": [
					"......OOOO......",
					"....OOhllmO.....",
					"...OhllmmmmO....",
					"..OhllmmOmmmO...",
					".OhlmmmOmmmdO...",
					".OllmmOmmmmddO..",
					".OlmmmmmmmdddO..",
					".OmmmOmmmmdddO..",
					".OmmOmmddddddO..",
					"..OmmddddddddO..",
					"..OddddOmmdddO..",
					"...OddddmdddO...",
					"....OddddddO....",
					".....OOOOOO.....",
					"................",
					"................",
				],
			}
		"cyclone":
			return {
				"pal": {
					"d": Color("#2a7a75"),
					"c": Color("#5ad1bd"),
					"w": Color("#d9fff5"),
				},
				"rows": [
					"..OOOOOOOOOOOO..",
					".OcwwwwwwwwwwcO.",
					"..OddddddddddO..",
					"...OOOOOOOOOO...",
					"...OcwwwwwwcO...",
					"....OddddddO....",
					"....OOOOOOOO....",
					"....OcwwwwcO....",
					".....OddddO.....",
					".....OOOOOO.....",
					".....OcwwcO.....",
					"......OddO......",
					"......OOOO......",
					".......OcO......",
					".......OO.......",
					"................",
				],
			}
		"steam":
			return {
				"pal": {
					"g": Color("#8794a8"),
					"l": Color("#c8d3e3"),
					"w": Color("#f2f7ff"),
					"o": Color("#e88c4a"),
				},
				"rows": [
					"......OOOO......",
					"....OOwwwwOO....",
					"...OwwllllwwO...",
					"..OwwlllllllwO..",
					"..OlllllllllgO..",
					".OOllwllllllgOO.",
					"OwwllllllggggllO",
					"OwllllgggggggglO",
					"OllgggggggggggoO",
					".OggggggoooooOO.",
					"..OOOOOOOOOOOO..",
					"....OO....OO....",
					"...OlO...OlO....",
					"....OO....OO....",
					"................",
					"................",
				],
			}
		"lava":
			return {
				"pal": {
					"d": Color("#521b17"),
					"r": Color("#c9301e"),
					"o": Color("#f57c22"),
					"y": Color("#ffe054"),
				},
				"rows": [
					"................",
					"....OO....OO....",
					"...OyoO..OyoO...",
					"....OO....OO....",
					".......OO.......",
					"......OyyO......",
					"...OOOroorOOO...",
					"..OrrooyyoorrO..",
					".OdrroyyyyoorrO.",
					".OdrrrooooorrdO.",
					".OddrrryyrrrrdO.",
					".OddrrrrrrrrddO.",
					"..OddddddddddO..",
					"...OOOOOOOOOO...",
					"................",
					"................",
				],
			}
		"flame_wave":
			return {
				"pal": {
					"r": Color("#c43022"),
					"o": Color("#f27922"),
					"y": Color("#ffd854"),
					"w": Color("#fff8cc"),
				},
				"rows": [
					"........OOOO....",
					"......OOroooO...",
					".....OrooyyyO...",
					"....OroyywwyO...",
					"...OroyywwyoO...",
					"..OroyywwyoO....",
					"..OroywwyyoO....",
					"..OroywwyyoO....",
					"..OroyywwyoO....",
					"...OroyywwyoO...",
					"....OroyywwyO...",
					".....OrooyyyO...",
					"......OOroooO...",
					"........OOOO....",
					"................",
					"................",
				],
			}
		"mud":
			return {
				"pal": {
					"d": Color("#473322"),
					"m": Color("#755538"),
					"l": Color("#a37c56"),
					"h": Color("#c7a279"),
				},
				"rows": [
					"................",
					"................",
					".....OO.........",
					"....OhlO....OO..",
					".....OO....OmlO.",
					"....OOOOO...OO..",
					"..OOmmlmmOO.....",
					".OmmhlmmmmmmOO..",
					".OmmmmmmmhlmmmO.",
					"OmdmmmmmmmmmmmdO",
					"OddmmmmmmmmmmddO",
					".OdddddmmdddddO.",
					"..OddddddddddO..",
					"...OOOOOOOOOO...",
					"................",
					"................",
				],
			}
		"lightning":
			return {
				"pal": {
					"o": Color("#d99a26"),
					"y": Color("#ffe44d"),
					"w": Color("#ffffe0"),
				},
				"rows": [
					".......OOOOO....",
					"......OyyyyO....",
					".....OyywwyO....",
					"....OyywwyO.....",
					"...OyywwyO......",
					"..OyywwyyOOOO...",
					"..OywwwwyyyyyO..",
					"..OOOOOyywwwyO..",
					"......OyywwyO...",
					".....OyywwyO....",
					"....OyywwyO.....",
					"...OyywyoO......",
					"...OyyyoO.......",
					"...OyyoO........",
					"...OOO..........",
					"................",
				],
			}
		"sandstorm":
			return {
				"pal": {
					"d": Color("#8a6d3b"),
					"m": Color("#c7a65c"),
					"l": Color("#f0d78c"),
				},
				"rows": [
					"....OOOOOOOO....",
					"..OOllllllllOO..",
					".OllmmOOOOmmllO.",
					".OlmO..OO..OmlO.",
					"OlmO.OllllO.OmO.",
					"OmdO.OlOOlO.OdO.",
					"OmdO..OmlO..OdO.",
					"OmdO..OddO..OdO.",
					".OmdO......OmdO.",
					".OdmO.OOOO.OmdO.",
					"..OdmOllllOmdO..",
					"...OOmmmmmmOO...",
					".....OOOOOO.....",
					"..OO........OO..",
					"..OO........OO..",
					"................",
				],
			}
		"cold_breeze":
			return {
				"pal": {
					"b": Color("#3896cc"),
					"c": Color("#85e6ff"),
					"w": Color("#f0fdff"),
				},
				"rows": [
					"...........OO...",
					"..........OwwO..",
					"..OOOOOO...OO...",
					".OcwwwwcOO......",
					".ObbbbcccwO.....",
					"..OOOOO.OO..OO..",
					".OOOOOOOO..OwwO.",
					"OcwwwwwwwcO.OO..",
					"ObbbbbbbbbO.....",
					".OOOOOOOOO......",
					"...OOOOO...OO...",
					"..OcwwwcO.OwwO..",
					"...ObbbO...OO...",
					"....OOO.........",
					"................",
					"................",
				],
			}
		"ice_spikes":
			return {
				"pal": {
					"d": Color("#2a6fa8"),
					"c": Color("#70d6f5"),
					"w": Color("#e8fcff"),
				},
				"rows": [
					".......OO.......",
					"......OwcO......",
					"......OwcO......",
					".....OwwcdO.....",
					"..OO.OwwcdO.OO..",
					".OwcOOwccdOOwcO.",
					".OwcOwwccddOwcO.",
					".OwcdwwccddwcdO.",
					".OwcdwwccddwcdO.",
					".OccdwwccddccdO.",
					".OccdwwccddccdO.",
					".OcddwwccddcddO.",
					".OdddccdddddddO.",
					".OOOOOOOOOOOOOO.",
					"................",
					"................",
				],
			}
		"meteor":
			return {
				"pal": {
					"d": Color("#543a2e"),
					"r": Color("#c93022"),
					"o": Color("#f57c22"),
					"y": Color("#ffe054"),
					"w": Color("#fff8d1"),
				},
				"rows": [
					"............OO..",
					"..........OOyO..",
					"........OOoyyO..",
					"......OOrooyO...",
					"....OOrooyyO....",
					"...OrooywwyO....",
					"..OroyywwwO.....",
					".OrrOddywwO.....",
					".OrOdddOyoO.....",
					".OOdddddOO......",
					".OddddddO.......",
					".OddddOO........",
					"..OOOO..........",
					"................",
					"................",
					"................",
				],
			}
		"volcano":
			return {
				"pal": {
					"d": Color("#3b302e"),
					"m": Color("#695750"),
					"r": Color("#cc3322"),
					"o": Color("#f58222"),
					"y": Color("#ffe459"),
				},
				"rows": [
					"......O..O......",
					".....OyOOyO.....",
					"....OroyyorO....",
					".....OoyyoO.....",
					".....OroyoO.....",
					"....OOroooOO....",
					"...OmmrooommO...",
					"...OmmrroommO...",
					"..OmmmrooommmO..",
					"..OmmddroddmmO..",
					".OmmmddddddmmmO.",
					".OmmddddddddmmO.",
					".OddddddddddddO.",
					".OOOOOOOOOOOOOO.",
					"................",
					"................",
				],
			}
		"storm_cloud":
			return {
				"pal": {
					"d": Color("#3d4963"),
					"m": Color("#64769c"),
					"l": Color("#99aed4"),
					"y": Color("#ffe44d"),
					"w": Color("#ffffe0"),
				},
				"rows": [
					".....OOOOO......",
					"...OOlllllOO....",
					"..OllmmmmmllO...",
					".OOmmmmmmmmmOO..",
					"OllmmmmmmmmmmmlO",
					"OmmdddddddddddmO",
					"OddddddddddddddO",
					".OOOOOOyyOOOOOO.",
					"......OywyO.....",
					".....OywyO......",
					".....OywyyO.....",
					"......OOwyO.....",
					".......OwyO.....",
					".......OyO......",
					"........O.......",
					"................",
				],
			}
		"fire_tornado":
			return {
				"pal": {
					"r": Color("#bf2e22"),
					"o": Color("#f27822"),
					"y": Color("#ffd84d"),
					"w": Color("#fff8cc"),
				},
				"rows": [
					"..OOOOOOOOOOOO..",
					".OroyywwwwyyorO.",
					"..OrrooooooorO..",
					"...OOOOOOOOOO...",
					"...OroywwyorO...",
					"....OrrooorO....",
					"....OOOOOOOO....",
					"....OroyyorO....",
					".....OrrorO.....",
					".....OOOOOO.....",
					".....OroyoO.....",
					"......OrrO......",
					"......OOOO......",
					".......OrO......",
					".......OO.......",
					"................",
				],
			}
		"sun":
			return {
				"pal": {
					"o": Color("#e68a22"),
					"y": Color("#ffd447"),
					"w": Color("#fff8c7"),
				},
				"rows": [
					".......OO.......",
					"..O...OyyO...O..",
					".OyO...OO...OyO.",
					"..OO..OOOO..OO..",
					"....OOyyyyOO....",
					"...OyywwwwyyO...",
					".OOOywwwwwwyOOO.",
					"OyyOwwwwwwwwOyyO",
					"OyyOwwwwwwwwOyyO",
					".OOOywwwwwwyOOO.",
					"...OyywwwwyyO...",
					"....OOyyyyOO....",
					"..OO..OOOO..OO..",
					".OyO...OO...OyO.",
					"..O...OyyO...O..",
					".......OO.......",
				],
			}
		"swamp":
			return {
				"pal": {
					"d": Color("#2a472a"),
					"g": Color("#4f8545"),
					"l": Color("#82bf65"),
					"b": Color("#b8eb7a"),
				},
				"rows": [
					"................",
					"....OO..........",
					"...OblO....OO...",
					"....OO....OblO..",
					"...........OO...",
					"...OOOOOOOOOO...",
					"..OggllggllggO..",
					".OgllggggggllgO.",
					"OgdggggbgggggdgO",
					"OddggggggggggddO",
					"OddddggggggddddO",
					".OddddddddddddO.",
					"..OOOOOOOOOOOO..",
					"................",
					"................",
					"................",
				],
			}
		"unknown":
			return {
				"pal": {
					"d": Color("#252834"),
					"m": Color("#4c5166"),
					"l": Color("#7d839e"),
				},
				"rows": [
					"....OOOOOOOO....",
					"..OOddddddddOO..",
					".OddddddddddddO.",
					".OddddllllldddO.",
					".OdddlmmmmldddO.",
					".OdddmddddldddO.",
					".OdddddddlddddO.",
					".OddddddldddddO.",
					".OdddddlddddddO.",
					".OddddddddddddO.",
					".OdddddlddddddO.",
					".OddddddddddddO.",
					"..OOddddddddOO..",
					"....OOOOOOOO....",
					"................",
					"................",
				],
			}
		"grimoire":
			return {
				"pal": {
					"c": Color("#6e312c"),
					"r": Color("#9c443b"),
					"g": Color("#d9b362"),
					"y": Color("#f5dc8c"),
					"p": Color("#e0d6be"),
				},
				"rows": [
					"................",
					"...OOOOOOOOOO...",
					"..OgcrrrrrrrgO..",
					"..OgrrrrrrrrgO..",
					"..OgrrryyyrrgO..",
					"..OgrrygyyrrgO..",
					"..OgrrryyyrrgO..",
					"..OgrrrrrrrrgO..",
					"..OgrrrrrrrrgO..",
					"..OgcrrrrrrrgO..",
					"..OgppppppppgO..",
					"..OgpprrppppgO..",
					"...OOOrrOOOOO...",
					"......OO........",
					"................",
					"................",
				],
			}
		"debug":
			return {
				"pal": {
					"m": Color("#9a8b74"),
					"l": Color("#d4b47a"),
				},
				"rows": [
					".....OO.....",
					"..O.OllO.O..",
					".OlOOmmOOlO.",
					"..OmmmmmmO..",
					".OmmOOOOmmO.",
					"OlmO....OmlO",
					"OlmO....OmlO",
					".OmmOOOOmmO.",
					"..OmmmmmmO..",
					".OlOOmmOOlO.",
					"..O.OmmO.O..",
					".....OO.....",
				],
			}
		"merge":
			return {
				"pal": {
					"y": Color("#ffd859"),
					"w": Color("#fff8d6"),
					"v": Color("#c87aff"),
				},
				"rows": [
					".....OO.....",
					"....OyyO....",
					"....OwyO....",
					"..OOywwyOO..",
					".OywwwwwwyO.",
					".OywvvvvwyO.",
					"..OOywwyOO..",
					"....OwyO....",
					"....OyyO....",
					".....OO.....",
					"............",
					"............",
				],
			}
		"heart":
			return {
				"pal": {
					"d": Color("#872222"),
					"r": Color("#d43d37"),
					"h": Color("#ff8f85"),
				},
				"rows": [
					".OOO..OOO.",
					"OrhrOOrhrO",
					"OrhrrrrrdO",
					"OrrrrrrrdO",
					".OrrrrrdO.",
					"..OrrrdO..",
					"...OrrdO..",
					"....OO....",
				],
			}
		"xp_crystal":
			return {
				"pal": {
					"d": Color("#1d648c"),
					"c": Color("#3dbbe0"),
					"h": Color("#bffaff"),
				},
				"rows": [
					"...OO...",
					"..OhcO..",
					".OhhhdO.",
					".OhccdO.",
					".OccddO.",
					"..OddO..",
					"...OO...",
					"........",
				],
			}
		"alchemy_orb":
			return {
				"pal": {
					"d": Color("#8f6724"),
					"g": Color("#e0b24c"),
					"w": Color("#fff3b8"),
					"v": Color("#b475ff"),
				},
				"rows": [
					"..OOOO..",
					".OgwwgO.",
					"OgwvvggO",
					"OgvvgggO",
					"OggggddO",
					".OgdddO.",
					"..OOOO..",
					"........",
				],
			}
		_:
			# Empty etched arcane slot diamond
			return {
				"pal": {
					"d": Color("#2a2e3b"),
					"m": Color("#464b5e"),
				},
				"rows": [
					"................",
					"................",
					".......OO.......",
					"......OmmO......",
					".....OmddmO.....",
					"....OmddddmO....",
					"...OmddddddmO...",
					"..OmddddddddmO..",
					"..OmddddddddmO..",
					"...OmddddddmO...",
					"....OmddddmO....",
					".....OmddmO.....",
					"......OmmO......",
					".......OO.......",
					"................",
					"................",
				],
			}
