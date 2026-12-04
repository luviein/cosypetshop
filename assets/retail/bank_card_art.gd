extends Node2D

const Profiles := preload("res://assets/retail/bank_card_profiles.gd")
const SIZE := Vector2i(1024, 646)
const FOREST := Color("#41493C")
static var templates: Dictionary[String, Texture2D] = {}
var profile: Dictionary
var reverse := false
var bold := FontVariation.new()
var script_font := FontVariation.new()


func _ready() -> void:
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.65
	script_font.base_font = ThemeDB.fallback_font
	script_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)


func _draw() -> void:
	if profile.is_empty():
		return
	var junior: bool = profile.type == "junior"
	var ink: Color = Profiles.ink(profile)
	draw_texture(template(profile, reverse), Vector2.ZERO)
	if reverse:
		print_line(profile.bank, Vector2(65, 77), 39, ink, 650, bold)
		print_line(profile.signature, Vector2(87, 373), 49, FOREST, 608, script_font)
		print_line("If found, please return to its owner.", Vector2(66, 530), 25, ink, 660)
	elif junior:
		print_line(profile.bank, Vector2(60, 85), 40, FOREST, 580, bold)
		print_line(Profiles.JUNIOR_NAMES[profile.variant], Vector2(60, 152), 67, ink, 720, bold)
		print_right("JUNIOR SAVINGS", Vector2(962, 78), 28, FOREST, bold)
		print_line("\u2022\u2022\u2022\u2022  \u2022\u2022\u2022\u2022  " + profile.last_four, Vector2(64, 416), 42, ink, 490, bold)
		print_line("LITTLE SAVER", Vector2(64, 495), 25, FOREST, 450)
		print_line(profile.cardholder.to_upper(), Vector2(60, 550), 46, ink, 565, bold)
	else:
		print_line(profile.bank, Vector2(62, 113), 70, ink, 750, bold)
		print_right("DEBIT", Vector2(955, 102), 35, ink)
		print_line("\u2022\u2022\u2022\u2022  \u2022\u2022\u2022\u2022  \u2022\u2022\u2022\u2022  " + profile.last_four, Vector2(62, 407), 57, ink, 765)
		print_line("CARDHOLDER", Vector2(64, 471), 27, ink, 510)
		print_line(profile.cardholder.to_upper(), Vector2(61, 525), 46, ink, 710, bold)
		print_line("VALID THRU " + profile.expiry, Vector2(64, 586), 27, ink, 480)
	print_right("PawPay", Vector2(960, 589), 48, ink, bold)


