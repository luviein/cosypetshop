extends Node

signal advanced

const WAITING_SPACING = 0.82

var customers: Array[Node3D] = []

@onready var aisle: Marker3D = $"../VisitRoute/Aisle"
@onready var counter: Marker3D = $"../VisitRoute/Checkout"
@onready var first_waiting_spot: Marker3D = $"../VisitRoute/CheckoutQueue"


func approach_counter(actor: Node3D, model: Node3D) -> void:
	var position_in_line := customers.size()
	customers.append(actor)
	await ShopWalk.follow_route(actor, model, [aisle.global_position, spot_for(position_in_line)], 0.0).finished

	while customers[0] != actor:
		var updated_position := customers.find(actor)
		if updated_position == position_in_line:
			model.rotation.y = 0.0
			await advanced
		else:
			position_in_line = updated_position
			await ShopWalk.follow_route(actor, model, [spot_for(position_in_line)], 0.0).finished

	if position_in_line != 0:
		await ShopWalk.follow_route(actor, model, [counter.global_position], 0.0).finished
	model.rotation.y = PI * 0.5


func release_counter(actor: Node3D) -> void:
	assert(not customers.is_empty() and customers[0] == actor)
	customers.pop_front()
	advanced.emit()


func spot_for(position_in_line: int) -> Vector3:
	if position_in_line == 0:
		return counter.global_position
	return first_waiting_spot.global_position + Vector3.FORWARD * WAITING_SPACING * (position_in_line - 1)
