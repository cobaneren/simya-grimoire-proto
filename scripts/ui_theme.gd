extends RefCounted
class_name UiTheme

## Builds cohesive desaturated dark-fantasy slate/parchment StyleBoxFlat styles
## for HUD bars, buttons, and panels.


static func panel_box(bg: Color = Color(0.09, 0.10, 0.12, 0.92), border: Color = Color(0.46, 0.40, 0.28, 0.85), bw: int = 2, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func button_box(bg: Color = Color(0.14, 0.16, 0.19, 0.92), border: Color = Color(0.48, 0.42, 0.30, 0.82), bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func apply_button(btn: Button, accent: Color = Color(0.48, 0.42, 0.30, 0.82)) -> void:
	btn.add_theme_stylebox_override("normal", button_box(Color(0.12, 0.14, 0.17, 0.90), accent, 1))
	btn.add_theme_stylebox_override("hover", button_box(Color(0.19, 0.22, 0.26, 0.96), accent.lightened(0.22), 1))
	btn.add_theme_stylebox_override("pressed", button_box(Color(0.08, 0.10, 0.12, 0.98), accent.lightened(0.35), 2))
	btn.add_theme_stylebox_override("disabled", button_box(Color(0.09, 0.10, 0.12, 0.55), Color(0.28, 0.28, 0.30, 0.4), 1))
	btn.add_theme_color_override("font_color", Color(0.90, 0.86, 0.76))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86))


static func apply_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.06, 0.07, 0.09, 0.90)) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = Color(0.46, 0.40, 0.28, 0.85)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(3)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
