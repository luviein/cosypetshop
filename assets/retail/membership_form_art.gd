extends Control

const INK = Color("#644739")
const WRITING = Color("#524458")
const RULE = Color("#c9aa83")
const PEACH = Color("#f1c199")

var shopper_name := ""
var email := ""
var details := {}
var print_font: Font = ThemeDB.fallback_font
var handwriting: Font


func _ready() -> void:
	var script_font := SystemFont.new()
	script_font.font_names = PackedStringArray(["Segoe Print", "Comic Sans MS"])
	handwriting = script_font


func _draw() -> void:
	var sheet := Rect2(0, 0, 480, 650)
	draw_rect(sheet, Color("#fff1ce"))
	draw_rect(Rect2(8, 8, 464, 634), Color("#f7dba7"), false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(53, 0), Vector2(0, 53)]), Color("#f4cea5"))
	paw(Vector2(51, 82), 1.0, Color("#bc846e"))
	cat(Vector2(425, 81))
	centered("PET SHOP", 86, 53, INK, PEACH)
	centered("MEMBERSHIP FORM", 129, 31, INK)
	draw_line(Vector2(32, 150), Vector2(448, 150), RULE, 2)

	field("Full name", shopper_name, 184, 132)
	field("Email", email, 227, 84)
	field("Phone", details.get("phone", ""), 270, 92)
	field("Date of birth", details.get("birthday", ""), 313, 158)
	text(print_font, "Pets owned", 32, 356, 22, INK)
	var pets: Array = details.get("pets", [])
	checkbox("Dog", 32, 390, "Dog" in pets)
	checkbox("Cat", 124, 390, "Cat" in pets)
	checkbox("Bird", 215, 390, "Bird" in pets)
	checkbox("Other", 318, 390, "Other" in pets)
	field("Pet names", details.get("pet_names", ""), 438, 138)
	text(print_font, "Favorite pet activities", 32, 480, 22, INK)
	var activities: Array = details.get("activities", [])
	checkbox("Grooming", 32, 514, "Grooming" in activities)
	checkbox("Boarding", 167, 514, "Boarding" in activities)
	checkbox("Buying treats", 294, 514, "Buying treats" in activities)
	draw_line(Vector2(32, 552), Vector2(208, 552), RULE, 2)
	draw_line(Vector2(272, 552), Vector2(448, 552), RULE, 2)
	paw(Vector2(240, 551), 0.72, Color("#bc846e"))
	field("Signature", shopper_name, 610, 135, 31)


func centered(value: String, y: float, font_size: int, color: Color, fill := Color.TRANSPARENT) -> void:
	var width := print_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := Vector2((480.0 - width) * 0.5, y)
	if fill.a > 0.0:
		draw_string_outline(print_font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, color)
		draw_string(print_font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill)
	else:
		draw_string(print_font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func field(label: String, value: String, y: float, start: float, font_size := 24) -> void:
	text(print_font, label, 32, y, 22, INK)
	var label_width := print_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var line_start := maxf(start, 32 + label_width + 9)
	draw_line(Vector2(line_start, y + 5), Vector2(448, y + 5), RULE, 1.5)
	text(handwriting, value, line_start + 5, y, font_size, WRITING)


func checkbox(label: String, x: float, y: float, checked: bool) -> void:
	draw_rect(Rect2(x, y - 16, 16, 16), INK, false, 2)
	if checked:
		draw_polyline(PackedVector2Array([Vector2(x + 3, y - 8), Vector2(x + 7, y - 3), Vector2(x + 17, y - 17)]), WRITING, 2.8, true)
	text(print_font, label, x + 23, y, 18, INK)


func text(font: Font, value: String, x: float, y: float, font_size: int, color: Color) -> void:
	var fitted := font_size
	while fitted > 16 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > 448.0 - x:
		fitted -= 1
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, color)


func paw(center: Vector2, icon_scale: float, color: Color) -> void:
	draw_circle(center + Vector2(0, 6) * icon_scale, 8 * icon_scale, color, true, -1, true)
	for offset in [Vector2(-10, -4), Vector2(-4, -11), Vector2(5, -11), Vector2(11, -4)]:
		draw_circle(center + offset * icon_scale, 4.1 * icon_scale, color, true, -1, true)


func cat(center: Vector2) -> void:
	for side in [-1, 1]:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(side * 6, -8), center + Vector2(side * 14, -23), center + Vector2(side * 18, -3)
		]), PEACH)
	draw_circle(center, 17, PEACH, true, -1, true)
	for side in [-1, 1]:
		draw_circle(center + Vector2(side * 6, -1), 1.7, INK, true, -1, true)
		draw_line(center + Vector2(side * 13, 4), center + Vector2(side * 21, 3), INK, 1.4, true)
	draw_circle(center + Vector2(0, 4), 1.6, INK, true, -1, true)
