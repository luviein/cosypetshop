extends Control

const SHOP_FLOOR := Rect2(-2.85, -2.83, 5.70, 5.64)
const DAYCARE_FLOOR := Rect2(-2.78, -7.12, 5.56, 2.40)
const RACK_SIZE := Vector2(0.86, 1.32)
const BED_SIZE := Vector2(1.40, 1.00)
const SHOP_CLEAR_AREAS := [
	Rect2(-0.50, 2.20, 1.00, 0.61),
	Rect2(-2.85, -1.92, 0.74, 0.88),
	Rect2(-1.76, -2.83, 1.25, 0.40),
	Rect2(-2.80, -2.80, 1.34, 0.93),
]

var previous_camera: Camera3D
var selected_rack := -1
var selected_bed: Node3D
var selected_counter := false
var selected_tabletop := ""
var selected_wall: Node3D
var selected_window := -1
var dragging := false
var drag_offset := Vector2.ZERO
var drag_changed := false
var rotation_preview := Transform3D.IDENTITY
var blocked_rotation := MeshInstance3D.new()
var expansion_back: MeshInstance3D
var expansion_back_trim: MeshInstance3D
var expansion_right_upper: MeshInstance3D

@onready var camera: Camera3D = $LayoutCamera
@onready var shelf := $"../RetailShelf"
@onready var checkout := $"../CheckoutLine"
@onready var register := $"../CheckoutRegister"
@onready var open_button: Button = $Rearrange
@onready var toolbar: HBoxContainer = $Tools
@onready var rotate_button: Button = $Tools/Rotate
@onready var hint: Label = $Hint


func _ready() -> void:
	open_button.pressed.connect(open_layout)
	$Tools/Done.pressed.connect(close_layout)
	rotate_button.pressed.connect(rotate_selection)
	var marker := BoxMesh.new()
	marker.size = Vector3(1.0, 0.02, 1.0)
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color(0.95, 0.12, 0.16, 0.55)
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blocked_rotation.mesh = marker
	blocked_rotation.material_override = tint
	blocked_rotation.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blocked_rotation)
	blocked_rotation.hide()


func shop_floor() -> Rect2:
	var bounds := SHOP_FLOOR
	bounds.size.x += $"../RetailShelf".expansion_width()
	return bounds


func expand_shop(width: float) -> void:
	var floor_mesh: MeshInstance3D = $"../Floor"
	var floor_box := floor_mesh.mesh.duplicate() as BoxMesh
	floor_box.size.x = 6.0 + width
	floor_mesh.mesh = floor_box
	floor_mesh.position.x = width * 0.5

	var shell := $"../ShopLayout/InteriorShell"
	var ceiling: MeshInstance3D = shell.get_node("ShopCeiling")
	ceiling.position.x = width * 0.5
	ceiling.scale.x = 6.0 + width
	var right_wall := $"../ShopLayout/RightWall"
	right_wall.position.x = 2.94 + width

	var front: MeshInstance3D = $"../ShopLayout/FrontRight"
	var front_upper: MeshInstance3D = shell.get_node("FrontRightUpperWall")
	var right_upper: MeshInstance3D = shell.get_node("RightUpperWall")
	if expansion_back == null:
		expansion_back = front_upper.duplicate() as MeshInstance3D
		shell.add_child(expansion_back)
		expansion_back_trim = front.duplicate() as MeshInstance3D
		front.get_parent().add_child(expansion_back_trim)
		expansion_right_upper = right_upper.duplicate() as MeshInstance3D
		shell.add_child(expansion_right_upper)
	for wall in [front, front_upper]:
		wall.position.x = 1.89 + width * 0.5
		wall.scale.x = 2.22 + width
	for wall in [expansion_back, expansion_back_trim]:
		wall.position.x = 3.0 + width * 0.5
		wall.position.z = -3.0
		wall.scale.x = width
	right_upper.position.z = -5.2
	right_upper.scale.z = 4.4
	expansion_right_upper.position.x = 2.94 + width
	expansion_right_upper.position.z = 0
	expansion_right_upper.scale.z = 6.0

	var layout_camera := $LayoutCamera
	layout_camera.position.x = (width - 2.12) * 0.5
	layout_camera.minimum_visible_width = 8.8 + width
	layout_camera.fit_shop.call_deferred()


