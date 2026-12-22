extends Control
class_name TouchJoystick

## Warm-dark retro pixel-art virtual joystick supporting multi-touch
## (by finger index) and mouse drag for testing on PC.

@export var outer_radius: float = 68.0
@export var inner_radius: float = 28.0
@export var deadzone: float = 0.12

var direction: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _mouse_active: bool = false
var _knob_offset: Vector2 = Vector2.ZERO

static var _base_idle_tex: ImageTexture = null
static var _base_active_tex: ImageTexture = null
static var _knob_idle_tex: ImageTexture = null
static var _knob_active_tex: ImageTexture = null


func _ready() -> void:
	custom_minimum_size = Vector2(outer_radius * 2.4, outer_radius * 2.4)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_textures()
	queue_redraw()


static func _ensure_textures() -> void:
	if _base_idle_tex != null:
		return
	_base_idle_tex = _build_base_tex(false)
	_base_active_tex = _build_base_tex(true)
	_knob_idle_tex = _build_knob_tex(false)
	_knob_active_tex = _build_knob_tex(true)


static func _build_base_tex(active: bool) -> ImageTexture:
	# 48x48 virtual pixel ring upscaled 3x -> 144x144 (outer radius ~68px)
	var s := 48
	var c := (s - 1) * 0.5
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var outline := Color(0.094, 0.078, 0.110, 0.72 if active else 0.52)
	var bronze := Color(0.831, 0.690, 0.431, 0.85 if active else 0.58)
	var bronze_hi := Color(0.920, 0.800, 0.540, 0.88 if active else 0.62)
	var bronze_lo := Color(0.470, 0.365, 0.220, 0.82 if active else 0.54)
	var inner_sh := Color(0.059, 0.067, 0.090, 0.60 if active else 0.40)
	var fill := Color(0.106, 0.114, 0.141, 0.52 if active else 0.34)
	var pip := Color(0.850, 0.710, 0.450, 0.78 if active else 0.46)

	for y in range(s):
		for x in range(s):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var d: float = sqrt(dx * dx + dy * dy)
			if d > 23.4:
				continue
			if d >= 22.0:
				img.set_pixel(x, y, outline)
			elif d >= 20.4:
				if dx + dy < -4.0:
					img.set_pixel(x, y, bronze_hi)
				elif dx + dy > 4.0:
					img.set_pixel(x, y, bronze_lo)
				else:
					img.set_pixel(x, y, bronze)
			elif d >= 19.2:
				img.set_pixel(x, y, inner_sh)
			else:
				img.set_pixel(x, y, fill)

	# 4 crisp cardinal compass pips (N, S, E, W)
	var mid := s / 2
	for pt in [
		Vector2i(mid - 1, 6), Vector2i(mid, 6), Vector2i(mid - 1, 7), Vector2i(mid, 7),
		Vector2i(mid - 1, s - 8), Vector2i(mid, s - 8), Vector2i(mid - 1, s - 7), Vector2i(mid, s - 7),
		Vector2i(6, mid - 1), Vector2i(6, mid), Vector2i(7, mid - 1), Vector2i(7, mid),
		Vector2i(s - 8, mid - 1), Vector2i(s - 8, mid), Vector2i(s - 7, mid - 1), Vector2i(s - 7, mid),
	]:
		img.set_pixel(pt.x, pt.y, pip)

	img.resize(s * 3, s * 3, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


static func _build_knob_tex(active: bool) -> ImageTexture:
	# 20x20 virtual pixel medallion upscaled 3x -> 60x60 (inner radius ~28px)
	var s := 20
	var c := (s - 1) * 0.5
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var outline := Color(0.094, 0.078, 0.110, 0.92)
	var rim := Color("#f5d276") if active else Color("#b08d57")
	var rim_hi := rim.lightened(0.25)
	var rim_lo := rim.darkened(0.28)
	var body := Color("#2e2920") if active else Color("#222530")
	var body_sh := body.darkened(0.28)
	var core := Color("#ffe994") if active else Color("#c9a259")
	var core_hi := Color("#fff8d6") if active else Color("#e6c982")

	for y in range(s):
		for x in range(s):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var d: float = sqrt(dx * dx + dy * dy)
			if d > 9.4:
				continue
			if d >= 8.2:
				img.set_pixel(x, y, outline)
			elif d >= 6.8:
				if dx + dy < -2.0:
					img.set_pixel(x, y, rim_hi)
				elif dx + dy > 2.0:
					img.set_pixel(x, y, rim_lo)
				else:
					img.set_pixel(x, y, rim)
			elif d >= 5.8:
				img.set_pixel(x, y, body_sh)
			elif d <= 2.3:
				img.set_pixel(x, y, core_hi if (dx < 0.0 and dy < 0.0) else core)
			else:
				img.set_pixel(x, y, body)

	img.resize(s * 3, s * 3, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


func _get_center() -> Vector2:
	return size * 0.5


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			var local_pos := touch.position - global_position
			if local_pos.distance_to(_get_center()) <= outer_radius * 1.45:
				_touch_index = touch.index
				_update_knob(local_pos)
		elif not touch.pressed and touch.index == _touch_index:
			_reset()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			var local_pos := drag.position - global_position
			_update_knob(local_pos)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var local_pos := mb.position - global_position
				if local_pos.distance_to(_get_center()) <= outer_radius * 1.25:
					_mouse_active = true
					_update_knob(local_pos)
			elif _mouse_active:
				_reset()
	elif event is InputEventMouseMotion and _mouse_active:
		var mm := event as InputEventMouseMotion
		var local_pos := mm.position - global_position
		_update_knob(local_pos)


func _update_knob(local_pos: Vector2) -> void:
	var delta := local_pos - _get_center()
	var dist := delta.length()
	if dist > outer_radius:
		delta = delta.normalized() * outer_radius
	_knob_offset = delta

	var strength := delta.length() / outer_radius
	if strength < deadzone:
		direction = Vector2.ZERO
	else:
		direction = delta.normalized() * ((strength - deadzone) / (1.0 - deadzone))
	queue_redraw()


func _reset() -> void:
	_touch_index = -1
	_mouse_active = false
	_knob_offset = Vector2.ZERO
	direction = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var center := _get_center()
	var active := (_touch_index != -1 or _mouse_active)

	var base_tex: ImageTexture = _base_active_tex if active else _base_idle_tex
	if base_tex != null:
		var bsize := Vector2(base_tex.get_size())
		var bpos := (center - bsize * 0.5).snapped(Vector2(2.0, 2.0))
		draw_texture(base_tex, bpos)

	var knob_tex: ImageTexture = _knob_active_tex if active else _knob_idle_tex
	if knob_tex != null:
		var ksize := Vector2(knob_tex.get_size())
		var kpos := (center + _knob_offset - ksize * 0.5).snapped(Vector2(2.0, 2.0))
		draw_texture(knob_tex, kpos)
