extends Node3D

const SHOPPER_RENDER_LAYER = 20

const ShopperProfiles = preload("res://shopper_profiles.gd")
const SHOPPER = preload("res://assets/characters/shoppers/retail_shopper.tscn")
const FIRST_ARRIVAL_DELAY = 1.8
const ARRIVAL_INTERVAL = 4.0
const BASKET_CAPACITY = 3
const VARIETY_CHANCE = 0.5
const HOLD_DELAY = 0.33
const REFILL_INTERVAL = 0.13
const PRODUCT_NAMES = ["Dog treats", "Chew bone"]
const PRODUCT_CAPACITY = [8, 12]
const PRODUCT_MODELS = [
	preload("res://assets/retail/dog_treat_pouch.glb"),
	preload("res://assets/retail/chew_bone.glb"),
]
const CRATE_ICONS = [
	preload("res://assets/retail/treats_crate_icon.svg"),
	preload("res://assets/retail/toy_crate_icon.svg"),
]

@export_range(1, 10000) var price_cents := 425
@export_range(1, 10000) var toy_price_cents := 650
@export_range(1, 10000) var treats_market_cents := 425
@export_range(1, 10000) var bone_market_cents := 650
@export_range(0, 999, 1, "or_greater") var starting_treats := 12
@export_range(0, 999, 1, "or_greater") var starting_toys := 12
@export var stock_save_path := "user://shop_stock.cfg"

var row_products: Array[int] = [-1, -1]
var product_meshes: Array[Mesh] = []
var selected_product := -1
var active_profiles: Array[int] = []
var next_shopper_index := 0
var held_row := -1
var time_until_refill := 0.0
var previous_camera: Camera3D
var reserved_units: Dictionary[MeshInstance3D, Vector2i] = {}
var shop_cash := 10000
var pending_orders: Array[Dictionary] = []

@onready var desk := $"../DaycareDesk"
@onready var checkout := $"../CheckoutPayment"
@onready var entrance: Marker3D = $"../VisitRoute/Entrance"
@onready var aisle: Marker3D = $"../VisitRoute/Aisle"
@onready var browse_spots: Node3D = $BrowseSpots
@onready var shelf_rows: Array[Node3D] = [$Stock/TopRow, $Stock/MiddleRow]
@onready var stock_crates: Array[Node3D] = [$Stockroom/TreatCrate, $Stockroom/ToyCrate]
@onready var reserve_stock: Array[int] = [starting_treats, starting_toys]
@onready var prices: Array[int] = [price_cents, toy_price_cents]
@onready var market_prices: Array[int] = [treats_market_cents, bone_market_cents]
@onready var status_label: Label = $RetailStatus/StockStatus
@onready var checkout_hint: Label = $RetailStatus/CheckoutHint
@onready var shelf_camera: Camera3D = $ShelfCamera
@onready var shelf_view: Control = $ShelfView
@onready var price_pad := $ShelfView/PricePad
@onready var shelf_tags: Node3D = $ShelfTags
@onready var row_tags: Array[Node3D] = [$ShelfTags/Top, $ShelfTags/Middle]
@onready var product_buttons: Array[Button] = [$ShelfView/Products/Treats/Icon, $ShelfView/Products/Bones/Icon]
@onready var product_previews: Array[SubViewport] = [$ShelfView/TreatPreview, $ShelfView/BonePreview]
@onready var reserve_labels: Array[Label] = [$ShelfView/Products/Treats/Reserve, $ShelfView/Products/Bones/Reserve]
@onready var selection_marks: Array[ColorRect] = [$ShelfView/Products/Treats/Selected, $ShelfView/Products/Bones/Selected]
@onready var shelf_hint: Label = $ShelfView/Hint


func _ready() -> void:
	shelf_camera.set_cull_mask_value(SHOPPER_RENDER_LAYER, false)
	for walker: Node3D in get_tree().get_nodes_in_group("shop_walkers"):
		exclude_from_shelf_camera(walker)
	$ShelfTap.input_event.connect(on_shelf_tapped)
	$ShelfView/Done.pressed.connect(close_shelf_view)
	price_pad.price_saved.connect(set_product_price)
	shelf_view.gui_input.connect(on_shelf_view_input)
	set_process(false)
	for product_index in range(PRODUCT_NAMES.size()):
		var model: Node3D = PRODUCT_MODELS[product_index].instantiate()
		var sample: MeshInstance3D = model if model is MeshInstance3D else model.find_children("*", "MeshInstance3D", true, false)[0]
		product_meshes.append(sample.mesh)
		model.free()
		stock_crates[product_index].get_node("Lid/ProductIcon").texture = CRATE_ICONS[product_index]
		var preview := product_previews[product_index]
		var preview_product: MeshInstance3D = preview.get_node("Product")
		preview_product.mesh = product_meshes[product_index]
		preview_product.position = -preview_product.get_aabb().get_center()
		preview.get_node("Camera").look_at_from_position(Vector3(0.72, 0.31, 0.34), Vector3.ZERO)
		product_buttons[product_index].icon = preview.get_texture()
		product_buttons[product_index].tooltip_text = PRODUCT_NAMES[product_index]
		product_buttons[product_index].pressed.connect(select_product.bind(product_index))
	load_stock()
	checkout.takings_received.connect(record_takings)
	desk.food_stock_changed.connect(save_stock)
	update_stock_display()
	stream_shoppers.call_deferred()


