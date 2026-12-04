extends Control

enum Kind { ORDER, UPGRADE, STAFF, HOME, SETTINGS, EXIT, WALLET, STATUS, WALLPAPER, PAW, CART }

const COCOA := Color("#5D5046")
const CREAM := Color("#F4E6CE")
const OAT := Color("#E2CDB1")

var kind := Kind.ORDER


func _draw() -> void:
	if kind == Kind.WALLPAPER:
		for row in range(ceili(size.y / 58.0)):
			for column in range(ceili(size.x / 79.0)):
				var center := Vector2(29 + column * 79 + (row % 2) * 24, 26 + row * 58)
				if center.x < size.x - 19 and center.y < size.y - 14:
					draw_set_transform(center, -0.48 if (row + column) % 2 == 0 else 0.28)
					draw_paw(0.60, Color(0.36, 0.28, 0.22, 0.075))
		return
	var side := minf(size.x, size.y)
	var extent := side / 48.0
	var origin := (size - Vector2.ONE * side) * 0.5
	draw_set_transform(origin, 0, Vector2.ONE * extent)
	match kind:
		Kind.ORDER:
			polygon([Vector2(6, 17), Vector2(24, 9), Vector2(42, 17), Vector2(24, 26)], CREAM)
			polygon([Vector2(6, 17), Vector2(24, 26), Vector2(24, 42), Vector2(6, 33)], OAT)
			polygon([Vector2(24, 26), Vector2(42, 17), Vector2(42, 33), Vector2(24, 42)], Color("#A8794F"))
			polygon([Vector2(13, 14), Vector2(18, 12), Vector2(36, 21), Vector2(36, 29), Vector2(31, 31), Vector2(31, 24)], Color("#FFF3D9"))
		Kind.UPGRADE:
			polygon([Vector2(5, 22), Vector2(24, 7), Vector2(43, 22)], CREAM)
			draw_rect(Rect2(10, 22, 28, 18), OAT)
			stroke([Vector2(24, 36), Vector2(24, 24), Vector2(18, 29)], Color("#587054"), 3.1)
			stroke([Vector2(24, 24), Vector2(30, 29)], Color("#587054"), 3.1)
		Kind.STAFF:
			draw_circle(Vector2(33, 21), 7, Color("#E2BFC0"), true, -1, true)
			draw_circle(Vector2(17, 17), 8, CREAM, true, -1, true)
			draw_half_disc(Vector2(32, 39), 13, Color("#E2BFC0"))
			draw_half_disc(Vector2(17, 39), 15, CREAM)
		Kind.HOME:
			stroke([Vector2(8, 22), Vector2(24, 9), Vector2(40, 22)], CREAM, 3.6)
			stroke([Vector2(13, 21), Vector2(13, 38), Vector2(35, 38), Vector2(35, 21)], CREAM, 3.2)
		Kind.SETTINGS:
			draw_arc(Vector2(24, 24), 10, 0, TAU, 32, CREAM, 5, true)
			for i in range(8):
				var direction := Vector2.RIGHT.rotated(TAU * i / 8.0)
				draw_line(Vector2(24, 24) + direction * 12, Vector2(24, 24) + direction * 17, CREAM, 4.8, true)
		Kind.EXIT:
			stroke([Vector2(13, 13), Vector2(35, 35)], CREAM, 4.0)
			stroke([Vector2(35, 13), Vector2(13, 35)], CREAM, 4.0)
		Kind.WALLET:
			draw_circle(Vector2(24, 24), 24, Color("#E3E5CE"), true, -1, true)
			var wallet := StyleBoxFlat.new()
			wallet.bg_color = Color("#6D7A61")
			wallet.set_corner_radius_all(5)
			draw_style_box(wallet, Rect2(10, 15, 27, 18))
			draw_rect(Rect2(27, 18, 12, 11), Color("#8D9B7D"))
			draw_circle(Vector2(30.5, 23.5), 2, CREAM, true, -1, true)
		Kind.STATUS:
			draw_set_transform(Vector2(0, size.y * 0.5 - 8))
			for radius in [5.0, 9.0, 13.0]:
				draw_arc(Vector2(15, 14), radius, -2.30, -0.84, 18, COCOA, 1.4, true)
			draw_circle(Vector2(15, 14), 1.3, COCOA, true, -1, true)
			draw_rect(Rect2(34, 3, 19, 10), COCOA, false, 1.2)
			draw_rect(Rect2(36, 5, 15, 6), COCOA)
			draw_rect(Rect2(54, 6, 2, 4), COCOA)
		Kind.PAW:
			draw_set_transform(size * 0.5, 0, Vector2.ONE * extent)
			draw_paw(1.1, Color("#D6DCC1"))
		Kind.CART:
			stroke([Vector2(5, 9), Vector2(12, 9), Vector2(18, 31), Vector2(37, 31), Vector2(43, 15), Vector2(14, 15)], CREAM, 3)
			draw_circle(Vector2(20, 38), 3, CREAM, true, -1, true)
			draw_circle(Vector2(35, 38), 3, CREAM, true, -1, true)


func draw_paw(paw_scale: float, color: Color) -> void:
	draw_circle(Vector2(0, 5) * paw_scale, 10 * paw_scale, color, true, -1, true)
	for toe: Vector2 in [Vector2(-12, -5), Vector2(-5, -12), Vector2(5, -12), Vector2(12, -5)]:
		draw_circle(toe * paw_scale, 4.3 * paw_scale, color, true, -1, true)


func draw_half_disc(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(21):
		points.append(center + Vector2.RIGHT.rotated(PI + PI * i / 20.0) * radius)
	draw_colored_polygon(points, color)


func polygon(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func stroke(points: Array[Vector2], color: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(points), color, width, true)
