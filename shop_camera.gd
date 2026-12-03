extends Camera3D

@export var minimum_visible_width := 8.8

@onready var minimum_visible_height := size


func _ready() -> void:
	get_viewport().size_changed.connect(fit_shop)
	fit_shop()


func fit_shop() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	size = maxf(minimum_visible_height, minimum_visible_width * viewport_size.y / maxf(viewport_size.x, 1.0))
