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
	draw_circle(center, 48.0, Color("#e2cdb1bd"), true, -1, true)
	draw_circle(center, 48.0, Color("#8b6853b3"), false, 2.0, true)
	draw_circle(center + direction * 26.0, 20.0, Color("#8e9b7dde"), true, -1, true)
	draw_circle(center + direction * 26.0, 20.0, Color("#5d5046d1"), false, 1.7, true)
