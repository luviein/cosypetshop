extends "res://assets/retail/bank_card_art.gd"

const COCOA := Color("#6B503D")
const CREAM := Color("#F1E2C8")
static var pawclub_templates: Dictionary[bool, Texture2D] = {}


func _draw() -> void:
	draw_texture(pawclub_template(reverse), Vector2.ZERO)
	if reverse:
		print_line("PawClub", Vector2(282, 334), 61, COCOA, 335, bold)
		print_line("Pet Shop Membership", Vector2(285, 380), 28, COCOA, 330)
		print_line(str(profile.get("member_id", "")), Vector2(679, 406), 31, COCOA, 245, bold)
		print_line("Good things come to little paws.", Vector2(122, 553), 32, CREAM, 630, bold)
		draw_barcode(str(profile.get("member_id", "")))
	else:
		print_line("PawClub", Vector2(230, 148), 105, COCOA, 445, bold)
		print_line("M E M B E R   C A R D", Vector2(236, 207), 32, COCOA, 435, bold)
		print_line("MEMBER NAME", Vector2(82, 329), 31, COCOA, 440)
		print_line(str(profile.get("member_name", "")), Vector2(76, 408), 66, COCOA, 446, bold)
		print_line("MEMBER ID", Vector2(82, 494), 28, COCOA, 410)
		print_line(str(profile.get("member_id", "")), Vector2(77, 554), 45, COCOA, 430, bold)
		var date: String = profile.get("registered_on", "")
		if not date.is_empty():
			print_line("MEMBER SINCE " + date, Vector2(81, 599), 22, COCOA, 430)


func draw_barcode(member_id: String) -> void:
	var pattern := member_id.sha256_text()
	var x := 665.0
	for index in range(30):
		var width := 3.0 + posmod(pattern.unicode_at(index), 5)
		draw_rect(Rect2(x, 278, width, 88), COCOA)
		x += width + 4.0


static func pawclub_template(back: bool) -> Texture2D:
	if pawclub_templates.has(back):
		return pawclub_templates[back]
	var shapes := '<rect width="1024" height="646" fill="#8E9B7D"/><rect x="19" y="19" width="986" height="608" rx="51" fill="#F1E2C8"/>'
	if back:
		shapes += '<rect x="19" y="85" width="986" height="112" fill="#514238"/><rect x="627" y="251" width="334" height="178" rx="29" fill="#F7EBD6"/><rect x="72" y="267" width="157" height="145" rx="31" fill="#D6B58C"/><path d="M249 285v106" stroke="#a18160" stroke-width="3"/><path d="M19 493Q236 423 479 497T1005 467V576Q1005 627 954 627H70Q19 627 19 576Z" fill="#8E9B7D"/>'
		shapes += '<g transform="translate(153 339) scale(.53)">%s</g><g transform="translate(841 554) scale(.35)">%s</g><g transform="translate(924 557) scale(.30)">%s</g>' % [paw("#79604B"), paw("#F1E2C8"), paw("#F1E2C8")]
	else:
		shapes += '<rect x="57" y="273" width="481" height="163" rx="32" fill="#F8ECD7"/><g transform="translate(145 131) rotate(-12) scale(.78)">%s</g><g transform="translate(865 102) rotate(15) scale(.36)" opacity=".72">%s</g><g transform="translate(944 177) rotate(21) scale(.29)" opacity=".66">%s</g>' % [paw("#8E9B7D"), paw("#A8B293"), paw("#A8B293")]
		shapes += '<rect x="59" y="275" width="477" height="159" rx="30" fill="none" stroke="#D6B58C" stroke-opacity=".34" stroke-width="3"/><path d="M698 235l-3-19m17 15 9-20m3 29 18-11" fill="none" stroke="#D6B58C" stroke-width="5" stroke-linecap="round"/>'
		shapes += '<g transform="translate(520 227)">%s</g>' % animals()
		shapes += '<path d="M571 627q4-71 91-89 41-95 168-62 57-47 175 1v99q0 51-51 51Z" fill="#A8B293"/><g transform="translate(831 553) scale(.48)">%s</g>' % paw("#F1E2C8")
	var bitmap := Image.new()
	bitmap.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="646">%s</svg>' % shapes)
	var result := ImageTexture.create_from_image(bitmap)
	pawclub_templates[back] = result
	return result


