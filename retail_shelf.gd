extends Node3D

signal shelf_visit_advanced

const SHOPPER_RENDER_LAYER = 20
const LEVEL_THRESHOLDS := [0, 60, 180, 350, 570, 850, 1200, 1650, 2200, 2850]
const RETAIL_XP := 10
const DAYCARE_XP := 15

const ShopperProfiles = preload("res://shopper_profiles.gd")
const SHOPPER = preload("res://assets/characters/shoppers/retail_shopper.tscn")
const FIRST_ARRIVAL_DELAY = 1.8
const ARRIVAL_INTERVAL = 4.0
const BASKET_CAPACITY = 3
const VARIETY_CHANCE = 0.5
const HOLD_DELAY = 0.33
const REFILL_INTERVAL = 0.13
const Catalog := preload("res://retail_catalog.gd")
const ProductPreview := preload("res://assets/retail/product_preview.tscn")
const StockCrate := preload("res://assets/retail/stock_crate.tscn")
const StockroomRack := preload("res://assets/retail/stockroom_rack.tscn")
const STOCKROOM_UPGRADE_PRICE := 7500
const CARGO_SLOTS := 4
const STRIP_PAGE_SIZE := 5
const CRATE_COLORS := [Color("#C58F83"), Color("#8E9B7D")]
const SHELF_PRICE := 3000
const RACK_CENTERS := [Vector3(2.4, 0, -0.735), Vector3(2.4, 0, -2.085), Vector3(0.75, 0, -2.39)]
const EXPANSION_PRICES := [12000, 24000]
const EXPANSION_WIDTH := 2.0
const RACKS_PER_EXPANSION := 2
const AUTHORED_RACK := Vector3(2.4, 0, -1.41)
const ROW_SPAN := 1.08

@export_range(1, 10000) var price_cents := 425
@export_range(1, 10000) var toy_price_cents := 650
@export_range(1, 10000) var treats_market_cents := 425
@export_range(1, 10000) var bone_market_cents := 650
@export_range(0, 999, 1, "or_greater") var starting_treats := 12
@export_range(0, 999, 1, "or_greater") var starting_toys := 12
@export var stock_save_path := "user://shop_stock.cfg"

var row_products: Array[int] = [-1, -1]
var products := Catalog.products()
var product_meshes: Dictionary[int, Mesh] = {}
var product_previews: Dictionary[int, SubViewport] = {}
var owned_licenses: Array[String] = []
var stockroom_page := 0
var stockroom_expanded := false
var shop_expansion_level := 0
var strip_page := 0
var strip_buttons: Dictionary[int, Button] = {}
var strip_counts: Dictionary[int, Label] = {}
var displayed_crates: Dictionary[int, Node3D] = {}
var stockroom_navigation: HBoxContainer
var previous_stockroom_page: Button
var next_stockroom_page: Button
var stockroom_page_label: Label
var selected_product := -1
var active_profiles: Array[int] = []
var shelf_visitors: Array[Node3D] = []
var next_shopper_index := 0
var held_row := -1
var time_until_refill := 0.0
var previous_camera: Camera3D
var reserved_units: Dictionary[MeshInstance3D, Vector2i] = {}
var shop_cash := 10000
var shop_xp := 0
var pending_orders: Array[Dictionary] = []
var rack_frames: Array[Transform3D] = []
var rack_layout_revision := 0
var open_rack := 0
var starter_visuals: Node3D
var rack_visuals: Array[Node3D] = []
var rack_taps: Array[Area3D] = []

