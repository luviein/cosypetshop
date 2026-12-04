extends Node

signal advanced

const WAITING_SPACING = 0.82
const COUNTER_SIZE := Vector2(0.86, 2.20)
const QUEUE_RECT := Rect2(-1.39, -2.94, 0.76, 3.32)

var customers: Array[Node3D] = []

@onready var aisle: Marker3D = $"../VisitRoute/Aisle"
@onready var counter: Marker3D = $"../VisitRoute/Checkout"
@onready var first_waiting_spot: Marker3D = $"../VisitRoute/CheckoutQueue"
@onready var fixture: Node3D = $"../ShopLayout/CheckoutCounter"
@onready var payment := $"../CheckoutPayment"
@onready var fixture_parts: Array[Node3D] = [
	$"../ShopLayout/CheckoutTop",
	$"../CheckoutCamera", $"../CheckoutRegister", $"../CounterProductSpots",
	$"../HandScanner", counter, first_waiting_spot,
]


func place_counter(frame: Transform3D) -> void:
	var change := frame * fixture.global_transform.affine_inverse()
	fixture.global_transform = frame
	for part in fixture_parts:
		part.global_transform = change * part.global_transform
	if payment.is_node_ready():
		payment.scanner_rest = payment.hand_scanner.global_position


func blocks_walk(point: Vector3) -> bool:
	var local := fixture.to_local(point)
	return absf(local.x) < COUNTER_SIZE.x * 0.5 + 0.18 and absf(local.z) < COUNTER_SIZE.y * 0.5 + 0.18


func queue_area(frame: Transform3D) -> Rect2:
	var start := frame * Vector3(QUEUE_RECT.position.x, 0, QUEUE_RECT.position.y)
	var end := frame * Vector3(QUEUE_RECT.end.x, 0, QUEUE_RECT.end.y)
	return Rect2(Vector2(start.x, start.z), Vector2(end.x - start.x, end.z - start.z)).abs()


func approach_counter(actor: Node3D, model: Node3D, walk_timeout := 0.0) -> bool:
	var position_in_line := customers.size()
	customers.append(actor)
	if not await walk_to_line(actor, model, [aisle.global_position, spot_for(position_in_line)], walk_timeout):
		return false

	while customers[0] != actor:
		var updated_position := customers.find(actor)
		if updated_position == position_in_line:
			model.rotation.y = fixture.rotation.y
			await advanced
		else:
			position_in_line = updated_position
			if not await walk_to_line(actor, model, [spot_for(position_in_line)], walk_timeout):
				return false

	if position_in_line != 0:
		if not await walk_to_line(actor, model, [counter.global_position], walk_timeout):
			return false
	model.rotation.y = fixture.rotation.y + PI * 0.5
	return true


func walk_to_line(actor: Node3D, model: Node3D, waypoints: Array[Vector3], walk_timeout: float) -> bool:
	var walk := ShopWalk.follow_route(actor, model, waypoints, 0.0)
	walk.timeout = walk_timeout
	await walk.finished
	if walk_timeout > 0.0 and not walk.arrived:
		customers.erase(actor)
		advanced.emit()
		return false
	return true


func release_counter(actor: Node3D) -> void:
	assert(not customers.is_empty() and customers[0] == actor)
	customers.pop_front()
	advanced.emit()


func spot_for(position_in_line: int) -> Vector3:
	if position_in_line == 0:
		return counter.global_position
	return first_waiting_spot.to_global(Vector3.FORWARD * WAITING_SPACING * (position_in_line - 1))
