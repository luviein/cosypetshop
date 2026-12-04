extends PanelContainer

const PHASES := [
	["Sunrise", 366],
	["Daytime", 720],
	["Golden hour", 1050],
	["Sunset", 1122],
	["Night", 1320],
]

var desk: Node
var status: Label
var live_button: Button
var phase_index := -1


func _ready() -> void:
	add_to_group("shop_hud")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = -155.0
	offset_right = 155.0
	offset_top = 60.0
	offset_bottom = 96.0
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#352F2B")
	panel.bg_color.a = 0.92
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 5.0
	panel.content_margin_right = 5.0
	panel.content_margin_top = 4.0
	panel.content_margin_bottom = 4.0
	add_theme_stylebox_override("panel", panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	add_child(row)
	var previous := add_button(row, "Prev", "Preview the previous time of day")
	previous.pressed.connect(step.bind(-1))
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_color_override("font_color", Color("#F5EDDF"))
	status.add_theme_font_size_override("font_size", 14)
	row.add_child(status)
	var next := add_button(row, "Next", "Preview the next time of day")
	next.pressed.connect(step.bind(1))
	live_button = add_button(row, "Live", "Return to the running shop clock")
	live_button.pressed.connect(resume_live)
	resume_live()


func add_button(row: HBoxContainer, caption: String, hint: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_NONE
	row.add_child(button)
	return button


func step(direction: int) -> void:
	if phase_index == -1:
		var current: float = desk.shop_time_minutes()
		phase_index = 0 if direction > 0 else PHASES.size() - 1
		for index in range(PHASES.size()):
			var candidate := index if direction > 0 else PHASES.size() - 1 - index
			if (float(PHASES[candidate][1]) - current) * direction > 0.01:
				phase_index = candidate
				break
	else:
		phase_index = posmod(phase_index + direction, PHASES.size())
	var phase: Array = PHASES[phase_index]
	var minutes: int = phase[1]
	desk.debug_time_override = float(minutes)
	status.text = "%s  %02d:%02d" % [phase[0], floori(minutes / 60.0), minutes % 60]
	live_button.disabled = false


func resume_live() -> void:
	phase_index = -1
	desk.debug_time_override = -1.0
	status.text = "Dev time · Live"
	live_button.disabled = true
