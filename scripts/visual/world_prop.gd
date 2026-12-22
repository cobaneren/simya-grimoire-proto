extends Node2D
class_name WorldProp

## Y-sorted 3/4 oblique world prop instance.
## Node global_position sits strictly on the ground contact baseline so Godot's
## Y-sort naturally renders props behind the player when north and overlaps the
## player's lower boots/legs when south.

var prop_id: String = ""
var _frames: Array = []
var _frame_dur: float = 0.0
var _anim_timer: float = 0.0
var _anim_idx: int = 0
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _light: PointLight2D = null
var _base_energy: float = 0.0
var _flicker_amp: float = 0.0
var _flicker_phase: float = 0.0
var _has_embers: bool = false
var _ember_offset: Vector2 = Vector2.ZERO
var _ember_timer: float = 0.0


func setup(id: String, world_pos: Vector2, flip_x: bool = false, enable_collision: bool = true) -> void:
	prop_id = id
	position = PixelPipeline.snap_pos(world_pos)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var spec: Dictionary = PropLibrary.get_prop_spec(id)
	_frames = spec.get("frames", [])
	_frame_dur = float(spec.get("frame_dur", 0.0))
	_flicker_phase = randf() * TAU
	_anim_timer = randf() * maxf(0.01, _frame_dur)
	if _frames.size() > 1:
		_anim_idx = randi() % _frames.size()

	# 1. Grounded contact shadow offset 1px south-east (consistent top-left key light)
	var sh_sz: Vector2i = spec.get("shadow", Vector2i(8, 3))
	if sh_sz.x > 0 and sh_sz.y > 0:
		_shadow = Sprite2D.new()
		_shadow.texture = PixelPipeline.get_shadow_tex(sh_sz.x, sh_sz.y)
		_shadow.position = Vector2(1.0, 1.0)
		_shadow.z_index = -1
		add_child(_shadow)

	# 2. Normal-mapped 3/4 prop sprite anchored at its ground contact baseline
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.flip_h = flip_x
	var pivot: Vector2 = spec.get("pivot", Vector2.ZERO)
	if not _frames.is_empty():
		var ct: CanvasTexture = _frames[_anim_idx]
		_sprite.texture = ct
		var w: float = float(ct.get_width())
		var ox: float = (w - pivot.x) if flip_x else pivot.x
		_sprite.position = Vector2(-roundf(ox), -roundf(pivot.y))
	add_child(_sprite)

	# 3. Optional small smooth base footprint StaticBody2D collider
	var col_r: float = float(spec.get("collider_r", 0.0))
	if enable_collision and col_r > 0.5:
		var sb := StaticBody2D.new()
		sb.collision_layer = 4
		sb.collision_mask = 0
		var cs := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = col_r
		cs.shape = shape
		cs.position = Vector2(0.0, -2.0)
		sb.add_child(cs)
		add_child(sb)

	# 4. Optional localized PointLight2D (lanterns, candles, rune monuments, campfires)
	if spec.has("light"):
		var linfo: Dictionary = spec["light"]
		_light = PointLight2D.new()
		_light.texture = PixelPipeline.get_light_tex(int(linfo.get("diameter", 112)))
		var loff: Vector2 = linfo.get("offset", Vector2(0, -12))
		if flip_x:
			loff.x = -loff.x
		_light.position = loff
		_light.color = linfo.get("color", PixelPipeline.LIGHT_LANTERN)
		_base_energy = float(linfo.get("energy", 0.85))
		_flicker_amp = float(linfo.get("flicker", 0.08))
		_light.energy = _base_energy
		_light.height = 18.0
		_light.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(_light)

	if spec.has("embers"):
		_has_embers = true
		_ember_offset = spec["embers"]
		if flip_x:
			_ember_offset.x = -_ember_offset.x
		_ember_timer = randf_range(0.2, 1.4)

	set_process(_frames.size() > 1 or _light != null or _has_embers)


func _process(delta: float) -> void:
	_flicker_phase += delta
	if _frames.size() > 1 and _frame_dur > 0.0:
		_anim_timer += delta
		if _anim_timer >= _frame_dur:
			_anim_timer -= _frame_dur
			_anim_idx = (_anim_idx + 1) % _frames.size()
			if _sprite != null:
				_sprite.texture = _frames[_anim_idx]

	if _light != null:
		var w1: float = sin(_flicker_phase * 7.3) * 0.6 + sin(_flicker_phase * 13.7) * 0.4
		_light.energy = maxf(0.1, _base_energy + w1 * _flicker_amp)

	if _has_embers and PixelParticleSystem.instance != null:
		_ember_timer -= delta
		if _ember_timer <= 0.0:
			_ember_timer = randf_range(0.55, 1.35)
			PixelParticleSystem.instance.emit_particle(
				global_position + _ember_offset + Vector2(randf_range(-2.0, 2.0), 0.0),
				Vector2(randf_range(-4.0, 4.0), randf_range(-16.0, -9.0)),
				Color("#ffd875"),
				Color("#d94e34"),
				randf_range(0.75, 1.25),
				PixelParticleSystem.Shape.DOT,
				true,
				1.2,
				-3.0
			)
