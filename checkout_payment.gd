extends Control

signal payment_completed
signal tender_taken
signal takings_received(cents: int, items: Array[Dictionary])

const CASH_CHANCE = 0.60
const CASH_TENDER_STEP = 2000
const BILLS = [1000, 500, 200, 100]
const COINS = [50, 20, 10, 5, 1]
const MAX_HEARTS = 5
const BankProfiles := preload("res://assets/retail/bank_card_profiles.gd")

enum MembershipStep { NONE, OFFER, FORM, REVIEW, PRINTING, COLLECT, HANDOFF }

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
var card_approved := false
var card_amount_cents := 0
var transaction_card: Dictionary = {}
var dragging_card := false
var terminal_stage := Node3D.new()
var terminal_camera := Camera3D.new()
var terminal_total: Label3D
var terminal_hint: Label3D
var terminal_counter_transform: Transform3D
var card_counter_transform: Transform3D
var card_stage_rest := Vector3(-0.17, 0.025, -0.055)
var approval_return: SceneTreeTimer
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
var membership_details: Dictionary = {}
var dragging_membership_card := false
var printed_card_rest := Transform3D.IDENTITY
var exchanging := false
var tender_presented := false
var tender_held := false
var cash_sale := false

@onready var payment_layout: CenterContainer = $PaymentLayout
@onready var payment_panel: PanelContainer = $PaymentLayout/Panel
@onready var register := $"../CheckoutRegister"
@onready var desk := $"../DaycareDesk"
@onready var counter_fixture: Node3D = $"../ShopLayout/CheckoutCounter"
@onready var scanner_rest: Vector3 = hand_scanner.global_position
@onready var hand_scanner_mesh: MeshInstance3D = hand_scanner.find_children("*", "MeshInstance3D", true, false)[0]
@onready var cash: VBoxContainer = %Cash
@onready var feedback: Label = %Feedback
@onready var hearts: Label = %Hearts
@onready var membership_actions: HBoxContainer = %MembershipActions
@onready var back: Button = $BackToShop
@onready var reset_hearts_button: Button = $ResetCustomerHearts


func _ready() -> void:
	familiarity.load(familiarity_save_path)
	if OS.is_debug_build():
		apply_dev_command(OS.get_cmdline_user_args())
	back.pressed.connect(back_from_checkout)
	reset_hearts_button.pressed.connect(reset_current_customer)
	%OfferMembership.pressed.connect(offer_membership)
	%SkipMembership.pressed.connect(release_customer.bind("Sale complete."))
	%HandForm.pressed.connect(hand_over_form)
	register.stock_till(BILLS, COINS)
	%ClearChange.pressed.connect(clear_change)
	%GiveChange.pressed.connect(give_change)
	build_terminal_view()
	resized.connect(update_counter_layout)


func queue_payment(total_cents: int, description := "Daycare fee", model: Node3D = null, identity: Dictionary = {}) -> void:
	fee_cents = total_cents
	sale_label = description
	customer_model = model
	transaction_card = bank_card_for(identity)
	payment_waiting = true
	if visible:
		begin_payment()


func queue_retail_payment(items: Array[Dictionary], name_on_receipt: String, model: Node3D = null, identity: Dictionary = {}) -> void:
	products = items
	shopper_name = name_on_receipt
	var basket_total := 0
	for item in products:
		basket_total += item.price_cents
	queue_payment(basket_total, public_shopper_name(shopper_name), model, identity)


func bank_card_for(identity: Dictionary) -> Dictionary:
	var holder: String = identity.get("name", shopper_name if not shopper_name.is_empty() else "Shop Customer")
	var owner: String = identity.get("id", holder.to_snake_case())
	var section := "bank_card/" + owner
	var saved: Dictionary = familiarity.get_value(section, "profile", {})
	if saved.is_empty():
		saved = BankProfiles.create(owner, holder, identity.get("age_category", "adult"))
		familiarity.set_value(section, "profile", saved)
		save_familiarity()
	return saved


func all_products_scanned() -> bool:
	return scanned_products.size() == products.size()


