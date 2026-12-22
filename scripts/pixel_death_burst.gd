extends Node2D
class_name PixelDeathBurst

## 6-frame dissolving dark ink/smoke pixel burst on enemy death
## rendered on the exact PIXEL_SCALE = 4 virtual pixel grid.

const PIXEL_SCALE: int = 4
const GRID_SZ: int = 18
const FRAME_DUR: float = 0.055 # 6 frames = 0.33s snappy burst

static var _frames: Array[ImageTexture] = []

var _elapsed: float = 0.0
var _frame_idx: int = 0
var _scale_mult: float = 1.0


func setup(pos: Vector2, scale_mult: float = 1.0) -> void:
	global_position = pos
	_scale_mult = scale_mult
	z_index = 10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_frames()
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	_frame_idx = int(_elapsed / FRAME_DUR)
	if _frame_idx >= _frames.size():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _frames.is_empty() or _frame_idx >= _frames.size():
		return
	var tex: ImageTexture = _frames[_frame_idx]
	var w: float = float(GRID_SZ * PIXEL_SCALE) * _scale_mult
	draw_texture_rect(tex, Rect2(-w * 0.5, -w * 0.5, w, w), false)


static func _ensure_frames() -> void:
	if _frames.size() == 6:
		return
	_frames.clear()

	var c_ink := Color("#18141c")
	var c_smoke := Color("#2c3038")
	var c_moss := Color("#3b4a36")
	var c_flash := Color("#e8e2d0")
	var c_fade := Color(0.16, 0.18, 0.21, 0.65)
	var c_wisp := Color(0.14, 0.16, 0.19, 0.38)

	# 6 handcrafted dissolving dark ink/smoke pixel-art frames
	var patterns: Array[Array] = [
		# Frame 0: impact pop core
		[
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			".......IIII.......",
			"......ISFFSI......",
			".....ISFFFFSI.....",
			".....ISFFFFSI.....",
			"......ISFFSI......",
			".......IIII.......",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
		# Frame 1: expanding jagged ink splatter + moss smoke
		[
			"..................",
			"..................",
			"..................",
			".......II.........",
			".....IISSI..I.....",
			"....ISMMSSI.......",
			"...ISSMMFFSI......",
			"...ISFFFFMSI......",
			"....ISMMSSI.......",
			"....IISSSII..I....",
			"......IIII........",
			"........I.........",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
		# Frame 2: hollowing smoke ring + flying ink droplets
		[
			"..................",
			"......I...........",
			"....ISS....II.....",
			"...ISMI...ISSI....",
			"..ISMI.....ISMI...",
			"..ISI..II...ISI...",
			"..IS........ISI...",
			"..ISI......ISMI...",
			"...ISI....ISSI....",
			"....ISMI.ISSI.....",
			".....IISSSII......",
			"...I....I....I....",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
		# Frame 3: breaking apart into dark puffs
		[
			"......I...........",
			"....SS.....I......",
			"..SSI.....SSI.....",
			"..SM.......SMI....",
			".SI.........SI....",
			".S...........S....",
			".............SI...",
			"..SI........SM....",
			"...SI......SS.....",
			"....SM...SSI......",
			"......I..I........",
			"..I..........I....",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
		# Frame 4: drifting dissolving wisps
		[
			".....D............",
			"...DS.......D.....",
			".DS........DS.....",
			".D..........D.....",
			".................. ",
			".............D....",
			".................. ",
			".D..........D.....",
			"..D........DS.....",
			"....D....DD.......",
			"..........D.......",
			".D...........D....",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
		# Frame 5: final faint ink dust specks
		[
			"....W.............",
			"..W.........W.....",
			"............W.....",
			"W.................",
			"..................",
			"..............W...",
			"..................",
			".W................",
			"...........W......",
			"...W..............",
			".........W........",
			".............W....",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
			"..................",
		],
	]

	for pat in patterns:
		var img := Image.create(GRID_SZ, GRID_SZ, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in range(GRID_SZ):
			var row: String = str(pat[y])
			for x in range(mini(GRID_SZ, row.length())):
				var ch: String = row[x]
				match ch:
					"I": img.set_pixel(x, y, c_ink)
					"S": img.set_pixel(x, y, c_smoke)
					"M": img.set_pixel(x, y, c_moss)
					"F": img.set_pixel(x, y, c_flash)
					"D": img.set_pixel(x, y, c_fade)
					"W": img.set_pixel(x, y, c_wisp)
		_frames.append(ImageTexture.create_from_image(img))
