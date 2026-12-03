class_name ShopWalk
extends Node

signal finished

const WALK_SPEED = 3.0
const TURN_TIME = 0.15
const CLEARANCE = 0.72
const DETOUR_DISTANCE = 0.85
const DETOUR_ANGLES = [1.3, -1.3, 1.85, -1.85]
const BLOCKED_PAUSE = 0.25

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


static func enter_shop(actor: Node3D, entrance: Vector3) -> void:
	while not position_is_clear(actor, entrance):
		await actor.get_tree().physics_frame
	actor.global_position = entrance
	actor.show()


static func position_is_clear(actor: Node3D, point: Vector3) -> bool:
	for other: Node3D in actor.get_tree().get_nodes_in_group("shop_walkers"):
		if other != actor and other.is_visible_in_tree() and point.distance_squared_to(other.global_position) < CLEARANCE * CLEARANCE:
			return false
	return true


func _physics_process(delta: float) -> void:
	if pause_remaining > 0.0:
		pause_remaining -= delta
		return
	var position_now := walker.global_position
	while waypoint_index < route.size():
		var destination := route[waypoint_index]
		var remaining := destination - position_now
		var distance := remaining.length()
		if not detouring and waypoint_index < route.size() - 1 and distance < 0.25:
			waypoint_index += 1
			continue
		if distance < 0.035 and position_is_clear(walker, destination):
			walker.global_position = destination
			detouring = false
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
	if use_stockroom and point.x < -2.45 and point.x >= -4.75:
		if point.x > -3.15:
			return absf(point.z + 1.48) <= 0.31 and position_is_clear(walker, point)
		return point.z > -2.63 and point.z < -0.55 and position_is_clear(walker, point)
	if point.x < -2.55 or point.x > 1.78 or point.z < -4.55 or point.z > 3.38:
		return false
	if absf(point.z - 2.94) < 0.28 and absf(point.x) > 0.53:
		return false
	if absf(point.z + 3.0) < 0.28 and (point.x < -1.67 or point.x > -0.61):
		return false
	if point.z > 0.27 and point.z < 2.82 and point.x > 1.28:
		return false
	return position_is_clear(walker, point)


func set_moving(active: bool) -> void:
	if moving == active:
		return
	moving = active
	for model in models:
		play_motion(model, "Walk" if active else "Idle")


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