@onready var desk := $"../DaycareDesk"
@onready var checkout := $"../CheckoutPayment"
@onready var checkout_line := $"../CheckoutLine"
@onready var entrance: Marker3D = $"../VisitRoute/Entrance"
@onready var aisle: Marker3D = $"../VisitRoute/Aisle"
@onready var browse_spots: Node3D = $BrowseSpots
@onready var shelf_rows: Array[Node3D] = [$Stock/TopRow, $Stock/MiddleRow]
@onready var stockroom_rack: Node3D = $Stockroom/StarterRack
@onready var stockroom_slots: Array[Node3D] = [
	$Stockroom/StarterRack/TopLeft, $Stockroom/StarterRack/TopRight,
	$Stockroom/StarterRack/MiddleLeft, $Stockroom/StarterRack/MiddleRight,
	$Stockroom/StarterRack/BottomLeft, $Stockroom/StarterRack/BottomRight,
]
@onready var progress_badge := $"../ShopLevelBadge"
@onready var reserve_stock: Array[int] = [starting_treats, starting_toys]
@onready var prices: Array[int] = [price_cents, toy_price_cents]
@onready var market_prices: Array[int] = [treats_market_cents, bone_market_cents]
@onready var checkout_hint: Label = $RetailStatus/CheckoutHint
@onready var shelf_camera: Camera3D = $ShelfCamera
@onready var shelf_view: Control = $ShelfView
@onready var price_pad := $ShelfView/PricePad
@onready var shelf_tags: Node3D = $ShelfTags
@onready var row_tags: Array[Node3D] = [$ShelfTags/Top, $ShelfTags/Middle]
@onready var product_strip: HBoxContainer = $ShelfView/Products
@onready var shelf_hint: Label = $ShelfView/Hint


func _ready() -> void:
	shelf_camera.set_cull_mask_value(SHOPPER_RENDER_LAYER, false)
	for walker: Node3D in get_tree().get_nodes_in_group("shop_walkers"):
		exclude_from_shelf_camera(walker)
	build_starter_rack()
	$ShelfView/Done.pressed.connect(close_shelf_view)
	price_pad.price_saved.connect(set_product_price)
	shelf_view.gui_input.connect(on_shelf_view_input)
	set_process(false)
	for index in range(Catalog.STARTER_COUNT, products.size()):
		reserve_stock.append(0)
		prices.append(products[index].market)
		market_prices.append(products[index].market)
	build_stockroom_navigation()
	load_stock()
	refresh_stockroom()
	update_shop_progress()
	refresh_browse_spots()
	checkout.takings_received.connect(record_takings)
	desk.food_stock_changed.connect(save_stock)
	update_stock_display()
	stream_shoppers.call_deferred()


func product_mesh(index: int) -> Mesh:
	if not product_meshes.has(index):
		var scene := load(products[index].path) as PackedScene
		var model := scene.instantiate()
		var sample: MeshInstance3D = model if model is MeshInstance3D else model.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh := sample.mesh
		for surface in range(mesh.get_surface_count()):
			var colors: Variant = mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			var material := mesh.surface_get_material(surface) as StandardMaterial3D
			if material != null and colors is PackedColorArray and not colors.is_empty():
				material.vertex_color_use_as_albedo = true
		product_meshes[index] = mesh
		model.free()
	return product_meshes[index]


func product_thumbnail(index: int) -> Texture2D:
	if not product_previews.has(index):
		var preview: SubViewport = ProductPreview.instantiate()
		add_child(preview)
		var item: MeshInstance3D = preview.get_node("Product")
		item.mesh = product_mesh(index)
		item.position = -item.get_aabb().get_center()
		preview.get_node("Camera").look_at_from_position(Vector3(-0.72, 0.49, 0.42), Vector3.ZERO)
		preview.render_target_update_mode = SubViewport.UPDATE_ONCE
		product_previews[index] = preview
	return product_previews[index].get_texture()


func product_unlocked(index: int) -> bool:
	return index >= 0 and index < products.size() and (products[index].license == "" or products[index].license in owned_licenses)


func buy_license(id: String) -> bool:
	if id in owned_licenses:
		return false
	for license: Dictionary in Catalog.LICENSES:
		if license.id == id and shop_level() >= license.level and shop_cash >= license.price:
			shop_cash -= license.price
			owned_licenses.append(id)
			save_stock()
			refresh_stockroom()
			return true
	return false


func build_stockroom_navigation() -> void:
	stockroom_navigation = HBoxContainer.new()
	stockroom_navigation.theme = shelf_view.theme
	get_parent().add_child.call_deferred(stockroom_navigation)
	stockroom_navigation.offset_left = 16
	stockroom_navigation.offset_top = 72
	previous_stockroom_page = Button.new()
	previous_stockroom_page.text = "‹"
	previous_stockroom_page.custom_minimum_size = Vector2(42, 38)
	previous_stockroom_page.pressed.connect(change_stockroom_page.bind(-1))
	stockroom_navigation.add_child(previous_stockroom_page)
	stockroom_page_label = Label.new()
	stockroom_navigation.add_child(stockroom_page_label)
	next_stockroom_page = Button.new()
	next_stockroom_page.text = "›"
	next_stockroom_page.custom_minimum_size = Vector2(42, 38)
	next_stockroom_page.pressed.connect(change_stockroom_page.bind(1))
	stockroom_navigation.add_child(next_stockroom_page)
	stockroom_navigation.hide()


