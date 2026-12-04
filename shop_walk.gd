class_name ShopWalk
extends Node

signal finished

const WALK_SPEED = 3.0
const TURN_TIME = 0.15
const CLEARANCE = 0.72
const DETOUR_DISTANCE = 0.85
const DETOUR_ANGLES = [1.3, -1.3, 1.85, -1.85]
const BLOCKED_PAUSE = 0.25
const REPLAN_AFTER := 1.15
const ROUTE_CELL = 0.10
const ROUTE_REGION = Rect2i(-47, -45, 73, 79)

var walker: Node3D
var models: Array[Node3D] = []
var route: Array[Vector3] = []
var waypoint_index := 0
var speed := WALK_SPEED
var moving := false
var detour_target := Vector3.ZERO
var detouring := false
var pause_remaining := 0.0
var use_stockroom := false
var use_entrance_sidewalk := false
var require_exact_destination := false
var planned_waypoint := -1
var planned_revision := -1
var shelf_detour: Array[Vector3] = []
var timeout := 0.0
var arrived := false
var elapsed := 0.0
var time_without_progress := 0.0
var closest_to_waypoint := INF
@onready var shelving := get_tree().get_first_node_in_group("layout_shelves")


static func follow_route(
	actor: Node3D, model: Node3D, waypoints: Array[Vector3], duration: float,
	companion: Node3D = null
) -> ShopWalk:
	var walk := ShopWalk.new()
	walk.walker = actor
	walk.models.append(model)
	if companion != null:
		walk.models.append(companion)
	walk.route = waypoints
	var previous := actor.global_position
	var path_length := 0.0
	for waypoint in waypoints:
		path_length += previous.distance_to(waypoint)
		previous = waypoint
	if duration > 0.0 and path_length > 0.0:
		walk.speed = path_length / duration
	actor.add_child(walk)
	return walk


static func enter_shop(actor: Node3D, entrance: Vector3, model: Node3D = null) -> void:
	var start := entrance if model == null else sidewalk_start(actor, entrance)
	while not position_is_clear(actor, start):
		await actor.get_tree().physics_frame
	actor.global_position = start
	actor.show()
	if model != null:
		model.rotation.y = atan2(entrance.x - start.x, 0.0)
		var turn := Vector3(entrance.x, entrance.y, start.z)
		var walk := follow_route(actor, model, [turn, entrance], 0.0)
		walk.use_entrance_sidewalk = true
		await walk.finished


static func sidewalk_start(actor: Node3D, entrance: Vector3) -> Vector3:
	var side := -1.0 if String(actor.name).hash() % 2 == 0 else 1.0
	return entrance + Vector3(side * 5.1, 0, 0.17)


static func leave_sidewalk(actor: Node3D, model: Node3D, entrance: Vector3) -> void:
	var end := sidewalk_start(actor, entrance)
	var turn := Vector3(entrance.x, entrance.y, end.z)
	var walk := follow_route(actor, model, [turn, end], 0.0)
	walk.use_entrance_sidewalk = true
	walk.timeout = 10.0
	await walk.finished


static func position_is_clear(actor: Node3D, point: Vector3) -> bool:
	for other: Node3D in actor.get_tree().get_nodes_in_group("shop_walkers"):
		if other != actor and other.is_visible_in_tree() and point.distance_squared_to(other.global_position) < CLEARANCE * CLEARANCE:
			return false
	return true


func _physics_process(delta: float) -> void:
	elapsed += delta
	if timeout > 0.0 and elapsed >= timeout:
		finish_walk()
		return
	if pause_remaining > 0.0:
		pause_remaining -= delta
		return
	var position_now := walker.global_position
	var skipped_shelf_waypoint := false
	while waypoint_index < route.size():
		var destination := route[waypoint_index]
		if shelving != null:
			if waypoint_index < route.size() - 1 and shelving.blocks_player(destination):
				waypoint_index += 1
				skipped_shelf_waypoint = true
				continue
			if planned_waypoint != waypoint_index or planned_revision != shelving.rack_layout_revision:
				planned_waypoint = waypoint_index
				planned_revision = shelving.rack_layout_revision
				detouring = false
				shelf_detour.clear()
				closest_to_waypoint = INF
				time_without_progress = 0.0
				if skipped_shelf_waypoint or crosses_obstacle(position_now, destination):
					shelf_detour = plan_shelf_detour(position_now, destination)
					if require_exact_destination and waypoint_index == route.size() - 1:
						if shelf_detour.is_empty() or not shelf_detour.back().is_equal_approx(destination):
							break
			var waypoint_distance := position_now.distance_to(destination)
			if waypoint_distance < closest_to_waypoint - 0.04:
				closest_to_waypoint = waypoint_distance
				time_without_progress = 0.0
			else:
				time_without_progress += delta
			if time_without_progress >= REPLAN_AFTER:
				time_without_progress = 0.0
				var alternative := plan_shelf_detour(position_now, destination, true)
				if not alternative.is_empty() and alternative.back().is_equal_approx(destination):
					shelf_detour = alternative
					detouring = false
			if not shelf_detour.is_empty():
				destination = shelf_detour[0]
		var remaining := destination - position_now
		var distance := remaining.length()
		if shelf_detour.is_empty() and not detouring and waypoint_index < route.size() - 1 and distance < 0.25:
			waypoint_index += 1
			continue
		if distance < 0.035 and can_step_to(destination):
			walker.global_position = destination
			position_now = destination
			detouring = false
			if not shelf_detour.is_empty():
				shelf_detour.pop_front()
				if not shelf_detour.is_empty():
					continue
			waypoint_index += 1
			continue
		var step := choose_step(position_now, destination, speed * delta)
		if step.is_zero_approx():
			set_moving(false)
			pause_remaining = BLOCKED_PAUSE
			return
		set_moving(true)
		walker.global_position += step
		var heading := atan2(step.x, step.z)
		for model in models:
			model.rotation.y = lerp_angle(model.rotation.y, heading, minf(delta / TURN_TIME, 1.0))
		return
	arrived = waypoint_index >= route.size()
	finish_walk()