func _input(event: InputEvent) -> void:
	if not visible or exchanging:
		return
	if terminal_camera.is_current():
		handle_terminal_input(event)
		return
	if dragging_membership_card:
		if event is InputEventMouseMotion:
			move_membership_card(event.position)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			move_membership_card(event.position)
			if membership_recipient_at(event.position):
				dragging_membership_card = false
				hand_over_membership_card()
			else:
				cancel_membership_drag()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var origin := closeup_camera.project_ray_origin(event.position)
		var direction := closeup_camera.project_ray_normal(event.position)
		if membership_step == MembershipStep.REVIEW and register.points_at(register.printer_fixture.button, origin, direction, 0.004):
			print_membership_card()
			get_viewport().set_input_as_handled()
			return
		if membership_step == MembershipStep.COLLECT and register.points_at(register.member_card_mesh, origin, direction, 0.018):
			start_membership_drag(event.position)
			get_viewport().set_input_as_handled()
			return
		if tender_held and register.points_at(tender_prop().get_child(0), origin, direction, 0.035):
			tender_held = false
			set_exchanging(true)
			tender_taken.emit()
			get_viewport().set_input_as_handled()
			return
		if payment_waiting and cash.visible and tender_presented:
			var cents: int = register.denomination_at(origin, direction)
			if cents > 0:
				add_change(cents)
				get_viewport().set_input_as_handled()
				return
		if payment_waiting and tender_presented and not cash_sale:
			if card_approved and (points_at_customer(origin, direction) or (not is_instance_valid(customer_model)
					and register.points_at(register.payment_card.get_child(0), origin, direction, 0.035))):
				return_payment_card()
				get_viewport().set_input_as_handled()
				return
			if not card_approved and (register.points_at(register.payment_card.get_child(0), origin, direction, 0.035)
					or register.points_at(register.card_terminal.scan_zone, origin, direction, 0.040)):
				open_terminal_view()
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
		lines.append("%d \u00d7 %s   %s" % [quantities[product_name], product_name, money(prices[product_name])])
	lines.append("Total   %s" % money(fee_cents if products.is_empty() else scanned_total_cents))
	if cash.visible and tender_presented:
		lines.append("Cash received   %s" % money(cash_tendered))
		lines.append("Change due   %s" % money(cash_tendered - fee_cents))
		lines.append("Change picked   %s" % money(change_selected))
	register.set_receipt(lines)


func stop_scanning() -> void:
	scanning = false
	hand_scanner.global_position = scanner_rest


func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().get_camera_3d().name == &"LayoutCamera":
		return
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
		register.membership_card.visible = membership_step in [MembershipStep.COLLECT, MembershipStep.HANDOFF]
		register.paper_form.visible = membership_step == MembershipStep.REVIEW
		return
	if payment_started:
		hand_scanner.visible = not products.is_empty()
		register.drawer.visible = cash.visible and tender_presented
		register.change_tray.visible = register.drawer.visible
		register.tender_cash.visible = (tender_held or tender_presented) and cash_sale
		register.payment_card.visible = (tender_held or tender_presented) and not cash_sale
		return
	payment_started = true
	tender_presented = false
	tender_held = false
	update_hearts()
	scanned_products.clear()
	scanned_total_cents = 0
	if not products.is_empty():
		stage_products()
	cash_sale = choose_cash_payment()
	cash.hide()
	reset_card_terminal()
	feedback.text = ""
	if cash_sale:
		@warning_ignore("integer_division")
		cash_tendered = (fee_cents / CASH_TENDER_STEP + 1) * CASH_TENDER_STEP
		clear_change()
	set_payment_locked(true)
	update_receipt()
	if not products.is_empty():
		feedback.text = "Drag the hand scanner over each item."
	else:
		present_tender()


func choose_cash_payment() -> bool:
	return not desk.card_only_mode and randf() < CASH_CHANCE


