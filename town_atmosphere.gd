extends Node3D

const SKY_SHADER := preload("res://assets/interior/town_sky.gdshader")
const CLOUD_SHADER := preload("res://assets/interior/town_cloud.gdshader")
const TimeControls := preload("res://town_time_controls.gd")
const TOWN_LAYER := 1 << 18
const DAY := [Color("#83B2CC"), Color("#B3D4DB"), Color("#EADCC4"), Color("#F7DDA4"), 0.80, 0.70, 0.0]
# Hour, zenith, lower sky, horizon, sunlight, sun energy, ambient energy, night visibility.
const PALETTES := [
	[0.0, Color("#253455"), Color("#344865"), Color("#596275"), Color("#A8B9E1"), 0.16, 0.38, 1.0],
	[4.8, Color("#253455"), Color("#344865"), Color("#596275"), Color("#A8B9E1"), 0.16, 0.38, 1.0],
	[6.1, Color("#718AB1"), Color("#ACB6CD"), Color("#EBC2A4"), Color("#FFD0A2"), 0.58, 0.56, 0.12],
	[8.4] + DAY,
	[15.9] + DAY,
	[17.5, Color("#819FC4"), Color("#BBC8CE"), Color("#EBC49D"), Color("#FFCC95"), 0.78, 0.62, 0.0],
	[18.7, Color("#666F9D"), Color("#A597BA"), Color("#E5A893"), Color("#F7B299"), 0.44, 0.52, 0.18],
	[20.1, Color("#253455"), Color("#344865"), Color("#596275"), Color("#A8B9E1"), 0.16, 0.38, 1.0],
	[24.0, Color("#253455"), Color("#344865"), Color("#596275"), Color("#A8B9E1"), 0.16, 0.38, 1.0],
]
const CLOUD_SHAPES := [
	[Vector4(-1.1, -0.20, 0.0, 1.00), Vector4(-0.25, 0.15, 0.05, 1.38), Vector4(0.72, -0.06, -0.12, 1.09), Vector4(1.44, -0.24, 0.15, 0.78)],
	[Vector4(-0.98, -0.20, 0.04, 0.88), Vector4(-0.31, 0.03, 0.04, 1.12), Vector4(0.38, 0.35, -0.09, 1.42), Vector4(1.23, -0.15, 0.04, 0.93)],
	[Vector4(-1.38, -0.25, 0.08, 0.80), Vector4(-0.63, 0.06, -0.13, 1.23), Vector4(0.20, 0.02, 0.11, 1.19), Vector4(1.02, -0.15, -0.04, 0.94), Vector4(1.64, -0.27, 0.10, 0.65)],
	[Vector4(-0.75, -0.17, 0.12, 0.93), Vector4(-0.12, 0.26, -0.14, 1.38), Vector4(0.59, 0.02, 0.13, 1.04)],
	[Vector4(-1.20, -0.21, -0.02, 0.92), Vector4(-0.51, 0.13, 0.03, 1.24), Vector4(0.24, 0.32, -0.18, 1.39), Vector4(0.55, -0.20, 0.37, 1.07), Vector4(1.34, -0.17, -0.13, 0.92)],
]
const RIDGE_RADII := [58.0, 86.0, 124.0]
const RIDGE_COLORS := [Color("#869A79"), Color("#92A798"), Color("#A3B6B4")]
const TREE_COLORS := [Color("#718967"), Color("#809997"), Color("#97ADB0")]

var sky_material := ShaderMaterial.new()
var cloud_material := ShaderMaterial.new()
var clouds: Array[MeshInstance3D] = []
var environment: Environment
var sunlight: DirectionalLight3D
var daylight_basis: Basis
var last_sky: Array = []
var last_night := -1.0

@onready var town := get_parent()
@onready var desk := get_node("../../DaycareDesk")
@onready var paw_pad := get_node_or_null("../../StockOrder")


func _ready() -> void:
	var world := get_node("../../WorldEnvironment") as WorldEnvironment
	environment = world.environment.duplicate() as Environment
	world.environment = environment
	sunlight = get_node("../../DirectionalLight3D") as DirectionalLight3D
	daylight_basis = sunlight.basis
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky_material.shader = SKY_SHADER
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.fog_enabled = true
	environment.fog_density = 0.0024
	environment.fog_sky_affect = 0.0
	build_landscape()
	build_clouds()
	apply_time(desk.shop_time_minutes())
	if OS.is_debug_build():
		var controls := TimeControls.new()
		controls.name = "TownTimeControls"
		controls.desk = desk
		get_parent().get_parent().add_child.call_deferred(controls)


func _process(delta: float) -> void:
	apply_time(desk.shop_time_minutes())
	if paw_pad != null and paw_pad.reduce_motion:
		return
	for index in range(clouds.size()):
		var cloud := clouds[index]
		cloud.position.x += delta * (0.085 + 0.025 * (index % 4))
		cloud.position.z += delta * 0.017
		if cloud.position.x > 145.0:
			cloud.position.x -= 290.0
		if cloud.position.z > 112.0:
			cloud.position.z -= 224.0


