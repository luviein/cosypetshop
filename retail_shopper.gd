extends Node3D

signal finished

const MIN_BROWSE_TIME = 2.0
const MAX_BROWSE_TIME = 4.0

@onready var store := get_parent()
@onready var checkout := $"../../CheckoutPayment"
@onready var checkout_line := $"../../CheckoutLine"
@onready var basket: Node3D = $Basket
@onready var dialogue: Label3D = $Dialogue


func visit(profile: Dictionary, browse_spot: Marker3D) -> void:
	var model: Node3D = profile.model.instantiate()
	add_child(model)
	store.exclude_from_shelf_camera(self)
	await ShopWalk.enter_shop(self, store.entrance.global_position)
	await ShopWalk.follow_route(self, model, [store.aisle.global_position, browse_spot.global_position], 0.0).finished
	model.rotation.y = PI * 0.5
	await get_tree().create_timer(randf_range(MIN_BROWSE_TIME, MAX_BROWSE_TIME), false).timeout

	var basket_result: Dictionary = store.reserve_purchases(profile, self)
	var items: Array[Dictionary] = basket_result.items
	if basket_result.complaint != "":
		comment_on_price(checkout.public_shopper_name(profile.name), basket_result.complaint)

	for index in range(items.size()):
		var slot := Vector3(0, 0.07, (index - (items.size() - 1) * 0.5) * 0.105)
		await place_in_basket(model, items[index].mesh, slot)

	if items.is_empty():
		await get_tree().create_timer(0.65, false).timeout
	else:
		await checkout_line.approach_counter(self, model)
		checkout.queue_retail_payment(items, profile.name, model)
		var label: String = checkout.public_shopper_name(profile.name)
		store.checkout_hint.text = "Tap the counter to serve %s." % label if label != "Customer" else "Tap the counter to serve the customer."
		store.checkout_hint.show()
		await checkout.payment_completed
		store.checkout_hint.hide()

	await ShopWalk.follow_route(self, model, [store.aisle.global_position, store.entrance.global_position], 0.0).finished
	hide()
	if not items.is_empty():
		checkout_line.release_counter(self)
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
