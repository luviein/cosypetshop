extends Node

signal front_desk_released
signal shop_opened
signal food_stock_changed
signal care_selected(bed_number: int)
signal beds_reassigned(first_bed: MeshInstance3D, second_bed: MeshInstance3D)

const FOOD_CAPACITY = 3
const DOG_SIZES = ["S", "M", "L"]
const DOG_SCALES = [0.8, 1.0, 1.25]

@export_range(1, 10000) var small_fee_cents := 865
@export_range(1, 10000) var medium_fee_cents := 1100
@export_range(1, 10000) var large_fee_cents := 1450
@export_range(0.0, 60.0, 0.5) var minimum_arrival_gap := 10.0
@export_range(0.0, 60.0, 0.5) var maximum_arrival_gap := 16.0

var front_desk_busy := false
var is_shop_open := false
var food_stock := FOOD_CAPACITY
var next_size := 0

@onready var open_button: Button = $"../ShopOpening/OpenShop"
@onready var day_status: Label = $"../ShopOpening/DayStatus"


func _ready() -> void:
	open_button.pressed.connect(open_shop)


func open_shop() -> void:
	if is_shop_open:
		return
	is_shop_open = true
	day_status.text = "Day 1 · Open"
	open_button.hide()
	shop_opened.emit()


func next_dog_size() -> int:
	var size := next_size
	next_size = (next_size + 1) % DOG_SIZES.size()
	return size


func fee_for_size(size: int) -> int:
	return [small_fee_cents, medium_fee_cents, large_fee_cents][size]


func select_care(bed_number: int) -> void:
	care_selected.emit(bed_number)


func reassign_beds(first_bed, second_bed) -> void:
	var first_puppy: Node3D = first_bed.puppy
	first_bed.puppy = second_bed.puppy
	second_bed.puppy = first_puppy
	beds_reassigned.emit(first_bed, second_bed)


func reserve_front_desk() -> void:
	while front_desk_busy:
		await front_desk_released
	front_desk_busy = true


func release_front_desk() -> void:
	var gap := randf_range(minimum_arrival_gap, maxf(minimum_arrival_gap, maximum_arrival_gap))
	await get_tree().create_timer(gap, false).timeout
	front_desk_busy = false
	front_desk_released.emit()


func restock_food() -> void:
	food_stock = FOOD_CAPACITY
	food_stock_changed.emit()


func use_food() -> void:
	food_stock -= 1
	food_stock_changed.emit()
