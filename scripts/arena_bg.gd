extends Node2D
class_name ArenaBackground

## Seamless non-repetitive dark-fantasy forest terrain using world-space fBm noise splatting
## and cool-toned color grading to eliminate visible tile repetition.

const GROUND_TILE_TEX := preload("res://assets/art/ground_tile.png")
const TERRAIN_SHADER := preload("res://shaders/ground_terrain.gdshader")

@export var half_size: Vector2 = Vector2(900.0, 550.0)

var _terrain_rect: ColorRect = null
var _shader_mat: ShaderMaterial = null


func _ready() -> void:
	_ensure_terrain()
	queue_redraw()


func _ensure_terrain() -> void:
	if _terrain_rect != null:
		_terrain_rect.position = -half_size
		_terrain_rect.size = half_size * 2.0
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("arena_half_size", half_size)
		return

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = TERRAIN_SHADER
	_shader_mat.set_shader_parameter("base_tex", GROUND_TILE_TEX)
	_shader_mat.set_shader_parameter("arena_half_size", half_size)

	_terrain_rect = ColorRect.new()
	_terrain_rect.position = -half_size
	_terrain_rect.size = half_size * 2.0
	_terrain_rect.color = Color.WHITE
	_terrain_rect.material = _shader_mat
	_terrain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_terrain_rect.z_index = -10
	add_child(_terrain_rect)


func _draw() -> void:
	_ensure_terrain()
	var rect := Rect2(-half_size, half_size * 2.0)

	# Outer void background (deep cool charcoal-navy)
	draw_rect(rect.grow(900.0), Color(0.03, 0.04, 0.06), true)

	# Broken weathered stone border outline framing the clearing
	draw_rect(rect.grow(4.0), Color(0.18, 0.19, 0.18), false, 10.0)
	draw_rect(rect.grow(-1.0), Color(0.08, 0.09, 0.10), false, 4.0)
