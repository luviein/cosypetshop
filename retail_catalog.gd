extends RefCounted

const DELIVERY_FEE := 250
const STARTER_COUNT := 2

const STARTER := [
	{"id":"dog_treat_pouch","name":"Dog treats","category":"Food","wholesale":200,"market":425,"capacity":8},
	{"id":"chew_bone","name":"Chew bone","category":"Toys","wholesale":300,"market":650,"capacity":12},
]

const LICENSES := [
	{"id": "puppy_pantry", "name": "Puppy Pantry", "level": 2, "price": 6000, "products": [
		{"id":"chicken_training_bites","name":"Chicken Training Bites","category":"Food","wholesale":225,"market":425,"capacity":8},
		{"id":"puppy_kibble","name":"Puppy Kibble","category":"Food","wholesale":475,"market":795,"capacity":8},
		{"id":"wet_puppy_food","name":"Wet Puppy Food","category":"Food","wholesale":275,"market":475,"capacity":8},
		{"id":"pumpkin_biscuits","name":"Pumpkin Biscuits","category":"Food","wholesale":475,"market":795,"capacity":8},
	]},
	{"id": "playtime_basics", "name": "Playtime Basics", "level": 2, "price": 6000, "products": [
		{"id":"squeaky_bear","name":"Squeaky Bear","category":"Toys","wholesale":650,"market":1095,"capacity":6},
		{"id":"tennis_ball_duo","name":"Tennis Ball Duo","category":"Toys","wholesale":499,"market":850,"capacity":8},
		{"id":"cotton_rope_tug","name":"Cotton Rope Tug","category":"Toys","wholesale":325,"market":575,"capacity":8},
		{"id":"rubber_fetch_ring","name":"Rubber Fetch Ring","category":"Toys","wholesale":425,"market":725,"capacity":8},
	]},
	{"id": "kitten_corner", "name": "Kitten Corner", "level": 3, "price": 9000, "products": [
		{"id":"kitten_kibble","name":"Kitten Kibble","category":"Food","wholesale":475,"market":795,"capacity":8},
		{"id":"wet_kitten_food","name":"Wet Kitten Food","category":"Food","wholesale":250,"market":425,"capacity":8},
		{"id":"catnip_mouse","name":"Catnip Mouse","category":"Toys","wholesale":350,"market":595,"capacity":8},
		{"id":"feather_wand","name":"Feather Wand","category":"Toys","wholesale":425,"market":725,"capacity":8},
	]},
	{"id": "bowls_feeding", "name": "Bowls & Feeding", "level": 3, "price": 11000, "products": [
		{"id":"ceramic_food_bowl","name":"Ceramic Food Bowl","category":"Accessories","wholesale":1100,"market":1795,"capacity":6},
		{"id":"stainless_steel_water_bowl","name":"Stainless Steel Water Bowl","category":"Accessories","wholesale":600,"market":995,"capacity":6},
		{"id":"slow_feeder_bowl","name":"Slow Feeder Bowl","category":"Accessories","wholesale":800,"market":1395,"capacity":6},
		{"id":"silicone_feeding_mat","name":"Silicone Feeding Mat","category":"Accessories","wholesale":400,"market":695,"capacity":6},
	]},
	{"id": "walkies_essentials", "name": "Walkies Essentials", "level": 4, "price": 12500, "products": [
		{"id":"adjustable_collar","name":"Adjustable Collar","category":"Accessories","wholesale":750,"market":1250,"capacity":8},
		{"id":"everyday_leash","name":"Everyday Leash","category":"Accessories","wholesale":990,"market":1595,"capacity":8},
		{"id":"step_in_harness","name":"Step-In Harness","category":"Accessories","wholesale":1300,"market":2095,"capacity":6},
		{"id":"waste_bag_rolls","name":"Waste Bag Rolls","category":"Accessories","wholesale":275,"market":475,"capacity":10},
	]},
	{"id": "everyday_dog_food", "name": "Everyday Dog Food", "level": 4, "price": 16500, "products": [
		{"id":"chicken_rice_kibble","name":"Chicken & Rice Kibble","category":"Food","wholesale":600,"market":995,"capacity":8},
		{"id":"salmon_oat_kibble","name":"Salmon & Oat Kibble","category":"Food","wholesale":700,"market":1195,"capacity":8},
		{"id":"beef_dinner_tray","name":"Beef Dinner Tray","category":"Food","wholesale":325,"market":575,"capacity":8},
		{"id":"chicken_dinner_tray","name":"Chicken Dinner Tray","category":"Food","wholesale":325,"market":575,"capacity":8},
	]},
	{"id": "everyday_cat_food", "name": "Everyday Cat Food", "level": 5, "price": 16500, "products": [
		{"id":"chicken_cat_kibble","name":"Chicken Cat Kibble","category":"Food","wholesale":575,"market":995,"capacity":8},
		{"id":"salmon_cat_kibble","name":"Salmon Cat Kibble","category":"Food","wholesale":650,"market":1095,"capacity":8},
		{"id":"tuna_dinner_pouch","name":"Tuna Dinner Pouch","category":"Food","wholesale":275,"market":495,"capacity":8},
		{"id":"chicken_pat_tin","name":"Chicken Pâté Tin","category":"Food","wholesale":350,"market":595,"capacity":8},
	]},
	{"id": "bath_brush", "name": "Bath & Brush", "level": 5, "price": 19000, "products": [
		{"id":"oatmeal_dog_shampoo","name":"Oatmeal Dog Shampoo","category":"Grooming","wholesale":1200,"market":1995,"capacity":8},
		{"id":"soft_slicker_brush","name":"Soft Slicker Brush","category":"Grooming","wholesale":850,"market":1395,"capacity":8},
		{"id":"grooming_comb","name":"Grooming Comb","category":"Grooming","wholesale":600,"market":995,"capacity":8},
		{"id":"pet_drying_towel","name":"Pet Drying Towel","category":"Grooming","wholesale":725,"market":1195,"capacity":6},
	]},
	{"id": "litter_cleanup", "name": "Litter & Cleanup", "level": 6, "price": 21000, "products": [
		{"id":"paper_pellet_litter","name":"Paper Pellet Litter","category":"Accessories","wholesale":750,"market":1245,"capacity":6},
		{"id":"clumping_litter","name":"Clumping Litter","category":"Accessories","wholesale":850,"market":1395,"capacity":6},
		{"id":"litter_scoop","name":"Litter Scoop","category":"Accessories","wholesale":325,"market":575,"capacity":8},
		{"id":"enzyme_stain_spray","name":"Enzyme Stain Spray","category":"Accessories","wholesale":675,"market":1095,"capacity":8},
	]},
	{"id": "beds_blankets", "name": "Beds & Blankets", "level": 6, "price": 24000, "products": [
		{"id":"donut_bed","name":"Donut Bed","category":"Accessories","wholesale":2500,"market":3295,"capacity":4},
		{"id":"washable_crate_mat","name":"Washable Crate Mat","category":"Accessories","wholesale":1600,"market":2495,"capacity":4},
		{"id":"fleece_pet_blanket","name":"Fleece Pet Blanket","category":"Accessories","wholesale":800,"market":1395,"capacity":6},
		{"id":"covered_cat_bed","name":"Covered Cat Bed","category":"Accessories","wholesale":2100,"market":3195,"capacity":4},
	]},
	{"id": "enrichment_scratching", "name": "Enrichment & Scratching", "level": 7, "price": 30000, "products": [
		{"id":"snuffle_mat","name":"Snuffle Mat","category":"Toys","wholesale":725,"market":1195,"capacity":6},
		{"id":"puzzle_feeder","name":"Puzzle Feeder","category":"Toys","wholesale":950,"market":1595,"capacity":6},
		{"id":"sisal_scratch_post","name":"Sisal Scratch Post","category":"Accessories","wholesale":1899,"market":2895,"capacity":4},
		{"id":"cardboard_cat_scratcher","name":"Cardboard Cat Scratcher","category":"Accessories","wholesale":675,"market":1095,"capacity":6},
	]},
	{"id": "travel_outdoors", "name": "Travel & Outdoors", "level": 8, "price": 34000, "products": [
		{"id":"foldable_water_bowl","name":"Foldable Water Bowl","category":"Accessories","wholesale":650,"market":1095,"capacity":6},
		{"id":"travel_water_bottle","name":"Travel Water Bottle","category":"Accessories","wholesale":750,"market":1295,"capacity":8},
		{"id":"soft_sided_pet_carrier","name":"Soft-Sided Pet Carrier","category":"Accessories","wholesale":2200,"market":3295,"capacity":4},
		{"id":"reflective_leash","name":"Reflective Leash","category":"Accessories","wholesale":990,"market":1595,"capacity":8},
	]},
	{"id": "small_pet_corner", "name": "Small Pet Corner", "level": 9, "price": 38000, "products": [
		{"id":"timothy_hay","name":"Timothy Hay","category":"Food","wholesale":550,"market":895,"capacity":6},
		{"id":"rabbit_pellets","name":"Rabbit Pellets","category":"Food","wholesale":500,"market":850,"capacity":8},
		{"id":"paper_bedding","name":"Paper Bedding","category":"Accessories","wholesale":700,"market":1195,"capacity":6},
		{"id":"willow_chew_balls","name":"Willow Chew Balls","category":"Toys","wholesale":350,"market":595,"capacity":8},
	]},
	{"id": "bird_corner", "name": "Bird Corner", "level": 10, "price": 42000, "products": [
		{"id":"budgie_seed_blend","name":"Budgie Seed Blend","category":"Food","wholesale":525,"market":895,"capacity":8},
		{"id":"millet_spray","name":"Millet Spray","category":"Food","wholesale":275,"market":495,"capacity":8},
		{"id":"natural_wood_perch","name":"Natural Wood Perch","category":"Accessories","wholesale":450,"market":795,"capacity":6},
		{"id":"foraging_bell_toy","name":"Foraging Bell Toy","category":"Toys","wholesale":475,"market":795,"capacity":8},
	]},
]


static func products() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in STARTER:
		result.append(item.merged({"license": "", "path": "res://assets/retail/%s.glb" % item.id}))
	for license: Dictionary in LICENSES:
		for item: Dictionary in license.products:
			result.append(item.merged({"license": license.id, "path": "res://assets/retail/license_products/%s.glb" % item.id}))
	return result
