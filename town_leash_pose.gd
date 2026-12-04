extends SkeletonModifier3D

const SEGMENTS := 9
const RADIUS := 0.011
const GRIP_RADIUS := 0.032

var shoulder := -1
var elbow := -1
var forearm_length := 0.0
var handle: Node3D
var collar_socket: Node3D
var segments: Array[MeshInstance3D] = []
var phase := 0.0


func prepare(rig: Skeleton3D, character: Node3D) -> bool:
	shoulder = rig.find_bone("Arm.L")
	if shoulder < 0:
		return false
	var length := rig.get_bone_rest(shoulder).origin.y * 0.52
	var elbow_offset := Vector3.DOWN * length * 0.48
	forearm_length = length * 0.39
	for visual in character.find_children("*", "MeshInstance3D", true, false):
		if visual.skin == null:
			continue
		var arm_bind := find_shoulder_bind(visual.skin)
		if arm_bind < 0:
			continue
		if elbow < 0:
			elbow = rig.get_bone_count()
			rig.add_bone("LeashForearm")
			rig.set_bone_parent(elbow, shoulder)
			rig.set_bone_rest(elbow, Transform3D(Basis.IDENTITY, elbow_offset))
			rig.reset_bone_pose(elbow)
		add_forearm_skin(visual, arm_bind, elbow_offset)
	return elbow >= 0


func find_shoulder_bind(skin: Skin) -> int:
	for index in range(skin.get_bind_count()):
		if skin.get_bind_name(index) == &"Arm.L" or skin.get_bind_bone(index) == shoulder:
			return index
	return -1


func add_forearm_skin(visual: MeshInstance3D, arm_bind: int, offset: Vector3) -> void:
	# The imported arm has one joint. Split its weights around the elbow on this walker.
	var skin := visual.skin.duplicate() as Skin
	var elbow_bind := skin.get_bind_count()
	var arm_bind_pose := skin.get_bind_pose(arm_bind)
	skin.add_named_bind("LeashForearm", Transform3D(Basis.IDENTITY, -offset) * arm_bind_pose)
	var original := visual.mesh as ArrayMesh
	var bent := ArrayMesh.new()
	for surface in range(original.get_surface_count()):
		var arrays := original.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var flags := 0
		if not bones.is_empty():
			var stride := bones.size() / vertices.size()
			if stride == 8:
				flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			for index in range(vertices.size()):
				var y := (arm_bind_pose * vertices[index]).y
				var amount := 1.0 - smoothstep(offset.y - 0.047, offset.y + 0.047, y)
				if amount <= 0:
					continue
				var arm_slot := -1
				var spare := -1
				for slot in range(index * stride, (index + 1) * stride):
					if weights[slot] <= 0.00001:
						spare = slot
					elif bones[slot] == arm_bind:
						arm_slot = slot
				if arm_slot < 0:
					continue
				if amount >= 0.999 or (spare < 0 and amount >= 0.5):
					bones[arm_slot] = elbow_bind
				elif spare >= 0:
					bones[spare] = elbow_bind
					weights[spare] = weights[arm_slot] * amount
					weights[arm_slot] -= weights[spare]
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		bent.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, [], {}, flags)
		bent.surface_set_material(surface, original.surface_get_material(surface))
	visual.mesh = bent
	visual.skin = skin


func _process_modification() -> void:
	var rig := get_skeleton()
	var swing := sin(phase)
	rig.set_bone_pose_rotation(shoulder, Quaternion(Vector3.RIGHT, deg_to_rad(-22.0 + 3.0 * swing)) * Quaternion(Vector3.BACK, 0.15))
	rig.set_bone_pose_rotation(elbow, Quaternion(Vector3.RIGHT, deg_to_rad(-48.0 - 4.0 * swing)))
	var hand_pose := rig.global_transform * rig.get_bone_global_pose(elbow)
	hand_pose.origin = hand_pose * Vector3(0, -forearm_length, 0.015)
	handle.global_transform = hand_pose.rotated_local(Vector3.RIGHT, PI / 4.0)
	update_curve(handle.to_global(Vector3.BACK * GRIP_RADIUS), collar_socket.global_position)


func update_curve(start: Vector3, end: Vector3) -> void:
	var distance := start.distance_to(end)
	var sag := lerpf(0.14, 0.035, clampf((distance - 0.32) / 0.48, 0.0, 1.0))
	var tangent_in := start.lerp(end, 0.30) - Vector3.UP * sag
	var tangent_out := start.lerp(end, 0.74) - Vector3.UP * sag
	var previous := start
	for index in range(segments.size()):
		var next := start.bezier_interpolate(tangent_in, tangent_out, end, float(index + 1) / segments.size())
		var segment := segments[index]
		var direction := (next - previous).normalized()
		segment.global_position = (previous + next) * 0.5
		segment.global_basis = Basis(Quaternion(Vector3.UP, direction)).scaled_local(Vector3(1, previous.distance_to(next) + 0.004, 1))
		previous = next