func print_line(value: String, at: Vector2, size: int, color: Color, width: float, font: Font = null) -> void:
	var chosen := font if font != null else ThemeDB.fallback_font
	var fitted := size
	while fitted > 19 and chosen.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
		fitted -= 1
	if chosen.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
		while value.length() > 1 and chosen.get_string_size(value + "\u2026", HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > width:
			value = value.left(-1)
		value += "\u2026"
	draw_string(chosen, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, color)


func print_right(value: String, at: Vector2, size: int, color: Color, font: Font = null) -> void:
	var chosen := font if font != null else ThemeDB.fallback_font
	var width := chosen.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(chosen, at - Vector2(width, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func template(data: Dictionary, back: bool) -> Texture2D:
	var key := "%s/%d/%s" % [data.type, data.variant, back]
	if templates.has(key):
		return templates[key]
	var base := "#" + Profiles.base(data).to_html(false)
	var ink := "#" + Profiles.ink(data).to_html(false)
	var junior: bool = data.type == "junior"
	var art := '<rect width="1024" height="646" fill="%s"/><rect x="7" y="7" width="1010" height="632" rx="43" fill="none" stroke="#fff0d3" stroke-opacity=".21" stroke-width="5"/>' % base
	if back:
		art += '<rect y="111" width="1024" height="105" fill="#333a35"/><rect x="64" y="282" width="650" height="118" rx="11" fill="#f1e6cb"/><path d="M84 384h610" stroke="#b9ad91" stroke-width="2"/>'
		if junior:
			art += '<g transform="translate(785 270) scale(.49)">%s</g>' % mascot(data.variant)
	elif junior:
		art += '<path d="M0 481 Q220 370 510 511 T1024 465 V646 H0Z" fill="#fff0d8" opacity=".17"/>'
		art += '<g transform="translate(626 175)">%s</g>' % mascot(data.variant)
		for point: Vector2 in [Vector2(575, 221), Vector2(530, 330), Vector2(930, 165), Vector2(953, 425), Vector2(572, 495)]:
			art += '<g transform="translate(%s %s)">%s</g>' % [point.x, point.y, sparkle(ink)]
		for point: Vector2 in [Vector2(598, 276), Vector2(954, 317)]:
			art += '<g opacity=".54" transform="translate(%s %s) scale(.33)">%s</g>' % [point.x, point.y, junior_motif(data.variant, ink)]
	else:
		art += adult_pattern(data.variant, ink)
	if not back:
		art += chip_symbol(ink)
	art += '<g transform="translate(853 492) scale(.46)">%s</g>' % paw(ink)
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="646" viewBox="0 0 1024 646">%s</svg>' % art)
	var texture := ImageTexture.create_from_image(image)
	templates[key] = texture
	return texture


static func chip_symbol(ink: String) -> String:
	return '<rect x="65" y="180" width="138" height="100" rx="15" fill="#d9bc7e" stroke="#b18e54" stroke-width="3"/><path d="M65 211h39l29 20 29-20h41M65 251h39l29-20 29 20h41M104 180v31m58-31v31m-58 40v29m58-29v29" fill="none" stroke="#9b7b47" stroke-width="3"/><path d="M236 216q19 14 0 29m15-39q32 24 0 49m15-59q45 34 0 69" fill="none" stroke="%s" stroke-width="5" stroke-linecap="round"/>' % ink


static func paw(ink: String) -> String:
	return '<g fill="%s"><ellipse rx="65" ry="45" cy="37"/><ellipse cx="-68" cy="-17" rx="19" ry="27" transform="rotate(-21 -68 -17)"/><ellipse cx="-27" cy="-47" rx="22" ry="30"/><ellipse cx="27" cy="-47" rx="22" ry="30"/><ellipse cx="68" cy="-17" rx="19" ry="27" transform="rotate(21 68 -17)"/></g>' % ink


static func sparkle(ink: String) -> String:
	return '<path d="M0-16Q4-4 16 0 4 4 0 16-4 4-16 0-4-4 0-16Z" fill="%s" opacity=".72"/>' % ink


static func heart(ink: String) -> String:
	return '<path d="M0 46C-104-24-47-89 0-49 47-89 104-24 0 46Z" fill="%s"/>' % ink


static func junior_motif(variant: int, ink: String) -> String:
	match variant:
		0: return paw(ink)
		1: return heart(ink)
		2: return '<g fill="none" stroke="%s" stroke-width="5"><circle r="30"/><circle cx="52" cy="-34" r="20"/></g>' % ink
		_: return '<path d="M-40 0h80q-3 67-40 80Q-37 67-40 0M-45 0q1-40 45-40T45 0Z" fill="%s"/>' % ink


static func adult_pattern(variant: int, ink: String) -> String:
	match variant:
		0:
			return '<g transform="translate(778 327) rotate(-19) scale(2.05)" opacity=".16">%s</g>' % paw(ink)
		1:
			return '<g opacity=".16"><g transform="translate(737 265) scale(1.6)">%s</g><g transform="translate(922 408) scale(1.25)">%s</g><g transform="translate(641 548) scale(1.10)">%s</g></g>' % [heart(ink), heart(ink), heart(ink)]
		2:
			return '<g fill="%s"><path d="M353 646Q598 260 1024 150V646Z" opacity=".14"/><path d="M566 646Q720 425 1024 352V646Z" opacity=".11"/></g>' % ink
		_:
			var leaf := '<path d="M0 0C-25-18-45-12-50-30c-3-12 9-18 22-17-21-13-18-33-2-36 7-2 13 1 20 6C-19-101-5-112 0-123c5 11 19 22 10 46 7-5 13-8 20-6 16 3 19 23-2 36 13-1 25 5 22 17C45-12 25-18 0 0Z"/>'
			return '<g fill="%s" opacity=".17"><path d="M688 462Q732 366 819 248l35-58M789 291q38 5 67 32" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round"/><g transform="translate(757 345) rotate(-42)">%s</g><g transform="translate(802 273) rotate(29) scale(.91)">%s</g><g transform="translate(744 387) rotate(56) scale(.72)">%s</g><g transform="translate(879 371) rotate(-22)"><path d="M-29-7H29C27 20 15 39 0 45-15 39-27 20-29-7Z"/><path d="M-36-14q5-25 32-25v-10h8v10q27 0 32 25Z"/></g></g>' % [ink, ink, leaf, leaf, leaf]


static func mascot(variant: int) -> String:
	var eyes := '<g fill="#4d392d"><ellipse cx="97" cy="113" rx="11" ry="17"/><ellipse cx="192" cy="113" rx="11" ry="17"/></g><g fill="#fff2d6"><circle cx="94" cy="108" r="3"/><circle cx="189" cy="108" r="3"/></g>'
	var blush := '<g fill="#d88784" opacity=".61"><ellipse cx="75" cy="147" rx="23" ry="12"/><ellipse cx="214" cy="147" rx="23" ry="12"/></g>'
	var smile := '<path d="M143 154v12m0 0q-14 22-31 1m31-1q14 22 31 1" stroke="#594034" stroke-width="5" stroke-linecap="round" fill="none"/>'
	match variant:
		0:
			return '<g fill="#bd936b" stroke="#956f55" stroke-width="5"><ellipse cx="145" cy="230" rx="78" ry="76"/><circle cx="65" cy="56" r="43"/><circle cx="224" cy="56" r="43"/><circle cx="145" cy="123" r="113"/></g><g fill="#e9ccaa"><circle cx="66" cy="58" r="26"/><circle cx="223" cy="57" r="26"/><ellipse cx="145" cy="153" rx="53" ry="39"/></g><ellipse cx="145" cy="143" rx="17" ry="11" fill="#594034"/>%s%s%s<circle cx="145" cy="238" r="41" fill="#efc871" stroke="#a57c42" stroke-width="6"/><path d="M156 224q-25-14-26 4 1 9 24 13 17 15-22 19m15-47v53" stroke="#9e7540" stroke-width="5" fill="none"/>' % [eyes, blush, smile]
		1:
			return '<g fill="#f2e0ca" stroke="#b99c90" stroke-width="5"><ellipse cx="145" cy="227" rx="78" ry="77"/><ellipse cx="76" cy="17" rx="30" ry="100" transform="rotate(-18 76 17)"/><ellipse cx="213" cy="17" rx="30" ry="100" transform="rotate(17 213 17)"/><ellipse cx="145" cy="122" rx="106" ry="82"/></g><g fill="#d8a1a9"><ellipse cx="75" cy="16" rx="13" ry="72" transform="rotate(-18 75 16)"/><ellipse cx="213" cy="16" rx="13" ry="72" transform="rotate(17 213 16)"/></g><ellipse cx="145" cy="123" rx="101" ry="79" fill="#f2e0ca"/>%s%s%s<path d="M130 139q14-11 28 0l-14 12Z" fill="#b77e83"/><g transform="translate(145 247) scale(.68)">%s</g>' % [eyes, blush, smile, heart("#b97686")]
		2:
			return '<ellipse cx="150" cy="220" rx="105" ry="68" fill="#e8c16a" stroke="#c79e54" stroke-width="6"/><ellipse cx="205" cy="218" rx="42" ry="32" fill="#d7ad58"/><path d="M122 32Q101-24 137 5 146-29 166 21" fill="#edca73"/><circle cx="145" cy="112" r="98" fill="#f0d38b" stroke="#cda65b" stroke-width="5"/>%s%s<ellipse cx="145" cy="151" rx="41" ry="22" fill="#d59d5c"/><path d="M112 152h66" stroke="#b4814f" stroke-width="4" stroke-linecap="round"/><path d="M22 304q25-15 65-7t67 0 65 3 55-6" fill="none" stroke="#dce6dc" stroke-width="6" stroke-linecap="round"/>' % [eyes, blush]
		_:
			return '<path d="M182 266q144-39 121-157-15-88-83-72-39 12-18 62 47-23 57 35 8 60-70 89Z" fill="#aa7758" stroke="#875942" stroke-width="6"/><ellipse cx="145" cy="227" rx="73" ry="77" fill="#bc8b65"/><ellipse cx="66" cy="44" rx="36" ry="64" transform="rotate(-22 66 44)" fill="#b78562"/><ellipse cx="210" cy="44" rx="36" ry="64" transform="rotate(22 210 44)" fill="#b78562"/><ellipse cx="145" cy="119" rx="110" ry="88" fill="#c49a75" stroke="#906449" stroke-width="5"/><ellipse cx="145" cy="153" rx="68" ry="45" fill="#edcba4"/>%s%s<ellipse cx="145" cy="144" rx="14" ry="10" fill="#594034"/><ellipse cx="145" cy="231" rx="54" ry="47" fill="#edcba4"/><path d="M112 238h66q-2 47-33 63-31-16-33-63Z" fill="#a7794d"/><path d="M106 238q-2-30 38-30 39 0 38 30Zm35-27q-4-20 13-25" fill="#79593f" stroke="#79593f" stroke-width="5"/>' % [eyes, blush]
