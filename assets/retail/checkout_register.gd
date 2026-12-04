extends Node3D

const PawPay := preload("res://assets/retail/paw_pay_terminal.gd")
const CardMesh := preload("res://assets/retail/bank_card.glb")
const CardArt := preload("res://assets/retail/bank_card_art.gd")
const MemberArt := preload("res://assets/retail/pawclub_card_art.gd")
const PawClubPrinter := preload("res://assets/retail/pawclub_printer.gd")
const CardProfiles := preload("res://assets/retail/bank_card_profiles.gd")
const HONEY = Color("#d6b58c")
const COCOA = Color("#5d5046")
const OAT = Color("#e2cdb1")
const PALE_SAGE = Color("#cbd1b7")
const INK = Color("#433b32")
const NOTE_COLORS = [Color("#a6cbb2"), Color("#e9b6b3"), Color("#adcbe6"), Color("#d3bde7")]
const COIN_COLORS = [Color("#f0cf86"), Color("#d9e4e9"), Color("#e3bb82"), Color("#e0dbea"), Color("#e0a38a")]
const TABLETOP_BOUNDS := Rect2(-1.76, -0.18, 2.16, 0.85)
const TABLETOP_SIZES := {"printer": Vector2(0.28, 0.25), "pawpay": Vector2(0.21, 0.45)}
const PRODUCT_AREA := Rect2(-0.94, -0.13, 0.55, 0.26)
const TABLETOP_CLEAR := [
	Rect2(-0.38, -0.16, 0.76, 0.71),
	PRODUCT_AREA,
	Rect2(-0.67, 0.23, 0.27, 0.27),
	Rect2(-1.01, 0.29, 0.40, 0.34),
]
var tabletop_positions: Dictionary = {"printer": Vector2(-1.57, 0.06), "pawpay": Vector2(-1.12, 0.43)}
var product_area_marker: MeshInstance3D

var drawer := Node3D.new()
var receipt: Label3D
var cash_slots: Dictionary[int, MeshInstance3D] = {}
var change_tray := Node3D.new()
var change_stacks: Dictionary[int, Node3D] = {}
var printer: MeshInstance3D
var printer_fixture := PawClubPrinter.new()
var payment_card: Node3D
var bank_card_mesh: MeshInstance3D
var card_appearances: Dictionary[String, Array] = {}
var card_terminal := PawPay.new()
var tender_cash: Node3D
var membership_card: Node3D
var member_card_mesh: MeshInstance3D
var member_appearances: Dictionary[String, Array] = {}
var paper_form := Node3D.new()
var form_marks := Node3D.new()
var form_rules := Node3D.new()
var form_pen: MeshInstance3D
var form_details: Control
var form_viewport: SubViewport
var form_surface: MeshInstance3D


func set_receipt(lines: PackedStringArray) -> void:
	var font := receipt.font if receipt.font != null else ThemeDB.fallback_font
	var widest := 1.0
	for line: String in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, receipt.font_size).x)
	receipt.pixel_size = minf(0.00121, 0.574 / widest)
	receipt.text = "\n".join(lines)


