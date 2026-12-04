extends Node3D

signal finished

const MIN_BROWSE_TIME = 2.0
const MAX_BROWSE_TIME = 4.0
const BROWSE_WALK_TIMEOUT := 7.0
const PICKUP_WALK_TIMEOUT := 9.0
const CHECKOUT_WALK_TIMEOUT := 14.0
const EXIT_WALK_TIMEOUT := 14.0

@onready var store := get_parent()
@onready var checkout := $"../../CheckoutPayment"
@onready var checkout_line := $"../../CheckoutLine"
@onready var basket: Node3D = $Basket
@onready var dialogue: Label3D = $Dialogue
@onready var reach_bubble: Sprite3D = $ReachBubble


func visit(profile: Dictionary, browse_spot: Marker3D) -> void:
	var model: Node3D = profile.model.instantiate()
	add_child(model)
	var pet_scene: PackedScene = profile.get("shopping_pet")
	if pet_scene != null and randf() < 0.55:
		var pet := pet_scene.instantiate() as Node3D
		pet.name = "ShoppingPet"
		model.add_child(pet)
		pet.position = Vector3(0.30, 0.19, -0.40)
		pet.scale = Vector3.ONE * 0.60
		set_meta("shopping_pet", pet)
		ShopWalk.play_motion(pet, "Idle")
	store.exclude_from_shelf_camera(self)
	hide()
	await store.wait_for_shelf_visit(self)
	await ShopWalk.enter_shop(self, store.entrance.global_position, model)
	if browse_spot.get_meta("accessible", false):
		var browse_walk := ShopWalk.follow_route(self, model, [store.aisle.global_position, browse_spot.global_position], 0.0)
		browse_walk.require_exact_destination = true
		browse_walk.timeout = BROWSE_WALK_TIMEOUT
		await browse_walk.finished
		if browse_spot.global_position.distance_squared_to(global_position) < 0.08 * 0.08:
			model.rotation.y = float(browse_spot.get_meta("facing"))
			await get_tree().create_timer(randf_range(MIN_BROWSE_TIME, MAX_BROWSE_TIME), false).timeout

	var basket_result: Dictionary = store.reserve_purchases(profile, self)
	var reserved: Array[Dictionary] = basket_result.items
	var items: Array[Dictionary] = []
	var blocked_stock: bool = basket_result.blocked_stock
	if basket_result.complaint != "" and not blocked_stock:
		comment_on_price(checkout.public_shopper_name(profile.name), basket_result.complaint)

	for item in reserved:
		var approach: Vector3 = item.approach
		if global_position.distance_squared_to(approach) >= 0.08 * 0.08:
			var pickup_walk := ShopWalk.follow_route(self, model, [approach], 0.0)
			pickup_walk.require_exact_destination = true
			pickup_walk.timeout = PICKUP_WALK_TIMEOUT
			await pickup_walk.finished
		if not store.shelf_pickup_is_valid(item, global_position):
			store.return_shelf_item(item.mesh)
			blocked_stock = true
			continue
		var direction: Vector3 = item.mesh.global_position - model.global_position
		model.rotation.y = atan2(direction.x, direction.z)
		var slot := Vector3(0, 0.07, (items.size() - (reserved.size() - 1) * 0.5) * 0.105)
		await place_in_basket(model, item.mesh, slot)
		items.append(item)

	if blocked_stock:
		dialogue.hide()
		reach_bubble.show()
		await get_tree().create_timer(2.0, false).timeout
		reach_bubble.hide()

	# Clear the shelf aisle before the next shopper enters it.
	var exit_aisle := ShopWalk.follow_route(self, model, [store.aisle.global_position], 0.0)
	exit_aisle.timeout = EXIT_WALK_TIMEOUT
	await exit_aisle.finished
	if not exit_aisle.arrived:
		for item in items:
			store.return_shelf_item(item.mesh)
		hide()
		store.leave_shelf_visit(self)
		finished.emit()
		return
	store.leave_shelf_visit(self)

	var reached_checkout := false
	if items.is_empty() and not blocked_stock:
		await get_tree().create_timer(0.65, false).timeout
	elif not items.is_empty():
		reached_checkout = await checkout_line.approach_counter(self, model, CHECKOUT_WALK_TIMEOUT)
		if reached_checkout:
			checkout.queue_retail_payment(items, profile.name, model, profile)
			var label: String = checkout.public_shopper_name(profile.name)
			store.checkout_hint.text = "Tap the counter to serve %s." % label if label != "Customer" else "Tap the counter to serve the customer."
			store.checkout_hint.show()
			await checkout.payment_completed
			store.checkout_hint.hide()
		else:
			for item in items:
				store.return_shelf_item(item.mesh)

	if not global_position.is_equal_approx(store.entrance.global_position):
		var exit_walk := ShopWalk.follow_route(self, model, [store.aisle.global_position, store.entrance.global_position], 0.0)
		exit_walk.timeout = EXIT_WALK_TIMEOUT
		await exit_walk.finished
	if reached_checkout:
		checkout_line.release_counter(self)
	if global_position.distance_squared_to(store.entrance.global_position) < 0.08 * 0.08:
		await ShopWalk.leave_sidewalk(self, model, store.entrance.global_position)
	hide()
	finished.emit()


