extends Node3D

const LILAC = Color("#c8b0d8")
const PLUM = Color("#5b4967")
const CREAM = Color("#fff3dc")
const MINT = Color("#d9efe1")
const INK = Color("#284942")
const NOTE_COLORS = [Color("#a6cbb2"), Color("#e9b6b3"), Color("#adcbe6"), Color("#d3bde7")]
const COIN_COLORS = [Color("#f0cf86"), Color("#d9e4e9"), Color("#e3bb82"), Color("#e0dbea"), Color("#e0a38a")]

var drawer := Node3D.new()
var receipt: Label3D
var cash_slots: Dictionary[int, MeshInstance3D] = {}
var change_tray := Node3D.new()
var change_stacks: Dictionary[int, Node3D] = {}
var printer: MeshInstance3D
var payment_card: Node3D
var tender_cash: Node3D
var membership_card: Node3D
var paper_form := Node3D.new()
var form_marks := Node3D.new()
var form_rules := Node3D.new()
var form_pen: MeshInstance3D
var form_details: Control
var form_viewport: SubViewport
var form_surface: MeshInstance3D


func _ready() -> void:
	block(self, "Register base", Vector3(0.68, 0.085, 0.30), Vector3(0, 0.043, 0), LILAC)
	block(self, "Cash drawer face", Vector3(0.62, 0.058, 0.018), Vector3(0, 0.045, 0.159), CREAM)
	block(self, "Drawer pull", Vector3(0.14, 0.018, 0.027), Vector3(0, 0.047, 0.179), PLUM)
	block(self, "Monitor stand", Vector3(0.145, 0.17, 0.12), Vector3(0, 0.17, -0.07), LILAC)
	block(self, "Monitor housing", Vector3(0.73, 0.59, 0.105), Vector3(0, 0.475, 0), LILAC)
	block(self, "Screen bezel", Vector3(0.681, 0.528, 0.021), Vector3(0, 0.49, 0.058), PLUM)
	block(self, "Screen", Vector3(0.645, 0.491, 0.008), Vector3(0, 0.49, 0.071), MINT, true)
	var header := lettering(self, "PET SHOP", Vector3(-0.287, 0.697, 0.077), 0.00125, INK)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block(self, "Receipt divider", Vector3(0.575, 0.003, 0.002), Vector3(0, 0.671, 0.077), INK, true)
	receipt = lettering(self, "Ready", Vector3(-0.287, 0.656, 0.078), 0.00121, INK)
	receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	receipt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	receipt.line_spacing = 0.0
	for column in range(7):
		block(self, "Register key", Vector3(0.031, 0.012, 0.037),
			Vector3((column - 3) * 0.044, 0.093, 0.10), MINT if column < 5 else CREAM)
	drawer.name = "Till"
	drawer.position = Vector3(0, 0, 0.35)
	add_child(drawer)
	block(drawer, "Till base", Vector3(0.73, 0.038, 0.39), Vector3(0, 0.025, 0), LILAC)
	block(drawer, "Till insert", Vector3(0.69, 0.014, 0.35), Vector3(0, 0.047, 0), PLUM)
	for side in [-1.0, 1.0]:
		block(drawer, "Till side", Vector3(0.023, 0.065, 0.39), Vector3(side * 0.354, 0.051, 0), LILAC)
		block(drawer, "Till rim", Vector3(0.73, 0.065, 0.022), Vector3(0, 0.051, side * 0.187), LILAC)
	block(drawer, "Open drawer pull", Vector3(0.145, 0.024, 0.025), Vector3(0, 0.052, 0.205), CREAM)
	drawer.hide()
	build_accessories()


