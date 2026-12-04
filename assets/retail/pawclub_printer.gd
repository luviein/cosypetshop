extends Node3D

const Model := preload("res://assets/retail/pawclub_printer.glb")
const CardArt := preload("res://assets/retail/bank_card_art.gd")
const GREEN := Color("#73966C")
const AMBER := Color("#D4A55D")
const INK := Color("#5E6953")

var body: MeshInstance3D
var button: MeshInstance3D
var spawn_point: Node3D
var output: MeshInstance3D
var lcd_status: Label3D
var led_material: StandardMaterial3D
var audio := AudioStreamPlayer3D.new()
var click_sound: AudioStreamWAV
var motor_sound: AudioStreamWAV
var chime_sound: AudioStreamWAV
var pulse: Tween
var state := ""


func _ready() -> void:
	var model := Model.instantiate()
	add_child(model)
	body = model.find_child("Printer_Body", true, false) as MeshInstance3D
	button = model.find_child("Print_Button", true, false) as MeshInstance3D
	spawn_point = model.find_child("Card_SpawnPoint", true, false) as Node3D
	output = model.find_child("Card_OutputSlot", true, false) as MeshInstance3D
	var screen := model.find_child("Printer_Screen", true, false) as MeshInstance3D
	var lcd_material := StandardMaterial3D.new()
	lcd_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lcd_material.albedo_color = Color("#DDE1C8")
	screen.material_override = lcd_material
	var led := model.find_child("Status_LED", true, false) as MeshInstance3D
	led_material = StandardMaterial3D.new()
	led_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led.material_override = led_material
	screen_line(screen, "PawClub", Vector3(0, 0.008, 0.0037), 0.00064)
	lcd_status = screen_line(screen, "", Vector3(0, -0.008, 0.0037), 0.00049)
	add_button_paw()
	audio.unit_size = 0.62
	audio.max_distance = 3.5
	add_child(audio)
	audio.position = Vector3(0, 0.09, 0.10)
	click_sound = synth(0.077, 290.0, 0.13)
	motor_sound = synth(0.47, 113.0, 0.095)
	chime_sound = synth(0.19, 690.0, 0.12)
	set_state("Ready")


func screen_line(screen: MeshInstance3D, text: String, at: Vector3, pixels: float) -> Label3D:
	var line := Label3D.new()
	line.text = text
	line.font_size = 32
	line.pixel_size = pixels
	line.outline_size = 0
	line.modulate = INK
	line.position = at
	screen.add_child(line)
	return line


func add_button_paw() -> void:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="-95 -86 190 190">%s</svg>' % CardArt.paw("#82768B"))
	var badge := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.031, 0.031)
	badge.mesh = quad
	badge.rotation.x = -PI * 0.5
	badge.position.y = 0.0073
	var surface := StandardMaterial3D.new()
	surface.albedo_texture = ImageTexture.create_from_image(image)
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	badge.material_override = surface
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	button.add_child(badge)


func set_state(value: String) -> void:
	state = value
	lcd_status.text = value
	if pulse != null:
		pulse.kill()
		pulse = null
	led_material.albedo_color = GREEN if value in ["Ready", "Collect card", "Thank you!"] else AMBER
	if value == "Printing...":
		pulse = create_tween().set_loops()
		pulse.tween_property(led_material, "albedo_color", AMBER.lightened(0.55), 0.13)
		pulse.tween_property(led_material, "albedo_color", AMBER.darkened(0.35), 0.13)
	elif value == "Unable to print":
		led_material.albedo_color = Color("#B97873")


func print_card(card: Node3D) -> void:
	var resting := button.position
	var press := create_tween()
	press.tween_property(button, "position", resting - Vector3(0, 0.0008, 0.006), 0.055)
	press.tween_property(button, "position", resting, 0.075)
	play_sound(click_sound)
	set_state("Printing...")
	await press.finished
	play_sound(motor_sound)
	card.global_position = spawn_point.global_position
	card.rotation = Vector3.ZERO
	card.show()
	var travel := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var destination := output.global_position + global_basis.z.normalized() * 0.060
	travel.tween_property(card, "global_position", destination, 0.46)
	await travel.finished
	set_state("Collect card")
	play_sound(chime_sound)


func completed() -> void:
	set_state("Thank you!")
	await get_tree().create_timer(0.75).timeout
	if state == "Thank you!":
		set_state("Ready")


func play_sound(sound: AudioStreamWAV) -> void:
	audio.stream = sound
	audio.play()


func synth(duration: float, frequency: float, volume: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var frames := int(sound.mix_rate * duration)
	var samples := PackedByteArray()
	samples.resize(frames * 2)
	for index in range(frames):
		var time := float(index) / sound.mix_rate
		var envelope := minf(time * 90.0, 1.0) * pow(maxf(0.0, 1.0 - time / duration), 1.5)
		var frequency_now := frequency * (1.25 if frequency >= 600.0 and time > duration * 0.38 else 1.0)
		var wave := 0.78 * sin(TAU * time * frequency_now) + 0.22 * sin(TAU * time * frequency_now * 2.74)
		samples.encode_s16(index * 2, int(wave * envelope * volume * 32767.0))
	sound.data = samples
	return sound
