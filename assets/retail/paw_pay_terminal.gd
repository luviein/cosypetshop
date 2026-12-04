extends Node3D

const SAGE := Color("#8E9B7D")
const BEZEL := Color("#48574A")
const LCD := Color("#CBD6B8")
const CREAM := Color("#E2CDB1")
const INK := Color("#384439")
const PAD := Color("#7C8B71")
const KEY_ROWS := [
	["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"],
	["00", "0", "Backspace"], ["Cancel", "Clear", "Confirm"],
]

var scan_zone: MeshInstance3D
var snap_point: Marker3D
var status_led: MeshInstance3D
var keys: Dictionary[String, MeshInstance3D] = {}
var key_positions: Dictionary[String, float] = {}
var key_colors: Dictionary[String, Color] = {}
var key_tweens: Dictionary[String, Tween] = {}
var mesh_cache: Dictionary[Vector4, ArrayMesh] = {}
var materials: Dictionary[Color, StandardMaterial3D] = {}
var screen_status: Label3D
var screen_amount: Label3D
var screen_caption: Label3D
var detection_sound: AudioStreamPlayer


func _ready() -> void:
	part(self, "Terminal_Stand", Vector3(0.29, 0.036, 0.59), Vector3(0, -0.027, 0.018), BEZEL, 0.035)
	part(self, "Terminal_Body", Vector3(0.32, 0.054, 0.756), Vector3(0, 0, 0), Color("#65765E"), 0.032)
	part(self, "Casing", Vector3(0.294, 0.022, 0.73), Vector3(0, 0.031, 0), SAGE, 0.024)
	letter(self, "PawPay", Vector3(0.012, 0.044, -0.337), 0.00049, Color("#F6E8CD"))
	add_paw(Vector3(-0.052, 0.044, -0.337))
	part(self, "Bezel", Vector3(0.262, 0.010, 0.154), Vector3(0, 0.045, -0.225), BEZEL, 0.018)
	part(self, "Terminal_Screen", Vector3(0.240, 0.009, 0.13), Vector3(0, 0.050, -0.225), LCD, 0.013)
	screen_status = letter(self, "", Vector3(0, 0.056, -0.264), 0.00040, INK)
	screen_amount = letter(self, "", Vector3(0, 0.056, -0.224), 0.00091, INK)
	screen_caption = letter(self, "", Vector3(0, 0.056, -0.186), 0.00045, INK)
	scan_zone = part(self, "Card_ScanZone", Vector3(0.258, 0.010, 0.086), Vector3(0, 0.047, -0.091), PAD, 0.010)
	# Three nested arcs mark the contactless target.
	for index in range(3):
		var radius := 0.006 + index * 0.004
		for segment in range(6):
			var angle := -0.80 + float(segment) * 0.32
			var spot := Vector3(cos(angle) * radius - 0.009, 0.054, -0.105 + sin(angle) * radius)
			part(self, "Contactless arc", Vector3(0.003, 0.002, 0.004), spot, Color("#F5E8CC"), 0.0015).rotation.y = -angle
	letter(self, "Tap card here", Vector3(0, 0.054, -0.070), 0.00038, Color("#F5E8CC"))
	snap_point = Marker3D.new()
	snap_point.name = "Card_SnapPoint"
	snap_point.position = Vector3(0, 0.063, -0.089)
	add_child(snap_point)
	for row in range(KEY_ROWS.size()):
		for column in range(3):
			var key: String = KEY_ROWS[row][column]
			add_key(key, Vector3((column - 1) * 0.090, 0.048, 0.002 + row * 0.073))
	part(self, "Bottom accent", Vector3(0.259, 0.004, 0.008), Vector3(0, 0.044, 0.339), BEZEL, 0.003)
	status_led = part(self, "Status_LED", Vector3(0.018, 0.005, 0.010), Vector3(0.105, 0.046, -0.337), BEZEL, 0.004)
	detection_sound = AudioStreamPlayer.new()
	detection_sound.stream = make_detection_sound()
	add_child(detection_sound)
	show_readout("TAP CUSTOMER CARD", "$0.00", "Amount payable")


func add_paw(at: Vector3) -> void:
	var ink := Color("#F6E8CD")
	part(self, "Paw pad", Vector3(0.012, 0.002, 0.009), at + Vector3(0, 0, 0.005), ink, 0.004)
	for index in range(4):
		var x := (index - 1.5) * 0.005
		var z := -0.006 + absf(x) * 0.44
		part(self, "Paw toe", Vector3(0.0045, 0.002, 0.005), at + Vector3(x, 0, z), ink, 0.002)