func build_accessories() -> void:
	change_tray.name = "ChangeTray"
	change_tray.position = Vector3(-0.805, 0, 0.46)
	add_child(change_tray)
	block(change_tray, "Tray base", Vector3(0.42, 0.035, 0.33), Vector3(0, 0.026, 0), CREAM)
	block(change_tray, "Mint felt", Vector3(0.382, 0.008, 0.288), Vector3(0, 0.047, 0), MINT)
	for side in [-1.0, 1.0]:
		block(change_tray, "Tray rim", Vector3(0.42, 0.035, 0.018), Vector3(0, 0.051, side * 0.156), LILAC)
		block(change_tray, "Tray rim", Vector3(0.018, 0.035, 0.294), Vector3(side * 0.201, 0.051, 0), LILAC)
	var tray_label := lettering(change_tray, "CHANGE", Vector3(0, 0.056, 0.128), 0.00065, INK)
	tray_label.rotation.x = -PI * 0.5
	change_tray.hide()
	printer = block(self, "Membership card printer", Vector3(0.23, 0.115, 0.20), Vector3(-1.57, 0.062, 0.06), LILAC)
	block(self, "Printer top", Vector3(0.20, 0.013, 0.171), Vector3(-1.57, 0.124, 0.06), CREAM)
	block(self, "Printer slot", Vector3(0.14, 0.014, 0.008), Vector3(-1.57, 0.083, 0.164), PLUM)
	block(self, "Printer light", Vector3(0.022, 0.006, 0.022), Vector3(-1.64, 0.134, 0.085), Color("#80baa1"), true)
	payment_card = make_card("Payment card", Color("#b4d5ea"), "BANK")
	membership_card = make_card("Membership card", Color("#a6d4bd"), "PET SHOP")
	tender_cash = Node3D.new()
	tender_cash.name = "Customer cash"
	add_child(tender_cash)
	for index in range(3):
		block(tender_cash, "Folded note", Vector3(0.14, 0.006, 0.082), Vector3(index * 0.005, index * 0.005, 0), NOTE_COLORS[0])
	block(tender_cash, "Note border", Vector3(0.112, 0.001, 0.061), Vector3(0.01, 0.014, 0), CREAM)
	block(tender_cash, "Printed face", Vector3(0.104, 0.001, 0.054), Vector3(0.01, 0.015, 0), NOTE_COLORS[0])
	var cash_imprint := lettering(tender_cash, "$", Vector3(0.01, 0.017, 0), 0.0012, INK)
	cash_imprint.rotation.x = -PI * 0.5
	tender_cash.hide()
	paper_form.name = "Membership form"
	add_child(paper_form)
	block(paper_form, "Clipboard", Vector3(0.207, 0.012, 0.27), Vector3(0, -0.008, 0), Color("#bd8c69"))
	block(paper_form, "Board bevel highlight", Vector3(0.203, 0.003, 0.266), Vector3(0, -0.001, 0), Color("#e1af87"))
	block(paper_form, "Paper", Vector3(0.19, 0.006, 0.25), Vector3.ZERO, CREAM)
	block(paper_form, "Clip shadow", Vector3(0.103, 0.009, 0.026), Vector3(0, 0.009, -0.122), Color("#81737c"))
	var clip := block(paper_form, "Silver spring clip", Vector3(0.089, 0.009, 0.018),
		Vector3(0, 0.016, -0.123), Color("#dacecf"))
	clip.material_override.roughness = 0.32
	block(paper_form, "Clip highlight", Vector3(0.079, 0.002, 0.006), Vector3(0, 0.022, -0.127), Color("#fff3e9"))
	paper_form.add_child(form_marks)
	paper_form.add_child(form_rules)
	build_form_surface()
	for index in range(3):
		var line_z := -0.04 + index * 0.052
		block(form_rules, "Form rule", Vector3(0.14, 0.001, 0.002), Vector3(0, 0.004, line_z), LILAC)
		block(form_marks, "Ink", Vector3(0.078 - index * 0.012, 0.001, 0.005),
			Vector3(-0.018, 0.005, line_z - 0.009), PLUM)
	form_pen = block(paper_form, "Pen", Vector3(0.013, 0.012, 0.077), Vector3.ZERO, PLUM)
	form_pen.rotation.y = -0.38
	form_pen.hide()
	paper_form.hide()


