extends Control

signal payment_completed
signal tender_taken
signal takings_received(cents: int, items: Array[Dictionary])

const CASH_CHANCE = 0.60
const CASH_TENDER_STEP = 2000
const BILLS = [1000, 500, 200, 100]
const COINS = [50, 20, 10, 5, 1]
const MAX_HEARTS = 5

enum MembershipStep { NONE, OFFER, FORM, REVIEW, HANDOFF }

@export var counter: MeshInstance3D
@export var closeup_camera: Camera3D
@export var product_spots: Node3D
@export var hand_scanner: Node3D
@export var familiarity_save_path := "user://shopper_familiarity.cfg"

var fee_cents := 0
var sale_label := ""
var payment_waiting := false
var payment_started := false
var cash_tendered := 0
var change_selected := 0
var card_scanned := false
var products: Array[Dictionary] = []
var scanned_products: Array[MeshInstance3D] = []
var scanned_total_cents := 0
var product_basket: Node3D
var basket_transforms: Array[Transform3D] = []
var shop_camera: Camera3D
var scanning := false
var change_counts: Dictionary[int, int] = {}
var familiarity := ConfigFile.new()
var customer_model: Node3D
var shopper_name := ""
var membership_step := MembershipStep.NONE
var exchanging := false
var tender_presented := false
var tender_held := false
var cash_sale := false

@onready var payment_layout: CenterContainer = $PaymentLayout
@onready var payment_panel: PanelContainer = $PaymentLayout/Panel
@onready var register := $"../CheckoutRegister"
@onready var scanner_rest: Vector3 = hand_scanner.global_position
@onready var hand_scanner_mesh: MeshInstance3D = hand_scanner.find_children("*", "MeshInstance3D", true, false)[0]
@onready var cash: VBoxContainer = %Cash
@onready var card_payment: VBoxContainer = %CardPayment
@onready var card: Button = %Card
@onready var scanner: Label = %Scanner
@onready var amount: LineEdit = %Amount
@onready var charge: Button = %Charge
@onready var feedback: Label = %Feedback
@onready var hearts: Label = %Hearts
@onready var membership_actions: HBoxContainer = %MembershipActions
@onready var back: Button = $BackToShop
@onready var reset_hearts_button: Button = $ResetCustomerHearts
@onready var membership_form: VBoxContainer = %MembershipForm


func _ready() -> void:
	familiarity.load(familiarity_save_path)
	if OS.is_debug_build():
		apply_dev_command(OS.get_cmdline_user_args())
	back.pressed.connect(close_counter_view)
	reset_hearts_button.pressed.connect(reset_current_customer)
	%OfferMembership.pressed.connect(offer_membership)
	%SkipMembership.pressed.connect(release_customer.bind("Sale complete."))
	%HandForm.pressed.connect(hand_over_form)
	%PrintMembership.pressed.connect(print_membership_card)
	register.stock_till(BILLS, COINS)
	%ClearChange.pressed.connect(clear_change)
	%GiveChange.pressed.connect(give_change)
	card.set_drag_forwarding(drag_card, Callable(), Callable())
	scanner.set_drag_forwarding(Callable(), can_scan_card, scan_card)
	charge.pressed.connect(charge_card)
	amount.text_submitted.connect(func(_text: String): charge_card())
	resized.connect(update_counter_layout)


func queue_payment(total_cents: int, description := "Daycare fee", model: Node3D = null) -> void:
	fee_cents = total_cents
	sale_label = description
	customer_model = model
	payment_waiting = true
	if visible:
		begin_payment()


func queue_retail_payment(items: Array[Dictionary], name_on_receipt: String, model: Node3D = null) -> void:
	products = items
	shopper_name = name_on_receipt
	var basket_total := 0
	for item in products:
		basket_total += item.price_cents
	queue_payment(basket_total, public_shopper_name(shopper_name), model)


func all_products_scanned() -> bool:
	return scanned_products.size() == products.size()