func present_tender() -> void:
	if tender_presented or tender_held or exchanging:
		return
	var prop := tender_prop()
	if not cash_sale:
		register.apply_payment_card(transaction_card)
	var spot := counter_fixture.to_global(Vector3(-0.35, 0.773, -0.02))
	if is_instance_valid(customer_model):
		set_exchanging(true)
		if cash_sale:
			await ShopWalk.exchange_prop(customer_model, prop, spot, false, tender_taken, hold_tender)
		else:
			await ShopWalk.exchange_prop(customer_model, prop, spot, false)
	else:
		prop.global_position = spot
		prop.show()
		if cash_sale:
			hold_tender()
			await tender_taken
	set_exchanging(false)
	tender_presented = true
	cash.visible = cash_sale
	register.drawer.visible = cash_sale
	register.change_tray.visible = cash_sale
	update_receipt()
	feedback.text = "Tap the notes and coins for change." if cash.visible else "Tap the card or PawPay to open the terminal."
	set_payment_locked(false)
	if not cash_sale and visible:
		open_terminal_view()
	elif not visible:
		hide_register_props()


func tender_prop() -> Node3D:
	return register.tender_cash if cash_sale else register.payment_card


func hold_tender() -> void:
	tender_held = true
	set_exchanging(false)
	feedback.text = "Tap the cash in the customer's hand."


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
	if terminal_camera.is_current():
		update_terminal_camera()
		return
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


func build_terminal_view() -> void:
	terminal_stage.name = "PawPayCloseup"
	register.add_child(terminal_stage)
	terminal_total = register.lettering(terminal_stage, "", Vector3(0, 0.01, 0.258), 0.00040, Color("#594A3B"))
	terminal_total.rotation.x = -PI * 0.5
	terminal_hint = register.lettering(terminal_stage, "", Vector3(0, 0.01, 0.287), 0.00034, Color("#594A3B"))
	terminal_hint.rotation.x = -PI * 0.5
	terminal_camera.name = "PawPayCamera"
	terminal_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	terminal_camera.far = 3.0
	terminal_stage.add_child(terminal_camera)
	terminal_camera.position = Vector3(0, 0.86, 0.46)
	terminal_camera.rotation.x = -1.08


func open_terminal_view() -> void:
	if terminal_camera.is_current():
		return
	var terminal = register.card_terminal
	var bank_card: Node3D = register.payment_card
	terminal_counter_transform = terminal.transform
	card_counter_transform = bank_card.transform
	terminal_stage.position = terminal_counter_transform.origin
	terminal.reparent(terminal_stage, false)
	terminal.transform = Transform3D(terminal_counter_transform.basis, Vector3.ZERO)
	bank_card.reparent(terminal_stage, false)
	bank_card.transform = Transform3D.IDENTITY
	bank_card.scale = Vector3.ONE * 0.73
	bank_card.position = card_stage_rest
	if card_scanned:
		snap_payment_card()
	bank_card.show()
	terminal_total.text = "Customer total: " + money(fee_cents)
	update_terminal()
	payment_layout.hide()
	reset_hearts_button.hide()
	back.text = "Back to Counter"
	update_terminal_camera()
	terminal_camera.make_current()


func leave_terminal_view() -> void:
	if not terminal_camera.is_current():
		return
	cancel_card_drag()
	approval_return = null
	register.card_terminal.reparent(register, false)
	register.card_terminal.transform = terminal_counter_transform
	register.payment_card.reparent(register, false)
	register.payment_card.transform = card_counter_transform
	closeup_camera.make_current()
	payment_layout.show()
	back.text = "Back to Shop"
	update_hearts()
	feedback.text = "Click the customer to return their card." if card_approved else "Tap the card or PawPay to open the terminal."
	update_counter_layout()


func back_from_checkout() -> void:
	if terminal_camera.is_current():
		leave_terminal_view()
	else:
		close_counter_view()


func update_terminal_camera() -> void:
	var aspect := size.x / maxf(size.y, 1.0)
	terminal_camera.size = maxf(0.67, 0.60 / maxf(aspect, 0.10))