func add_key(key: String, at: Vector3) -> void:
	var color := CREAM
	var caption := key
	match key:
		"Backspace":
			caption = "⌫"
		"Cancel":
			caption = "×"
			color = Color("#B97873")
		"Clear":
			caption = "C"
			color = Color("#C6A35D")
		"Confirm":
			caption = "✓"
			color = Color("#5D805D")
	var cap := part(self, "Key_" + key, Vector3(0.078, 0.014, 0.060), at, color, 0.009)
	var ink := Color("#FFF4D8") if key in ["Cancel", "Clear", "Confirm"] else INK
	letter(cap, caption, Vector3(0, 0.008, 0), 0.00069, ink)
	keys[key] = cap
	key_positions[key] = at.y
	key_colors[key] = color


func press_key(key: String) -> void:
	if not keys.has(key):
		return
	var cap := keys[key]
	if key_tweens.has(key):
		key_tweens[key].kill()
	var rest := key_positions[key]
	cap.position.y = rest - 0.006
	cap.material_override = surface(key_colors[key].darkened(0.17))
	var press := create_tween()
	press.tween_property(cap, "position:y", rest, 0.12).set_trans(Tween.TRANS_SINE)
	press.tween_callback(cap.set.bind("material_override", surface(key_colors[key])))
	key_tweens[key] = press


func show_readout(status: String, amount: String, caption: String) -> void:
	screen_status.text = status
	screen_amount.text = amount
	screen_caption.text = caption


func highlight_scan(active: bool) -> void:
	scan_zone.material_override = surface(Color("#B5CB9F") if active else PAD)


func set_status(color: Color) -> void:
	status_led.material_override = surface(color)


func key_at(origin: Vector3, direction: Vector3) -> String:
	for key: String in keys:
		if hits(keys[key], origin, direction, 0.002):
			return key
	return ""


func hits(mesh: MeshInstance3D, origin: Vector3, direction: Vector3, margin: float) -> bool:
	return mesh.get_aabb().grow(margin).intersects_ray(mesh.to_local(origin), mesh.global_basis.inverse() * direction) != null


func letter(parent: Node3D, caption: String, at: Vector3, size: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 32
	label.pixel_size = size
	label.position = at
	label.rotation.x = -PI * 0.5
	label.modulate = ink
	label.outline_size = 0
	parent.add_child(label)
	return label


func part(parent: Node3D, part_name: String, size: Vector3, at: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var mesh_key := Vector4(size.x, size.y, size.z, radius)
	if not mesh_cache.has(mesh_key):
		mesh_cache[mesh_key] = rounded_part(size, radius)
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = mesh_cache[mesh_key]
	instance.material_override = surface(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance


func surface(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.roughness = 0.86
		materials[color] = material
	return materials[color]


func rounded_part(size: Vector3, radius: float) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector3Array()
	for corner in range(4):
		var angle := corner * PI * 0.5
		var center := Vector2(signf(cos(angle + PI * 0.25)), signf(sin(angle + PI * 0.25))) * (Vector2(size.x, size.z) * 0.5 - Vector2.ONE * radius)
		for step in range(5):
			var spoke := angle + step * PI / 8.0
			ring.append(Vector3(center.x + cos(spoke) * radius, size.y * 0.5, center.y + sin(spoke) * radius))
	var bevel := minf(size.y * 0.21, radius * 0.38)
	for index in range(ring.size()):
		var a := ring[index]
		var b := ring[(index + 1) % ring.size()]
		var inset_a := a * Vector3(1.0 - 2.0 * bevel / size.x, 1, 1.0 - 2.0 * bevel / size.z)
		var inset_b := b * Vector3(1.0 - 2.0 * bevel / size.x, 1, 1.0 - 2.0 * bevel / size.z)
		var edge_a := a - Vector3.UP * bevel
		var edge_b := b - Vector3.UP * bevel
		var low_a := a - Vector3.UP * size.y
		var low_b := b - Vector3.UP * size.y
		for vertex in [Vector3.UP * size.y * 0.5, inset_a, inset_b, inset_a, edge_a, edge_b,
				inset_a, edge_b, inset_b, edge_a, low_a, low_b, edge_a, low_b, edge_b]:
			mesh.add_vertex(vertex)
	mesh.generate_normals()
	return mesh.commit()


func make_detection_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var frames := int(sound.mix_rate * 0.15)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for index in range(frames):
		var time := float(index) / sound.mix_rate
		var note_time := fmod(time, 0.075)
		var envelope := minf(note_time * 180.0, 1.0) * maxf(1.0 - note_time / 0.075, 0.0)
		var frequency := 660.0 if time < 0.075 else 880.0
		samples.encode_s16(index * 2, int(sin(time * frequency * TAU) * envelope * 3000.0))
	sound.data = samples
	return sound