func exclude_from_shelf_camera(actor: Node3D) -> void:
	for visual: VisualInstance3D in actor.find_children("*", "VisualInstance3D", true, false):
		visual.layers = 1 << (SHOPPER_RENDER_LAYER - 1)


func on_shelf_tapped(
	_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int
) -> void:
	if shelf_view.visible or checkout.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		previous_camera = get_viewport().get_camera_3d()
		select_product(-1)
		shelf_camera.make_current()
		get_tree().call_group("shop_hud", "hide")
		shelf_tags.show()
		shelf_view.show()
		refresh_product_previews()


func refresh_product_previews() -> void:
	for preview in product_previews:
		preview.render_target_update_mode = SubViewport.UPDATE_ONCE


func close_shelf_view() -> void:
	stop_refill()
	shelf_view.hide()
	shelf_tags.hide()
	previous_camera.make_current()
	get_tree().call_group("shop_hud", "show")


func _input(event: InputEvent) -> void:
	if held_row == -1:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		stop_refill()


func select_product(product_index: int) -> void:
	stop_refill()
	selected_product = product_index
	for index in range(selection_marks.size()):
		selection_marks[index].modulate.a = 1.0 if index == selected_product else 0.0
	update_stock_display()


func on_shelf_view_input(event: InputEvent) -> void:
	if price_pad.visible or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var ray_origin := shelf_camera.project_ray_origin(event.position)
	var ray_direction := shelf_camera.project_ray_normal(event.position)
	for index in range(row_tags.size()):
		if not row_tags[index].visible:
			continue
		var plate: MeshInstance3D = row_tags[index].get_node("PricePlate")
		var local_direction := plate.global_basis.inverse() * ray_direction
		if plate.get_aabb().intersects_ray(plate.to_local(ray_origin), local_direction) != null:
			var product_index := row_products[index]
			stop_refill()
			price_pad.edit_price(
				product_index, PRODUCT_NAMES[product_index], prices[product_index], market_prices[product_index]
			)
			return
	var plane := Plane(Vector3.RIGHT, 2.035)
	var hit = plane.intersects_ray(ray_origin, ray_direction)
	if hit == null or absf(hit.z - shelf_rows[0].global_position.z) > 1.23:
		return
	for index in range(shelf_rows.size()):
		var row_height := shelf_rows[index].global_position.y
		if hit.y >= row_height - 0.085 and hit.y <= row_height + 0.42:
			start_refill(index)
			return


func set_product_price(product_index: int, cents: int) -> void:
	prices[product_index] = cents
	save_stock()
	update_stock_display()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and held_row != -1:
		stop_refill()


func start_refill(row_index: int) -> void:
	held_row = row_index
	if refill_one(row_index):
		time_until_refill = HOLD_DELAY
		set_process(true)
	else:
		stop_refill()


func stop_refill() -> void:
	held_row = -1
	set_process(false)


func _process(delta: float) -> void:
	time_until_refill -= delta
	while held_row != -1 and time_until_refill <= 0.0:
		if not refill_one(held_row):
			stop_refill()
			return
		time_until_refill += REFILL_INTERVAL


func refill_one(row_index: int) -> bool:
	if not can_refill(row_index):
		return false
	var row := shelf_rows[row_index]
	var product_index := selected_product
	row_products[row_index] = product_index
	var spacing: float = 2.16 / (PRODUCT_CAPACITY[product_index] - 1)
	var occupied_slots := {}
	for existing: Node3D in row.get_children():
		occupied_slots[roundi((existing.position.z + 1.08) / spacing)] = true
	var slot := 0
	while occupied_slots.has(slot):
		slot += 1
	add_shelf_unit(row_index, product_index, slot)
	reserve_stock[product_index] -= 1
	save_stock()
	update_stock_display()
	return can_refill(row_index)