func unlocked_products() -> Array[int]:
	var result: Array[int] = []
	for index in range(products.size()):
		if product_unlocked(index):
			result.append(index)
	return result


func stockroom_pages() -> int:
	return ceili(float(Catalog.STARTER_COUNT + owned_licenses.size() * 4) / stockroom_slots.size())


func buy_stockroom_upgrade() -> bool:
	if stockroom_expanded or shop_cash < STOCKROOM_UPGRADE_PRICE:
		return false
	shop_cash -= STOCKROOM_UPGRADE_PRICE
	install_stockroom_upgrade()
	stockroom_page = 0
	refresh_stockroom()
	save_stock()
	return true


func install_stockroom_upgrade() -> void:
	stockroom_expanded = true
	stockroom_rack.position.z = -2.20
	var rack := StockroomRack.instantiate() as Node3D
	rack.name = "SecondRack"
	rack.position = Vector3(stockroom_rack.position.x, stockroom_rack.position.y, -0.94)
	stockroom_rack.get_parent().add_child(rack)
	for slot_name in ["TopLeft", "TopRight", "MiddleLeft", "MiddleRight", "BottomLeft", "BottomRight"]:
		stockroom_slots.append(rack.get_node(slot_name))


func change_stockroom_page(delta: int) -> void:
	stockroom_page = clampi(stockroom_page + delta, 0, stockroom_pages() - 1)
	refresh_stockroom()


func refresh_stockroom() -> void:
	for crate: Node3D in displayed_crates.values():
		crate.queue_free()
	displayed_crates.clear()
	var indices := unlocked_products()
	for slot in range(stockroom_slots.size()):
		var offset := stockroom_page * stockroom_slots.size() + slot
		if offset >= indices.size():
			break
		var index := indices[offset]
		var crate := StockCrate.instantiate()
		crate.body_color = CRATE_COLORS[index % CRATE_COLORS.size()]
		stockroom_slots[slot].add_child(crate)
		crate.set_product(product_mesh(index))
		crate.set_quantity(reserve_stock[index])
		displayed_crates[index] = crate
	stockroom_page_label.text = "Stockroom %d / %d" % [stockroom_page + 1, stockroom_pages()]
	previous_stockroom_page.disabled = stockroom_page == 0
	next_stockroom_page.disabled = stockroom_page + 1 >= stockroom_pages()


func delivery_target(index: int) -> Vector3:
	if displayed_crates.has(index):
		return displayed_crates[index].global_position
	return stockroom_rack.global_position + Vector3(0.55, 0.20, 0.4)


func exclude_from_shelf_camera(actor: Node3D) -> void:
	for visual: VisualInstance3D in actor.find_children("*", "VisualInstance3D", true, false):
		visual.layers = 1 << (SHOPPER_RENDER_LAYER - 1)


func build_starter_rack() -> void:
	var frame := Transform3D(Basis.IDENTITY, RACK_CENTERS[0])
	rack_frames.append(frame)
	starter_visuals = Node3D.new()
	starter_visuals.name = "StarterShelf"
	add_child(starter_visuals)
	rack_visuals.append(starter_visuals)
	starter_visuals.transform = frame
	for part: Node3D in $"../ShopLayout".get_children().filter(
		func(node): return node.name.begins_with("Shelf") or node.name in [&"TopShelfTrim", &"MiddleShelfTrim"]
	):
		part.reparent(starter_visuals, false)
		part.position -= AUTHORED_RACK
		part.position.z *= 0.5
		if part is Label3D:
			part.pixel_size *= 0.56
		else:
			part.scale.z *= 0.5
			if part.name == &"ShelfSign":
				part.scale.z *= 1.12
	for row in shelf_rows:
		row.position.z = frame.origin.z
	for tag in row_tags:
		tag.position.z = frame.origin.z
	var area: Area3D = $ShelfTap
	rack_taps.append(area)
	area.position = frame * Vector3(0, 0.88, 0)
	var shape := $ShelfTap/CollisionShape3D.shape.duplicate() as BoxShape3D
	shape.size.z *= 0.5
	$ShelfTap/CollisionShape3D.shape = shape
	area.input_event.connect(on_shelf_tapped.bind(0))


