extends Node

const LOOK_SLOP = 12.0
const SWIPE_SENSITIVITY = 0.006

enum Gesture { POINTER, TAP, LOOK, SCROLL }

var interaction_finger := -1
var pointer := Vector2.ZERO
var touch_start := Vector2.ZERO
var gesture := Gesture.TAP

@onready var player_camera := $"../Camera3D"
@onready var stock_order := $"../StockOrder"


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if interaction_finger != -1:
				return
			interaction_finger = event.index
			pointer = event.position
			touch_start = pointer
			var awaiting_swipe: bool = stock_order.is_over_catalog(pointer) or (
				player_camera.is_current() and not stock_order.is_open() and not starts_object_drag(pointer)
			)
			gesture = Gesture.TAP if awaiting_swipe else Gesture.POINTER
			if gesture == Gesture.POINTER:
				push_touch_button(true)
		elif event.index != interaction_finger:
			return
		else:
			interaction_finger = -1
			pointer = event.position
			if event.canceled:
				$"../CheckoutPayment".cancel_card_drag()
				$"../CheckoutPayment".cancel_membership_drag()
			if gesture == Gesture.TAP and not event.canceled:
				push_touch_button(true)
				push_touch_button(false)
			elif gesture == Gesture.POINTER:
				push_touch_button(false)
	elif event is InputEventScreenDrag and event.index == interaction_finger:
		move_touch(event)
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and interaction_finger != -1:
		interaction_finger = -1
		if gesture == Gesture.POINTER:
			push_touch_button(false)


func starts_object_drag(at: Vector2) -> bool:
	for bed in get_tree().get_nodes_in_group("daycare_beds"):
		if bed.can_touch_drag(at):
			return true
	return false


func move_touch(event: InputEventScreenDrag) -> void:
	var delta := event.position - pointer
	pointer = event.position
	if gesture == Gesture.TAP:
		delta = pointer - touch_start
		if delta.length() < LOOK_SLOP:
			return
		gesture = Gesture.SCROLL if stock_order.is_open() else Gesture.LOOK
	if gesture == Gesture.SCROLL:
		stock_order.scroll_catalog(delta.y)
		return
	if gesture == Gesture.LOOK:
		if player_camera.is_current():
			player_camera.look(delta * SWIPE_SENSITIVITY)
		return
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = pointer
	motion.global_position = pointer
	motion.relative = delta
	get_viewport().push_input(motion, true)


func push_touch_button(pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	click.pressed = pressed
	click.position = pointer
	click.global_position = pointer
	get_viewport().push_input(click, true)
