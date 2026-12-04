extends Node3D

const TOWN_LAYER := 1 << 18
const PAVEMENT := Color("#D6BE9F")
const CURB := Color("#DFCCB0")
const ASPHALT := Color("#858780")
const MARKING := Color("#C5BFA7")
const CREAM := Color("#F0DFC2")
const GLASS := Color("#789799")
const COCOA := Color("#69574E")
const SAGE := Color("#849375")
const MAPLE := Color("#BD956C")
const LILAC := Color("#AD8D9F")
const TEAL := Color("#7E9C9C")
const WOOD := Color("#78604D")
const FOLIAGE := Color("#687E58")
const ROAD_WIDTH := 4.25
const PAVING_SHADER := preload("res://assets/interior/shop_floor.gdshader")
const LeashPose := preload("res://town_leash_pose.gd")
const Atmosphere := preload("res://town_atmosphere.gd")
const SPHERE := preload("res://assets/interior/town_ellipsoid.tres")
const VEHICLE_COLORS := [
	Color("#B9766D"), Color("#789995"), Color("#C8A06D"),
	Color("#8189A5"), Color("#8E9A76"),
]
const PEDESTRIANS := [
	preload("res://assets/characters/owner_blue.glb"),
	preload("res://assets/characters/owner_lavender.glb"),
	preload("res://assets/characters/shopper_sage.glb"),
	preload("res://assets/characters/shoppers/mina_lim.glb"),
	preload("res://assets/characters/shoppers/omar_aziz.glb"),
	preload("res://assets/characters/shoppers/irene_dubois.glb"),
]
const DOGS := [
	preload("res://assets/characters/puppy_apricot.glb"),
	preload("res://assets/characters/puppy_cocoa.glb"),
]

class Passerby:
	var model: Node3D
	var start: Vector3
	var end: Vector3
	var progress := 0.0
	var speed := 0.0
	var pause := 0.0
	var vehicle := false
	var delivery_van := false
	var leash_pose: LeashPose

var rng := RandomNumberGenerator.new()
var materials: Dictionary[Color, StandardMaterial3D] = {}
var box_meshes: Dictionary[Vector3, BoxMesh] = {}
var cylinder_meshes: Dictionary[Vector2, CylinderMesh] = {}
var rounded_meshes: Dictionary[Vector4, ArrayMesh] = {}
var compact_shell: ArrayMesh
var compact_windows: ArrayMesh
var paving: ShaderMaterial
var contact_material: ShaderMaterial
var passers: Array[Passerby] = []
var window_materials: Dictionary[Color, StandardMaterial3D] = {}
var lamp_material: StandardMaterial3D
var street_lights: Array[OmniLight3D] = []


func _ready() -> void:
	rng.randomize()
	paving = ShaderMaterial.new()
	paving.shader = PAVING_SHADER
	paving.set_shader_parameter("base_tone", PAVEMENT)
	paving.set_shader_parameter("accent_tone", Color("#CBB296"))
	paving.set_shader_parameter("seam_tone", Color("#BAA289"))
	paving.set_shader_parameter("unit_size", Vector2(0.52, 0.28))
	paving.set_shader_parameter("plank_layout", true)
	var contact_shader := Shader.new()
	contact_shader.code = "shader_type spatial; render_mode unshaded, shadows_disabled, depth_draw_never; void fragment() { ALBEDO = vec3(0.31, 0.24, 0.18); ALPHA = (1.0 - smoothstep(0.16, 0.5, length(UV - vec2(0.5)))) * 0.25; }"
	contact_material = ShaderMaterial.new()
	contact_material.shader = contact_shader
	build_streets()
	build_storefronts()
	var atmosphere := Atmosphere.new()
	atmosphere.name = "TownAtmosphere"
	add_child(atmosphere)
	add_traffic(Vector3(-8.1, 0, -23), Vector3(-8.1, 0, 23))
	add_traffic(Vector3(-10.0, 0, 23), Vector3(-10.0, 0, -23))
	add_traffic(Vector3(-6.3, 0, 7.75), Vector3(28, 0, 7.75))
	add_traffic(Vector3(28, 0, 5.85), Vector3(-6.3, 0, 5.85))
	add_traffic(Vector3(-6.3, 0, -10.75), Vector3(28, 0, -10.75))
	add_traffic(Vector3(28, 0, -12.65), Vector3(-6.3, 0, -12.65))
	add_footpath(Vector3(-6.1, 0.08, -8.65), Vector3(-6.1, 0.08, 3.7))
	add_footpath(Vector3(-12.3, 0.08, 20), Vector3(-12.3, 0.08, -20))
	add_footpath(Vector3(-5.4, 0.08, 4.15), Vector3(24, 0.08, 4.15))
	add_footpath(Vector3(24, 0.08, 9.5), Vector3(-5.4, 0.08, 9.5))
	add_footpath(Vector3(-5.4, 0.08, -8.9), Vector3(24, 0.08, -8.9))
	add_footpath(Vector3(24, 0.08, -14.65), Vector3(-5.4, 0.08, -14.65))


func build_streets() -> void:
	box(self, Vector3(66, 0.16, 58), Vector3(0, -0.19, 0), Color("#A4A98A"))
	box(self, Vector3(14.35, 0.14, 13.8), Vector3(0.575, -0.012, -2.45), PAVEMENT)
	box(self, Vector3(ROAD_WIDTH, 0.08, 50), Vector3(-9.05, -0.048, 0), ASPHALT)
	for z in [6.8, -11.7]:
		box(self, Vector3(41.05, 0.08, ROAD_WIDTH), Vector3(9.475, -0.047, z), ASPHALT)
		for side in [-1.0, 1.0]:
			var far_side: bool = (z > 0 and side > 0) or (z < 0 and side < 0)
			var walk_width := 2.70 if far_side else 1.55
			box(self, Vector3(36.5, 0.14, walk_width), Vector3(11.75, -0.01, z + side * (ROAD_WIDTH * 0.5 + walk_width * 0.5)), PAVEMENT)
			add_kerb(Vector3(11.75, 0, z + side * 2.19), 36.5, false)
		for x in range(-4, 30, 3):
			box(self, Vector3(1.35, 0.01, 0.065), Vector3(x, 0.0, z), MARKING)
	add_kerb(Vector3(-11.24, 0, 0), 50.0, true)
	for span in [Vector2(-25, -13.825), Vector2(-9.575, 4.675), Vector2(8.925, 25)]:
		add_kerb(Vector3(-6.86, 0, (span.y + span.x) * 0.5), span.y - span.x, true)
	box(self, Vector3(3.48, 0.14, 50), Vector3(-12.915, -0.01, 0), PAVEMENT)
	for z in range(-23, 24, 3):
		if absf(z - 6.8) > 2.8 and absf(z + 11.7) > 2.8:
			box(self, Vector3(0.065, 0.01, 1.4), Vector3(-9.05, 0, z), MARKING)
	for offset in range(7):
		box(self, Vector3(0.25, 0.012, 1.18), Vector3(-10.7 + offset * 0.55, 0.0, 1.8), MARKING)
		box(self, Vector3(1.20, 0.012, 0.24), Vector3(0, 0.0, 5.05 + offset * 0.58), MARKING)


