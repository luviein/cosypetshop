extends RefCounted

const HIGH_PRICE_PERCENT = 120
const PILOT = [
	{
		"name": "Mina Lim",
		"id": "mina_lim",
		"age_category": "adult",
		"model": preload("res://assets/characters/shoppers/mina_lim.glb"),
		"shopping_pet": preload("res://assets/characters/puppy_apricot.glb"),
		"budget_cents": 650,
		"maximum_markup": 20,
		"premium_buy_chance": 0,
		"treat_preference": 0.75,
		"application": {"phone": "555-0199", "birthday": "12 / 04 / 1995", "pets": ["Dog", "Bird"], "pet_names": "Bubbles, Pip", "activities": ["Boarding", "Buying treats"]},
	},
	{
		"name": "Omar Aziz",
		"id": "omar_aziz",
		"age_category": "adult",
		"model": preload("res://assets/characters/shoppers/omar_aziz.glb"),
		"shopping_pet": preload("res://assets/characters/puppy_cocoa.glb"),
		"budget_cents": 2250,
		"maximum_markup": 37,
		"premium_buy_chance": 52,
		"treat_preference": 0.0,
		"application": {"phone": "555-0147", "birthday": "22 / 09 / 1987", "pets": ["Dog"], "pet_names": "Biscuit", "activities": ["Grooming", "Buying treats"]},
	},
	{
		"name": "Irene Dubois",
		"id": "irene_dubois",
		"age_category": "elderly",
		"model": preload("res://assets/characters/shoppers/irene_dubois.glb"),
		"budget_cents": 3400,
		"maximum_markup": 60,
		"premium_buy_chance": 82,
		"treat_preference": 0.65,
		"application": {"phone": "555-0162", "birthday": "07 / 02 / 1953", "pets": ["Cat", "Bird"], "pet_names": "Miso, Poppy", "activities": ["Boarding", "Buying treats"]},
	},
]


static func is_overpriced(price: int, market: int) -> bool:
	return price * 100 > market * HIGH_PRICE_PERCENT


static func will_buy(profile: Dictionary, price: int, market: int, budget: int) -> bool:
	if price > budget:
		return false
	if not is_overpriced(price, market):
		return true
	if price * 100 > market * (100 + profile.maximum_markup):
		return false
	return randi_range(1, 100) <= profile.premium_buy_chance
