extends Node3D

const LOOK_TIME := 1.35
const HEART_COLORS := [Color("#ed779d"), Color("#ffb0c5"), Color("#e891bc")]

var hit_parts: Array[MeshInstance3D] = []
var resting_eyes: Array[MeshInstance3D] = []
var happy_eyes: Array[MeshInstance3D] = []
var head: Node3D
var expression_time := 0.0
var heart_cooldown := 0.0


func _ready() -> void:
	var dog := get_parent()
	head = dog.find_children("HeadNod*", "Node3D", true, false)[0]
	for part: MeshInstance3D in dog.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(part.name)
		if part_name.begins_with("Head sculpt") or part_name.begins_with("Continuous body"):
			hit_parts.append(part)
		if part_name.begins_with("Recessed eye"):
			happy_eyes.append(make_happy_eye(part))
		if part_name.begins_with("Recessed eye") or part_name.begins_with("Upper eyelid") or "catchlight" in part_name:
			resting_eyes.append(part)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.name != &"Camera3D":
		return
	var origin := camera.project_ray_origin(event.position)
	var direction := camera.project_ray_normal(event.position)
	for part in hit_parts:
		var local_ray := part.global_basis.inverse() * direction
		var hit = part.get_aabb().grow(0.035).intersects_ray(part.to_local(origin), local_ray)
		if hit != null and origin.distance_to(part.to_global(hit)) <= 4.5:
			pet()
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	heart_cooldown = maxf(0.0, heart_cooldown - delta)
	if expression_time <= 0.0:
		return
	expression_time -= delta
	if expression_time <= 0.0:
		show_happy_eyes(false)


func pet() -> void:
	expression_time = LOOK_TIME
	show_happy_eyes(true)
	if heart_cooldown > 0.0:
		return
	heart_cooldown = 0.36
	for index in range(HEART_COLORS.size()):
		float_heart(index)


func show_happy_eyes(active: bool) -> void:
	for eye in resting_eyes:
		eye.visible = not active
	for eye in happy_eyes:
		eye.visible = active


func make_happy_eye(open_eye: MeshInstance3D) -> MeshInstance3D:
	var bounds := open_eye.get_aabb()
	var middle := bounds.get_center()
	var width := bounds.size.x * 0.43
	var height := bounds.size.y * 0.26
	var front := bounds.end.z + 0.006
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(25):
		var u := index / 12.0 - 1.0
		var x := middle.x + u * width
		var y := middle.y - height * 0.30 + height * (1.0 - u * u)
		var thickness := 0.009 * sqrt(maxf(0.0, 1.0 - pow(absf(u), 6.0)))
		strip.surface_add_vertex(Vector3(x, y - thickness, front))
		strip.surface_add_vertex(Vector3(x, y + thickness, front))
	strip.surface_end()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#42261d")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var arch := MeshInstance3D.new()
	arch.name = "Happy closed eye"
	arch.mesh = strip
	arch.material_override = material
	arch.transform = open_eye.transform
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	open_eye.get_parent().add_child(arch)
	arch.hide()
	return arch


func float_heart(index: int) -> void:
	var heart := Label3D.new()
	heart.text = "♥"
	heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	heart.font_size = 32
	heart.pixel_size = 0.009
	heart.modulate = HEART_COLORS[index]
	heart.outline_size = 4
	heart.outline_modulate = Color("#fff1ee")
	heart.position = Vector3((index - 1) * 0.25, 0.98, 0.28)
	heart.scale = Vector3.ONE * 0.18
	head.add_child(heart)
	var spread := Vector3((index - 1) * 0.16, 0.67 + index * 0.08, 0)
	var rise := heart.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_property(heart, "position", heart.position + spread, 0.95).set_delay(index * 0.11)
	rise.tween_property(heart, "scale", Vector3.ONE * (0.86 + index * 0.10), 0.20).set_delay(index * 0.11)
	rise.tween_property(heart, "modulate:a", 0.0, 0.34).set_delay(0.60 + index * 0.11)
	rise.tween_property(heart, "outline_modulate:a", 0.0, 0.34).set_delay(0.60 + index * 0.11)
	rise.chain().tween_callback(heart.queue_free)