func apply_time(minutes: float) -> void:
	var hour := fposmod(minutes, 1440.0) / 60.0
	var index := 0
	while hour >= PALETTES[index + 1][0]:
		index += 1
	var first: Array = PALETTES[index]
	var next: Array = PALETTES[index + 1]
	var blend := smoothstep(float(first[0]), float(next[0]), hour)
	var zenith: Color = first[1].lerp(next[1], blend)
	var lower: Color = first[2].lerp(next[2], blend)
	var horizon: Color = first[3].lerp(next[3], blend)
	var sun_color: Color = first[4].lerp(next[4], blend)
	var night := lerpf(first[7], next[7], blend)
	var sky_colors := [zenith, lower, horizon]
	if sky_colors != last_sky:
		sky_material.set_shader_parameter("zenith", zenith)
		sky_material.set_shader_parameter("lower_sky", lower)
		sky_material.set_shader_parameter("horizon", horizon)
		last_sky = sky_colors
	if night != last_night:
		sky_material.set_shader_parameter("night_amount", night)
		last_night = night
	environment.ambient_light_energy = lerpf(first[6], next[6], blend)
	environment.ambient_light_color = Color("#F8EEDE").lerp(Color("#CCD9F0"), night)
	environment.fog_light_color = horizon.lerp(lower, 0.43)
	sunlight.light_color = Color.WHITE.lerp(sun_color, 0.55)
	sunlight.light_energy = lerpf(first[5], next[5], blend)
	var sweep := clampf((hour - 12.0) / 7.0, -1.0, 1.0)
	sunlight.basis = daylight_basis.rotated(Vector3.UP, sweep * 0.65 * (1.0 - night))
	cloud_material.set_shader_parameter("cloud_top", Color("#F5EDDF").lerp(sun_color, 0.13).lerp(Color("#64738E"), night))
	cloud_material.set_shader_parameter("cloud_base", Color("#CCDADB").lerp(horizon, 0.18).lerp(Color("#39485F"), night))
	town.set_night_glow(smoothstep(0.06, 0.70, night))


func build_clouds() -> void:
	cloud_material.shader = CLOUD_SHADER
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 11
	var shapes: Array[ArrayMesh] = []
	for profile in CLOUD_SHAPES:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for puff: Vector4 in profile:
			var proportions := Vector3(1.25, 0.95, 1.05) * puff.w
			surface.append_from(sphere, 0, Transform3D(Basis.from_scale(proportions), Vector3(puff.x, puff.y, puff.z)))
		var arrays := surface.commit_to_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in range(vertices.size()):
			var point := vertices[index]
			if point.y < -0.48:
				point.y = -0.48 + (point.y + 0.48) * 0.18
				vertices[index] = point
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		shapes.append(mesh)
	for index in range(23):
		var angle := index * 2.399963 + 0.55
		var high_cloud := index >= 17
		var radius := 14.0 + float((index * 5) % 15) if high_cloud else 28.0 + float((index * 23) % 57)
		var height := 25.0 + float((index * 7) % 13) if high_cloud else 8.0 + float((index * 13) % 23)
		var size := (1.46 + float((index * 7) % 9) * 0.16) * (0.88 + radius * 0.017)
		var cloud := add_mesh(shapes[index % shapes.size()], cloud_material)
		cloud.position = Vector3(cos(angle) * radius, height, sin(angle) * radius)
		cloud.rotation.y = -angle - PI * 0.5 + sin(index * 7.4) * 0.38
		cloud.scale = Vector3.ONE * size
		clouds.append(cloud)


func build_landscape() -> void:
	var ground := CylinderMesh.new()
	ground.top_radius = 150.0
	ground.bottom_radius = 150.0
	ground.height = 0.12
	ground.radial_segments = 48
	add_mesh(ground, scenery_material(Color("#A0A589"))).position.y = -0.32
	for band in range(RIDGE_RADII.size()):
		var radius: float = RIDGE_RADII[band]
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for step in range(72):
			var angle := step * TAU / 72.0
			var next := (step + 1) * TAU / 72.0
			var inner := polar_point(angle, radius - 24.0, -0.27)
			var inner_next := polar_point(next, radius - 24.0, -0.27)
			var ridge := polar_point(angle, radius, ridge_height(angle, band))
			var ridge_next := polar_point(next, radius, ridge_height(next, band))
			var outer := polar_point(angle, radius + 23.0, -0.27)
			var outer_next := polar_point(next, radius + 23.0, -0.27)
			for vertex in [inner, ridge, ridge_next, inner, ridge_next, inner_next,
					ridge, outer, outer_next, ridge, outer_next, ridge_next]:
				surface.add_vertex(vertex)
		surface.generate_normals()
		add_mesh(surface.commit(), scenery_material(RIDGE_COLORS[band]))
		add_tree_line(band, radius)


func add_tree_line(band: int, radius: float) -> void:
	var crown := CylinderMesh.new()
	crown.top_radius = 0.13
	crown.bottom_radius = 0.53
	crown.height = 2.35
	crown.radial_segments = 6
	var count := 62
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = crown
	trees.instance_count = count * 2
	for index in range(count):
		var angle := (index + 0.34 * sin(index * 13.7 + band)) * TAU / count
		var size := 0.55 + (0.5 + 0.5 * sin(index * 6.73 + band * 3.0)) * 0.68
		var at := polar_point(angle, radius - 0.7, ridge_height(angle, band) - 0.16)
		var basis := Basis.from_scale(Vector3.ONE * size)
		trees.set_instance_transform(index * 2, Transform3D(basis, at + Vector3.UP * size * 0.70))
		trees.set_instance_transform(index * 2 + 1, Transform3D(basis.scaled(Vector3(0.81, 0.79, 0.81)), at + Vector3.UP * size * 1.42))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = trees
	instance.material_override = scenery_material(TREE_COLORS[band])
	instance.layers = TOWN_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func ridge_height(angle: float, band: int) -> float:
	var phase := band * 1.8
	return 4.0 + band * 2.9 + sin(angle * 4.0 + phase) * (1.7 + band * 0.65) + sin(angle * 7.0 - phase) * 1.1


func polar_point(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


func scenery_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


func add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.layers = TOWN_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