func _input(event: InputEvent) -> void:
	if not visible or exchanging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var origin := closeup_camera.project_ray_origin(event.position)
		var direction := closeup_camera.project_ray_normal(event.position)
		if membership_step == MembershipStep.REVIEW and register.points_at(register.printer, origin, direction):
			print_membership_card()
			get_viewport().set_input_as_handled()
			return
		if tender_held and register.points_at(tender_prop().get_child(0), origin, direction, 0.035):
			tender_held = false
			set_exchanging(true)
			tender_taken.emit()
			get_viewport().set_input_as_handled()
			return
		if membership_step == MembershipStep.HANDOFF and points_at_customer(origin, direction):
			hand_over_membership_card()
			get_viewport().set_input_as_handled()
			return
		if payment_waiting and cash.visible and tender_presented:
			var cents: int = register.denomination_at(origin, direction)
			if cents > 0:
				add_change(cents)
				get_viewport().set_input_as_handled()
				return
		if payment_waiting and register.payment_card.visible and not card_scanned:
			if register.points_at(register.payment_card.get_child(0), origin, direction):
				force_drag(card, make_card_preview())
				get_viewport().set_input_as_handled()
				return
	if not payment_waiting or products.is_empty():
		return
	if scanning and event is InputEventMouseMotion:
		move_scanner(event.position)
		scan_product_at(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and scanning:
			scan_product_at(event.position)
			stop_scanning()
			if all_products_scanned():
				present_tender()
			get_viewport().set_input_as_handled()
		elif event.pressed and not all_products_scanned() and points_at_scanner(event.position):
			scanning = true
			move_scanner(event.position)
			get_viewport().set_input_as_handled()


func points_at_scanner(screen_position: Vector2) -> bool:
	var origin := hand_scanner_mesh.to_local(closeup_camera.project_ray_origin(screen_position))
	var direction := hand_scanner_mesh.global_basis.inverse() * closeup_camera.project_ray_normal(screen_position)
	return hand_scanner_mesh.get_aabb().grow(0.025).intersects_ray(origin, direction) != null


func move_scanner(screen_position: Vector2) -> void:
	var drag_plane := Plane(Vector3.UP, scanner_rest.y + 0.21)
	var hit = drag_plane.intersects_ray(
		closeup_camera.project_ray_origin(screen_position), closeup_camera.project_ray_normal(screen_position)
	)
	if hit != null:
		hand_scanner.global_position = hit


func scan_product_at(screen_position: Vector2) -> void:
	if all_products_scanned():
		return
	var ray_origin := closeup_camera.project_ray_origin(screen_position)
	var ray_direction := closeup_camera.project_ray_normal(screen_position)
	for item in products:
		var mesh: MeshInstance3D = item.mesh
		if mesh in scanned_products:
			continue
		var local_direction := mesh.global_basis.inverse() * ray_direction
		if mesh.get_aabb().intersects_ray(mesh.to_local(ray_origin), local_direction) != null:
			record_scan(item)
			return


func record_scan(item: Dictionary) -> void:
	scanned_products.append(item.mesh)
	scanned_total_cents += item.price_cents
	update_receipt()
	if not all_products_scanned():
		feedback.text = "%d of %d items scanned" % [scanned_products.size(), products.size()]
		return
	if scanning:
		feedback.text = "Release the scanner to take payment."
	else:
		present_tender()


func update_receipt() -> void:
	var quantities := {}
	var prices := {}
	for item in products:
		if item.mesh in scanned_products:
			quantities[item.name] = quantities.get(item.name, 0) + 1
			prices[item.name] = item.price_cents
	var lines := PackedStringArray([sale_label])
	for product_name in quantities:
		lines.append("%d × %s   %s" % [quantities[product_name], product_name, money(prices[product_name])])
	lines.append("Total   %s" % money(fee_cents if products.is_empty() else scanned_total_cents))
	if cash.visible and tender_presented:
		lines.append("Cash received   %s" % money(cash_tendered))
		lines.append("Change due   %s" % money(cash_tendered - fee_cents))
		lines.append("Change picked   %s" % money(change_selected))
	register.receipt.text = "\n".join(lines)


func stop_scanning() -> void:
	scanning = false
	hand_scanner.global_position = scanner_rest


func _unhandled_input(event: InputEvent) -> void:
	if (not payment_waiting and membership_step == MembershipStep.NONE) or visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var camera := get_viewport().get_camera_3d()
		var counter_plane := Plane(Vector3.UP, counter.to_global(Vector3(0, 0.5, 0)).y)
		var hit = counter_plane.intersects_ray(
			camera.project_ray_origin(event.position), camera.project_ray_normal(event.position)
		)
		if hit != null:
			var local_hit := counter.to_local(hit)
			if absf(local_hit.x) <= 0.5 and absf(local_hit.z) <= 0.5:
				begin_payment()
				get_viewport().set_input_as_handled()


func begin_payment() -> void:
	if not visible:
		open_counter_view()
		show()
	if membership_step != MembershipStep.NONE:
		register.membership_card.visible = membership_step == MembershipStep.HANDOFF
		register.paper_form.visible = membership_step == MembershipStep.REVIEW
		return
	if payment_started:
		hand_scanner.visible = not products.is_empty()
		register.drawer.visible = cash.visible and tender_presented
		register.change_tray.visible = register.drawer.visible
		register.tender_cash.visible = (tender_held or tender_presented) and cash_sale
		register.payment_card.visible = (tender_held or tender_presented) and not cash_sale and not card_scanned
		return
	payment_started = true
	tender_presented = false
	tender_held = false
	update_hearts()
	scanned_products.clear()
	scanned_total_cents = 0
	if not products.is_empty():
		stage_products()
	cash_sale = randf() < CASH_CHANCE
	cash.hide()
	card_payment.hide()
	feedback.text = ""
	if cash_sale:
		@warning_ignore("integer_division")
		cash_tendered = (fee_cents / CASH_TENDER_STEP + 1) * CASH_TENDER_STEP
		clear_change()
	else:
		card_scanned = false
		card.disabled = false
		amount.clear()
		amount.editable = false
		charge.disabled = true
	set_payment_locked(true)
	update_receipt()
	if not products.is_empty():
		feedback.text = "Drag the hand scanner over each item."
	else:
		present_tender()


func present_tender() -> void:
	if tender_presented or tender_held or exchanging:
		return
	var prop := tender_prop()
	var spot := Vector3(1.60, 0.873, 1.53)
	if is_instance_valid(customer_model):
		set_exchanging(true)
		await ShopWalk.exchange_prop(customer_model, prop, spot, false, tender_taken, hold_tender)
	else:
		prop.global_position = spot
		prop.show()
		hold_tender()
		await tender_taken
	set_exchanging(false)
	tender_presented = true
	cash.visible = cash_sale
	card_payment.visible = not cash_sale
	register.drawer.visible = cash_sale
	register.change_tray.visible = cash_sale
	update_receipt()
	feedback.text = "Tap the notes and coins for change." if cash.visible else "Drag the card to the reader."
	set_payment_locked(false)


func tender_prop() -> Node3D:
	return register.tender_cash if cash_sale else register.payment_card


func hold_tender() -> void:
	tender_held = true
	set_exchanging(false)
	feedback.text = "Tap the cash in the customer's hand." if cash_sale else "Tap the card in the customer's hand."


func open_counter_view() -> void:
	shop_camera = get_viewport().get_camera_3d()
	closeup_camera.make_current()
	get_tree().call_group("shop_hud", "hide")
	mouse_filter = Control.MOUSE_FILTER_STOP
	update_counter_layout()


func stage_products() -> void:
	basket_transforms.clear()
	product_basket = products[0].mesh.get_parent()
	for index in range(products.size()):
		var mesh: MeshInstance3D = products[index].mesh
		basket_transforms.append(mesh.transform)
		mesh.reparent(product_spots.get_child(index), false)
		mesh.transform = Transform3D.IDENTITY
		mesh.position.y = -mesh.get_aabb().position.y
	hand_scanner.show()


func update_counter_layout() -> void:
	if get_viewport().get_camera_3d() != closeup_camera:
		return
	var aspect := size.x / maxf(size.y, 1.0)
	closeup_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(27.0)) * maxf(1.4 / maxf(aspect, 0.1), 1.0)))
	payment_layout.anchor_right = 0.0
	payment_layout.offset_left = 16.0
	var signing_up := membership_step != MembershipStep.NONE
	payment_panel.custom_minimum_size.x = 228.0 if signing_up else 304.0
	payment_layout.anchor_top = 0.0 if signing_up else 1.0
	payment_layout.anchor_bottom = payment_layout.anchor_top
	payment_layout.offset_right = 244.0 if signing_up else 320.0
	payment_layout.offset_top = 76.0 if signing_up else -194.0
	payment_layout.offset_bottom = 236.0 if signing_up else -14.0