func open_layout() -> void:
	for bed in get_tree().get_nodes_in_group("daycare_beds"):
		if bed.dragging_puppy:
			return
	previous_camera = get_viewport().get_camera_3d()
	camera.make_current()
	get_tree().call_group("shop_hud", "hide")
	get_tree().call_group("waiting_pads", "show")
	register.product_area_marker.show()
	get_tree().call_group("movable_window_walls", "show_window_handles", true)
	toolbar.show()
	hint.show()
	show_selection()


func close_layout() -> void:
	finish_drag()
	blocked_rotation.hide()
	selected_rack = -1
	selected_bed = null
	selected_counter = false
	selected_tabletop = ""
	selected_wall = null
	selected_window = -1
	toolbar.hide()
	hint.hide()
	previous_camera.make_current()
	get_tree().call_group("waiting_pads", "hide")
	register.product_area_marker.hide()
	get_tree().call_group("movable_window_walls", "show_window_handles", false)
	get_tree().call_group("shop_hud", "show")


func _unhandled_input(event: InputEvent) -> void:
	if not camera.is_current():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var origin := camera.project_ray_origin(event.position)
		var direction := camera.project_ray_normal(event.position)
		var surface_item: String = register.tabletop_target(origin, direction)
		if not surface_item.is_empty():
			start_tabletop_drag(surface_item, origin, direction)
			get_viewport().set_input_as_handled()
			return
		var hit = Plane(Vector3.UP, 0.1).intersects_ray(origin, direction)
		if hit != null:
			var point := Vector2(hit.x, hit.z)
			if select_at(point):
				var at := proposed_transform().origin
				drag_offset = Vector2(at.x, at.z) - point
				dragging = true
			else:
				move_selection(point)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not dragging or not camera.is_current():
		return
	if event is InputEventMouseMotion:
		var height: float = 0.1 if selected_tabletop.is_empty() else register.global_position.y
		var hit = Plane(Vector3.UP, height).intersects_ray(
			camera.project_ray_origin(event.position), camera.project_ray_normal(event.position)
		)
		if hit != null:
			if selected_tabletop.is_empty():
				move_selection(Vector2(hit.x, hit.z) + drag_offset, false)
			else:
				move_tabletop(hit)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		finish_drag()
		get_viewport().set_input_as_handled()


func finish_drag() -> void:
	if drag_changed:
		shelf.save_stock()
	dragging = false
	drag_changed = false


func start_tabletop_drag(item: String, origin: Vector3, direction: Vector3) -> void:
	if checkout.payment.payment_started or checkout.payment.membership_step != checkout.payment.MembershipStep.NONE:
		hint.text = "Finish the current payment before moving counter equipment."
		return
	var hit = Plane(Vector3.UP, register.global_position.y).intersects_ray(origin, direction)
	if hit == null:
		return
	selected_tabletop = item
	selected_counter = false
	selected_rack = -1
	selected_bed = null
	selected_wall = null
	blocked_rotation.hide()
	var local: Vector3 = register.to_local(hit)
	drag_offset = register.tabletop_positions[item] - Vector2(local.x, local.z)
	dragging = true
	show_selection()


func move_tabletop(hit: Vector3) -> void:
	var local: Vector3 = register.to_local(hit)
	var point := Vector2(local.x, local.z) + drag_offset
	if register.place_tabletop(selected_tabletop, point):
		drag_changed = true
		show_selection()
	else:
		hint.text = "Keep the equipment on the counter with room around it."