static func animals() -> String:
	return '''<g stroke="#795D48" stroke-width="7" stroke-linecap="round" stroke-linejoin="round">
	<path d="M82 305Q79 235 120 201q42-28 93-14 54 18 59 118" fill="#D5AC7D"/>
	<path d="M139 232q38-24 76 0 23 17 26 63H113q3-46 26-63Z" fill="#F3DEBB" stroke="none"/>
	<path d="M90 63Q121 15 177 16q69 2 96 53 23 54-4 105-28 57-95 57-66 0-95-51-29-55 11-117Z" fill="#EDC99B"/>
	<path d="M151 22Q177 16 203 22c-3 23-13 43-10 63 2 16 15 28 16 45h-64c1-17 14-29 16-45 3-20-7-40-10-63Z" fill="#F5DCB6" stroke="none"/>
	<path d="M96 63Q77 49 58 71q-22 21-36 59-12 30 5 51 22 25 52 7 32-23 18-79" fill="#BF9169"/>
	<path d="M232 36q30-13 54 19 17 18 34 63 7 28-14 39-27 13-47-14-16-23-14-55" fill="#BF9169"/>
	<g transform="translate(10 0)">
	<ellipse cx="169" cy="157" rx="66" ry="45" fill="#F6DFBE" stroke="none"/>
	<path d="M104 126q12-18 25 0m71 0q13-18 26 0" fill="none" stroke-width="6"/>
	<ellipse cx="110" cy="147" rx="13" ry="7" fill="#D79885" stroke="none"/>
	<ellipse cx="224" cy="147" rx="13" ry="7" fill="#D79885" stroke="none"/>
	<path d="M146 163q22 8 43-1-5 33-22 33-15 0-21-32Z" fill="#885953" stroke-width="4"/>
	<path d="M155 180q13-8 25 1-5 10-13 10-7 0-12-11Z" fill="#E2A298" stroke="none"/>
	<path d="M167 146v12m0 0q-13 13-27 1m27-1q13 13 27 1" fill="none" stroke-width="4.5"/>
	<path d="M154 137q13-8 27 0 4 7-6 13-8 5-16-1-8-6-5-12Z" fill="#634836" stroke="none"/>
	</g>
	<path d="M240 275q26-61 69-54l84-1q42 18 45 71" fill="#D7C8B9"/>
	<path d="M267 146q-4-38 6-70 4-13 17-5l38 28q33-13 66 0l34-25q13-9 17 6l4 62q29 31 16 65-17 49-95 53-82 3-108-41-21-33 5-73Z" fill="#A39B96"/>
	<path d="M283 89l28 20-29 20Zm150 3-25 17 28 21Z" fill="#E6B6A9" stroke="none"/>
	<path d="M281 203q10-23 34-27 23-4 48-33 18 30 42 34 31 4 42 26-19 41-78 43-58 1-88-43Z" fill="#F5E6D4" stroke="none"/>
	<path d="M300 171q12-17 25 0m73 0q12-17 25 0" fill="none" stroke-width="5"/>
	<ellipse cx="303" cy="191" rx="13" ry="6" fill="#CF9691" stroke="none"/>
	<ellipse cx="423" cy="191" rx="13" ry="6" fill="#CF9691" stroke="none"/>
	<path d="M356 182q9-5 18 0l-9 7Z" fill="#977064" stroke-width="2.5"/>
	<path d="M365 189v8q-9 12-21 3m21-3q9 12 21 3m-91 3-23-5m24 13-19 4m150-12 23-5m-24 13 19 4" fill="none" stroke-width="3.2"/>
	</g>'''