func build_form_surface() -> void:
	form_viewport = SubViewport.new()
	form_viewport.size = Vector2i(480, 650)
	form_viewport.disable_3d = true
	form_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	paper_form.add_child(form_viewport)
	form_details = preload("res://assets/retail/membership_form_art.gd").new()
	form_viewport.add_child(form_details)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.19, 0.25)
	form_surface = MeshInstance3D.new()
	form_surface.mesh = quad
	form_surface.rotation.x = -PI * 0.5
	form_surface.position.y = 0.005
	var material := finish(Color.WHITE, true)
	material.albedo_texture = form_viewport.get_texture()
	form_surface.material_override = material
	paper_form.add_child(form_surface)
	form_surface.hide()


func prepare_form() -> void:
	paper_form.scale = Vector3.ONE
	paper_form.rotation = Vector3.ZERO
	form_surface.hide()
	form_marks.hide()
	form_rules.show()


func show_filled_form(shopper_name: String, email: String, application: Dictionary) -> void:
	form_marks.hide()
	form_rules.hide()
	form_details.shopper_name = shopper_name
	form_details.email = email
	form_details.details = application
	form_details.queue_redraw()
	form_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	form_surface.show()
	paper_form.global_position = Vector3(2.02, 1.42, 1.70)
	paper_form.rotation = Vector3(0.97, 0, 0)
	paper_form.rotate_object_local(Vector3.UP, -0.055)
	paper_form.scale = Vector3.ONE * 3.55
	paper_form.show()


func fill_form() -> void:
	form_pen.position = Vector3(-0.064, 0.012, -0.040)
	form_pen.show()
	var writing := create_tween().set_trans(Tween.TRANS_SINE)
	for index in range(3):
		var line_z := -0.04 + index * 0.052
		writing.tween_property(form_pen, "position", Vector3(-0.064, 0.012, line_z), 0.11)
		writing.tween_property(form_pen, "position:x", 0.047 - index * 0.012, 0.26)
		writing.tween_callback(form_marks.get_child(index).show)
	for mark: Node3D in form_marks.get_children():
		mark.hide()
	form_marks.show()
	await writing.finished
	form_pen.hide()


func make_card(card_name: String, color: Color, title: String) -> Node3D:
	var asset := Node3D.new()
	asset.name = card_name
	add_child(asset)
	block(asset, "Card", Vector3(0.156, 0.008, 0.100), Vector3.ZERO, color)
	block(asset, "Chip", Vector3(0.029, 0.002, 0.023), Vector3(-0.047, 0.005, 0.019), Color("#e8c778"))
	var imprint := lettering(asset, title, Vector3(0.005, 0.006, -0.024), 0.00059, PLUM)
	imprint.rotation.x = -PI * 0.5
	asset.hide()
	return asset


func show_change(cents: int, count: int) -> void:
	if change_stacks.has(cents):
		var previous := change_stacks[cents]
		change_tray.remove_child(previous)
		previous.queue_free()
	if count == 0:
		change_stacks.erase(cents)
		return
	var slot := cash_slots.keys().find(cents)
	var stack := Node3D.new()
	change_tray.add_child(stack)
	change_stacks[cents] = stack
	@warning_ignore("integer_division")
	var row := slot / 3
	stack.position = Vector3((slot % 3 - 1) * 0.122, 0.056, (row - 1) * 0.088 - 0.013)
	for index in range(mini(count, 5)):
		var at := Vector3(index * 0.002, index * 0.004, 0)
		if cents >= 100:
			block(stack, "Change banknote", Vector3(0.10, 0.004, 0.061), at, NOTE_COLORS[slot])
		else:
			coin(stack, 0.029, at, COIN_COLORS[slot - 4], 0.006)
	var value := "$%d" % (cents / 100.0) if cents >= 100 else "%d¢" % cents
	var badge := lettering(stack, "%s ×%d" % [value, count] if count > 1 else value, Vector3(0, 0.024, 0), 0.0008, PLUM)
	badge.rotation.x = -PI * 0.5


