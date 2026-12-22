extends RefCounted
class_name UiTheme

## Warm-dark retro pixel-art UI theme:
## - Deep muted slate/charcoal panels (#1b1d24)
## - Crisp 2px pixel-style bronze/ochre borders (#b08d57) with #18141c outer trim
##   and subtle dark inner shadows (#0f1117) via cached 9-patch StyleBoxTextures
## - Crisp retro-readable monospace headings paired with clean numbers

const PANEL_BG := Color("#1b1d24")
const PANEL_DARK := Color("#13151b")
const PANEL_HOVER := Color("#252834")
const PANEL_PRESSED := Color("#111319")
const OUTLINE := Color("#18141c")
const BORDER_BRONZE := Color("#b08d57")
const BORDER_MUTED := Color("#635745")
const INNER_SHADOW := Color("#0f1117")
const TEXT_CREAM := Color("#efe6d2")
const TEXT_MUTED := Color("#a8a397")
const TEXT_GOLD := Color("#f5d276")
const TEXT_SHADOW := Color("#0b0c10")

static var _box_cache: Dictionary = {}
static var _heading_font: Font = null
static var _body_font: Font = null


static func heading_font() -> Font:
	if _heading_font != null:
		return _heading_font
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"monospace",
		"Droid Sans Mono",
		"Roboto Mono",
		"DejaVu Sans Mono",
		"Liberation Mono",
		"Courier New",
	])
	sys.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	sys.hinting = TextServer.HINTING_NORMAL
	var fv := FontVariation.new()
	fv.base_font = sys
	fv.spacing_glyph = 1
	fv.variation_embolden = 0.25
	_heading_font = fv
	return _heading_font


static func body_font() -> Font:
	if _body_font != null:
		return _body_font
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"monospace",
		"Droid Sans Mono",
		"Roboto Mono",
		"DejaVu Sans Mono",
		"Liberation Mono",
		"Courier New",
	])
	sys.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	sys.hinting = TextServer.HINTING_NORMAL
	_body_font = sys
	return _body_font


static func style_heading(lbl: Label, size: int = 18, col: Color = TEXT_CREAM) -> void:
	lbl.add_theme_font_override("font", heading_font())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", TEXT_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_constant_override("shadow_outline_size", 0)


static func style_label(lbl: Label, size: int = 13, col: Color = TEXT_CREAM) -> void:
	lbl.add_theme_font_override("font", body_font())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", TEXT_SHADOW)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("shadow_outline_size", 0)


static func _make_pixel_frame_texture(
	bg: Color,
	border: Color,
	inner_shadow: Color,
	bevel_light: bool = true,
	corner_studs: bool = true,
	stud_override: Color = Color(0, 0, 0, 0)
) -> ImageTexture:
	var s := 24
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(bg)

	var has_dual: bool = (stud_override.a > 0.05)
	var border_hi: Color = stud_override if has_dual else (border.lightened(0.24) if bevel_light else border)
	var border_lo: Color = border.darkened(0.26)
	var stud_col: Color = stud_override if has_dual else border.lightened(0.38)

	for y in range(s):
		for x in range(s):
			var is_outer_corner := (x == 0 or x == s - 1) and (y == 0 or y == s - 1)
			if is_outer_corner:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if x < 2 or x >= s - 2 or y < 2 or y >= s - 2:
				img.set_pixel(x, y, OUTLINE)
				continue

			if x < 4 or x >= s - 4 or y < 4 or y >= s - 4:
				if y == 2 or x == 2:
					img.set_pixel(x, y, border_hi)
				elif y == s - 3 or x == s - 3:
					img.set_pixel(x, y, border_lo)
				else:
					img.set_pixel(x, y, border)
				continue

			if y < 6 or x < 6:
				img.set_pixel(x, y, inner_shadow)
			elif y == s - 5 or x == s - 5:
				img.set_pixel(x, y, bg.darkened(0.18))

	if corner_studs:
		for pt in [
			Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5),
			Vector2i(s - 5, 4), Vector2i(s - 6, 4), Vector2i(s - 5, 5),
			Vector2i(4, s - 5), Vector2i(5, s - 5), Vector2i(4, s - 6),
			Vector2i(s - 5, s - 5), Vector2i(s - 6, s - 5), Vector2i(s - 5, s - 6),
		]:
			img.set_pixel(pt.x, pt.y, stud_col)

	return ImageTexture.create_from_image(img)


static func pixel_box(
	bg: Color = PANEL_BG,
	border: Color = BORDER_BRONZE,
	pad_x: int = 10,
	pad_y: int = 8,
	bevel_light: bool = true,
	corner_studs: bool = true,
	inner_shadow: Color = INNER_SHADOW,
	stud_override: Color = Color(0, 0, 0, 0)
) -> StyleBoxTexture:
	var key := "%s|%s|%d|%d|%s|%s|%s|%s" % [
		bg.to_html(true), border.to_html(true), pad_x, pad_y,
		str(bevel_light), str(corner_studs), inner_shadow.to_html(true), stud_override.to_html(true)
	]
	if _box_cache.has(key):
		return _box_cache[key] as StyleBoxTexture

	var sb := StyleBoxTexture.new()
	sb.texture = _make_pixel_frame_texture(bg, border, inner_shadow, bevel_light, corner_studs, stud_override)
	sb.texture_margin_left = 8
	sb.texture_margin_right = 8
	sb.texture_margin_top = 8
	sb.texture_margin_bottom = 8
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	_box_cache[key] = sb
	return sb


