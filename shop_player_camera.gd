extends Camera3D

const WALK_SPEED = 2.65
const LOOK_SPEED = 0.0036
const KEY_LOOK_SPEED = 1.8
const BODY_RADIUS = 0.18
const SHOP_BOUNDS = Rect2(-2.76, -2.81, 5.52, 5.59)
const DAYCARE_BOUNDS = Rect2(-2.76, -7.16, 5.52, 3.99)
const DAYCARE_DOOR = Rect2(-1.78, -3.30, 1.28, 0.62)
const STOCKROOM_BOUNDS = Rect2(-5.12, -2.71, 2.05, 2.40)
const STOCKROOM_DOOR = Rect2(-3.22, -1.95, 0.60, 0.89)
const FIXTURES = [
	Rect2(1.46, 0.27, 1.10, 2.56),
	Rect2(1.96, -2.88, 0.85, 2.95),
	Rect2(-4.62, -2.58, 0.86, 1.67),
]

var looking := false
var use_touch := false

@onready var touch_controls: Control = $"../PlayerTouch"
@onready var move_pad := $"../PlayerTouch/Move"
@onready var desktop_controls: Label = $"../PlayerControls"


func _ready() -> void:
	var touch_preview := OS.is_debug_build() and "--preview-touch" in OS.get_cmdline_user_args()
	use_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or touch_preview
	touch_controls.visible = use_touch
	if use_touch:
		get_window().content_scale_size = Vector2i(760, 380)


func _process(delta: float) -> void:
	var active: bool = is_current() and not $"../StockOrder".is_open()
	touch_controls.visible = use_touch and active
	desktop_controls.visible = not use_touch and active
	if not active:
		looking = false
		move_pad.clear()
		return
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	input = (input + move_pad.direction).limit_length()
	var turning := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
	)
	look(turning.limit_length() * KEY_LOOK_SPEED * delta)
	var heading := Basis(Vector3.UP, rotation.y)
	var step := heading * Vector3(input.x, 0, input.y) * WALK_SPEED * delta
	move_in_shop(step)


func _unhandled_input(event: InputEvent) -> void:
	if not is_current() or $"../StockOrder".is_open():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		looking = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and looking:
		if not event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			looking = false
			return
		look(event.relative * LOOK_SPEED)
		get_viewport().set_input_as_handled()


func look(amount: Vector2) -> void:
	rotation.y -= amount.x
	rotation.x = clampf(rotation.x - amount.y, deg_to_rad(-72.0), deg_to_rad(34.0))


func move_in_shop(step: Vector3) -> void:
	var target := position + Vector3(step.x, 0, 0)
	if can_stand(target):
		position = target
	target = position + Vector3(0, 0, step.z)
	if can_stand(target):
		position = target


func can_stand(point: Vector3) -> bool:
	var floor_point := Vector2(point.x, point.z)
	var is_inside := SHOP_BOUNDS.has_point(floor_point) or DAYCARE_BOUNDS.has_point(floor_point) \
		or DAYCARE_DOOR.has_point(floor_point) or STOCKROOM_BOUNDS.has_point(floor_point) \
		or STOCKROOM_DOOR.has_point(floor_point)
	if not is_inside:
		return false
	for fixture: Rect2 in FIXTURES:
		if fixture.has_point(floor_point):
			return false
	for bed: Node3D in get_tree().get_nodes_in_group("daycare_beds"):
		var offset := point - bed.global_position
		if absf(offset.x) < 0.7 + BODY_RADIUS and absf(offset.z) < 0.5 + BODY_RADIUS:
			return false
	return true
