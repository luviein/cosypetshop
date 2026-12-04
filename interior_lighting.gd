extends Node3D

const SWITCH_RANGE := 2.65
const LIGHT_ENERGY := 2.3
const WARM_LIGHT := Color("#FFE0AD")
const CREAM := Color("#EEE1C7")
const BRASS := Color("#937354")
const OFF_LENS := Color("#D4C9B1")

var wall_switch: Node3D
var rocker: MeshInstance3D
var indicator: StandardMaterial3D
var bulb: StandardMaterial3D
var lights: Array[OmniLight3D] = []
var enabled := false

@onready var camera: Camera3D = $"../Camera3D"
@onready var paw_pad := $"../StockOrder"


func _ready() -> void:
	add_switch()
	bulb = material(OFF_LENS)
	bulb.emission_enabled = true
	bulb.emission = WARM_LIGHT
	for fixture_position: Vector3 in [
		Vector3(-1.22, 2.57, 0.92), Vector3(1.13, 2.57, -0.94),
		Vector3(-1.35, 2.57, -5.43), Vector3(1.28, 2.57, -5.43),
	]:
		add_fixture(fixture_position)
	set_lights(false)


func _unhandled_input(event: InputEvent) -> void:
	if not camera.is_current() or paw_pad.is_open():
		return
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var origin := camera.project_ray_origin(event.position)
	var direction := camera.project_ray_normal(event.position)
	if hits_switch(origin, direction):
		set_lights(not enabled)
		get_viewport().set_input_as_handled()


func hits_switch(origin: Vector3, direction: Vector3) -> bool:
	var local_origin := wall_switch.to_local(origin)
	var local_direction := wall_switch.global_basis.inverse() * direction
	if local_origin.z <= 0.0 or local_direction.z >= -0.001:
		return false
	var distance := -local_origin.z / local_direction.z
	if distance > SWITCH_RANGE:
		return false
	var hit := local_origin + local_direction * distance
	return absf(hit.x) < 0.17 and hit.y > -0.17 and hit.y < 0.25


func add_switch() -> void:
	wall_switch = Node3D.new()
	wall_switch.name = "LightSwitch"
	add_child(wall_switch)
	wall_switch.position = Vector3(-1.43, 1.36, 2.87)
	wall_switch.rotation.y = PI
	var mount := BoxMesh.new()
	mount.size = Vector3(0.25, 0.30, 0.040)
	add_mesh(wall_switch, mount, Vector3(0, 0, 0.022), material(CREAM))
	var rocker_mesh := BoxMesh.new()
	rocker_mesh.size = Vector3(0.096, 0.132, 0.038)
	rocker = add_mesh(wall_switch, rocker_mesh, Vector3(0, -0.027, 0.057), material(BRASS))
	var indicator_mesh := BoxMesh.new()
	indicator_mesh.size = Vector3(0.055, 0.018, 0.012)
	indicator = material(OFF_LENS)
	indicator.emission_enabled = true
	add_mesh(wall_switch, indicator_mesh, Vector3(0, 0.089, 0.047), indicator)
	var title := Label3D.new()
	title.text = "Lights"
	title.font_size = 40
	title.pixel_size = 0.00125
	title.outline_size = 7
	title.modulate = CREAM
	title.outline_modulate = Color("#443629")
	wall_switch.add_child(title)
	title.position = Vector3(0, 0.204, 0.04)


func add_fixture(at: Vector3) -> void:
	var housing := CylinderMesh.new()
	housing.top_radius = 0.31
	housing.bottom_radius = 0.32
	housing.height = 0.091
	housing.radial_segments = 24
	add_mesh(self, housing, at, material(BRASS))
	var diffuser := CylinderMesh.new()
	diffuser.top_radius = 0.284
	diffuser.bottom_radius = 0.25
	diffuser.height = 0.085
	diffuser.radial_segments = 24
	add_mesh(self, diffuser, at + Vector3.DOWN * 0.056, bulb)
	var light := OmniLight3D.new()
	light.light_color = WARM_LIGHT
	light.light_cull_mask = 1
	light.omni_range = 4.65
	light.omni_attenuation = 1.35
	add_child(light)
	light.position = at + Vector3.DOWN * 0.20
	lights.append(light)


func set_lights(on: bool) -> void:
	enabled = on
	rocker.rotation.x = -0.20 if enabled else 0.20
	indicator.albedo_color = Color("#A2BC86") if enabled else OFF_LENS
	indicator.emission = Color("#AFD891") if enabled else Color("#D9A567")
	indicator.emission_energy_multiplier = 0.65 if enabled else 0.16
	bulb.albedo_color = WARM_LIGHT if enabled else OFF_LENS
	bulb.emission_energy_multiplier = 1.15 if enabled else 0.0
	for light in lights:
		light.visible = enabled
		light.light_energy = LIGHT_ENERGY if enabled else 0.0


func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	return result


func add_mesh(parent: Node3D, mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = surface
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	instance.position = at
	return instance
