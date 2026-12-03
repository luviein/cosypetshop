extends MeshInstance3D

signal puppy_checked_in
signal puppy_handed_back
signal puppy_selected

const BED_HALF_SIZE = Vector3(0.7, 0.15, 0.5)
const BED_CUSHION_HEIGHT = 0.085
const PUPPY_HALF_HEIGHT = 0.3

@export var bed_area: Rect2
@export var puppy: Node3D
@export var pickup_spot: Marker3D
@export var bed_number := 1
@onready var desk := $"../DaycareDesk"
var check_in_available := false
var handoff_available := false
var care_available := false
var dragging_bed = false
var dragging_puppy = false
var bed_grab_offset = Vector3.ZERO
var puppy_start_position = Vector3.ZERO
var drag_position := Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		finish_drag(event.position)
	elif event is InputEventMouseMotion:
		move_dragged_object(event.position)


func _process(_delta: float) -> void:
	if dragging_puppy or dragging_bed:
		move_dragged_object(drag_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		start_drag(event.position)
		if dragging_puppy or dragging_bed:
			get_viewport().set_input_as_handled()


func start_drag(mouse_position: Vector2) -> void:
	drag_position = mouse_position
	if (check_in_available or handoff_available or care_available) and is_over_puppy(mouse_position):
		if check_in_available or handoff_available:
			dragging_puppy = true
			puppy_start_position = puppy.global_position
			ShopWalk.play_motion(puppy, "Drag")
			return
		if care_available:
			puppy_selected.emit()
			get_viewport().set_input_as_handled()
			return

	var hit = point_at_height(mouse_position, global_position.y + BED_HALF_SIZE.y)
	if is_over_bed(hit):
		dragging_bed = true
		bed_grab_offset = hit - global_position


func can_touch_drag(mouse_position: Vector2) -> bool:
	var can_move_puppy := check_in_available or handoff_available
	return (can_move_puppy and is_over_puppy(mouse_position)) \
		or is_over_bed(point_at_height(mouse_position, global_position.y + BED_HALF_SIZE.y))


func is_over_puppy(mouse_position: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	var model: MeshInstance3D = puppy.find_children("*", "MeshInstance3D", true, false)[0]
	var origin := model.to_local(camera.project_ray_origin(mouse_position))
	var direction := model.global_basis.inverse() * camera.project_ray_normal(mouse_position)
	return model.get_aabb().grow(0.035).intersects_ray(origin, direction) != null


func move_dragged_object(mouse_position: Vector2) -> void:
	if not dragging_puppy and not dragging_bed:
		return
	drag_position = mouse_position
	if dragging_puppy:
		var carry_height = global_position.y + BED_HALF_SIZE.y + PUPPY_HALF_HEIGHT + 0.08
		var hit = point_at_height(mouse_position, carry_height)
		var camera := get_viewport().get_camera_3d()
		if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
			var camera_at_carry_height := Vector3(camera.global_position.x, carry_height, camera.global_position.z)
			if hit == null:
				var aim := camera.project_ray_normal(mouse_position)
				hit = camera_at_carry_height + Vector3(aim.x, 0, aim.z).normalized() * 1.8
			hit = camera_at_carry_height + (hit - camera_at_carry_height).limit_length(2.1)
		if hit != null:
			puppy.global_position = hit
	elif dragging_bed:
		var hit = point_at_height(mouse_position, global_position.y + BED_HALF_SIZE.y)
		if hit == null:
			return

		var target: Vector3 = hit - bed_grab_offset
		global_position = Vector3(
			clampf(target.x, bed_area.position.x, bed_area.end.x),
			global_position.y,
			clampf(target.z, bed_area.position.y, bed_area.end.y)
		)


func finish_drag(mouse_position: Vector2) -> void:
	dragging_bed = false
	if not dragging_puppy:
		return

	dragging_puppy = false
	ShopWalk.play_motion(puppy, "Idle")
	if handoff_available:
		var pickup_hit = point_at_height(mouse_position, pickup_spot.global_position.y)
		if pickup_hit != null and pickup_spot.global_position.distance_to(pickup_hit) <= 0.55:
			handoff_available = false
			puppy_handed_back.emit()
		else:
			puppy.global_position = puppy_start_position
		return

	var hit = point_at_height(mouse_position, global_position.y + BED_HALF_SIZE.y)
	for candidate in get_tree().get_nodes_in_group("daycare_beds"):
		if candidate.is_over_bed(hit) and candidate.puppy.get_parent() != candidate:
			check_in_available = false
			if candidate != self:
				desk.reassign_beds(self, candidate)
			candidate.accept_puppy()
			return
	puppy.global_position = puppy_start_position


func accept_puppy() -> void:
	puppy.reparent(self)
	puppy.position = Vector3(0, BED_CUSHION_HEIGHT + PUPPY_HALF_HEIGHT * puppy.scale.y, 0)
	puppy_checked_in.emit()


func is_over_bed(hit: Variant) -> bool:
	if hit == null:
		return false

	var offset: Vector3 = hit - global_position
	return absf(offset.x) <= BED_HALF_SIZE.x and absf(offset.z) <= BED_HALF_SIZE.z


func point_at_height(mouse_position: Vector2, height: float) -> Variant:
	var camera = get_viewport().get_camera_3d()
	var plane = Plane(Vector3.UP, height)
	return plane.intersects_ray(
		camera.project_ray_origin(mouse_position),
		camera.project_ray_normal(mouse_position)
	)
