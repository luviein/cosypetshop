extends Control

const COCOA := Color("#5D5046")
const CHESTNUT := Color("#8B6853")
const OAT := Color("#E2CDB1")
const SAGE := Color("#8E9B7D")
const CREAM := Color("#FFF2DA")
const TITLES := [
	"Rookie Pawprietor",
	"Treat Dealer",
	"Pawsitive Influence",
	"The Cat's Whiskers",
	"Top Dog in Town",
]

var shop_level := 1
var earned_xp := 0
var needed_xp := 60


func set_progress(level: int, earned: int, needed: int) -> void:
	shop_level = level
	earned_xp = earned
	needed_xp = needed
	queue_redraw()


func _draw() -> void:
	var width := size.x
	rounded_panel(Rect2(30, 8, width - 31, 53), OAT, 14, CHESTNUT)
	draw_circle(Vector2(32, 35), 31, CHESTNUT, true, -1, true)
	draw_circle(Vector2(32, 32), 28, OAT, true, -1, true)
	draw_circle(Vector2(32, 32), 25, SAGE, true, -1, true)
	draw_circle(Vector2(32, 24), 6, CREAM, true, -1, true)
	for toe: Vector2 in [Vector2(24, 19), Vector2(29, 15), Vector2(35, 15), Vector2(40, 19)]:
		draw_circle(toe, 3, CREAM, true, -1, true)
	write_text(str(shop_level), Rect2(11, 46, 42, 0), 20, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	write_text("LEVEL %d" % shop_level, Rect2(71, 25, 100, 0), 14, COCOA)
	var title_index := mini((shop_level - 1) >> 1, TITLES.size() - 1)
	write_text(TITLES[title_index], Rect2(140, 25, width - 154, 0), 13, COCOA, HORIZONTAL_ALIGNMENT_RIGHT)

	var track := Rect2(70, 32, width - 84, 19)
	rounded_panel(track, Color("#BAA78C"), 9, Color("#A79176"))
	var fill := track.grow(-2)
	var fraction := clampf(float(earned_xp) / needed_xp, 0.0, 1.0) if needed_xp > 0 else 1.0
	fill.size.x *= fraction
	if fill.size.x >= 1.0:
		rounded_panel(fill, SAGE, mini(8, floori(fill.size.x * 0.5)))
	var points := "%d / %d XP" % [earned_xp, needed_xp] if needed_xp > 0 else "MAX LEVEL"
	write_text(points, Rect2(track.position.x, 46, track.size.x, 0), 13, COCOA, HORIZONTAL_ALIGNMENT_CENTER)


func rounded_panel(rect: Rect2, color: Color, radius: int, border := Color.TRANSPARENT) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(radius)
	if border.a > 0.0:
		panel.border_color = border
		panel.set_border_width_all(2)
	draw_style_box(panel, rect)


func write_text(value: String, rect: Rect2, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(get_theme_default_font(), rect.position, value, alignment, rect.size.x, font_size, color)