func add_kerb(at: Vector3, length: float, vertical: bool) -> void:
	var lower := Vector3(0.15, 0.085, length) if vertical else Vector3(length, 0.085, 0.15)
	var cap := Vector3(0.125, 0.025, length) if vertical else Vector3(length, 0.025, 0.125)
	box(self, lower, at + Vector3.UP * 0.025, CURB.darkened(0.12))
	box(self, cap, at + Vector3.UP * 0.071, CURB)


func build_storefronts() -> void:
	var west := [
		["The Daily Sprout", "grocer", Color("#929A6E"), MAPLE, "flat", 3.15],
		["Petal & Stem", "florist", Color("#B78A93"), FOLIAGE, "gable", 3.80],
		["Maple Town Hall", "hall", Color("#C3AD8C"), FOLIAGE, "tower", 3.80],
		["Paws & Claws", "vet", Color("#819DAE"), TEAL.darkened(0.22), "flat", 3.05],
	]
	var south := [
		["Maple Books", "books", MAPLE, TEAL.darkened(0.13), "gable", 4.24],
		["Sunday Cafe", "cafe", SAGE, MAPLE.darkened(0.10), "gable", 4.06],
		["Scoop There It Is", "ice_cream", Color("#A59AB9"), Color("#B97E8C"), "arched", 3.18],
		["Corner Bakery", "bakery", Color("#C99184"), Color("#9E645E"), "gable", 3.58],
		["Snail Mail", "post", Color("#B77E69"), WOOD, "gable", 3.38],
	]
	var north := [
		["Rooting for You", "garden", Color("#7E967D"), MAPLE, "greenhouse", 3.30],
		["Little Wonders", "toys", Color("#729B96"), Color("#C3A16D"), "flat", 3.46],
		["Sew & Tell", "boutique", Color("#A4899E"), WOOD, "gable", 4.00],
		["Kiln & Kind", "pottery", Color("#B89278"), WOOD, "gable", 3.25],
	]
	for index in range(west.size()):
		build_shop(Vector3(-14.45, 0.06, -12.6 + index * 8.25), PI * 0.5, west[index])
	for index in range(south.size()):
		build_shop(Vector3(-3.7 + index * 7.4, 0.06, 11.45), PI, south[index])
	for index in range(north.size()):
		build_shop(Vector3(-3.7 + index * 7.4, 0.06, -16.45), 0, north[index])
	for position in [
		Vector3(-3.68, 0.06, 0.54), Vector3(-4.65, 0.06, -7.0),
		Vector3(0, 0.06, 10.76), Vector3(7.4, 0.06, 10.76), Vector3(14.8, 0.06, 10.76),
		Vector3(-3.6, 0.06, -8.05), Vector3(3.1, 0.06, -8.05), Vector3(8.7, 0.06, -8.05),
	]:
		add_tree(position)
	for position in [Vector3(-5.02, 0.06, 0.80), Vector3(6.52, 0.06, 10.70), Vector3(0.2, 0.06, -8.05)]:
		add_lamp(position)
	add_bench(Vector3(16.05, 0.06, 10.85), PI)
	add_bench(Vector3(2.1, 0.06, -8.04), PI)
	add_bicycle(Vector3(-4.64, 0.06, 2.25), PI * 0.5)
	for position in [Vector3(-4.53, 0.06, -7), Vector3(-3.6, 0.06, -8.05), Vector3(8.7, 0.06, -8.05)]:
		box(self, Vector3(1.25, 0.026, 0.94), position, FOLIAGE)
	for index in range(8):
		var x := -3.6 + index * 1.32
		var leaf := box(self, Vector3(0.09, 0.007, 0.053), Vector3(x, 0.067, -8.15 + sin(index) * 0.19), MAPLE.darkened(0.12))
		leaf.rotation.y = index * 1.8