static func panel_box(bg: Color = PANEL_BG, border: Color = BORDER_BRONZE) -> StyleBoxTexture:
	return pixel_box(bg, border, 12, 10, true, true, INNER_SHADOW)


static func subpanel_box(bg: Color = PANEL_DARK, border: Color = Color("#7d643d")) -> StyleBoxTexture:
	return pixel_box(bg, border, 8, 6, false, false, Color("#0a0c10"))


static func toast_box() -> StyleBoxTexture:
	return pixel_box(Color(0.106, 0.114, 0.141, 0.94), BORDER_BRONZE, 14, 6, true, true, INNER_SHADOW)


static func apply_button(
	btn: Button,
	accent: Color = BORDER_BRONZE,
	pad_x: int = 10,
	pad_y: int = 6,
	font_size: int = 13,
	use_heading_font: bool = true
) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", pixel_box(PANEL_BG, accent, pad_x, pad_y, true, false, INNER_SHADOW))
	btn.add_theme_stylebox_override("hover", pixel_box(PANEL_HOVER, accent.lightened(0.22), pad_x, pad_y, true, true, Color("#141720")))
	btn.add_theme_stylebox_override("pressed", pixel_box(PANEL_PRESSED, accent.lightened(0.32), pad_x, pad_y, false, false, Color("#08090d")))
	btn.add_theme_stylebox_override("disabled", pixel_box(Color(0.09, 0.10, 0.13, 0.72), Color(0.32, 0.30, 0.27, 0.65), pad_x, pad_y, false, false, Color("#0a0b0f")))
	btn.add_theme_stylebox_override("focus", pixel_box(PANEL_HOVER, accent.lightened(0.28), pad_x, pad_y, true, true, INNER_SHADOW))

	btn.add_theme_font_override("font", heading_font() if use_heading_font else body_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT_CREAM)
	btn.add_theme_color_override("font_hover_color", Color("#fff8e6"))
	btn.add_theme_color_override("font_pressed_color", TEXT_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.49, 0.46, 0.72))
	btn.add_theme_color_override("font_shadow_color", TEXT_SHADOW)
	btn.add_theme_constant_override("shadow_offset_x", 1)
	btn.add_theme_constant_override("shadow_offset_y", 1)


static func apply_slot_frame(
	btn: Button,
	border_col: Color,
	bg_col: Color = PANEL_BG,
	highlight: bool = false,
	stud_override: Color = Color(0, 0, 0, 0)
) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var normal_bg := bg_col
	var hover_bg := bg_col.lightened(0.09)
	btn.add_theme_stylebox_override("normal", pixel_box(normal_bg, border_col, 8, 6, true, highlight, INNER_SHADOW, stud_override))
	btn.add_theme_stylebox_override("hover", pixel_box(hover_bg, border_col.lightened(0.24), 8, 6, true, true, INNER_SHADOW, stud_override))
	btn.add_theme_stylebox_override("pressed", pixel_box(PANEL_PRESSED, border_col.lightened(0.35), 8, 6, false, true, Color("#08090d"), stud_override))
	btn.add_theme_stylebox_override("disabled", pixel_box(Color("#12141a"), Color("#3e3a34"), 8, 6, false, false, Color("#0a0c10")))
	btn.add_theme_stylebox_override("focus", pixel_box(hover_bg, border_col.lightened(0.30), 8, 6, true, true, INNER_SHADOW, stud_override))


static func _make_bar_fill_texture(fill_col: Color) -> ImageTexture:
	var w := 12
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi: Color = fill_col.lightened(0.34)
	var mid_hi: Color = fill_col.lightened(0.14)
	var lo: Color = fill_col.darkened(0.26)
	var cap: Color = fill_col.lightened(0.22)

	for y in range(4, h - 4):
		var c: Color = fill_col
		if y == 4:
			c = hi
		elif y == 5:
			c = mid_hi
		elif y >= h - 6:
			c = lo
		for x in range(4, w - 4):
			img.set_pixel(x, y, cap if (x == w - 5 and y > 4 and y < h - 5) else c)
	return ImageTexture.create_from_image(img)


static func apply_bar(bar: ProgressBar, fill_col: Color, border_col: Color = BORDER_BRONZE) -> void:
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bg := pixel_box(Color("#101218"), border_col, 0, 0, true, false, Color("#08090e"))
	bg.texture_margin_left = 6
	bg.texture_margin_right = 6
	bg.texture_margin_top = 6
	bg.texture_margin_bottom = 6

	var fill := StyleBoxTexture.new()
	fill.texture = _make_bar_fill_texture(fill_col)
	fill.texture_margin_left = 4
	fill.texture_margin_right = 4
	fill.texture_margin_top = 4
	fill.texture_margin_bottom = 4

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func apply_scroll_theme(scroll: ScrollContainer) -> void:
	var vbar := scroll.get_v_scroll_bar()
	if vbar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#111319")
	track.border_color = Color("#3a3329")
	track.set_border_width_all(1)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("#7d643d")
	grab.border_color = BORDER_BRONZE
	grab.set_border_width_all(1)
	var grab_hi := StyleBoxFlat.new()
	grab_hi.bg_color = BORDER_BRONZE
	grab_hi.border_color = Color("#dfc088")
	grab_hi.set_border_width_all(1)
	vbar.add_theme_stylebox_override("scroll", track)
	vbar.add_theme_stylebox_override("grabber", grab)
	vbar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	vbar.add_theme_stylebox_override("grabber_pressed", grab_hi)