func set_payment_locked(locked: bool) -> void:
	for button: Button in %CashActions.get_children():
		button.disabled = locked
	card.disabled = locked
	scanner.text = "Scan the items first" if locked else "Drop card here"


func add_change(cents: int) -> void:
	change_counts[cents] = change_counts.get(cents, 0) + 1
	register.show_change(cents, change_counts[cents])
	change_selected += cents
	feedback.text = ""
	update_receipt()


func clear_change() -> void:
	change_selected = 0
	change_counts.clear()
	register.clear_tray()
	feedback.text = ""
	update_receipt()


func give_change() -> void:
	if not visible or not payment_waiting or not cash.visible or not tender_presented:
		return
	if change_selected != cash_tendered - fee_cents:
		feedback.text = "Give the exact change to finish payment."
		return
	finish_payment()


func drag_card(_position: Vector2) -> Variant:
	if card_scanned or not tender_presented or not payment_waiting:
		return null
	if not register.payment_card.visible:
		return null
	set_drag_preview(make_card_preview())
	return card


func make_card_preview() -> Control:
	var preview := Button.new()
	preview.text = "BANK   ▰"
	preview.modulate = Color("#c5dfef")
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return preview


func can_scan_card(_position: Vector2, data: Variant) -> bool:
	return data == card and not card_scanned and tender_presented and payment_waiting