func add_rack() -> void:
	var index := rack_frames.size()
	var frame := rack_slot(index)
	rack_frames.append(frame)
	var display := starter_visuals.duplicate() as Node3D
	display.name = "PurchasedShelf%d" % index
	add_child(display)
	rack_visuals.append(display)
	display.transform = frame
	var area := $ShelfTap.duplicate(0) as Area3D
	add_child(area)
	rack_taps.append(area)
	area.transform = frame * Transform3D(Basis.IDENTITY, Vector3(0, 0.88, 0))
	area.input_event.connect(on_shelf_tapped.bind(index))
	for row_index in range(2):
		var marker := Node3D.new()
		$Stock.add_child(marker)
		marker.transform = frame * rack_frames[0].affine_inverse() * shelf_rows[row_index].transform
		shelf_rows.append(marker)
		var tag := row_tags[row_index].duplicate() as Node3D
		shelf_tags.add_child(tag)
		tag.transform = frame * rack_frames[0].affine_inverse() * row_tags[row_index].transform
		row_tags.append(tag)
		row_products.append(-1)
	refresh_browse_spots()


func place_rack(index: int, frame: Transform3D) -> void:
	var change := frame * rack_frames[index].affine_inverse()
	rack_frames[index] = frame
	rack_layout_revision += 1
	rack_visuals[index].transform = frame
	rack_taps[index].transform = change * rack_taps[index].transform
	for row_index in range(index * 2, index * 2 + 2):
		shelf_rows[row_index].transform = change * shelf_rows[row_index].transform
		row_tags[row_index].transform = change * row_tags[row_index].transform
	refresh_browse_spots()


func refresh_browse_spots() -> void:
	var candidates: Array[Vector3] = []
	var facings: Array[float] = []
	for frame in rack_frames:
		for offset: float in [-0.76, 0.0, 0.76]:
			var point := frame * Vector3(-0.96, 0.1, offset)
			if shelf_front_is_walkable(point):
				candidates.append(point)
				facings.append(atan2(frame.basis.x.x, frame.basis.x.z))
	for index in range(browse_spots.get_child_count()):
		var marker: Marker3D = browse_spots.get_child(index)
		marker.set_meta("accessible", index < candidates.size())
		if index < candidates.size():
			marker.global_position = candidates[index]
			marker.set_meta("facing", facings[index])


func shelf_front_is_walkable(point: Vector3) -> bool:
	var layout := $"../FurnitureLayout"
	var bounds: Rect2 = layout.shop_floor()
	return bounds.has_point(Vector2(point.x, point.z)) and ShopWalk.floor_allows(point, self)


func expansion_width() -> float:
	return shop_expansion_level * EXPANSION_WIDTH


func rack_capacity() -> int:
	return RACK_CENTERS.size() + shop_expansion_level * RACKS_PER_EXPANSION


func rack_slot(index: int) -> Transform3D:
	if index < RACK_CENTERS.size():
		return Transform3D(Basis(Vector3.UP, PI * 0.5 if index == 2 else 0.0), RACK_CENTERS[index])
	var extra := index - RACK_CENTERS.size()
	var lane := extra / RACKS_PER_EXPANSION + 1
	var z := -0.735 if extra % RACKS_PER_EXPANSION == 0 else -2.085
	return Transform3D(Basis.IDENTITY, Vector3(2.4 + lane * EXPANSION_WIDTH, 0, z))


func buy_shop_expansion() -> bool:
	if shop_expansion_level >= EXPANSION_PRICES.size():
		return false
	var price: int = EXPANSION_PRICES[shop_expansion_level]
	if shop_cash < price:
		return false
	shop_cash -= price
	install_shop_expansion(shop_expansion_level + 1)
	save_stock()
	update_stock_display()
	return true


func install_shop_expansion(level: int) -> void:
	shop_expansion_level = level
	$"../FurnitureLayout".expand_shop(expansion_width())
	rack_layout_revision += 1
	refresh_browse_spots()


func available_shelf_slot() -> int:
	if rack_frames.size() >= rack_capacity():
		return -1
	var layout := $"../FurnitureLayout"
	for index in range(rack_capacity()):
		var frame := rack_slot(index)
		if layout.can_place(layout.footprint(frame, layout.RACK_SIZE), true):
			return index
	return -1


