extends Control

var direction := Vector2.ZERO
var finger := -1
var origin := Vector2.ZERO


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1 and get_global_rect().has_point(event.position):
			finger = event.index
			origin = event.position
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif not event.pressed and finger == event.index:
			clear()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and finger == event.index:
		direction = ((event.position - origin) / 38.0).limit_length()
		queue_redraw()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear()


func clear() -> void:
	if finger == -1:
		return
	finger = -1
	direction = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if finger == -1:
		return
	var center := origin - global_position
	draw_circle(center, 48.0, Color(0.97, 0.91, 0.98, 0.74), true, -1, true)
	draw_circle(center, 48.0, Color(0.52, 0.40, 0.60, 0.70), false, 2.0, true)
	draw_circle(center + direction * 26.0, 20.0, Color(0.64, 0.48, 0.73, 0.87), true, -1, true)
	draw_circle(center + direction * 26.0, 20.0, Color(0.45, 0.34, 0.53, 0.82), false, 1.7, true)