func _ready() -> void:
	block(self, "Register base", Vector3(0.68, 0.085, 0.30), Vector3(0, 0.043, 0), HONEY)
	block(self, "Cash drawer face", Vector3(0.62, 0.058, 0.018), Vector3(0, 0.045, 0.159), OAT)
	block(self, "Drawer pull", Vector3(0.14, 0.018, 0.027), Vector3(0, 0.047, 0.179), COCOA)
	block(self, "Monitor stand", Vector3(0.145, 0.17, 0.12), Vector3(0, 0.17, -0.07), HONEY)
	block(self, "Monitor housing", Vector3(0.73, 0.59, 0.105), Vector3(0, 0.475, 0), HONEY)
	block(self, "Screen bezel", Vector3(0.681, 0.528, 0.021), Vector3(0, 0.49, 0.058), COCOA)
	block(self, "Screen", Vector3(0.645, 0.491, 0.008), Vector3(0, 0.49, 0.071), PALE_SAGE, true)
	var header := lettering(self, "PET SHOP", Vector3(-0.287, 0.697, 0.077), 0.00125, INK)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block(self, "Receipt divider", Vector3(0.575, 0.003, 0.002), Vector3(0, 0.671, 0.077), INK, true)
	receipt = lettering(self, "Ready", Vector3(-0.287, 0.656, 0.078), 0.00121, INK)
	receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	receipt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	receipt.line_spacing = 0.0
	for column in range(7):
		block(self, "Register key", Vector3(0.031, 0.012, 0.037),
			Vector3((column - 3) * 0.044, 0.093, 0.10), PALE_SAGE if column < 5 else OAT)
	drawer.name = "Till"
	drawer.position = Vector3(0, 0, 0.35)
	add_child(drawer)
	block(drawer, "Till base", Vector3(0.73, 0.038, 0.39), Vector3(0, 0.025, 0), HONEY)
	block(drawer, "Till insert", Vector3(0.69, 0.014, 0.35), Vector3(0, 0.047, 0), COCOA)
	for side in [-1.0, 1.0]:
		block(drawer, "Till side", Vector3(0.023, 0.065, 0.39), Vector3(side * 0.354, 0.051, 0), HONEY)
		block(drawer, "Till rim", Vector3(0.73, 0.065, 0.022), Vector3(0, 0.051, side * 0.187), HONEY)
	block(drawer, "Open drawer pull", Vector3(0.145, 0.024, 0.025), Vector3(0, 0.052, 0.205), OAT)
	drawer.hide()
	build_accessories()
	build_product_area_marker()


func build_product_area_marker() -> void:
	var center := PRODUCT_AREA.get_center()
	product_area_marker = block(self, "CustomerProductArea", Vector3(PRODUCT_AREA.size.x, 0.003, PRODUCT_AREA.size.y),
		Vector3(center.x, 0.016, center.y), Color(0.87, 0.18, 0.19, 0.46), true)
	product_area_marker.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	product_area_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := lettering(product_area_marker, "Customer products", Vector3(0, 0.004, 0), 0.00083, Color("#641D20"))
	label.rotation.x = -PI * 0.5
	product_area_marker.hide()


func build_accessories() -> void:
	change_tray.name = "ChangeTray"
	change_tray.position = Vector3(-0.805, 0, 0.46)
	add_child(change_tray)
	block(change_tray, "Tray base", Vector3(0.42, 0.035, 0.33), Vector3(0, 0.026, 0), OAT)
	block(change_tray, "Mint felt", Vector3(0.382, 0.008, 0.288), Vector3(0, 0.047, 0), PALE_SAGE)
	for side in [-1.0, 1.0]:
		block(change_tray, "Tray rim", Vector3(0.42, 0.035, 0.018), Vector3(0, 0.051, side * 0.156), HONEY)
		block(change_tray, "Tray rim", Vector3(0.018, 0.035, 0.294), Vector3(side * 0.201, 0.051, 0), HONEY)
	var tray_label := lettering(change_tray, "CHANGE", Vector3(0, 0.056, 0.128), 0.00065, INK)
	tray_label.rotation.x = -PI * 0.5
	change_tray.hide()
	printer_fixture.name = "MembershipPrinter"
	printer_fixture.position = Vector3(tabletop_positions.printer.x, 0, tabletop_positions.printer.y)
	add_child(printer_fixture)
	printer = printer_fixture.body
	payment_card = Node3D.new()
	payment_card.name = "Payment card"
	add_child(payment_card)
	var imported := CardMesh.instantiate()
	var source := imported.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	bank_card_mesh = MeshInstance3D.new()
	bank_card_mesh.mesh = source.mesh
	payment_card.add_child(bank_card_mesh)
	imported.free()
	payment_card.hide()
	build_card_terminal()
	build_membership_card()
	tender_cash = Node3D.new()
	tender_cash.name = "Customer cash"
	add_child(tender_cash)
	for index in range(3):
		block(tender_cash, "Folded note", Vector3(0.14, 0.006, 0.082), Vector3(index * 0.005, index * 0.005, 0), NOTE_COLORS[0])
	block(tender_cash, "Note border", Vector3(0.112, 0.001, 0.061), Vector3(0.01, 0.014, 0), OAT)
	block(tender_cash, "Printed face", Vector3(0.104, 0.001, 0.054), Vector3(0.01, 0.015, 0), NOTE_COLORS[0])
	var cash_imprint := lettering(tender_cash, "$", Vector3(0.01, 0.017, 0), 0.0012, INK)
	cash_imprint.rotation.x = -PI * 0.5
	tender_cash.hide()
	paper_form.name = "Membership form"
	add_child(paper_form)
	block(paper_form, "Clipboard", Vector3(0.207, 0.012, 0.27), Vector3(0, -0.008, 0), Color("#bd8c69"))
	block(paper_form, "Board bevel highlight", Vector3(0.203, 0.003, 0.266), Vector3(0, -0.001, 0), Color("#e1af87"))
	block(paper_form, "Paper", Vector3(0.19, 0.006, 0.25), Vector3.ZERO, OAT)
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
		block(form_rules, "Form rule", Vector3(0.14, 0.001, 0.002), Vector3(0, 0.004, line_z), HONEY)
		block(form_marks, "Ink", Vector3(0.078 - index * 0.012, 0.001, 0.005),
			Vector3(-0.018, 0.005, line_z - 0.009), COCOA)
	form_pen = block(paper_form, "Pen", Vector3(0.013, 0.012, 0.077), Vector3.ZERO, COCOA)
	form_pen.rotation.y = -0.38
	form_pen.hide()
	paper_form.hide()