func place_in_basket(model: Node3D, product: MeshInstance3D, slot: Vector3) -> void:
	var rig: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var animation: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var arm := rig.find_bone("Arm.R")
	var parent := rig.get_bone_parent(arm)
	animation.seek(0.0, true)
	animation.pause()
	rig.force_update_all_bone_transforms()

	var resting := rig.get_bone_pose_rotation(arm)
	var rest_position := model.position
	var shelf_center := product.to_global(product.get_aabb().get_center())
	var toward_shelf := shelf_center - model.global_position
	var lean := Vector3(toward_shelf.x, 0.0, toward_shelf.z).normalized() * 0.20
	var reach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	reach.tween_method(func(weight: float):
		model.position = rest_position + lean * weight
		var reaching_pose := ShopWalk.arm_rotation_toward(rig, arm, parent, shelf_center)
		rig.set_bone_pose_rotation(arm, resting.slerp(reaching_pose, weight))
	, 0.0, 1.0, 0.38)
	await reach.finished

	var shelf_position := product.global_position
	var collect := create_tween().set_trans(Tween.TRANS_SINE)
	collect.tween_method(func(weight: float):
		move_held_product(product, shelf_position, ShopWalk.hand_position(rig, arm), weight)
	, 0.0, 1.0, 0.16)
	await collect.finished

	var raised := rig.get_bone_pose_rotation(arm)
	var basket_center := basket.to_global(slot)
	var lower := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lower.tween_property(product, "scale", Vector3.ONE * 0.55, 0.42)
	lower.parallel().tween_method(func(weight: float):
		model.position = rest_position + lean * (1.0 - weight)
		var lowered := ShopWalk.arm_rotation_toward(rig, arm, parent, basket_center)
		rig.set_bone_pose_rotation(arm, raised.slerp(lowered, weight))
		move_held_product(product, product.global_position, ShopWalk.hand_position(rig, arm), 1.0)
	, 0.0, 1.0, 0.42)
	await lower.finished

	product.reparent(basket)
	var release := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	release.tween_property(product, "position", slot, 0.18)
	release.tween_property(product, "rotation", Vector3.ZERO, 0.18)
	release.tween_method(func(pose: Quaternion): rig.set_bone_pose_rotation(arm, pose),
		rig.get_bone_pose_rotation(arm), resting, 0.22)
	await release.finished
	ShopWalk.play_motion(model, "Idle")


func move_held_product(product: MeshInstance3D, from: Vector3, hand: Vector3, weight: float) -> void:
	var center_offset := product.global_basis * product.get_aabb().get_center()
	product.global_position = from.lerp(hand - center_offset, weight)


func comment_on_price(shopper_name: String, product_name: String) -> void:
	dialogue.text = "%s\n%s? Too pricey!" % [shopper_name, product_name]
	dialogue.show()
	await get_tree().create_timer(2.4, false).timeout
	dialogue.hide()