func scan_card(_position: Vector2, _data: Variant) -> void:
	card_scanned = true
	register.payment_card.hide()
	card.disabled = true
	scanner.text = "Card scanned"
	amount.editable = true
	charge.disabled = false
	amount.grab_focus()


func charge_card() -> void:
	if not visible or not payment_waiting or not card_payment.visible or not card_scanned:
		return
	if parse_amount(amount.text.strip_edges()) != fee_cents:
		feedback.text = "Enter the exact amount shown."
		return
	finish_payment()


func finish_payment() -> void:
	payment_waiting = false
	payment_started = false
	takings_received.emit(fee_cents, products)
	register.receipt.text = "Paid   %s" % money(fee_cents)
	if not products.is_empty():
		for index in range(products.size()):
			var mesh: MeshInstance3D = products[index].mesh
			mesh.reparent(product_basket, false)
			mesh.transform = basket_transforms[index]
		products = []
		scanned_products.clear()
	stop_scanning()
	hand_scanner.hide()
	hide_register_props()
	register.clear_tray()
	cash.hide()
	card_payment.hide()
	if not shopper_name.is_empty():
		var current := mini(heart_count() + 1, MAX_HEARTS)
		familiarity.set_value(shopper_name, "hearts", current)
		save_familiarity()
		update_hearts()
		if not familiarity.get_value(shopper_name, "member", false):
			membership_step = MembershipStep.OFFER
			membership_actions.show()
			feedback.text = "Ask this customer to join the shop?"
			update_counter_layout()
			return
	release_customer("Sale complete.")


func close_counter_view() -> void:
	stop_scanning()
	hand_scanner.hide()
	hide_register_props()
	if is_instance_valid(shop_camera):
		shop_camera.make_current()
		shop_camera = null
		get_tree().call_group("shop_hud", "show")
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func hide_register_props() -> void:
	register.drawer.hide()
	register.change_tray.hide()
	register.payment_card.hide()
	register.tender_cash.hide()
	register.membership_card.hide()
	register.paper_form.hide()


func heart_count() -> int:
	return clampi(familiarity.get_value(shopper_name, "hearts", 0), 0, MAX_HEARTS)


func public_shopper_name(profile_name: String) -> String:
	if familiarity.get_value(profile_name, "member", false):
		return profile_name
	return "Customer"


func update_hearts() -> void:
	hearts.visible = not shopper_name.is_empty()
	reset_hearts_button.visible = OS.is_debug_build() and hearts.visible and payment_waiting
	if hearts.visible:
		var count := heart_count()
		hearts.text = "%s   %s%s%s" % [
			public_shopper_name(shopper_name), "♥".repeat(count), "♡".repeat(MAX_HEARTS - count),
			"   Member" if familiarity.get_value(shopper_name, "member", false) else ""
		]


func offer_membership() -> void:
	if membership_step != MembershipStep.OFFER:
		return
	membership_actions.hide()
	var chance := 0.40 + 0.10 * (heart_count() - 1)
	if randf() >= chance:
		release_customer("Customer: Maybe next time!")
		return
	membership_step = MembershipStep.FORM
	%HandForm.show()
	feedback.text = "Customer: I'd love to!"


