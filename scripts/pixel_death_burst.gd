extends Node2D
class_name PixelDeathBurst

## 6-frame dissolving dark ink & smoke pixel burst on enemy death rendered at
## native 1:1 virtual pixel density inside the 480x270 WorldViewport.

const GRID_SZ: int = 18
const FRAME_DUR: float = 0.052

static var _frames: Array[ImageTexture] = []

var _elapsed: float = 0.0
var _frame_idx: int = 0
var _scale_mult: float = 1.0


func setup(pos: Vector2, scale_mult: float = 1.0) -> void:
	global_position = PixelPipeline.snap_pos(pos)
	_scale_mult = 2.0 if scale_mult >= 1.55 else 1.0 # strictly integer pixel scaling!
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
	var w: float = float(GRID_SZ) * _scale_mult
	draw_texture_rect(tex, Rect2(-roundf(w * 0.5), -roundf(w * 0.5), w, w), false)


static func _ensure_frames() -> void:
	if _frames.size() == 6:
		return
	_frames.clear()

	var c_ink := PixelPipeline.INK_DARK
	var c_smoke := Color("#2e3540")
	var c_moss := Color("#3d4d38")
	var c_flash := Color("#ebe3d0")
	var c_fade := Color(0.16, 0.19, 0.24, 0.65)
	var c_wisp := Color(0.14, 0.16, 0.20, 0.38)

	var patterns: Array[Array] = [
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
		[
			".....D............",
			"...DS.......D.....",
			".DS........DS.....",
			".D..........D.....",
			"..................",
			".............D....",
			"..................",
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
				match row[x]:
					"I": img.set_pixel(x, y, c_ink)
					"S": img.set_pixel(x, y, c_smoke)
					"M": img.set_pixel(x, y, c_moss)
					"F": img.set_pixel(x, y, c_flash)
					"D": img.set_pixel(x, y, c_fade)
					"W": img.set_pixel(x, y, c_wisp)
		_frames.append(ImageTexture.create_from_image(img))