func add_shelf_unit(row_index: int, product_index: int, slot: int) -> void:
	var unit := MeshInstance3D.new()
	unit.mesh = product_meshes[product_index]
	if product_index == 1:
		unit.scale = Vector3.ONE * 0.74
		unit.rotation.y = 1.02
	var spacing: float = 2.16 / (PRODUCT_CAPACITY[product_index] - 1)
	unit.position = Vector3(0, -unit.get_aabb().position.y * unit.scale.y, -1.08 + spacing * slot)
	shelf_rows[row_index].add_child(unit)


func load_stock() -> void:
	var config := ConfigFile.new()
	if config.load(stock_save_path) != OK:
		return
	shop_cash = maxi(0, int(config.get_value("shop", "cash", shop_cash)))
	var saved_orders: Variant = config.get_value("shop", "pending_orders", [])
	if saved_orders is Array:
		for order in saved_orders:
			if order is Dictionary and order.get("units") is Vector2i and order.has("arrives"):
				pending_orders.append(order)
	for index in range(PRODUCT_NAMES.size()):
		var key: String = PRODUCT_NAMES[index]
		reserve_stock[index] = maxi(0, int(config.get_value("reserve", key, reserve_stock[index])))
		prices[index] = clampi(int(config.get_value("prices", key, prices[index])), 1, 10000)
	for index in range(shelf_rows.size()):
		var saved: Variant = config.get_value("rows", str(index), Vector2i(-1, 0))
		if saved is Vector2i and saved.x >= 0 and saved.x < PRODUCT_NAMES.size() and saved.y > 0:
			row_products[index] = saved.x
			for slot in range(mini(saved.y, PRODUCT_CAPACITY[saved.x])):
				add_shelf_unit(index, saved.x, slot)
	desk.food_stock = clampi(int(config.get_value("daycare", "food", desk.food_stock)), 0, desk.FOOD_CAPACITY)
	desk.food_stock_changed.emit()


func save_stock() -> void:
	var config := ConfigFile.new()
	var reserves := reserve_stock.duplicate()
	var rows: Array[Vector2i] = []
	for index in range(shelf_rows.size()):
		rows.append(Vector2i(row_products[index], shelf_rows[index].get_child_count()))
	# Unpaid baskets return to inventory on reload.
	for reservation: Vector2i in reserved_units.values():
		var row := rows[reservation.x]
		var product := reservation.y
		if (row.y == 0 or row.x == product) and row.y < PRODUCT_CAPACITY[product]:
			rows[reservation.x] = Vector2i(product, row.y + 1)
		else:
			reserves[product] += 1
	for index in range(PRODUCT_NAMES.size()):
		config.set_value("reserve", PRODUCT_NAMES[index], reserves[index])
		config.set_value("prices", PRODUCT_NAMES[index], prices[index])
	for index in range(rows.size()):
		config.set_value("rows", str(index), rows[index])
	config.set_value("daycare", "food", desk.food_stock)
	config.set_value("shop", "cash", shop_cash)
	config.set_value("shop", "pending_orders", pending_orders)
	var result := config.save(stock_save_path)
	if result != OK:
		push_warning("Could not save shop stock: %s" % error_string(result))


func record_takings(cents: int, items: Array[Dictionary]) -> void:
	for item in items:
		reserved_units.erase(item.mesh)
	shop_cash += cents
	save_stock()


func queue_order(quantities: Array[int], total: int) -> bool:
	if total <= 0 or total > shop_cash or quantities.size() != PRODUCT_NAMES.size():
		return false
	shop_cash -= total
	pending_orders.append({
		"units": Vector2i(quantities[0], quantities[1]),
		"arrives": Time.get_unix_time_from_system() + 10.0,
	})
	save_stock()
	update_stock_display()
	return true


func deposit_order() -> void:
	var order: Dictionary = pending_orders.pop_front()
	var units: Vector2i = order.units
	reserve_stock[0] += units.x
	reserve_stock[1] += units.y
	save_stock()
	update_stock_display()


func can_refill(row_index: int) -> bool:
	if selected_product == -1 or reserve_stock[selected_product] <= 0:
		return false
	var quantity := shelf_rows[row_index].get_child_count()
	return (quantity == 0 or row_products[row_index] == selected_product) and quantity < PRODUCT_CAPACITY[selected_product]


func stream_shoppers() -> void:
	if not desk.is_shop_open:
		await desk.shop_opened
	await get_tree().create_timer(FIRST_ARRIVAL_DELAY, false).timeout
	while is_inside_tree():
		start_next_shopper()
		await get_tree().create_timer(ARRIVAL_INTERVAL, false).timeout