func clear_tray() -> void:
	for cents in change_stacks.keys():
		show_change(cents, 0)


func points_at(mesh: MeshInstance3D, origin: Vector3, direction: Vector3, margin := 0.012) -> bool:
	return mesh.get_aabb().grow(margin).intersects_ray(mesh.to_local(origin), mesh.global_basis.inverse() * direction) != null


func stock_till(bills: Array, coins: Array) -> void:
	for index in range(bills.size()):
		var cents: int = bills[index]
		var x := (index - 1.5) * 0.166
		var pocket := block(drawer, "Note pocket", Vector3(0.155, 0.016, 0.185),
			Vector3(x, 0.06, -0.073), Color("#836d90"))
		cash_slots[cents] = pocket
		for layer in range(3):
			block(drawer, "Banknote", Vector3(0.129, 0.004, 0.164),
				Vector3(x + layer * 0.002, 0.075 + layer * 0.004, -0.075), NOTE_COLORS[index])
		block(drawer, "Printed banknote border", Vector3(0.104, 0.002, 0.132),
			Vector3(x + 0.004, 0.086, -0.075), CREAM)
		block(drawer, "Banknote ink", Vector3(0.097, 0.002, 0.124),
			Vector3(x + 0.004, 0.088, -0.075), NOTE_COLORS[index])
		face_value("$%d" % (cents / 100.0), Vector3(x, 0.091, -0.075), PLUM)

	for index in range(coins.size()):
		var cents: int = coins[index]
		var x := (index - 2.0) * 0.136
		cash_slots[cents] = block(drawer, "Coin pocket", Vector3(0.126, 0.016, 0.12),
			Vector3(x, 0.06, 0.103), Color("#836d90"))
		var radius := 0.052 - 0.003 * index
		for layer in range(3):
			coin(drawer, radius, Vector3(x, 0.075 + layer * 0.009, 0.103), COIN_COLORS[index].darkened((2 - layer) * 0.085))
		coin(drawer, radius * 0.82, Vector3(x, 0.096, 0.103), COIN_COLORS[index].lightened(0.26), 0.003)
		face_value("%d¢" % cents, Vector3(x, 0.099, 0.103), PLUM)


func denomination_at(origin: Vector3, direction: Vector3) -> int:
	var start := drawer.to_local(origin)
	var ray := drawer.global_basis.inverse() * direction
	for cents in cash_slots:
		var pocket := cash_slots[cents]
		var face := Plane(Vector3.UP, 0.091 if cents >= 100 else 0.099)
		var hit = face.intersects_ray(start, ray)
		if hit != null and absf(hit.x - pocket.position.x) <= pocket.mesh.size.x * 0.5 \
				and absf(hit.z - pocket.position.z) <= pocket.mesh.size.z * 0.5:
			return cents
	return 0


func face_value(text: String, at: Vector3, color: Color) -> void:
	var label := lettering(drawer, text, at, 0.0013, color)
	label.rotation.x = -PI * 0.5


func lettering(parent: Node3D, text: String, at: Vector3, pixel: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 32
	label.pixel_size = pixel
	label.modulate = color
	label.outline_size = 0
	parent.add_child(label)
	return label


func block(parent: Node3D, label: String, dimensions: Vector3, at: Vector3, color: Color, unshaded := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = at
	part.material_override = finish(color, unshaded)
	parent.add_child(part)
	return part


func coin(parent: Node3D, radius: float, at: Vector3, color: Color, thickness := 0.009) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 24
	var part := MeshInstance3D.new()
	part.name = "Coin"
	part.mesh = mesh
	part.position = at
	part.material_override = finish(color, false)
	parent.add_child(part)


func finish(color: Color, unshaded: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.78
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