func build_shop(at: Vector3, yaw: float, profile: Array) -> void:
	var title: String = profile[0]
	var kind: String = profile[1]
	var paint: Color = profile[2]
	var accent: Color = profile[3]
	var roofline: String = profile[4]
	var height: float = profile[5]
	var shop := Node3D.new()
	shop.name = title.replace(" ", "")
	shop.set_meta("building_kind", kind)
	add_child(shop)
	shop.position = at
	shop.rotation.y = yaw
	var cafe := kind == "cafe"
	var bookshop := kind == "books"
	var florist := kind == "florist"
	var greenhouse := roofline == "greenhouse"
	var storefront_color := paint.lightened(0.22) if greenhouse else paint
	var window_size := Vector2(2.14, 1.54) if greenhouse else Vector2(1.62, 1.46 if bookshop else 1.21)
	var window_center := Vector2(1.79, 1.14)
	if kind != "vet":
		build_recessed_storefront(shop, height, storefront_color, window_center, window_size)
	else:
		box(shop, Vector3(6.25, height, 3.8), Vector3(0, height * 0.5, -1.9), storefront_color)
	build_roof(shop, roofline, height, paint, accent)
	box(shop, Vector3(6.46, 0.15, 4), Vector3(0, height - 0.24, -1.9), CREAM)
	box(shop, Vector3(6.3, 0.25, 3.85), Vector3(0, 0.14, -1.9), paint.darkened(0.16))
	for side in [-1.0, 1.0]:
		var edge := box(shop, Vector3(0.10, height - 0.29, 0.10),
			Vector3(side * 3.10, (height - 0.21) * 0.5, 0.011), paint.lightened(0.12))
		edge.rotation.y = PI * 0.25
	contact_shadow(shop, Vector3(6.60, 0.01, 1.8), Vector3(0, 0.015, 0.24))
	var upper_positions := [-1.81, 1.81] if height >= 3.45 else []
	for x in upper_positions:
		var upper := Vector3(x, height - 0.82, 0.045)
		if cafe or kind == "hall":
			arched_window(shop, upper)
		else:
			glazed_panel(shop, upper, Vector2(0.86, 1.13 if bookshop else 0.90))
		if cafe or florist or bookshop:
			var sill := -0.40 if cafe else (-0.565 if bookshop else -0.45)
			flower_box(shop, upper + Vector3(0, sill - 0.23, 0.16), 0.98, accent)
	for x in [-window_center.x, window_center.x]:
		var window := Vector3(x, window_center.y, 0.05)
		if kind == "vet":
			arched_window(shop, window)
			continue
		add_recessed_window(shop, window, window_size)
		var display := window + Vector3(0, -window_size.y * 0.5 + 0.22, -0.33)
		if bookshop:
			add_window_books(shop, display)
		elif cafe:
			for side in [-1.0, 1.0]:
				box(shop, Vector3(0.24, 0.96, 0.045), window + Vector3(side * 0.61, 0.05, -0.12), CREAM.darkened(0.14))
		elif florist:
			flower_box(shop, display - Vector3.UP * 0.12, 1.18, SAGE)
		else:
			add_window_display(shop, kind, display)
	box(shop, Vector3(1.25, 2.02, 0.14), Vector3(0, 1.0, 0.045), CREAM)
	box(shop, Vector3(1.10, 1.96, 0.12), Vector3(0, 0.98, 0.087), WOOD if bookshop else accent.darkened(0.18))
	glazed_panel(shop, Vector3(0, 1.31, 0.144), Vector2(0.77, 1.10))
	box(shop, Vector3(0.09, 0.09, 0.10), Vector3(0.38, 0.84, 0.18), CREAM)
	var stripe_count := 10 if cafe else (14 if florist else 12)
	var stripe_width := (4.8 if bookshop else 5.78) / stripe_count
	var awning_depth := 0.56 if bookshop else 0.76
	var has_awning := kind not in ["hall", "vet", "post", "garden"]
	for index in range(stripe_count if has_awning else 0):
		var color := accent if index % 2 == 0 else CREAM
		var stripe := box(shop, Vector3(stripe_width, 0.07, awning_depth), Vector3((index + 0.5 - stripe_count * 0.5) * stripe_width, 2.15, awning_depth * 0.47), color)
		stripe.rotation.x = 0.35 if cafe else 0.22
		box(shop, Vector3(stripe_width, 0.10 if bookshop else 0.15, 0.06), Vector3(stripe.position.x, 2.006, awning_depth * 0.92), color)
	box(shop, Vector3(3.12, 0.42, 0.08), Vector3(0, 2.52, 0.075), CREAM)
	town_label(shop, title, Vector3(0, 2.52, 0.126), 0.006, COCOA)
	if cafe or bookshop or florist:
		hanging_sign(shop, cafe, bookshop, accent)
	if cafe:
		add_cafe_seating(shop, Vector3(-1.85, 0, 0.75))
	elif bookshop:
		chalkboard(shop, "BOOKS", Vector3(-2.16, 0, 0.70))
	elif florist:
		flower_box(shop, Vector3(-2.03, 0.14, 0.48), 1.32, WOOD)
	else:
		add_shop_details(shop, kind, accent)
	batch_storefront(shop)


func build_roof(shop: Node3D, roofline: String, height: float, paint: Color, accent: Color) -> void:
	match roofline:
		"gable", "greenhouse":
			var rise := 1.05 if roofline == "greenhouse" else 0.76
			roof_prism(shop, Vector3(6.54, rise, 4.04), Vector3(0, height + rise * 0.48, -1.9),
				GLASS.lightened(0.22) if roofline == "greenhouse" else accent.darkened(0.34))
			if roofline == "greenhouse":
				for x in [-2.05, -1.05, 0.0, 1.05, 2.05]:
					var top := height + rise * (1.0 - absf(x) / 3.27)
					rod(shop, Vector3(x, height - 0.07, 0.13), Vector3(x, top, 0.13), 0.031, paint.darkened(0.27))
				for sign_x in [-1.0, 1.0]:
					rod(shop, Vector3(0, height + rise, 0.15), Vector3(sign_x * 3.26, height, 0.15), 0.048, paint.darkened(0.27))
		"arched":
			var canopy := cylinder(shop, 1.0, 4.04, Vector3(0, height + 0.49, -1.9), paint.darkened(0.23))
			canopy.rotation.x = PI * 0.5
			canopy.scale = Vector3(3.24, 1.0, 0.76)
		_:
			box(shop, Vector3(6.45, 0.19, 3.94), Vector3(0, height, -1.9), accent.darkened(0.25))
	if roofline == "tower":
		box(shop, Vector3(1.78, 1.99, 1.75), Vector3(0, height + 0.69, -0.31), paint.lightened(0.13))
		roof_prism(shop, Vector3(2.02, 1.02, 1.98), Vector3(0, height + 2.15, -0.31), FOLIAGE.darkened(0.22))
		var at := Vector3(0, height + 0.95, 0.59)
		round_emblem(shop, at, 0.53, WOOD)
		round_emblem(shop, at + Vector3(0, 0, 0.047), 0.44, CREAM)
		rod(shop, at + Vector3(0, 0, 0.08), at + Vector3(0, 0.25, 0.08), 0.023, COCOA)
		rod(shop, at + Vector3(0, 0, 0.08), at + Vector3(0.21, -0.09, 0.08), 0.023, COCOA)


func roof_prism(parent: Node3D, dimensions: Vector3, at: Vector3, color: Color) -> void:
	var roof := PrismMesh.new()
	roof.size = dimensions
	piece(parent, roof, at, color)