func buy_shelf() -> bool:
	if shop_cash < SHELF_PRICE:
		return false
	var index := available_shelf_slot()
	if index == -1:
		return false
	shop_cash -= SHELF_PRICE
	add_rack()
	place_rack(rack_frames.size() - 1, rack_slot(index))
	save_stock()
	update_stock_display()
	return true


func blocks_player(point: Vector3) -> bool:
	if checkout_line.blocks_walk(point):
		return true
	for frame in rack_frames:
		var local := frame.affine_inverse() * point
		if local.x > -0.51 and local.x < 0.57 and absf(local.z) < 0.80:
			return true
	return false


func on_shelf_tapped(
	_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int, rack := 0
) -> void:
	if shelf_view.visible or checkout.visible or get_viewport().get_camera_3d().name == &"LayoutCamera":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		previous_camera = get_viewport().get_camera_3d()
		open_rack = rack
		strip_page = 0
		var frame := rack_frames[rack]
		shelf_camera.global_transform = frame * Transform3D(
			Basis.from_euler(Vector3(-0.31, -PI * 0.5, 0)), Vector3(-2.02, 1.4, 0)
		)
		select_product(-1)
		rebuild_product_strip()
		shelf_camera.make_current()
		get_tree().call_group("shop_hud", "hide")
		shelf_tags.show()
		shelf_view.show()
		refresh_product_previews()


func refresh_product_previews() -> void:
	for preview: SubViewport in product_previews.values():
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
	for index: int in strip_buttons:
		strip_buttons[index].set_pressed_no_signal(index == selected_product)
	update_stock_display()


func rebuild_product_strip() -> void:
	for child in product_strip.get_children():
		product_strip.remove_child(child)
		child.queue_free()
	strip_buttons.clear()
	strip_counts.clear()
	var indices := unlocked_products().filter(func(index: int): return index < Catalog.STARTER_COUNT or reserve_stock[index] > 0 or index in row_products)
	var page_count := ceili(float(indices.size()) / STRIP_PAGE_SIZE)
	strip_page = clampi(strip_page, 0, page_count - 1)
	if page_count > 1:
		add_strip_arrow("‹", -1, strip_page == 0)
	for offset in range(strip_page * STRIP_PAGE_SIZE, mini((strip_page + 1) * STRIP_PAGE_SIZE, indices.size())):
		var index: int = indices[offset]
		var item := VBoxContainer.new()
		item.add_theme_constant_override("separation", 0)
		product_strip.add_child(item)
		var icon := Button.new()
		icon.custom_minimum_size = Vector2(64, 53)
		icon.focus_mode = Control.FOCUS_NONE
		icon.flat = true
		icon.expand_icon = true
		icon.toggle_mode = true
		icon.icon = product_thumbnail(index)
		icon.tooltip_text = products[index].name
		icon.button_pressed = index == selected_product
		icon.pressed.connect(select_product.bind(index))
		item.add_child(icon)
		strip_buttons[index] = icon
		var count := Label.new()
		count.text = str(reserve_stock[index])
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.add_child(count)
		strip_counts[index] = count
	if page_count > 1:
		add_strip_arrow("›", 1, strip_page + 1 >= page_count)


func add_strip_arrow(caption: String, direction: int, at_end: bool) -> void:
	var arrow := Button.new()
	arrow.text = caption
	arrow.custom_minimum_size = Vector2(40, 42)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.disabled = at_end
	arrow.pressed.connect(func():
		strip_page += direction
		rebuild_product_strip()
	)
	product_strip.add_child(arrow)


