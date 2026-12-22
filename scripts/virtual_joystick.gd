extends Control
class_name VirtualJoystick

## Simple on-screen virtual joystick supporting multi-touch (by finger index)
## and mouse drag for easy testing on PC.

@export var outer_radius: float = 68.0
@export var inner_radius: float = 28.0
@export var deadzone: float = 0.12

var direction: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _mouse_active: bool = false
var _knob_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(outer_radius * 2.4, outer_radius * 2.4)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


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

	# Outer ring
	var base_alpha := 0.34 if active else 0.22
	draw_circle(center, outer_radius, Color(0.9, 0.95, 1.0, base_alpha * 0.45))
	draw_arc(center, outer_radius, 0.0, TAU, 48, Color(0.85, 0.92, 1.0, base_alpha + 0.18), 3.0, true)

	# Inner knob
	var knob_pos := center + _knob_offset
	var knob_color := Color(0.38, 0.78, 1.0, 0.85) if active else Color(0.85, 0.92, 1.0, 0.52)
	draw_circle(knob_pos, inner_radius, knob_color)
	draw_arc(knob_pos, inner_radius, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.7), 2.0, true)