func finish_walk() -> void:
	set_moving(false)
	set_physics_process(false)
	finished.emit()
	queue_free()


func choose_step(origin: Vector3, destination: Vector3, distance: float) -> Vector3:
	if detouring:
		var detour_remaining := detour_target - origin
		if detour_remaining.length() > 0.035:
			var step := detour_remaining.limit_length(distance)
			if can_step_to(origin + step):
				return step
			detouring = false
			return Vector3.ZERO
		detouring = false

	var remaining := destination - origin
	var direct_step := remaining.limit_length(distance)
	if can_step_to(origin + direct_step):
		return direct_step
	if waypoint_index == route.size() - 1 and remaining.length() < CLEARANCE and not position_is_clear(walker, destination):
		return Vector3.ZERO

	var direction := remaining.normalized()
	for angle: float in DETOUR_ANGLES:
		var offset := direction.rotated(Vector3.UP, angle) * DETOUR_DISTANCE
		if path_is_clear(origin, offset):
			detour_target = origin + offset
			detouring = true
			return offset.limit_length(distance)
	return Vector3.ZERO


func path_is_clear(origin: Vector3, offset: Vector3) -> bool:
	for sample in range(1, 6):
		if not can_step_to(origin + offset * (sample / 5.0)):
			return false
	return true


func can_step_to(point: Vector3) -> bool:
	return walkable_floor(point) and position_is_clear(walker, point)


func walkable_floor(point: Vector3) -> bool:
	if use_entrance_sidewalk and point.z >= 3.20 and point.z <= 4.21:
		return absf(point.x) <= 5.35
	return floor_allows(point, shelving, use_stockroom)


static func floor_allows(point: Vector3, shelving: Node, use_stockroom := false) -> bool:
	if use_stockroom and point.x < -2.55 and point.x >= -4.75:
		if point.x > -3.15:
			return absf(point.z + 1.48) <= 0.31 and (shelving == null or not shelving.blocks_player(point))
		return point.z > -2.63 and point.z < -0.55
	var extra_width: float = shelving.expansion_width() if shelving != null else 0.0
	var east_edge := 2.55 + extra_width if point.z > -2.72 and point.z < 2.82 else 2.55
	if point.x < -2.55 or point.x > east_edge or point.z < -4.55 or point.z > 3.38:
		return false
	if absf(point.z - 2.94) < 0.28 and absf(point.x) > 0.53:
		return false
	if absf(point.z + 3.0) < 0.28 and (point.x < -1.67 or point.x > -0.61):
		return false
	return shelving == null or not shelving.blocks_player(point)


func crosses_obstacle(origin: Vector3, destination: Vector3) -> bool:
	var samples := maxi(1, ceili(origin.distance_to(destination) / (ROUTE_CELL * 0.5)))
	for index in range(1, samples + 1):
		if not walkable_floor(origin.lerp(destination, float(index) / samples)):
			return true
	return false


func plan_shelf_detour(origin: Vector3, destination: Vector3, avoid_walkers := false) -> Array[Vector3]:
	var blockers: Array[Vector3] = []
	if avoid_walkers:
		for other: Node3D in get_tree().get_nodes_in_group("shop_walkers"):
			if other != walker and other.is_visible_in_tree():
				blockers.append(other.global_position)
		for point in blockers:
			if destination.distance_squared_to(point) < CLEARANCE * CLEARANCE:
				return []
	var grid := AStarGrid2D.new()
	var region := ROUTE_REGION
	if shelving != null:
		region.size.x += ceili(shelving.expansion_width() / ROUTE_CELL)
	if use_entrance_sidewalk:
		region = region.merge(Rect2i(-54, 32, 109, 11))
	grid.region = region
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var cell := Vector2i(x, z)
			var point := route_point(cell, origin.y)
			grid.set_point_solid(cell, not walkable_floor(point) or near_other_walker(point, blockers))
	var start := nearest_route_cell(grid, origin)
	var goal := nearest_route_cell(grid, destination)
	if not region.has_point(start) or not region.has_point(goal):
		return []
	var path := grid.get_id_path(start, goal)
	if path.is_empty():
		return []
	var points: Array[Vector3] = []
	for cell in path:
		points.append(route_point(cell, origin.y))
	if walkable_floor(destination) and points.back().distance_to(destination) <= ROUTE_CELL * 1.45:
		points.append(destination)
	return points