func on_shelf_view_input(event: InputEvent) -> void:
	if price_pad.visible or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	var ray_origin := shelf_camera.project_ray_origin(event.position)
	var ray_direction := shelf_camera.project_ray_normal(event.position)
	var first_row := open_rack * 2
	for index in range(first_row, first_row + 2):
		if not row_tags[index].visible:
			continue
		var plate: MeshInstance3D = row_tags[index].get_node("PricePlate")
		var local_direction := plate.global_basis.inverse() * ray_direction
		if plate.get_aabb().intersects_ray(plate.to_local(ray_origin), local_direction) != null:
			var product_index := row_products[index]
			stop_refill()
			price_pad.edit_price(
				product_index, products[product_index].name, prices[product_index], market_prices[product_index]
			)
			return
	var frame := rack_frames[open_rack]
	var plane := Plane(frame.basis.x, frame * Vector3(2.035 - AUTHORED_RACK.x, 0, 0))
	var hit = plane.intersects_ray(ray_origin, ray_direction)
	if hit == null or absf((frame.affine_inverse() * hit).z) > 0.62:
		return
	for index in range(first_row, first_row + 2):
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
	var spacing: float = ROW_SPAN / (products[product_index].capacity - 1)
	var occupied_slots := {}
	for existing: Node3D in row.get_children():
		occupied_slots[roundi((existing.position.z + ROW_SPAN * 0.5) / spacing)] = true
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
	unit.mesh = product_mesh(product_index)
	unit.scale = Vector3.ONE * 0.70
	if product_index == 1:
		unit.scale = Vector3.ONE * 0.43
		unit.rotation.y = 1.02
	var spacing: float = ROW_SPAN / (products[product_index].capacity - 1)
	if product_index >= Catalog.STARTER_COUNT:
		var available_width := minf(spacing * 0.9, 0.23)
		unit.scale = Vector3.ONE * minf(0.95, available_width / maxf(unit.get_aabb().size.z, 0.01))
	unit.position = Vector3(0, -unit.get_aabb().position.y * unit.scale.y, -ROW_SPAN * 0.5 + spacing * slot)
	shelf_rows[row_index].add_child(unit)


func load_stock() -> void:
	var config := ConfigFile.new()
	if config.load(stock_save_path) != OK:
		return
	var counter_frame: Variant = config.get_value("furniture", "checkout_counter", false)
	if counter_frame is Transform3D:
		checkout_line.place_counter(counter_frame)
	var register := $"../CheckoutRegister"
	for key: String in register.tabletop_positions:
		var position_on_counter: Variant = config.get_value("countertop", key)
		if position_on_counter is Vector2 and position_on_counter.is_finite():
			register.restore_tabletop(key, position_on_counter)
	shop_cash = maxi(0, int(config.get_value("shop", "cash", shop_cash)))
	shop_xp = maxi(0, int(config.get_value("shop", "xp", 0)))
	if bool(config.get_value("shop", "stockroom_expanded", false)):
		install_stockroom_upgrade()
	var expansion := clampi(int(config.get_value("shop", "expansion", 0)), 0, EXPANSION_PRICES.size())
	if expansion > 0:
		install_shop_expansion(expansion)
	var saved_licenses: Variant = config.get_value("shop", "licenses", [])
	if saved_licenses is Array:
		for license: Dictionary in Catalog.LICENSES:
			if license.id in saved_licenses:
				owned_licenses.append(license.id)
	var owned := clampi(int(config.get_value("shop", "shelves", 1)), 1, rack_capacity())
	while rack_frames.size() < owned:
		add_rack()
	for index in range(rack_frames.size()):
		var frame: Variant = config.get_value("furniture", "rack_%d" % index, rack_frames[index])
		if frame is Transform3D:
			place_rack(index, frame)
	for bed: Node3D in get_tree().get_nodes_in_group("daycare_beds"):
		var frame: Variant = config.get_value("furniture", String(bed.name), bed.transform)
		if frame is Transform3D:
			bed.transform = frame
	for wall in get_tree().get_nodes_in_group("movable_window_walls"):
		var centers: Variant = config.get_value("windows", String(wall.name), PackedFloat32Array())
		if centers is PackedFloat32Array:
			wall.restore_windows(centers)
	var saved_orders: Variant = config.get_value("shop", "pending_orders", [])
	if saved_orders is Array:
		for order in saved_orders:
			if not order is Dictionary or not order.has("arrives"):
				continue
			var saved_units: Variant = order.get("units")
			if saved_units is Vector2i:
				saved_units = {0: saved_units.x, 1: saved_units.y}
			if not saved_units is Dictionary:
				continue
			var units := {}
			for index in saved_units:
				if index is int and product_unlocked(index) and int(saved_units[index]) > 0:
					units[index] = int(saved_units[index])
			if not units.is_empty():
				split_delivery(units, float(order.arrives))
	for index in range(products.size()):
		var key: String = products[index].name
		reserve_stock[index] = maxi(0, int(config.get_value("reserve", key, reserve_stock[index])))
		prices[index] = clampi(int(config.get_value("prices", key, prices[index])), 1, 10000)
	for index in range(shelf_rows.size()):
		var saved: Variant = config.get_value("rows", str(index), Vector2i(-1, 0))
		if saved is Vector2i and product_unlocked(saved.x) and saved.y > 0:
			row_products[index] = saved.x
			for slot in range(mini(saved.y, products[saved.x].capacity)):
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
		if (row.y == 0 or row.x == product) and row.y < products[product].capacity:
			rows[reservation.x] = Vector2i(product, row.y + 1)
		else:
			reserves[product] += 1
	for index in range(products.size()):
		config.set_value("reserve", products[index].name, reserves[index])
		config.set_value("prices", products[index].name, prices[index])
	for index in range(rows.size()):
		config.set_value("rows", str(index), rows[index])
	config.set_value("daycare", "food", desk.food_stock)
	config.set_value("shop", "cash", shop_cash)
	config.set_value("shop", "xp", shop_xp)
	config.set_value("shop", "licenses", owned_licenses)
	config.set_value("shop", "stockroom_expanded", stockroom_expanded)
	config.set_value("shop", "expansion", shop_expansion_level)
	config.set_value("shop", "shelves", rack_frames.size())
	config.set_value("shop", "pending_orders", pending_orders)
	config.set_value("furniture", "checkout_counter", checkout_line.fixture.global_transform)
	var register := $"../CheckoutRegister"
	for key: String in register.tabletop_positions:
		config.set_value("countertop", key, register.tabletop_positions[key])
	for index in range(rack_frames.size()):
		config.set_value("furniture", "rack_%d" % index, rack_frames[index])
	for bed: Node3D in get_tree().get_nodes_in_group("daycare_beds"):
		config.set_value("furniture", String(bed.name), bed.transform)
	for wall in get_tree().get_nodes_in_group("movable_window_walls"):
		config.set_value("windows", String(wall.name), wall.window_centers)
	var result := config.save(stock_save_path)
	if result != OK:
		push_warning("Could not save shop stock: %s" % error_string(result))