func start_next_shopper() -> void:
	for attempt in range(ShopperProfiles.PILOT.size()):
		var profile_index := next_shopper_index
		next_shopper_index = (next_shopper_index + 1) % ShopperProfiles.PILOT.size()
		if profile_index in active_profiles:
			continue
		var profile: Dictionary = ShopperProfiles.PILOT[profile_index]
		var shopper := SHOPPER.instantiate()
		shopper.name = profile.name
		active_profiles.append(profile_index)
		add_child(shopper)
		shopper.finished.connect(func():
			active_profiles.erase(profile_index)
			shopper.queue_free()
		)
		shopper.visit(profile, browse_spots.get_child(profile_index))
		return


func reserve_purchases(profile: Dictionary, shopper: Node3D) -> Dictionary:
	var items: Array[Dictionary] = []
	var on_shelf := shelf_counts()
	var available := stocked_products(on_shelf)
	if available.is_empty():
		return {"items": items, "complaint": ""}
	var quantity := randi_range(1, mini(BASKET_CAPACITY, on_shelf[0] + on_shelf[1]))
	var prefer_variety := quantity > 1 and available.size() > 1 and randf() < VARIETY_CHANCE
	var preferences := available.duplicate()
	var budget: int = profile.budget_cents
	var complaint := -1
	while items.size() < quantity and not available.is_empty():
		if preferences.is_empty():
			preferences = available.duplicate()
		var selected: int = preferences.pick_random()
		if items.is_empty() and profile.treat_preference > 0.0 and 0 in preferences and randf() < profile.treat_preference:
			selected = 0
		var price := prices[selected]
		var market := market_prices[selected]
		if complaint == -1 and ShopperProfiles.is_overpriced(price, market):
			complaint = selected
		if not ShopperProfiles.will_buy(profile, price, market, budget):
			available.erase(selected)
			preferences.erase(selected)
			continue
		budget -= price
		on_shelf[selected] -= 1
		if on_shelf[selected] == 0:
			available.erase(selected)
		if prefer_variety or on_shelf[selected] == 0:
			preferences.erase(selected)
		var unit := nearest_shelf_item(selected, shopper.global_position)
		reserved_units[unit] = Vector2i(shelf_rows.find(unit.get_parent()), selected)
		unit.reparent(shopper)
		unit.layers = 1 << (SHOPPER_RENDER_LAYER - 1)
		items.append({"mesh": unit, "name": PRODUCT_NAMES[selected], "price_cents": price})
	update_stock_display()
	return {"items": items, "complaint": PRODUCT_NAMES[complaint] if complaint != -1 else ""}


func nearest_shelf_item(product_index: int, from: Vector3) -> MeshInstance3D:
	var nearest: MeshInstance3D
	var distance := INF
	for index in range(shelf_rows.size()):
		if row_products[index] != product_index:
			continue
		for unit: MeshInstance3D in shelf_rows[index].get_children():
			var offset := unit.global_position - from
			var candidate := Vector2(offset.x, offset.z).length_squared()
			if candidate < distance:
				nearest = unit
				distance = candidate
	return nearest


func shelf_counts() -> Array[int]:
	var totals: Array[int] = [0, 0]
	for index in range(shelf_rows.size()):
		var product_index := row_products[index]
		if product_index != -1:
			totals[product_index] += shelf_rows[index].get_child_count()
	return totals


func stocked_products(on_shelf: Array[int]) -> Array[int]:
	var available: Array[int] = []
	for product_index in range(on_shelf.size()):
		if on_shelf[product_index] > 0:
			available.append(product_index)
	return available


func update_stock_display() -> void:
	var lines := PackedStringArray()
	var on_shelf := shelf_counts()
	for product_index in range(on_shelf.size()):
		lines.append("%s  %d on shelf · %d in reserve" % [
			PRODUCT_NAMES[product_index], on_shelf[product_index], reserve_stock[product_index]
		])
		var amount: Label3D = stock_crates[product_index].get_node("Lid/Amount")
		amount.text = str(reserve_stock[product_index])
		amount.pixel_size = 0.004 * minf(1.0, 2.5 / amount.text.length())
		reserve_labels[product_index].text = str(reserve_stock[product_index])
	for index in range(row_tags.size()):
		var tag := row_tags[index]
		var product_index := row_products[index]
		tag.visible = product_index != -1
		if product_index != -1:
			tag.get_node("Price").text = checkout.money(prices[product_index])
			tag.get_node("Quantity").text = "%d/%d" % [
				shelf_rows[index].get_child_count(), PRODUCT_CAPACITY[product_index],
			]
	shelf_hint.text = "Choose a product" if selected_product == -1 else "Tap or hold a shelf row"
	lines.append("Tap the shelf to restock")
	if not pending_orders.is_empty():
		lines.append("Stock delivery on the way")
	status_label.text = "\n".join(lines)


