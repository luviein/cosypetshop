extends RefCounted

const BANKS := ["PawBank", "Honey Bank", "Willow Finance", "Acorn Savings"]
const ADULT_BASE := ["#788769", "#BC8582", "#7894A6", "#B28B5E"]
const ADULT_INK := ["#F3E5CD", "#FFF0DA", "#F1E8D9", "#FFF0DA"]
const JUNIOR_BASE := ["#8FA58A", "#C58F9F", "#819FB5", "#C5A06B"]
const JUNIOR_INK := ["#FFF0D8", "#FFF0DF", "#FFF0D8", "#FFF0D8"]
const JUNIOR_NAMES := ["Little Paws", "Honey Bunny", "Little Quackers", "Pocket Squirrel"]


static func create(owner_id: String, holder: String, age_category: String, variant := -1) -> Dictionary:
	var junior := age_category.to_lower() == "child"
	var bank := posmod(owner_id.hash(), BANKS.size()) if variant < 0 else clampi(variant, 0, BANKS.size() - 1)
	return {
		"owner_id": owner_id,
		"cardholder": holder,
		"type": "junior" if junior else "adult",
		"bank": BANKS[bank],
		"variant": bank,
		"last_four": "%04d" % posmod((owner_id + "/pan").hash(), 10000),
		"expiry": "" if junior else "%02d/%02d" % [1 + posmod((owner_id + "/expiry").hash(), 12), 30],
		"signature": holder,
	}


static func base(profile: Dictionary) -> Color:
	return Color(JUNIOR_BASE[profile.variant] if profile.type == "junior" else ADULT_BASE[profile.variant])


static func ink(profile: Dictionary) -> Color:
	return Color(JUNIOR_INK[profile.variant] if profile.type == "junior" else ADULT_INK[profile.variant])
