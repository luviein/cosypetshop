extends Node3D

const RETRIEVER = preload("res://assets/retail/delivery_retriever.glb")
const PETTING = preload("res://delivery_petting.gd")
const DOG_SCALE := 0.34
const TREAT_BOX := Color("#e9ad92")
const BONE_BOX := Color("#a4cab9")

@onready var shelf := $"../RetailShelf"

var delivering := false


func _process(_delta: float) -> void:
	if delivering or shelf.pending_orders.is_empty():
		return
	var order: Dictionary = shelf.pending_orders[0]
	if Time.get_unix_time_from_system() >= float(order.arrives):
		deliver(order.units)


func deliver(units: Dictionary) -> void:
	delivering = true
	var town := get_node_or_null("../TownExterior")
	if town != null:
		town.show_stock_delivery()
	var walker := Node3D.new()
	walker.name = "Stock delivery retriever"
	walker.add_to_group("shop_walkers")
	walker.hide()
	add_child(walker)
	var dog: Node3D = RETRIEVER.instantiate()
	walker.add_child(dog)
	dog.scale = Vector3.ONE * DOG_SCALE
	dog.rotation.y = PI
	enable_fur_colors(dog)
	dog.add_child(PETTING.new())
	var boxes: Array[Node3D] = []
	for index: int in units:
		boxes.append(add_cargo(dog, index, units[index], boxes.size()))
	var entry: Vector3 = shelf.entrance.global_position
	var bend := Vector3(0, entry.y, -1.48)
	var dock := Vector3(-3.88, entry.y, -1.48)
	await ShopWalk.enter_shop(walker, entry)
	var inbound := ShopWalk.follow_route(walker, dog, [bend, dock], 7.4)
	inbound.use_stockroom = true
	await inbound.finished
	var unloading := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for box in boxes:
		var product: int = box.get_meta("product")
		box.reparent(self)
		var target: Vector3 = shelf.delivery_target(product) + Vector3.UP * 0.12
		unloading.tween_property(box, "global_position", target, 0.64)
		unloading.tween_property(box, "scale", box.scale * 0.65, 0.64)
	await unloading.finished
	for box in boxes:
		box.queue_free()
	shelf.deposit_order()
	var outbound := ShopWalk.follow_route(walker, dog, [bend, entry], 7.4)
	outbound.use_stockroom = true
	await outbound.finished
	walker.queue_free()
	delivering = false


func enable_fur_colors(dog: Node3D) -> void:
	for part: MeshInstance3D in dog.find_children("*", "MeshInstance3D", true, false):
		for index in range(part.mesh.get_surface_count()):
			var material := part.mesh.surface_get_material(index) as StandardMaterial3D
			if material != null and material.resource_name.ends_with("Game Material"):
				material.vertex_color_use_as_albedo = true


func add_cargo(dog: Node3D, index: int, units: int, slot: int) -> Node3D:
	var cargo := Node3D.new()
	var product_name: String = shelf.products[index].name
	cargo.name = "%s shipment" % product_name
	cargo.set_meta("product", index)
	dog.add_child(cargo)
	cargo.position = Vector3(-0.31 if slot % 2 == 0 else 0.31, 0.70, -1.68 if slot < 2 else -2.20)
	var color := TREAT_BOX if index % 2 == 0 else BONE_BOX
	package_part(cargo, Vector3(0.54, 0.42, 0.48), Vector3.ZERO, color)
	package_part(cargo, Vector3(0.12, 0.015, 0.49), Vector3(0, 0.217, 0), Color("#fff0d3"))
	package_part(cargo, Vector3(0.55, 0.015, 0.49), Vector3(0, 0.175, 0), color.darkened(0.1))
	var sticker := Sprite3D.new()
	sticker.texture = shelf.product_thumbnail(index)
	sticker.pixel_size = 0.0022
	sticker.rotation.x = -PI * 0.5
	sticker.position = Vector3(0, 0.234, 0.12)
	cargo.add_child(sticker)
	var label := Label3D.new()
	label.text = "%s\n×%d" % [product_name, units]
	label.position.y = 0.36
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("#fff3dd")
	label.outline_modulate = Color("#684f66")
	label.font_size = 46
	label.outline_size = 11
	label.pixel_size = 0.0028
	cargo.add_child(label)
	return cargo


func package_part(cargo: Node3D, dimensions: Vector3, at: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	part.material_override = material
	cargo.add_child(part)