func handle_terminal_input(event: InputEvent) -> void:
	var terminal = register.card_terminal
	if event is InputEventKey and event.pressed and not event.echo and card_scanned and not card_approved:
		var key := terminal_key(event.keycode)
		if not key.is_empty():
			press_terminal_key(key)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and dragging_card:
		move_payment_card(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var origin := terminal_camera.project_ray_origin(event.position)
	var direction := terminal_camera.project_ray_normal(event.position)
	if not event.pressed and dragging_card:
		if terminal.hits(terminal.scan_zone, origin, direction, 0.019):
			dragging_card = false
			terminal.highlight_scan(false)
			snap_payment_card()
			terminal.detection_sound.play()
			card_scanned = true
			update_terminal()
		else:
			cancel_card_drag()
		get_viewport().set_input_as_handled()
	elif event.pressed:
		var bank_card: MeshInstance3D = register.payment_card.get_child(0)
		if terminal.hits(bank_card, origin, direction, 0.015):
			if card_approved:
				leave_terminal_view()
			elif not card_scanned:
				dragging_card = true
				register.payment_card.scale = Vector3.ONE * 0.90
				register.payment_card.rotation.x = 0.21
				move_payment_card(event.position)
			else:
				return
			get_viewport().set_input_as_handled()
		elif card_scanned and not card_approved:
			var key: String = terminal.key_at(origin, direction)
			if not key.is_empty():
				press_terminal_key(key)
				get_viewport().set_input_as_handled()


func move_payment_card(pointer: Vector2) -> void:
	var terminal = register.card_terminal
	var origin := terminal_camera.project_ray_origin(pointer)
	var direction := terminal_camera.project_ray_normal(pointer)
	var plane := Plane(Vector3.UP, terminal_stage.global_position.y + 0.065)
	var hit = plane.intersects_ray(origin, direction)
	if hit != null:
		register.payment_card.global_position = hit
	terminal.highlight_scan(terminal.hits(terminal.scan_zone, origin, direction, 0.035))


func snap_payment_card() -> void:
	var terminal = register.card_terminal
	var bank_card: Node3D = register.payment_card
	bank_card.global_position = terminal.snap_point.global_position
	bank_card.rotation.x = terminal.rotation.x
	bank_card.scale = Vector3.ONE * 0.73


func cancel_card_drag() -> void:
	if not dragging_card:
		return
	dragging_card = false
	register.card_terminal.highlight_scan(false)
	register.payment_card.rotation.x = 0.0
	register.payment_card.scale = Vector3.ONE * 0.73
	register.payment_card.position = card_stage_rest


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_card_drag()
		cancel_membership_drag()


func terminal_key(code: Key) -> String:
	if code >= KEY_0 and code <= KEY_9:
		return str(code - KEY_0)
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return str(code - KEY_KP_0)
	match code:
		KEY_BACKSPACE: return "Backspace"
		KEY_DELETE: return "Clear"
		KEY_ESCAPE: return "Cancel"
		KEY_ENTER, KEY_KP_ENTER: return "Confirm"
		KEY_PERIOD, KEY_KP_PERIOD: return "00"
	return ""


func press_terminal_key(key: String) -> void:
	if not payment_waiting or not tender_presented or not card_scanned or card_approved:
		return
	register.card_terminal.press_key(key)
	match key:
		"Confirm":
			if card_amount_cents != fee_cents:
				update_terminal(true)
				return
			card_approved = true
			takings_received.emit(fee_cents, products)
			register.set_receipt(PackedStringArray(["Paid   %s" % money(fee_cents)]))
			return_to_counter_after_approval()
		"Cancel", "Clear":
			card_amount_cents = 0
		"Backspace":
			@warning_ignore("integer_division")
			card_amount_cents /= 10
		_:
			var next := card_amount_cents * (100 if key == "00" else 10) + key.to_int()
			if next <= 99999999:
				card_amount_cents = next
	update_terminal()


func return_to_counter_after_approval() -> void:
	var timer := get_tree().create_timer(0.75)
	approval_return = timer
	await timer.timeout
	if approval_return == timer:
		leave_terminal_view()


func reset_card_terminal() -> void:
	approval_return = null
	card_scanned = false
	card_approved = false
	card_amount_cents = 0
	update_terminal()


func update_terminal(wrong_amount := false) -> void:
	var terminal = register.card_terminal
	var status := "TAP CUSTOMER CARD"
	var caption := "Amount payable"
	var hint := "Drag the card onto the contactless pad."
	var led := Color("#48574A")
	if card_approved:
		status = "PAYMENT APPROVED"
		caption = "Approved"
		hint = "Returning to the checkout counter..."
		led = Color("#91E080")
	elif wrong_amount:
		status = "INCORRECT AMOUNT"
		caption = "Check customer total"
		hint = "Correct the amount, then press the green tick."
		led = Color("#D48D7B")
	elif card_scanned:
		status = "ENTER AMOUNT"
		caption = "\u2022\u2022\u2022\u2022  " + str(transaction_card.get("last_four", ""))
		hint = "Enter cents on the keypad, then press the green tick."
		led = Color("#E0BC74")
	terminal.show_readout(status, money(card_amount_cents), caption)
	terminal.set_status(led)
	terminal_hint.text = hint


func return_payment_card() -> void:
	if not card_approved or not payment_waiting or exchanging:
		return
	if is_instance_valid(customer_model):
		set_exchanging(true)
		var reach_target := customer_model.global_position + counter_fixture.global_basis * Vector3(0.55, 0.65, 0)
		await ShopWalk.exchange_prop(customer_model, register.payment_card, reach_target, true)
		set_exchanging(false)
	finish_payment()


func finish_payment() -> void:
	payment_waiting = false
	payment_started = false
	if not card_approved:
		takings_received.emit(fee_cents, products)
	register.set_receipt(PackedStringArray(["Paid   %s" % money(fee_cents)]))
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
	reset_card_terminal()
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
	if terminal_camera.is_current():
		leave_terminal_view()
	cancel_membership_drag()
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
			public_shopper_name(shopper_name), "\u2665".repeat(count), "\u2661".repeat(MAX_HEARTS - count),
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
	feedback.text = "Customer: Could I get a PawClub card?"


func hand_over_form() -> void:
	if membership_step != MembershipStep.FORM or exchanging:
		return
	%HandForm.hide()
	feedback.text = "The customer is filling out the form."
	set_exchanging(true)
	var paper: Node3D = register.paper_form
	var counter_spot := counter_fixture.to_global(Vector3(-0.35, 0.774, -0.02))
	paper.global_position = counter_spot
	register.prepare_form()
	if is_instance_valid(customer_model):
		var reach := customer_model.global_position + counter_fixture.global_basis * Vector3(0.55, 0.65, 0)
		await ShopWalk.exchange_prop(customer_model, paper, reach, true)
	paper.global_position = counter_spot - counter_fixture.global_basis.x * 0.045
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
	register.printer_fixture.set_state("Ready to print")
	feedback.text = "Press the paw button on the PawClub printer."
	feedback.show()


func print_membership_card() -> void:
	if membership_step != MembershipStep.REVIEW or exchanging:
		return
	if shopper_name.is_empty() or transaction_card.is_empty():
		register.printer_fixture.set_state("Unable to print")
		feedback.text = "The registration is missing its customer details."
		return
	membership_step = MembershipStep.PRINTING
	set_exchanging(true)
	membership_details = get_membership_details()
	register.apply_membership_card(membership_details)
	register.paper_form.hide()
	await register.printer_fixture.print_card(register.membership_card)
	membership_step = MembershipStep.COLLECT
	set_exchanging(false)
	feedback.text = "Drag the card toward yourself to read it, then drop it on the customer."


func get_membership_details() -> Dictionary:
	var owner: String = transaction_card.owner_id
	var existing: Dictionary = familiarity.get_value("membership_cards", owner, {})
	if not existing.is_empty():
		return existing
	var number := int(familiarity.get_value("pawclub", "next_number", 10428))
	return {
		"owner_id": owner,
		"member_name": shopper_name,
		"member_id": "PC-%05d" % number,
		"registered_on": Time.get_date_string_from_system(),
	}


func start_membership_drag(pointer: Vector2) -> void:
	printed_card_rest = register.membership_card.transform
	dragging_membership_card = true
	membership_step = MembershipStep.HANDOFF
	move_membership_card(pointer)


func move_membership_card(pointer: Vector2) -> void:
	var view_size := get_viewport().get_visible_rect().size
	var camera_basis := closeup_camera.global_basis.orthonormalized()
	var forward := -camera_basis.z
	var closeness := 0.0
	var far_depth := 0.72
	var hand_position := pointer
	if is_instance_valid(customer_model):
		var target := customer_model.to_global(Vector3(0, 1.02, 0))
		hand_position = closeup_camera.unproject_position(customer_model.to_global(Vector3(0, 0.72, 0)))
		var target_pixels := closeup_camera.unproject_position(target)
		var distance_on_screen := pointer.distance_to(target_pixels) / maxf(view_size.y, 1.0)
		closeness = 1.0 - smoothstep(0.06, 0.27, distance_on_screen)
		far_depth = maxf(0.60, (target - closeup_camera.global_position).dot(forward) - 0.18)
	var close_pointer := pointer.clamp(view_size * Vector2(0.14, 0.13), view_size * Vector2(0.86, 0.87))
	var projected := close_pointer.lerp(pointer, closeness).lerp(hand_position, closeness * 0.72)
	var ray := closeup_camera.project_ray_normal(projected)
	var origin := closeup_camera.project_ray_origin(projected)
	var depth := lerpf(0.40, far_depth, closeness)
	var front_facing := Basis(camera_basis.x, camera_basis.z, -camera_basis.y)
	var handoff_basis: Basis = register.global_basis.orthonormalized()
	var card_basis := front_facing.slerp(handoff_basis, closeness * 0.68)
	register.membership_card.global_transform = Transform3D(card_basis, origin + ray * depth / maxf(ray.dot(forward), 0.01))
	feedback.text = "Release to hand over the card." if membership_recipient_at(pointer) else "Drag the card to the customer to hand it over."


func membership_recipient_at(pointer: Vector2) -> bool:
	if not is_instance_valid(customer_model):
		return false
	var head := closeup_camera.unproject_position(customer_model.to_global(Vector3(0, 1.45, 0)))
	var chest := closeup_camera.unproject_position(customer_model.to_global(Vector3(0, 0.78, 0)))
	if pointer.y < head.y or pointer.y > chest.y:
		return false
	return points_at_customer(closeup_camera.project_ray_origin(pointer), closeup_camera.project_ray_normal(pointer))


func cancel_membership_drag() -> void:
	if dragging_membership_card:
		restore_printed_card()


func restore_printed_card() -> void:
	dragging_membership_card = false
	membership_step = MembershipStep.COLLECT
	register.membership_card.transform = printed_card_rest
	feedback.text = "Drag the card toward yourself to read it, then drop it on the customer."


func points_at_customer(origin: Vector3, direction: Vector3) -> bool:
	if not is_instance_valid(customer_model):
		return false
	var bounds := AABB(Vector3(-0.29, 0.35, -0.29), Vector3(0.58, 1.1, 0.58))
	return bounds.intersects_ray(customer_model.to_local(origin), customer_model.global_basis.inverse() * direction) != null


func hand_over_membership_card() -> void:
	if membership_step != MembershipStep.HANDOFF or exchanging or not is_instance_valid(customer_model):
		return
	var owner: String = membership_details.owner_id
	var existing := familiarity.has_section_key("membership_cards", owner)
	var previous_number := int(familiarity.get_value("pawclub", "next_number", 10428))
	if not existing:
		familiarity.set_value("membership_cards", owner, membership_details)
		familiarity.set_value("pawclub", "next_number", previous_number + 1)
	familiarity.set_value(shopper_name, "member", true)
	if not save_familiarity():
		familiarity.set_value(shopper_name, "member", false)
		if not existing:
			familiarity.erase_section_key("membership_cards", owner)
			familiarity.set_value("pawclub", "next_number", previous_number)
		register.printer_fixture.set_state("Unable to print")
		restore_printed_card()
		feedback.text = "Could not save the membership. Drag the card to the customer to retry."
		return
	set_exchanging(true)
	var reach_target := customer_model.global_position + counter_fixture.global_basis * Vector3(0.55, 0.65, 0)
	await ShopWalk.exchange_prop(customer_model, register.membership_card, reach_target, true)
	set_exchanging(false)
	update_hearts()
	register.printer_fixture.completed()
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
	hide_register_props()
	membership_actions.hide()
	membership_details = {}
	%HandForm.hide()
	feedback.text = message
	update_counter_layout()
	shopper_name = ""
	customer_model = null
	transaction_card = {}
	update_hearts()
	payment_completed.emit()


func money(cents: int) -> String:
	@warning_ignore("integer_division")
	return "$%d.%02d" % [cents / 100, cents % 100]