func select_at(point: Vector2) -> bool:
	selected_tabletop = ""
	if blocked_rotation.visible and footprint(rotation_preview, selection_size()).has_point(point):
		return true
	for wall in get_tree().get_nodes_in_group("movable_window_walls"):
		var local: Vector3 = wall.to_local(Vector3(point.x, 0.1, point.y))
		if local.z < -0.18 or local.z > 0.55:
			continue
		for index in range(wall.window_centers.size()):
			if absf(local.x - wall.window_centers[index]) <= wall.opening_width() * 0.5 + 0.05:
				blocked_rotation.hide()
				selected_wall = wall
				selected_window = index
				selected_counter = false
				selected_rack = -1
				selected_bed = null
				show_selection()
				return true
	if footprint(checkout.fixture.global_transform, checkout.COUNTER_SIZE).has_point(point):
		if not selected_counter:
			blocked_rotation.hide()
		selected_counter = true
		selected_wall = null
		selected_rack = -1
		selected_bed = null
		show_selection()
		return true
	for index in range(shelf.rack_frames.size()):
		if footprint(shelf.rack_frames[index], RACK_SIZE).has_point(point):
			if index != selected_rack:
				blocked_rotation.hide()
			selected_rack = index
			selected_bed = null
			selected_counter = false
			selected_wall = null
			if not blocked_rotation.visible:
				show_selection()
			return true
	for bed: Node3D in get_tree().get_nodes_in_group("daycare_beds"):
		if footprint(bed.transform, BED_SIZE).has_point(point):
			if bed != selected_bed:
				blocked_rotation.hide()
			selected_rack = -1
			selected_bed = bed
			selected_counter = false
			selected_wall = null
			if not blocked_rotation.visible:
				show_selection()
			return true
	return false


func move_selection(point: Vector2, save := true) -> void:
	if not has_selection():
		return
	if selected_wall != null:
		var local := selected_wall.to_local(Vector3(point.x, 0.1, point.y))
		if selected_wall.move_window(selected_window, local.x):
			if save:
				shelf.save_stock()
			else:
				drag_changed = true
		return
	var current := proposed_transform()
	var candidate := current
	var floor_bounds := DAYCARE_FLOOR if selected_bed != null else shop_floor()
	var dimensions := selection_size()
	var half_size := footprint(current, dimensions).size * 0.5
	var inset := Vector2.ONE * 0.001
	var clamped := point.clamp(floor_bounds.position + half_size + inset, floor_bounds.end - half_size - inset)
	candidate.origin.x = clamped.x
	candidate.origin.z = clamped.y
	if not save and not blocked_rotation.visible and not selection_obstruction(candidate).is_empty():
		# Keep the unblocked part of a drag when the pointer crosses an obstacle.
		var along_x := candidate
		along_x.origin.z = current.origin.z
		var along_z := candidate
		along_z.origin.x = current.origin.x
		if absf(clamped.y - current.origin.z) > 0.001 and selection_obstruction(along_z).is_empty():
			candidate = along_z
		elif absf(clamped.x - current.origin.x) > 0.001 and selection_obstruction(along_x).is_empty():
			candidate = along_x
	apply_selection(candidate, save)


func selection_transform() -> Transform3D:
	if selected_wall != null:
		return selected_wall.global_transform * Transform3D(Basis.IDENTITY,
			Vector3(selected_wall.window_centers[selected_window], 0, 0))
	if selected_counter:
		return checkout.fixture.global_transform
	return shelf.rack_frames[selected_rack] if selected_rack >= 0 else selected_bed.transform


func proposed_transform() -> Transform3D:
	return rotation_preview if blocked_rotation.visible else selection_transform()


func rotate_selection() -> void:
	if not has_selection() or selected_wall != null:
		return
	var candidate := proposed_transform()
	candidate.basis = Basis(Vector3.UP, PI * 0.5) * candidate.basis
	apply_selection(candidate, true, true)


func apply_selection(candidate: Transform3D, save := true, rotating := false) -> void:
	if selection_transform().is_equal_approx(candidate):
		if blocked_rotation.visible:
			blocked_rotation.hide()
			show_selection()
		return
	var area := footprint(candidate, selection_size())
	var obstruction := selection_obstruction(candidate)
	if not obstruction.is_empty():
		hint.text = obstruction
		if (rotating or blocked_rotation.visible) and (not selected_counter or checkout.customers.is_empty()):
			rotation_preview = candidate
			var center := area.get_center()
			blocked_rotation.position = Vector3(center.x, 2.0, center.y)
			blocked_rotation.scale = Vector3(area.size.x, 1.0, area.size.y)
			blocked_rotation.show()
			hint.text += " Drag the red preview to place it."
		return
	blocked_rotation.hide()
	if selected_counter:
		checkout.place_counter(candidate)
		shelf.rack_layout_revision += 1
		shelf.refresh_browse_spots()
	elif selected_rack >= 0:
		shelf.place_rack(selected_rack, candidate)
	else:
		selected_bed.transform = candidate
	if save:
		shelf.save_stock()
	else:
		drag_changed = true
	show_selection()


