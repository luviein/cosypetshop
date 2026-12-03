@tool
extends Node3D

@export var width := 3.91
@export var height := 1.34
@export var window_count := 1
@export var panel_color := Color("#d9c6df")

const DEPTH = 0.12
const CREAM = Color("#f8e6d7")
const TRIM = Color("#fff0dc")
const FRAME = Color("#a9c6b7")


func _ready() -> void:
	var stile := 0.065
	var wainscot := minf(0.43, height * 0.58)
	var sill := maxf(wainscot + 0.09, 0.48)
	var head := height - 0.13
	var upper_base := wainscot
	part("Wainscot", Vector3(width, wainscot, DEPTH), Vector3(0, wainscot * 0.5, 0), panel_color)
	part("Baseboard", Vector3(width, 0.095, 0.032), Vector3(0, 0.0475, 0.064), CREAM)
	part("Chair rail", Vector3(width, 0.052, 0.04), Vector3(0, wainscot - 0.012, 0.067), TRIM)
	var panels := maxi(1, roundi(width / 0.57))
	for index in range(1, panels):
		var x := width * (float(index) / panels - 0.5)
		part("Panel divider", Vector3(0.018, wainscot - 0.12, 0.014),
			Vector3(x, (wainscot + 0.076) * 0.5, 0.063), panel_color.lightened(0.18))
	if window_count <= 0:
		wall_section("Upper wall", -width * 0.5, width * 0.5, upper_base, height)
		return

	var span := width / window_count
	var opening_width := minf(1.50, span * 0.66)
	wall_section("Wall below windows", -width * 0.5, width * 0.5, upper_base, sill)
	wall_section("Wall above windows", -width * 0.5, width * 0.5, head, height)
	var previous := -width * 0.5
	for index in range(window_count):
		var center := span * (index + 0.5) - width * 0.5
		var left := center - opening_width * 0.5
		var right := center + opening_width * 0.5
		wall_section("Window pier", previous, left, sill, head)
		add_window(center, opening_width, sill, head, stile)
		previous = right
	wall_section("Window pier", previous, width * 0.5, sill, head)


func add_window(center: float, opening_width: float, sill: float, head: float, stile: float) -> void:
	var opening_height := head - sill
	var middle := (head + sill) * 0.5
	for side in [-1, 1]:
		part("Window jamb", Vector3(stile, opening_height, 0.16),
			Vector3(center + side * opening_width * 0.5, middle, 0), FRAME)
	part("Window header", Vector3(opening_width + stile, stile, 0.16), Vector3(center, head, 0), FRAME)
	part("Window sill", Vector3(opening_width + 0.17, stile, 0.23), Vector3(center, sill, 0.018), TRIM)
	part("Vertical muntin", Vector3(0.032, opening_height, 0.09), Vector3(center, middle, 0), FRAME)
	part("Horizontal muntin", Vector3(opening_width, 0.032, 0.09), Vector3(center, middle, 0), FRAME)
	var glass := part("Clear glass", Vector3(opening_width, opening_height, 0.006),
		Vector3(center, middle, 0), Color(0.75, 0.90, 0.94, 0.13))
	var material: StandardMaterial3D = glass.material_override
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.22
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func wall_section(label: String, left: float, right: float, bottom: float, top: float) -> void:
	var size := Vector3(right - left, top - bottom, DEPTH)
	part(label, size, Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0), CREAM)


func part(label: String, dimensions: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	piece.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	piece.material_override = material
	piece.position = at
	add_child(piece)
	return piece