func build_card_terminal() -> void:
	card_terminal.name = "PawPay"
	card_terminal.position = Vector3(tabletop_positions.pawpay.x, 0.065, tabletop_positions.pawpay.y)
	card_terminal.rotation.x = 0.15
	card_terminal.scale = Vector3.ONE * 0.59
	add_child(card_terminal)


func tabletop_target(origin: Vector3, direction: Vector3) -> String:
	if points_at(printer, origin, direction, 0.018):
		return "printer"
	if points_at(card_terminal.get_node("Terminal_Body"), origin, direction, 0.018):
		return "pawpay"
	return ""


func place_tabletop(key: String, point: Vector2) -> bool:
	var area := tabletop_area(key, point)
	if not TABLETOP_BOUNDS.encloses(area):
		return false
	for obstacle: Rect2 in TABLETOP_CLEAR:
		if area.intersects(obstacle):
			return false
	var other := "pawpay" if key == "printer" else "printer"
	if area.intersects(tabletop_area(other, tabletop_positions[other])):
		return false
	restore_tabletop(key, point)
	return true


func restore_tabletop(key: String, point: Vector2) -> void:
	var footprint := tabletop_area(key, Vector2.ZERO)
	point = point.clamp(TABLETOP_BOUNDS.position - footprint.position, TABLETOP_BOUNDS.end - footprint.end)
	tabletop_positions[key] = point
	var prop: Node3D = printer_fixture if key == "printer" else card_terminal
	prop.position.x = point.x
	prop.position.z = point.y


func tabletop_area(key: String, point: Vector2) -> Rect2:
	var size: Vector2 = TABLETOP_SIZES[key]
	var area := Rect2(point - size * 0.5, size)
	if key == "printer":
		area.size.y += 0.115
	return area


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


func build_membership_card() -> void:
	membership_card = Node3D.new()
	membership_card.name = "Membership card"
	add_child(membership_card)
	member_card_mesh = MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var source := bank_card_mesh.mesh
	for index in range(source.get_surface_count()):
		var part := source.surface_get_material(index)
		if part.resource_name == "EMVChip":
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(index))
		mesh.surface_set_material(mesh.get_surface_count() - 1, part)
	member_card_mesh.mesh = mesh
	membership_card.add_child(member_card_mesh)
	membership_card.hide()


func apply_membership_card(profile: Dictionary) -> void:
	var key := str(profile)
	if not member_appearances.has(key):
		var materials: Array[StandardMaterial3D] = []
		for index in range(member_card_mesh.mesh.get_surface_count()):
			var part := member_card_mesh.mesh.surface_get_material(index).resource_name
			var material := finish(Color("#8E9B7D"), false)
			if part == "CardFront" or part == "CardBack":
				var reverse := part == "CardBack"
				material.albedo_color = Color("#E7E7E7")
				material.roughness = 0.61
				material.albedo_texture = MemberArt.pawclub_template(reverse)
				if DisplayServer.get_name() != "headless":
					var surface: Array[StandardMaterial3D] = [material]
					bake_bank_card_side(profile, reverse, surface, true)
			materials.append(material)
		member_appearances[key] = materials
	var appearance: Array = member_appearances[key]
	for index in range(appearance.size()):
		member_card_mesh.set_surface_override_material(index, appearance[index])