func round_emblem(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var emblem := cylinder(parent, radius, 0.056, at, color)
	emblem.rotation.x = PI * 0.5


func add_window_display(shop: Node3D, kind: String, at: Vector3) -> void:
	match kind:
		"grocer", "bakery", "ice_cream", "pottery", "toys", "garden":
			add_display_counter(shop, at, 1.25)
			for index in range(3):
				var spot := at + Vector3((index - 1) * 0.37, 0.09, 0.04)
				var colors := [MAPLE, SAGE, LILAC]
				match kind:
					"grocer":
						box(shop, Vector3(0.28, 0.14, 0.22), spot, MAPLE.darkened(0.17))
						round_emblem(shop, spot + Vector3(0, 0.11, 0.06), 0.11, [Color("#BD755D"), Color("#D0AD64"), SAGE][index])
					"bakery":
						round_emblem(shop, spot + Vector3.UP * 0.05, 0.13, MAPLE.lightened(0.26))
					"ice_cream":
						box(shop, Vector3(0.11, 0.22, 0.10), spot + Vector3.UP * 0.03, MAPLE)
						round_emblem(shop, spot + Vector3.UP * 0.17, 0.115, [CREAM, LILAC, Color("#CF9A9E")][index])
					"pottery":
						cylinder(shop, 0.11, 0.19 + index * 0.035, spot + Vector3.UP * 0.05, colors[index])
						cylinder(shop, 0.12, 0.035, spot + Vector3.UP * (0.16 + index * 0.018), colors[index].lightened(0.17))
					"toys":
						round_emblem(shop, spot, 0.12, colors[index])
						round_emblem(shop, spot + Vector3.UP * 0.16, 0.088, colors[index].lightened(0.1))
						for side in [-1, 1]:
							round_emblem(shop, spot + Vector3(side * 0.066, 0.223, -0.005), 0.036, colors[index])
					"garden":
						cylinder(shop, 0.10, 0.10, spot, MAPLE)
						round_emblem(shop, spot + Vector3.UP * 0.13, 0.12, FOLIAGE.lightened(index * 0.08))
		"boutique":
			add_display_counter(shop, at, 1.22)
			for x in [-0.35, 0.35]:
				var stand := at + Vector3(x, 0, 0)
				cylinder(shop, 0.028, 0.53, stand + Vector3.UP * 0.27, WOOD)
				roof_prism(shop, Vector3(0.31, 0.29, 0.12), stand + Vector3.UP * 0.23, LILAC if x < 0 else TEAL)
				box(shop, Vector3(0.14, 0.13, 0.10), stand + Vector3.UP * 0.39, CREAM)
		"post":
			add_display_counter(shop, at, 1.12)
			for x in [-0.33, 0.0, 0.33]:
				var height := 0.19 + absf(x) * 0.18
				box(shop, Vector3(0.25, height, 0.19), at + Vector3(x, height * 0.5 + 0.028, 0.03), MAPLE.lightened(absf(x) * 0.35))


func add_shop_details(shop: Node3D, kind: String, accent: Color) -> void:
	var emblem := Vector3(2.54, 2.52, 0.12)
	match kind:
		"vet":
			round_emblem(shop, emblem, 0.31, accent)
			box(shop, Vector3(0.34, 0.10, 0.04), emblem + Vector3(0, -0.01, 0.05), CREAM)
			box(shop, Vector3(0.10, 0.34, 0.04), emblem + Vector3(0, -0.01, 0.05), CREAM)
			box(shop, Vector3(1.24, 0.09, 0.34), Vector3(-1.95, 0.36, 0.45), MAPLE)
			for x in [-2.43, -1.47]:
				box(shop, Vector3(0.07, 0.36, 0.24), Vector3(x, 0.18, 0.45), WOOD)
		"post":
			box(shop, Vector3(0.49, 0.32, 0.075), emblem, CREAM)
			for side in [-1, 1]:
				rod(shop, emblem + Vector3(side * 0.22, 0.12, 0.05), emblem + Vector3(0, -0.035, 0.05), 0.018, WOOD)
			box(shop, Vector3(0.38, 0.64, 0.30), Vector3(-2.36, 0.32, 0.50), Color("#A76C60"))
			box(shop, Vector3(0.27, 0.055, 0.03), Vector3(-2.36, 0.48, 0.66), COCOA)
		"ice_cream":
			roof_prism(shop, Vector3(0.25, 0.29, 0.12), emblem + Vector3(0, -0.12, 0.0), MAPLE)
			round_emblem(shop, emblem + Vector3.UP * 0.12, 0.18, Color("#C993A1"))
			add_cafe_seating(shop, Vector3(1.82, 0, 0.70))
		"grocer", "pottery", "garden":
			var at := Vector3(2.03, 0.11, 0.47)
			box(shop, Vector3(1.08, 0.22, 0.38), at, WOOD)
			for index in range(3):
				var prop := at + Vector3((index - 1) * 0.31, 0.17, 0.03)
				cylinder(shop, 0.102, 0.16, prop, MAPLE if kind == "pottery" else accent)
				if kind != "pottery":
					round_emblem(shop, prop + Vector3.UP * 0.12, 0.10, FOLIAGE.lightened(0.12 + index * 0.08))
		"hall":
			flower_box(shop, Vector3(-1.87, 0.12, 0.46), 1.30, FOLIAGE)
			chalkboard(shop, "TOWN", Vector3(2.06, 0, 0.46))
		"boutique":
			round_emblem(shop, emblem, 0.24, MAPLE)
			for x in [-0.065, 0.065]:
				for y in [-0.065, 0.065]:
					round_emblem(shop, emblem + Vector3(x, y, 0.045), 0.023, COCOA)
		"toys":
			round_emblem(shop, emblem, 0.27, accent)
			for index in range(5):
				var angle := TAU * index / 5.0
				rod(shop, emblem + Vector3(0, 0, 0.045), emblem + Vector3(sin(angle) * 0.18, cos(angle) * 0.18, 0.045), 0.035, CREAM)


func batch_storefront(shop: Node3D) -> void:
	# Keep each facade independently culled while reducing its opaque draw calls.
	var surfaces: Dictionary[Material, SurfaceTool] = {}
	for child in shop.get_children():
		if not child is MeshInstance3D or child.material_override == contact_material:
			continue
		var material: Material = child.material_override
		if not surfaces.has(material):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[material] = surface
		surfaces[material].append_from(child.mesh, 0, child.transform)
		shop.remove_child(child)
		child.queue_free()
	var mesh := ArrayMesh.new()
	for material in surfaces:
		surfaces[material].set_material(material)
		surfaces[material].commit(mesh)
	var facade := MeshInstance3D.new()
	facade.mesh = mesh
	facade.layers = TOWN_LAYER
	facade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shop.add_child(facade)


func glazed_panel(parent: Node3D, at: Vector3, dimensions: Vector2, tint := GLASS) -> void:
	box(parent, Vector3(dimensions.x + 0.12, dimensions.y + 0.12, 0.10), at, CREAM)
	var pane := box(parent, Vector3(dimensions.x, dimensions.y, 0.024), at + Vector3(0, 0, 0.06), tint)
	pane.material_override = window_material(tint)
	box(parent, Vector3(0.042, dimensions.y, 0.026), at + Vector3(0, 0, 0.077), CREAM)
	box(parent, Vector3(dimensions.x, 0.034, 0.026), at + Vector3(0, 0.12, 0.077), CREAM)


func arched_window(parent: Node3D, at: Vector3) -> void:
	var arch := cylinder(parent, 0.49, 0.10, at + Vector3(0, 0.14, 0), CREAM)
	arch.rotation.x = PI * 0.5
	box(parent, Vector3(0.98, 0.53, 0.10), at + Vector3(0, -0.13, 0), CREAM)
	var glass := cylinder(parent, 0.412, 0.038, at + Vector3(0, 0.14, 0.058), GLASS)
	glass.rotation.x = PI * 0.5
	glass.material_override = window_material(GLASS)
	var lower_glass := box(parent, Vector3(0.824, 0.48, 0.038), at + Vector3(0, -0.10, 0.058), GLASS)
	lower_glass.material_override = window_material(GLASS)
	box(parent, Vector3(0.045, 0.84, 0.025), at + Vector3(0, 0.07, 0.085), CREAM)
	box(parent, Vector3(0.825, 0.045, 0.025), at + Vector3(0, 0.12, 0.085), CREAM)


func flower_box(parent: Node3D, at: Vector3, span: float, tint: Color) -> void:
	box(parent, Vector3(span, 0.19, 0.29), at, WOOD)
	box(parent, Vector3(span + 0.04, 0.045, 0.31), at + Vector3.UP * 0.073, tint)
	var blooms := [Color("#C9908C"), Color("#D2B477"), Color("#E1C9AC")]
	for index in range(5):
		var x := (index - 2) * span * 0.17
		var flower := at + Vector3(x, 0.14 + 0.035 * (index % 2), 0.015)
		box(parent, Vector3(0.14, 0.11, 0.16), flower - Vector3.UP * 0.04, FOLIAGE.lightened(0.06))
		cylinder(parent, 0.061, 0.05, flower + Vector3.UP * 0.033, blooms[index % blooms.size()])


func build_recessed_storefront(shop: Node3D, height: float, paint: Color, center: Vector2, opening: Vector2) -> void:
	var bottom := center.y - opening.y * 0.5
	var top := center.y + opening.y * 0.5
	var outer_edge := center.x + opening.x * 0.5
	var side_width := 3.125 - outer_edge
	box(shop, Vector3(6.25, height, 3.25), Vector3(0, height * 0.5, -2.175), paint)
	box(shop, Vector3(6.25, bottom, 0.55), Vector3(0, bottom * 0.5, -0.275), paint)
	box(shop, Vector3(6.25, height - top, 0.55), Vector3(0, (height + top) * 0.5, -0.275), paint)
	box(shop, Vector3(center.x * 2.0 - opening.x, opening.y, 0.55), Vector3(0, center.y, -0.275), paint)
	for side in [-1.0, 1.0]:
		box(shop, Vector3(side_width, opening.y, 0.55), Vector3(side * (outer_edge + side_width * 0.5), center.y, -0.275), paint)


func add_recessed_window(parent: Node3D, at: Vector3, opening: Vector2) -> void:
	for side in [-1.0, 1.0]:
		box(parent, Vector3(0.085, opening.y + 0.06, 0.13), at + Vector3(side * opening.x * 0.5, 0, 0), CREAM)
		box(parent, Vector3(opening.x, 0.085, 0.13), at + Vector3(0, side * opening.y * 0.5, 0), CREAM)
	box(parent, Vector3(0.04, opening.y - 0.03, 0.055), at + Vector3(0, 0, 0.022), CREAM)
	var tint := Color(0.67, 0.80, 0.80, 0.16)
	var pane := box(parent, Vector3(opening.x - 0.04, opening.y - 0.04, 0.012), at, tint)
	pane.material_override = window_material(tint)
	box(parent, Vector3(opening.x, opening.y, 0.02), at + Vector3(0, 0, -0.59), Color("#64574B"))


func add_display_counter(parent: Node3D, at: Vector3, width: float) -> void:
	box(parent, Vector3(width - 0.05, 0.26, 0.31), at - Vector3.UP * 0.13, WOOD.darkened(0.18))
	box(parent, Vector3(width, 0.055, 0.34), at, WOOD)


func add_window_books(parent: Node3D, stand: Vector3) -> void:
	add_display_counter(parent, stand, 1.35)
	var colors := [TEAL, MAPLE, LILAC, SAGE, Color("#C99184")]
	for index in range(colors.size()):
		var height := 0.27 + 0.07 * (index % 3)
		var x := [-0.49, -0.32, -0.17, 0.24, 0.43][index] as float
		box(parent, Vector3(0.13, height, 0.13), stand + Vector3(x, height * 0.5 + 0.028, 0.03), colors[index])


func town_label(parent: Node3D, caption: String, at: Vector3, pixel: float, color: Color) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 42
	sign.pixel_size = pixel
	sign.modulate = color
	sign.outline_size = 0
	sign.layers = TOWN_LAYER
	parent.add_child(sign)
	sign.position = at


func hanging_sign(parent: Node3D, cafe: bool, bookshop: bool, accent: Color) -> void:
	var at := Vector3(2.69, 2.58, 0.35)
	box(parent, Vector3(0.07, 0.07, 0.77), at + Vector3.UP * 0.31, WOOD)
	box(parent, Vector3(0.045, 0.26, 0.045), at + Vector3.UP * 0.22, WOOD)
	if cafe:
		var round_sign := cylinder(parent, 0.24, 0.07, at, accent.darkened(0.27))
		round_sign.rotation.x = PI * 0.5
		box(parent, Vector3(0.19, 0.10, 0.035), at + Vector3(-0.015, 0, 0.055), CREAM)
		box(parent, Vector3(0.07, 0.035, 0.035), at + Vector3(0.095, 0.02, 0.055), CREAM)
	elif bookshop:
		box(parent, Vector3(0.39, 0.32, 0.10), at, WOOD)
		box(parent, Vector3(0.31, 0.25, 0.052), at + Vector3(0, 0, 0.065), CREAM)
		box(parent, Vector3(0.024, 0.25, 0.020), at + Vector3(0, 0, 0.095), accent)
	else:
		box(parent, Vector3(0.41, 0.29, 0.09), at, accent)
		box(parent, Vector3(0.30, 0.055, 0.03), at + Vector3(0, 0, 0.052), CREAM)


func chalkboard(parent: Node3D, caption: String, at: Vector3) -> void:
	box(parent, Vector3(0.41, 0.58, 0.085), at + Vector3.UP * 0.32, WOOD)
	box(parent, Vector3(0.34, 0.40, 0.035), at + Vector3(0, 0.35, 0.055), Color("#526353"))
	town_label(parent, caption, at + Vector3(0, 0.42, 0.08), 0.0028, CREAM)
	for index in range(2):
		box(parent, Vector3(0.15 - 0.025 * index, 0.014, 0.016), at + Vector3(0, 0.30 - 0.047 * index, 0.076), CREAM)


func add_cafe_seating(parent: Node3D, at: Vector3) -> void:
	contact_shadow(parent, Vector3(1.62, 0.01, 0.86), at + Vector3.UP * 0.014)
	cylinder(parent, 0.32, 0.055, at + Vector3.UP * 0.54, WOOD)
	cylinder(parent, 0.044, 0.50, at + Vector3.UP * 0.26, SAGE.darkened(0.35))
	cylinder(parent, 0.068, 0.10, at + Vector3(0, 0.615, 0.02), CREAM)
	for side in [-1.0, 1.0]:
		var chair := at + Vector3(side * 0.56, 0, 0)
		cylinder(parent, 0.17, 0.055, chair + Vector3.UP * 0.31, MAPLE)
		cylinder(parent, 0.042, 0.30, chair + Vector3.UP * 0.15, WOOD)
		box(parent, Vector3(0.055, 0.25, 0.27), chair + Vector3(side * 0.13, 0.47, 0), SAGE)


func add_bench(at: Vector3, yaw: float) -> void:
	var bench := Node3D.new()
	add_child(bench)
	bench.position = at
	bench.rotation.y = yaw
	contact_shadow(bench, Vector3(1.72, 0.01, 0.79), Vector3(0, 0.012, 0))
	for side in [-0.57, 0.57]:
		box(bench, Vector3(0.08, 0.78, 0.08), Vector3(side, 0.39, -0.19), WOOD)
		box(bench, Vector3(0.08, 0.39, 0.08), Vector3(side, 0.195, 0.18), WOOD)
	for z in [-0.16, 0.0, 0.16]:
		box(bench, Vector3(1.45, 0.06, 0.145), Vector3(0, 0.40, z), MAPLE)
	for y in [0.56, 0.72]:
		box(bench, Vector3(1.45, 0.118, 0.055), Vector3(0, y, -0.20), MAPLE)


func add_bicycle(at: Vector3, yaw: float) -> void:
	var bike := Node3D.new()
	add_child(bike)
	bike.position = at
	bike.rotation.y = yaw
	var rim := TorusMesh.new()
	rim.inner_radius = 0.25
	rim.outer_radius = 0.29
	rim.rings = 12
	rim.ring_segments = 7
	for x in [-0.46, 0.46]:
		var wheel := piece(bike, rim, Vector3(x, 0.29, 0), COCOA)
		wheel.rotation.x = PI * 0.5
		for index in range(3):
			var spoke := box(bike, Vector3(0.49, 0.017, 0.017), wheel.position, CURB)
			spoke.rotation.z = index * PI / 3.0
	var crank := Vector3(0, 0.27, 0)
	var saddle := Vector3(-0.20, 0.60, 0)
	var head := Vector3(0.30, 0.62, 0)
	for joint in [[crank, saddle], [crank, head], [saddle, head], [Vector3(-0.46, 0.29, 0), saddle], [Vector3(0.46, 0.29, 0), head]]:
		rod(bike, joint[0], joint[1], 0.023, TEAL)
	box(bike, Vector3(0.19, 0.045, 0.11), saddle + Vector3.UP * 0.03, WOOD)
	rod(bike, head, head + Vector3(-0.07, 0.15, 0), 0.022, WOOD)
	box(bike, Vector3(0.045, 0.035, 0.32), head + Vector3(-0.07, 0.15, 0), WOOD)


func rod(parent: Node3D, start: Vector3, end: Vector3, radius: float, color: Color) -> void:
	var bar := cylinder(parent, radius, start.distance_to(end), (start + end) * 0.5, color)
	bar.quaternion = Quaternion(Vector3.UP, (end - start).normalized())


func contact_shadow(parent: Node3D, dimensions: Vector3, at: Vector3) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(dimensions.x, dimensions.z)
	var shadow := piece(parent, mesh, at, COCOA)
	shadow.material_override = contact_material


func add_tree(at: Vector3) -> void:
	contact_shadow(self, Vector3(1.38, 0.01, 1.38), at + Vector3.UP * 0.017)
	cylinder(self, 0.48, 0.17, at + Vector3.UP * 0.085, Color("#BA9075"))
	cylinder(self, 0.43, 0.025, at + Vector3.UP * 0.172, Color("#817458"))
	var trunk := CylinderMesh.new()
	trunk.bottom_radius = 0.115
	trunk.top_radius = 0.055
	trunk.height = 1.67
	piece(self, trunk, at + Vector3.UP * 0.98, WOOD)
	for branch: Vector3 in [Vector3(-0.31, 1.79, 0.11), Vector3(0.30, 1.81, -0.14), Vector3(0.03, 1.76, 0.28)]:
		rod(self, at + Vector3.UP * 1.38, at + branch, 0.052, WOOD)
	var crowns := [
		Vector4(0, 2.08, 0, 0.42), Vector4(-0.32, 1.83, 0.09, 0.34),
		Vector4(0.33, 1.85, -0.10, 0.34), Vector4(0.10, 1.84, 0.29, 0.33),
		Vector4(-0.14, 1.92, -0.29, 0.33), Vector4(0.22, 2.05, 0.14, 0.32),
	]
	var greens := [Color("#A4B783"), Color("#829C71"), Color("#91AA78")]
	for index in range(crowns.size()):
		var crown: Vector4 = crowns[index]
		ellipsoid(self, Vector3.ONE * crown.w * 2.0, at + Vector3(crown.x, crown.y, crown.z), greens[index % greens.size()])


func add_lamp(at: Vector3) -> void:
	var iron := Color("#626B60")
	cylinder(self, 0.08, 2.28, at + Vector3.UP * 1.14, iron)
	var lens := box(self, Vector3(0.23, 0.30, 0.23), at + Vector3.UP * 2.37, Color("#DEBF84"))
	if lamp_material == null:
		lamp_material = lens.material_override.duplicate() as StandardMaterial3D
		lamp_material.emission_enabled = true
		lamp_material.emission = Color("#FFD59D")
	lens.material_override = lamp_material
	for x in [-0.105, 0.105]:
		for z in [-0.105, 0.105]:
			box(self, Vector3(0.025, 0.29, 0.025), at + Vector3(x, 2.37, z), iron)
	box(self, Vector3(0.32, 0.08, 0.32), at + Vector3.UP * 2.55, iron)
	var light := OmniLight3D.new()
	light.light_color = Color("#FFD6A0")
	light.light_energy = 0.0
	light.light_cull_mask = TOWN_LAYER
	light.omni_range = 5.1
	add_child(light)
	light.position = at + Vector3.UP * 2.25
	street_lights.append(light)


func window_material(tint: Color) -> StandardMaterial3D:
	if not window_materials.has(tint):
		var material := materials[tint].duplicate() as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color("#FFD39A")
		window_materials[tint] = material
	return window_materials[tint]


func set_night_glow(amount: float) -> void:
	for tint: Color in window_materials:
		var material := window_materials[tint]
		var glass_color := tint.lerp(Color("#FFD49C"), amount * 0.74)
		glass_color.a = lerpf(tint.a, minf(1.0, tint.a + 0.35), amount)
		material.albedo_color = glass_color
		material.emission_energy_multiplier = amount * 0.65
	if lamp_material != null:
		lamp_material.emission_energy_multiplier = amount * 1.4
	for light in street_lights:
		light.visible = amount > 0.001
		light.light_energy = amount * 1.15


func add_traffic(start: Vector3, end: Vector3) -> void:
	add_passer(start, end, true)


func add_footpath(start: Vector3, end: Vector3) -> void:
	add_passer(start, end, false)
	var side := Vector3.UP.cross((end - start).normalized()) * 0.48
	add_passer(end + side, start + side, false)


func add_passer(start: Vector3, end: Vector3, vehicle: bool) -> void:
	var passer := Passerby.new()
	passer.start = start
	passer.end = end
	passer.vehicle = vehicle
	spawn_passer(passer)
	passer.progress = rng.randf_range(0.20, 0.61)
	passer.model.position = start.lerp(end, passer.progress)
	passers.append(passer)


func spawn_passer(passer: Passerby) -> void:
	passer.leash_pose = null
	if passer.vehicle:
		passer.model = make_car(VEHICLE_COLORS[rng.randi_range(0, VEHICLE_COLORS.size() - 1)], passer.delivery_van)
		passer.speed = rng.randf_range(4.4, 6.1)
	else:
		var profile: PackedScene = PEDESTRIANS[rng.randi_range(0, PEDESTRIANS.size() - 1)]
		passer.model = profile.instantiate() as Node3D
		add_child(passer.model)
		passer.speed = rng.randf_range(1.15, 1.50)
		ShopWalk.play_motion(passer.model, "Walk")
		var first_dog_walker := passers.size() == 6 or passers.size() == 9
		if first_dog_walker or rng.randf() < 0.27:
			passer.leash_pose = add_walking_dog(passer.model)
		elif rng.randf() < 0.48:
			add_pedestrian_bag(passer.model)
		for visual: VisualInstance3D in passer.model.find_children("*", "VisualInstance3D", true, false):
			visual.layers = TOWN_LAYER
			if visual is GeometryInstance3D:
				visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var direction := passer.end - passer.start
	passer.model.rotation.y = atan2(direction.x, direction.z)
	passer.model.position = passer.start
	passer.progress = 0.0


func add_walking_dog(walker: Node3D) -> LeashPose:
	var rigs := walker.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return null
	var rig := rigs[0] as Skeleton3D
	var pose := LeashPose.new()
	if not pose.prepare(rig, walker):
		pose.free()
		return null
	var breed: PackedScene = DOGS[rng.randi_range(0, DOGS.size() - 1)]
	var dog := breed.instantiate() as Node3D
	walker.add_child(dog)
	dog.name = "WalkingDog"
	dog.scale = Vector3.ONE * 0.72
	dog.position = Vector3(0.12, 0.23, 0.60)
	ShopWalk.play_motion(dog, "Walk")
	pose.collar_socket = Marker3D.new()
	dog.add_child(pose.collar_socket)
	pose.collar_socket.position = Vector3(0, 0.083, 0.083)
	var grip := TorusMesh.new()
	grip.inner_radius = 0.018
	grip.outer_radius = LeashPose.GRIP_RADIUS
	grip.rings = 12
	grip.ring_segments = 8
	pose.handle = piece(walker, grip, Vector3.ZERO, COCOA)
	for index in range(LeashPose.SEGMENTS):
		pose.segments.append(cylinder(walker, LeashPose.RADIUS, 1.0, Vector3.ZERO, COCOA))
	rig.add_child(pose)
	return pose


func add_pedestrian_bag(walker: Node3D) -> void:
	var rigs := walker.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	var rig := rigs[0] as Skeleton3D
	var arm := rig.find_bone("Arm.R")
	if arm < 0:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_idx = arm
	rig.add_child(hand)
	var grip := Vector3.DOWN * rig.get_bone_rest(arm).origin.y * 0.46
	var loop := TorusMesh.new()
	loop.inner_radius = 0.025
	loop.outer_radius = 0.034
	piece(hand, loop, grip + Vector3.DOWN * 0.02, COCOA).rotation.z = PI * 0.5
	var bag_color := Color("#D7AE85") if rng.randf() < 0.5 else Color("#9EB4A0")
	rounded_box(hand, Vector3(0.08, 0.13, 0.16), 0.03, grip + Vector3.DOWN * 0.10, bag_color)


func show_stock_delivery() -> void:
	var van := Passerby.new()
	van.start = Vector3(13, 0, 5.85)
	van.end = Vector3(-6.3, 0, 5.85)
	van.vehicle = true
	van.delivery_van = true
	spawn_passer(van)
	passers.append(van)


func make_car(paint: Color, delivery_van := false) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	contact_shadow(car, Vector3(1.95, 0.01, 3.15), Vector3(0, 0.012, 0))
	var glass := Color("#7799A4")
	if delivery_van:
		paint = Color("#DFC1A7")
		rounded_box(car, Vector3(1.34, 0.62, 2.70), 0.25, Vector3(0, 0.55, 0), paint)
		rounded_box(car, Vector3(1.30, 1.14, 1.57), 0.15, Vector3(0, 0.99, -0.50), Color("#A6C5BF"))
		rounded_box(car, Vector3(1.18, 0.69, 1.06), 0.18, Vector3(0, 0.99, 0.74), CREAM)
		rounded_box(car, Vector3(0.96, 0.36, 0.10), 0.045, Vector3(0, 1.04, 1.25), glass).rotation.x = -0.12
		for side in [-1.0, 1.0]:
			rounded_box(car, Vector3(0.07, 0.31, 0.49), 0.032, Vector3(side * 0.57, 1.04, 0.81), glass)
			var logo := Label3D.new()
			logo.text = "PawSupply"
			logo.font_size = 44
			logo.pixel_size = 0.003
			logo.modulate = Color("#426662")
			logo.outline_size = 0
			logo.layers = TOWN_LAYER
			car.add_child(logo)
			logo.position = Vector3(side * 0.657, 1.05, -0.49)
			logo.rotation.y = side * PI * 0.5
	else:
		rounded_box(car, Vector3(1.34, 0.65, 2.56), 0.30, Vector3(0, 0.55, 0), paint)
		add_compact_cabin(car, paint.lightened(0.47), glass)
		rounded_box(car, Vector3(0.47, 0.10, 0.065), 0.027, Vector3(0, 0.55, 1.27), paint.darkened(0.28))
		rounded_box(car, Vector3(0.34, 0.028, 0.022), 0.01, Vector3(0, 0.55, 1.308), CREAM)
		rounded_box(car, Vector3(0.29, 0.105, 0.035), 0.016, Vector3(0, 0.55, -1.28), CREAM)
	for z in [-1.28, 1.28]:
		rounded_box(car, Vector3(1.13, 0.14, 0.15), 0.065, Vector3(0, 0.39, z), CREAM)
	for side in [-1.0, 1.0]:
		ellipsoid(car, Vector3(0.22, 0.22, 0.11), Vector3(side * 0.43, 0.64, 1.22), CREAM)
		ellipsoid(car, Vector3(0.17, 0.15, 0.095), Vector3(side * 0.41, 0.62, -1.26), Color("#A44749"))
		ellipsoid(car, Vector3(0.24, 0.13, 0.16), Vector3(side * 0.64, 0.88, 0.51), paint.lightened(0.22))
		for z in [-0.83, 0.83]:
			var tire := cylinder(car, 0.29, 0.21, Vector3(side * 0.63, 0.29, z), Color("#494449"))
			tire.rotation.z = PI * 0.5
			var hub := cylinder(car, 0.157, 0.04, Vector3(side * 0.74, 0.29, z), CREAM)
			hub.rotation.z = PI * 0.5
	return car


func add_compact_cabin(car: Node3D, trim: Color, glass: Color) -> void:
	if compact_shell == null:
		build_compact_cabin()
	piece(car, compact_shell, Vector3.ZERO, trim)
	piece(car, compact_windows, Vector3.ZERO, glass)
	for side in [-1.0, 1.0]:
		rounded_box(car, Vector3(0.04, 0.034, 0.14), 0.015, Vector3(side * 0.65, 0.70, -0.15), trim)


func build_compact_cabin() -> void:
	# Matching octagonal rings define the cabin and the window planes.
	var belt := cabin_ring(0.59, 0.76, -1.02, 0.72, 0.12)
	var eaves := cabin_ring(0.49, 1.23, -0.80, 0.36, 0.11)
	var roof := cabin_ring(0.40, 1.32, -0.68, 0.21, 0.10)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(belt.size()):
		var next := (index + 1) % belt.size()
		add_car_quad(shell, belt[index], belt[next], eaves[next], eaves[index])
		add_car_quad(shell, eaves[index], eaves[next], roof[next], roof[index])
	for index in range(1, roof.size() - 1):
		for point in [roof[0], roof[index + 1], roof[index]]:
			shell.add_vertex(point)
	shell.generate_normals()
	compact_shell = shell.commit()

	var windows := SurfaceTool.new()
	windows.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: int in [0, 2, 4, 6]:
		var next := (face + 1) % belt.size()
		if face == 2 or face == 6:
			add_car_window(windows, belt[face], belt[next], eaves[face], eaves[next], 0.055, 0.47)
			add_car_window(windows, belt[face], belt[next], eaves[face], eaves[next], 0.52, 0.945)
		else:
			add_car_window(windows, belt[face], belt[next], eaves[face], eaves[next], 0.035, 0.965)
	windows.generate_normals()
	compact_windows = windows.commit()


func cabin_ring(half_width: float, height: float, rear: float, front: float, corner: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-half_width + corner, height, front), Vector3(half_width - corner, height, front),
		Vector3(half_width, height, front - corner), Vector3(half_width, height, rear + corner),
		Vector3(half_width - corner, height, rear), Vector3(-half_width + corner, height, rear),
		Vector3(-half_width, height, rear + corner), Vector3(-half_width, height, front - corner),
	])