func near_other_walker(point: Vector3, blockers: Array[Vector3]) -> bool:
	for other in blockers:
		if point.distance_squared_to(other) < CLEARANCE * CLEARANCE:
			return true
	return false


func nearest_route_cell(grid: AStarGrid2D, point: Vector3) -> Vector2i:
	var center := Vector2i(roundi(point.x / ROUTE_CELL), roundi(point.z / ROUTE_CELL))
	var closest := grid.region.end
	var best_distance := INF
	for z in range(center.y - 9, center.y + 10):
		for x in range(center.x - 9, center.x + 10):
			var cell := Vector2i(x, z)
			if not grid.region.has_point(cell) or grid.is_point_solid(cell):
				continue
			var distance := point.distance_squared_to(route_point(cell, point.y))
			if distance < best_distance:
				best_distance = distance
				closest = cell
	return closest


func route_point(cell: Vector2i, height: float) -> Vector3:
	return Vector3(cell.x * ROUTE_CELL, height, cell.y * ROUTE_CELL)


func set_moving(active: bool) -> void:
	if moving == active:
		return
	moving = active
	for model in models:
		play_motion(model, "Walk" if active else "Idle")
	if walker.has_meta("shopping_pet"):
		play_motion(walker.get_meta("shopping_pet"), "Walk" if active else "Idle")


static func play_motion(model: Node3D, motion_name: String) -> void:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player: AnimationPlayer = players[0]
	for clip in player.get_animation_list():
		if clip.begins_with(motion_name):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip, 0.06 if motion_name == "Drag" else 0.15)
			return
	if motion_name == "Idle" and player.is_playing():
		player.seek(0.0, true)
		player.stop(true)


static func arm_rotation_toward(rig: Skeleton3D, arm: int, parent: int, target: Vector3) -> Quaternion:
	var shoulder := rig.get_bone_global_pose(arm).origin
	var direction := (rig.to_local(target) - shoulder).normalized()
	var parent_rotation := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	return Quaternion(Vector3.DOWN, parent_rotation.inverse() * direction)


static func hand_position(rig: Skeleton3D, arm: int) -> Vector3:
	rig.force_update_all_bone_transforms()
	var hand_offset := Vector3.DOWN * rig.get_bone_rest(arm).origin.y * 0.43
	return rig.to_global(rig.get_bone_global_pose(arm) * hand_offset)


static func exchange_prop(
	model: Node3D, prop: Node3D, target: Vector3, receiving: bool,
	pickup: Signal = Signal(), on_hold: Callable = Callable()
) -> void:
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var animations := model.find_children("*", "AnimationPlayer", true, false)
	if rigs.is_empty() or animations.is_empty():
		prop.global_position = target
		prop.visible = not receiving
		if not pickup.is_null():
			on_hold.call()
			await pickup
		return
	var rig: Skeleton3D = rigs[0]
	var player: AnimationPlayer = animations[0]
	var arm := rig.find_bone("Arm.R")
	if arm == -1:
		prop.global_position = target
		prop.visible = not receiving
		if not pickup.is_null():
			on_hold.call()
			await pickup
		return
	var parent := rig.get_bone_parent(arm)
	player.seek(0.0, true)
	player.pause()
	rig.force_update_all_bone_transforms()
	var resting := rig.get_bone_pose_rotation(arm)
	var reach_target := target if pickup.is_null() else model.to_global(Vector3(-0.43, 0.97, 0.48))
	var extended := arm_rotation_toward(rig, arm, parent, reach_target)
	var prop_pitch := prop.rotation.x
	prop.show()
	var reach := model.create_tween().set_trans(Tween.TRANS_SINE)
	reach.tween_method(func(weight: float):
		rig.set_bone_pose_rotation(arm, resting.slerp(extended, weight))
		if not receiving:
			prop.global_position = hand_position(rig, arm) + Vector3.UP * 0.035
		if not pickup.is_null():
			prop.rotation.x = lerpf(prop_pitch, 0.94, weight)
	, 0.0, 1.0, 0.32)
	await reach.finished
	if not pickup.is_null():
		on_hold.call()
		await pickup
	var transfer := model.create_tween().set_trans(Tween.TRANS_SINE)
	transfer.tween_property(prop, "global_position", hand_position(rig, arm) if receiving else target, 0.18)
	if not pickup.is_null():
		transfer.parallel().tween_property(prop, "rotation:x", prop_pitch, 0.18)
	await transfer.finished
	var retract := model.create_tween().set_trans(Tween.TRANS_SINE)
	retract.tween_method(func(weight: float):
		rig.set_bone_pose_rotation(arm, extended.slerp(resting, weight))
		if receiving:
			prop.global_position = hand_position(rig, arm)
	, 0.0, 1.0, 0.28)
	await retract.finished
	prop.visible = not receiving
	play_motion(model, "Idle")