func record_takings(cents: int, items: Array[Dictionary]) -> void:
	for item in items:
		reserved_units.erase(item.mesh)
	shop_cash += cents
	if not items.is_empty():
		shop_xp += RETAIL_XP
		update_shop_progress()
	save_stock()


func record_daycare_handoff() -> void:
	shop_xp += DAYCARE_XP
	update_shop_progress()
	save_stock()


func shop_level() -> int:
	for index in range(LEVEL_THRESHOLDS.size() - 1, 0, -1):
		if shop_xp >= LEVEL_THRESHOLDS[index]:
			return index + 1
	return 1


func update_shop_progress() -> void:
	var level := shop_level()
	var level_start: int = LEVEL_THRESHOLDS[level - 1]
	var level_end: int = LEVEL_THRESHOLDS[level] if level < LEVEL_THRESHOLDS.size() else level_start
	progress_badge.set_progress(level, shop_xp - level_start, level_end - level_start)


func queue_order(quantities: Dictionary) -> bool:
	var subtotal := 0
	var confirmed := {}
	for index in quantities:
		var amount: int = quantities[index]
		if not index is int or not product_unlocked(index) or amount < 1 or amount > 999:
			return false
		confirmed[index] = amount
		subtotal += products[index].wholesale * amount
	var total := subtotal + Catalog.DELIVERY_FEE
	if subtotal == 0 or total > shop_cash:
		return false
	shop_cash -= total
	split_delivery(confirmed, Time.get_unix_time_from_system() + 10.0)
	save_stock()
	update_stock_display()
	return true


func split_delivery(units: Dictionary, arrival: float) -> void:
	var loadout := {}
	for index in units:
		loadout[index] = units[index]
		if loadout.size() == CARGO_SLOTS:
			pending_orders.append({"units": loadout, "arrives": arrival})
			loadout = {}
	if not loadout.is_empty():
		pending_orders.append({"units": loadout, "arrives": arrival})


func deposit_order() -> void:
	var order: Dictionary = pending_orders.pop_front()
	for index: int in order.units:
		reserve_stock[index] += order.units[index]
	if shelf_view.visible:
		rebuild_product_strip()
	save_stock()
	update_stock_display()


func can_refill(row_index: int) -> bool:
	if not product_unlocked(selected_product) or reserve_stock[selected_product] <= 0:
		return false
	var quantity := shelf_rows[row_index].get_child_count()
	return (quantity == 0 or row_products[row_index] == selected_product) and quantity < products[selected_product].capacity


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