func apply_payment_card(profile: Dictionary) -> void:
	var key := str(profile)
	if not card_appearances.has(key):
		var appearance: Array[StandardMaterial3D] = []
		var front: Array[StandardMaterial3D] = []
		var back: Array[StandardMaterial3D] = []
		for index in range(bank_card_mesh.mesh.get_surface_count()):
			var surface := bank_card_mesh.mesh.surface_get_material(index)
			var part := surface.resource_name
			var material := finish(Color.WHITE, false)
			match part:
				"CardFront", "EMVChip":
					material.albedo_texture = CardArt.template(profile, false)
					material.albedo_color = Color("#E7E7E7")
					material.roughness = 0.56 if part == "CardFront" else 0.42
					material.metallic = 0.36 if part == "EMVChip" else 0.0
					front.append(material)
				"CardBack":
					material.albedo_texture = CardArt.template(profile, true)
					back.append(material)
				_:
					material.albedo_color = CardProfiles.base(profile).darkened(0.12)
			appearance.append(material)
		card_appearances[key] = appearance
		if DisplayServer.get_name() != "headless":
			bake_bank_card_side(profile, false, front)
			bake_bank_card_side(profile, true, back)
	var appearance: Array = card_appearances[key]
	for index in range(appearance.size()):
		bank_card_mesh.set_surface_override_material(index, appearance[index])


func bake_bank_card_side(profile: Dictionary, reverse: bool, surfaces: Array[StandardMaterial3D], membership := false) -> void:
	var viewport := SubViewport.new()
	viewport.size = CardArt.SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var artwork = MemberArt.new() if membership else CardArt.new()
	artwork.profile = profile
	artwork.reverse = reverse
	viewport.add_child(artwork)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if not image.is_empty():
		image.generate_mipmaps()
		var result := ImageTexture.create_from_image(image)
		for surface in surfaces:
			surface.albedo_texture = result
	viewport.queue_free()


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
	var value := "$%d" % (cents / 100.0) if cents >= 100 else "%d\u00a2" % cents
	var badge := lettering(stack, "%s \u00d7%d" % [value, count] if count > 1 else value, Vector3(0, 0.024, 0), 0.0008, COCOA)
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
			Vector3(x, 0.06, -0.073), Color("#8b6853"))
		cash_slots[cents] = pocket
		for layer in range(3):
			block(drawer, "Banknote", Vector3(0.129, 0.004, 0.164),
				Vector3(x + layer * 0.002, 0.075 + layer * 0.004, -0.075), NOTE_COLORS[index])
		block(drawer, "Printed banknote border", Vector3(0.104, 0.002, 0.132),
			Vector3(x + 0.004, 0.086, -0.075), OAT)
		block(drawer, "Banknote ink", Vector3(0.097, 0.002, 0.124),
			Vector3(x + 0.004, 0.088, -0.075), NOTE_COLORS[index])
		face_value("$%d" % (cents / 100.0), Vector3(x, 0.091, -0.075), COCOA)

	for index in range(coins.size()):
		var cents: int = coins[index]
		var x := (index - 2.0) * 0.136
		cash_slots[cents] = block(drawer, "Coin pocket", Vector3(0.126, 0.016, 0.12),
			Vector3(x, 0.06, 0.103), Color("#8b6853"))
		var radius := 0.052 - 0.003 * index
		for layer in range(3):
			coin(drawer, radius, Vector3(x, 0.075 + layer * 0.009, 0.103), COIN_COLORS[index].darkened((2 - layer) * 0.085))
		coin(drawer, radius * 0.82, Vector3(x, 0.096, 0.103), COIN_COLORS[index].lightened(0.26), 0.003)
		face_value("%d\u00a2" % cents, Vector3(x, 0.099, 0.103), COCOA)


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