func has_selection() -> bool:
	return selected_counter or selected_rack >= 0 or selected_bed != null or selected_wall != null


func selection_size() -> Vector2:
	if selected_counter:
		return checkout.COUNTER_SIZE
	return RACK_SIZE if selected_rack >= 0 else BED_SIZE


func selection_obstruction(frame: Transform3D) -> String:
	var area := footprint(frame, selection_size())
	if not selected_counter:
		return placement_obstruction(area, selected_rack >= 0)
	if not checkout.customers.is_empty():
		return "Finish serving the checkout line before moving the counter."
	var obstruction := placement_obstruction(area, true, true)
	if not obstruction.is_empty():
		return obstruction
	var queue: Rect2 = checkout.queue_area(frame)
	if not Rect2(-2.55, -2.72, 5.10 + shelf.expansion_width(), 5.38).encloses(queue):
		return "Leave room for the checkout line inside the shop."
	return placement_obstruction(queue, true, true)


func can_place(area: Rect2, is_rack: bool) -> bool:
	return placement_obstruction(area, is_rack).is_empty()


func placement_obstruction(area: Rect2, shop_furniture: bool, moving_counter := false) -> String:
	if not (shop_floor() if shop_furniture else DAYCARE_FLOOR).encloses(area):
		return "Keep furniture inside the room."
	if shop_furniture:
		for clear_area: Rect2 in SHOP_CLEAR_AREAS:
			if area.intersects(clear_area):
				return "Keep doorways, check-in and checkout clear."
		for index in range(shelf.rack_frames.size()):
			if not moving_counter and index == selected_rack:
				continue
			if area.intersects(footprint(shelf.rack_frames[index], RACK_SIZE)):
				return "There's already a shelf here."
		if not moving_counter:
			var frame: Transform3D = checkout.fixture.global_transform
			if area.intersects(footprint(frame, checkout.COUNTER_SIZE)) or area.intersects(checkout.queue_area(frame)):
				return "Keep the checkout counter and line clear."
	else:
		for bed: Node3D in get_tree().get_nodes_in_group("daycare_beds"):
			if bed != selected_bed and area.intersects(footprint(bed.transform, BED_SIZE)):
				return "There's already a bed here."
		if area.intersects(Rect2(-0.72, -6.64, 1.44, 0.38)):
			return "Leave space around the daycare supplies."
	var padded := area.grow(0.18)
	if is_instance_valid(previous_camera) and padded.has_point(Vector2(previous_camera.position.x, previous_camera.position.z)):
		return "Leave space where you're standing."
	for walker: Node3D in get_tree().get_nodes_in_group("shop_walkers"):
		if walker.is_visible_in_tree() and padded.has_point(Vector2(walker.global_position.x, walker.global_position.z)):
			return "Wait for the customer or pet to move."
	return ""


func footprint(frame: Transform3D, dimensions: Vector2) -> Rect2:
	var width := dimensions if absf(frame.basis.x.x) > 0.5 else Vector2(dimensions.y, dimensions.x)
	var center := Vector2(frame.origin.x, frame.origin.z)
	return Rect2(center - width * 0.5, width)


func show_selection() -> void:
	if not selected_tabletop.is_empty():
		rotate_button.disabled = true
		var fixture_name := "membership printer" if selected_tabletop == "printer" else "PawPay terminal"
		hint.text = "Drag the %s. The red area is reserved for customer products." % fixture_name
		return
	if selected_wall != null:
		rotate_button.disabled = true
		hint.text = "Drag the window along its wall."
		return
	var item := ""
	if selected_rack >= 0:
		item = "Shelf %d" % (selected_rack + 1)
	elif selected_counter:
		item = "Checkout counter"
	elif selected_bed != null:
		item = "Bed %d" % selected_bed.bed_number
	rotate_button.disabled = item.is_empty()
	hint.text = "Tap furniture or a window to move it." if item.is_empty() else "%s selected. Tap the floor to move it, or tap Rotate." % item