func wait_for_shelf_visit(shopper: Node3D) -> void:
	shelf_visitors.append(shopper)
	while shelf_visitors.front() != shopper:
		await shelf_visit_advanced


func leave_shelf_visit(shopper: Node3D) -> void:
	assert(shelf_visitors.front() == shopper)
	shelf_visitors.pop_front()
	shelf_visit_advanced.emit()


func reserve_purchases(profile: Dictionary, shopper: Node3D) -> Dictionary:
	var items: Array[Dictionary] = []
	var units: Dictionary[int, Array] = {}
	var on_shelf: Array[int] = []
	on_shelf.resize(products.size())
	on_shelf.fill(0)
	var blocked_stock := false
	for row_index in range(shelf_rows.size()):
		var product := row_products[row_index]
		if product == -1:
			continue
		var frame := rack_frames[row_index >> 1]
		for unit: MeshInstance3D in shelf_rows[row_index].get_children():
			var local := frame.affine_inverse() * unit.global_position
			var approach := frame * Vector3(-0.79, shopper.global_position.y - frame.origin.y, local.z)
			if shelf_front_is_walkable(approach):
				if not units.has(product):
					units[product] = []
				units[product].append({"mesh": unit, "row": row_index, "approach": approach, "frame": frame})
				on_shelf[product] += 1
			else:
				blocked_stock = true
	var available := stocked_products(on_shelf)
	if available.is_empty():
		return {"items": items, "complaint": "", "blocked_stock": blocked_stock}
	var total_stock := 0
	for index: int in available:
		total_stock += on_shelf[index]
	var quantity := randi_range(1, mini(BASKET_CAPACITY, total_stock))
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
		var choice := nearest_shelf_item(units[selected], shopper.global_position)
		units[selected].erase(choice)
		var unit: MeshInstance3D = choice.mesh
		reserved_units[unit] = Vector2i(choice.row, selected)
		unit.reparent(shopper)
		unit.layers = 1 << (SHOPPER_RENDER_LAYER - 1)
		choice.merge({"name": products[selected].name, "price_cents": price})
		items.append(choice)
	update_stock_display()
	return {"items": items, "complaint": products[complaint].name if complaint != -1 else "", "blocked_stock": blocked_stock}


func nearest_shelf_item(units: Array, from: Vector3) -> Dictionary:
	var nearest: Dictionary
	var distance := INF
	for item: Dictionary in units:
		var approach: Vector3 = item.approach
		var candidate := approach.distance_squared_to(from)
		if candidate < distance:
			nearest = item
			distance = candidate
	return nearest


func shelf_pickup_is_valid(item: Dictionary, shopper_position: Vector3) -> bool:
	return rack_frames[item.row >> 1].is_equal_approx(item.frame) \
		and shelf_front_is_walkable(item.approach) \
		and shopper_position.distance_squared_to(item.approach) < 0.08 * 0.08


func return_shelf_item(unit: MeshInstance3D) -> void:
	var reservation := reserved_units[unit]
	reserved_units.erase(unit)
	var row := reservation.x
	var product := reservation.y
	var count := shelf_rows[row].get_child_count()
	if (count == 0 or row_products[row] == product) and count < products[product].capacity:
		row_products[row] = product
		add_shelf_unit(row, product, count)
	else:
		reserve_stock[product] += 1
	unit.queue_free()
	update_stock_display()


func shelf_counts() -> Array[int]:
	var totals: Array[int] = []
	totals.resize(products.size())
	totals.fill(0)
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
	for product_index: int in displayed_crates:
		displayed_crates[product_index].set_quantity(reserve_stock[product_index])
	for product_index: int in strip_counts:
		strip_counts[product_index].text = str(reserve_stock[product_index])
	for index in range(row_tags.size()):
		var tag := row_tags[index]
		var product_index := row_products[index]
		tag.visible = product_index != -1 and index >= open_rack * 2 and index < open_rack * 2 + 2
		if product_index != -1:
			tag.get_node("Price").text = checkout.money(prices[product_index])
			tag.get_node("Quantity").text = "%d/%d" % [
				shelf_rows[index].get_child_count(), products[product_index].capacity,
			]
	shelf_hint.text = "Choose a product" if selected_product == -1 else "Tap or hold a shelf row"