func add_car_window(surface: SurfaceTool, bottom_left: Vector3, bottom_right: Vector3, top_left: Vector3, top_right: Vector3, left: float, right: float) -> void:
	var outward := (bottom_right - bottom_left).cross(top_left - bottom_left).normalized() * 0.003
	var outline := [
		Vector2(left + 0.035, 0.12), Vector2(right - 0.035, 0.12),
		Vector2(right, 0.21), Vector2(right, 0.81), Vector2(right - 0.035, 0.90),
		Vector2(left + 0.035, 0.90), Vector2(left, 0.81), Vector2(left, 0.21),
	]
	var points := PackedVector3Array()
	for uv: Vector2 in outline:
		points.append(bottom_left.lerp(bottom_right, uv.x).lerp(top_left.lerp(top_right, uv.x), uv.y) + outward)
	for index in range(1, points.size() - 1):
		surface.add_vertex(points[0])
		surface.add_vertex(points[index + 1])
		surface.add_vertex(points[index])


func add_car_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, c, b, a, d, c]:
		surface.add_vertex(point)


func ellipsoid(parent: Node3D, dimensions: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var result := piece(parent, SPHERE, at, color)
	result.scale = dimensions
	return result


func rounded_box(parent: Node3D, dimensions: Vector3, radius: float, at: Vector3, color: Color) -> MeshInstance3D:
	var key := Vector4(dimensions.x, dimensions.y, dimensions.z, radius)
	if not rounded_meshes.has(key):
		var cube := BoxMesh.new()
		cube.size = Vector3(2, 2, 2)
		cube.subdivide_width = 9
		cube.subdivide_height = 9
		cube.subdivide_depth = 9
		var arrays := cube.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var core := dimensions * 0.5 - Vector3.ONE * radius
		var grid := Vector3.ONE * 0.6
		for index in range(vertices.size()):
			var point := vertices[index]
			var center := point.clamp(-grid, grid)
			var normal := (point - center).normalized()
			vertices[index] = center / 0.6 * core + normal * radius
			normals[index] = normal
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		rounded_meshes[key] = mesh
	return piece(parent, rounded_meshes[key], at, color)


func _process(delta: float) -> void:
	for index in range(passers.size() - 1, -1, -1):
		var passer := passers[index]
		if passer.model == null:
			passer.pause -= delta
			if passer.pause <= 0:
				spawn_passer(passer)
			continue
		var route_length := passer.start.distance_to(passer.end)
		passer.progress += passer.speed * delta / route_length
		if passer.progress >= 1.0:
			passer.model.queue_free()
			passer.model = null
			passer.leash_pose = null
			if passer.delivery_van:
				passers.remove_at(index)
				continue
			passer.pause = rng.randf_range(1.2, 4.5) if passer.vehicle else rng.randf_range(0.6, 3.2)
		else:
			passer.model.position = passer.start.lerp(passer.end, passer.progress)
			if not passer.vehicle:
				var stride := passer.progress * route_length * TAU / 0.48
				passer.model.position.y += 0.018 * (1.0 - cos(stride))
			if passer.leash_pose != null:
				passer.leash_pose.phase += delta * 8.0


func box(parent: Node3D, dimensions: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	if not box_meshes.has(dimensions):
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		box_meshes[dimensions] = mesh
	return piece(parent, box_meshes[dimensions], at, color)


func cylinder(parent: Node3D, radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var dimensions := Vector2(radius, height)
	if not cylinder_meshes.has(dimensions):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 12
		mesh.rings = 1
		cylinder_meshes[dimensions] = mesh
	return piece(parent, cylinder_meshes[dimensions], at, color)


func piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not materials.has(color):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = color
		if color.a < 1.0:
			surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		surface.roughness = 0.87
		materials[color] = surface
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = paving if color == PAVEMENT else materials[color]
	instance.layers = TOWN_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	instance.position = at
	return instance
