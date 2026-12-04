extends Node3D

@export var body_color := Color("#8E9B7D")

@onready var product: MeshInstance3D = $Lid/Product
@onready var amount: Label3D = $Lid/Quantity/Amount


func _ready() -> void:
	var body: MeshInstance3D = $WoodenCrate.get_child(0)
	for surface in range(body.mesh.get_surface_count()):
		var material := body.mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null and material.resource_name == "Muted sage":
			var tinted := material.duplicate() as StandardMaterial3D
			tinted.albedo_color = body_color
			body.set_surface_override_material(surface, tinted)


func set_product(model: Mesh) -> void:
	product.mesh = model
	var bounds := model.get_aabb()
	var longest_side := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	var scale_factor := 0.175 / longest_side
	product.scale = Vector3.ONE * scale_factor
	var base_center := bounds.get_center()
	base_center.y = bounds.position.y
	product.position = Vector3(0.073, 0.002, 0.085) - base_center * scale_factor


func set_quantity(quantity: int) -> void:
	amount.text = str(quantity)
	amount.pixel_size = 0.0022 * minf(1.0, 2.2 / amount.text.length())