func hand_over_form() -> void:
	if membership_step != MembershipStep.FORM or exchanging:
		return
	%HandForm.hide()
	feedback.text = "The customer is filling out the form."
	set_exchanging(true)
	var paper: Node3D = register.paper_form
	var counter_spot := Vector3(1.60, 0.874, 1.53)
	paper.global_position = counter_spot
	register.prepare_form()
	if is_instance_valid(customer_model):
		var reach := customer_model.global_position + Vector3(0.55, 0.65, 0)
		await ShopWalk.exchange_prop(customer_model, paper, reach, true)
	paper.global_position = counter_spot + Vector3(-0.045, 0, 0)
	paper.show()
	await register.fill_form()
	if is_instance_valid(customer_model):
		await ShopWalk.exchange_prop(customer_model, paper, counter_spot, false)
	membership_step = MembershipStep.REVIEW
	set_exchanging(false)
	var email := "%s@example.com" % shopper_name.to_lower().replace(" ", ".")
	var details := {}
	for profile: Dictionary in preload("res://shopper_profiles.gd").PILOT:
		if profile.name == shopper_name:
			details = profile.application
			break
	register.show_filled_form(shopper_name, email, details)
	membership_form.show()
	feedback.hide()


func print_membership_card() -> void:
	if membership_step != MembershipStep.REVIEW or exchanging:
		return
	membership_step = MembershipStep.HANDOFF
	membership_form.hide()
	feedback.show()
	register.paper_form.hide()
	var asset: Node3D = register.membership_card
	asset.position = register.printer.position + Vector3(0, 0.03, 0.078)
	asset.show()
	var printing := create_tween().set_trans(Tween.TRANS_SINE)
	printing.tween_property(asset, "position:z", asset.position.z + 0.17, 0.3)
	set_exchanging(true)
	await printing.finished
	set_exchanging(false)
	feedback.text = "Tap the customer to hand over the card."


func points_at_customer(origin: Vector3, direction: Vector3) -> bool:
	if not is_instance_valid(customer_model):
		return false
	var bounds := AABB(Vector3(-0.29, 0.35, -0.29), Vector3(0.58, 1.1, 0.58))
	return bounds.intersects_ray(customer_model.to_local(origin), customer_model.global_basis.inverse() * direction) != null


func hand_over_membership_card() -> void:
	set_exchanging(true)
	var reach_target := customer_model.global_position + Vector3(0.55, 0.65, 0)
	await ShopWalk.exchange_prop(customer_model, register.membership_card, reach_target, true)
	set_exchanging(false)
	familiarity.set_value(shopper_name, "member", true)
	save_familiarity()
	update_hearts()
	release_customer("%s: Thank you!" % shopper_name)


func set_exchanging(active: bool) -> void:
	exchanging = active
	back.disabled = active
	reset_hearts_button.disabled = active


func save_familiarity() -> bool:
	var result := familiarity.save(familiarity_save_path)
	if result != OK:
		push_warning("Could not save shopper familiarity: %s" % error_string(result))
	return result == OK


func apply_dev_command(args: PackedStringArray) -> void:
	var index := args.find("--reset-customer-hearts")
	if index == -1:
		return
	if index + 1 == args.size():
		push_warning("Pass a customer name after --reset-customer-hearts.")
		return
	var requested := args[index + 1].strip_edges()
	for profile: Dictionary in preload("res://shopper_profiles.gd").PILOT:
		var profile_name: String = profile.name
		if profile_name.nocasecmp_to(requested) == 0:
			if reset_familiarity(profile_name):
				print("Reset %s to 0 hearts and cleared membership." % profile_name)
			return
	push_warning("Unknown customer: %s" % requested)


func reset_familiarity(profile_name: String) -> bool:
	familiarity.set_value(profile_name, "hearts", 0)
	familiarity.set_value(profile_name, "member", false)
	return save_familiarity()


func reset_current_customer() -> void:
	if not OS.is_debug_build() or not payment_waiting or shopper_name.is_empty() or exchanging:
		return
	reset_familiarity(shopper_name)
	sale_label = public_shopper_name(shopper_name)
	update_hearts()
	update_receipt()


func release_customer(message: String) -> void:
	membership_step = MembershipStep.NONE
	membership_actions.hide()
	membership_form.hide()
	%HandForm.hide()
	feedback.text = message
	update_counter_layout()
	shopper_name = ""
	customer_model = null
	payment_completed.emit()


func parse_amount(input: String) -> int:
	var parts := input.split(".")
	if parts.size() > 2 or not parts[0].is_valid_int() or parts[0].begins_with("-"):
		return -1
	if parts.size() == 1:
		return parts[0].to_int() * 100
	var fraction := parts[1]
	if fraction.length() > 2 or not fraction.is_valid_int() or fraction.begins_with("+") or fraction.begins_with("-"):
		return -1
	return parts[0].to_int() * 100 + fraction.rpad(2, "0").to_int()


func money(cents: int) -> String:
	@warning_ignore("integer_division")
	return "$%d.%02d" % [cents / 100, cents % 100]
