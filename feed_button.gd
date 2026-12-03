extends VBoxContainer

signal departure_finished

const PICKUP_DELAY = 1.0

@export var bed_path: NodePath
@export var owner_path: NodePath

var needs_food := false
var needs_water := false
var dog_size := 0
var departing := false

@onready var bed := get_node(bed_path)
@onready var puppy: Node3D = bed.puppy
@onready var visiting_owner: Node3D = get_node(owner_path)
@onready var owner_model: Node3D = visiting_owner.get_node("Character")
@onready var carry_spot: Marker3D = visiting_owner.get_node("CarrySpot")
@onready var entrance: Marker3D = $"../VisitRoute/Entrance"
@onready var aisle: Marker3D = $"../VisitRoute/Aisle"
@onready var daycare_doorway: Marker3D = $"../VisitRoute/DaycareDoorway"
@onready var check_in_spot: Marker3D = $"../VisitRoute/CheckIn"
@onready var waiting_spot: Marker3D = $"../VisitRoute/PuppyWaiting"
@onready var desk := $"../DaycareDesk"
@onready var checkout_line := $"../CheckoutLine"
@onready var checkout := $"../CheckoutPayment"
@onready var status_label: Label = $Status
@onready var feed_button: Button = $Care/Feed
@onready var water_button: Button = $Care/Water
@onready var care_controls: HBoxContainer = $Care
@onready var title_label: Label = $Title


func _ready() -> void:
	connect_bed_signals()
	feed_button.pressed.connect(feed_or_restock)
	water_button.pressed.connect(give_water)
	desk.food_stock_changed.connect(update_buttons)
	desk.care_selected.connect(select_care)
	desk.beds_reassigned.connect(on_beds_reassigned)
	care_controls.hide()
	update_buttons()
	arrive_with_puppy.call_deferred()


func connect_bed_signals() -> void:
	bed.puppy_checked_in.connect(check_in)
	bed.puppy_handed_back.connect(complete_handoff)
	bed.puppy_selected.connect(select_this_pet)


func select_this_pet() -> void:
	desk.select_care(bed.bed_number)


func on_beds_reassigned(first_bed: MeshInstance3D, second_bed: MeshInstance3D) -> void:
	if bed != first_bed and bed != second_bed:
		return
	bed.puppy_checked_in.disconnect(check_in)
	bed.puppy_handed_back.disconnect(complete_handoff)
	bed.puppy_selected.disconnect(select_this_pet)
	bed = second_bed if bed == first_bed else first_bed
	connect_bed_signals()
	var on_left: bool = bed.bed_number == 1
	anchor_left = 0.0 if on_left else 1.0
	anchor_right = anchor_left
	offset_left = 16.0 if on_left else -300.0
	offset_right = 300.0 if on_left else -16.0
	grow_horizontal = Control.GROW_DIRECTION_END if on_left else Control.GROW_DIRECTION_BEGIN
	title_label.text = "Bed %d" % bed.bed_number


func arrive_with_puppy() -> void:
	status_label.text = "Bed available"
	title_label.text = "Bed %d" % bed.bed_number
	if not desk.is_shop_open:
		await desk.shop_opened
	await desk.reserve_front_desk()
	dog_size = desk.next_dog_size()
	puppy.scale = Vector3.ONE * desk.DOG_SCALES[dog_size]
	title_label.text = "%s %s arriving" % [desk.DOG_SIZES[dog_size], puppy.get_meta("breed", "dog")]
	status_label.text = "An owner is bringing in a puppy."
	carry_puppy()
	puppy.show()
	await ShopWalk.enter_shop(visiting_owner, entrance.global_position)
	await walk_owner([aisle.global_position, check_in_spot.global_position], 1.2).finished
	owner_model.rotation.y = 0.0
	puppy.reparent(bed.get_parent())
	puppy.rotation.y = 0.0
	puppy.global_position = waiting_spot.global_position + Vector3.UP * bed.PUPPY_HALF_HEIGHT * (puppy.scale.y - 1.0)
	bed.check_in_available = true
	status_label.text = "Drag the puppy onto an empty bed."


func check_in() -> void:
	title_label.text = "Bed %d  |  %s %s" % [bed.bed_number, desk.DOG_SIZES[dog_size], puppy.get_meta("breed", "dog")]
	status_label.text = "The owner is lining up to pay."
	await checkout_line.approach_counter(visiting_owner, owner_model)
	status_label.text = "Click the counter to take payment."
	checkout.queue_payment(desk.fee_for_size(dog_size), "Daycare fee", owner_model)
	await checkout.payment_completed
	departing = true
	walk_owner([aisle.global_position, entrance.global_position], 0.8).finished.connect(finish_departure)
	needs_food = true
	needs_water = true
	bed.care_available = true
	update_visit()


func finish_departure() -> void:
	visiting_owner.hide()
	checkout_line.release_counter(visiting_owner)
	desk.release_front_desk()
	departing = false
	departure_finished.emit()


func select_care(selected_bed: int) -> void:
	care_controls.visible = selected_bed == bed.bed_number and bed.care_available


func feed_or_restock() -> void:
	if desk.food_stock == 0:
		desk.restock_food()
	elif needs_food:
		needs_food = false
		desk.use_food()
		update_visit()


func give_water() -> void:
	if needs_water:
		needs_water = false
		update_visit()


func update_visit() -> void:
	update_buttons()
	if needs_food or needs_water:
		var food_status := "Needed" if needs_food else "Done"
		var water_status := "Needed" if needs_water else "Done"
		status_label.text = "Food: %s   Water: %s\nClick puppy for care." % [food_status, water_status]
		return

	status_label.text = "Care complete. The owner is on the way."
	bed.care_available = false
	care_controls.hide()
	await get_tree().create_timer(PICKUP_DELAY, false).timeout
	if departing:
		await departure_finished
	await ShopWalk.enter_shop(visiting_owner, entrance.global_position)
	var pickup_position: Vector3 = bed.pickup_spot.global_position
	pickup_position.y = aisle.global_position.y
	await walk_owner([aisle.global_position, daycare_doorway.global_position, pickup_position]).finished
	owner_model.rotation.y = PI
	bed.handoff_available = true
	status_label.text = "Drag the puppy to Pickup %d." % bed.bed_number


func complete_handoff() -> void:
	carry_puppy()
	status_label.text = "The owner collected the puppy."
	await walk_owner([daycare_doorway.global_position, aisle.global_position, entrance.global_position], 2.0).finished
	visiting_owner.hide()
	await get_tree().create_timer(0.5, false).timeout
	arrive_with_puppy()


func carry_puppy() -> void:
	if puppy.get_parent() != carry_spot:
		puppy.reparent(carry_spot, false)
	puppy.position = Vector3.UP * bed.PUPPY_HALF_HEIGHT * puppy.scale.y


func walk_owner(waypoints: Array[Vector3], duration := 0.0) -> ShopWalk:
	var companion := puppy if puppy.get_parent() == carry_spot else null
	return ShopWalk.follow_route(visiting_owner, owner_model, waypoints, duration, companion)


func update_buttons() -> void:
	var food_stock: int = desk.food_stock
	feed_button.text = "Restock food" if food_stock == 0 else "Feed (%d left)" % food_stock
	feed_button.disabled = not needs_food and food_stock > 0
	water_button.disabled = not needs_water
