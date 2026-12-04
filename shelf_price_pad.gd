extends CenterContainer

signal price_saved(product_index: int, cents: int)

const KEYS = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
const MAX_PRICE_CENTS = 10000

var product_index := -1
var market_cents := 0
var entry := ""
var replace_on_input := false

@onready var keypad: GridContainer = %Keypad
@onready var product_title: Label = %ProductTitle
@onready var market_value: Label = %MarketValue
@onready var market_difference: Label = %MarketDifference
@onready var price_display: Label = %PriceDisplay
@onready var feedback: Label = %Feedback


func _ready() -> void:
	for key: String in KEYS:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = Vector2(0, 43)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(enter_key.bind(key))
		keypad.add_child(button)
	%Clear.pressed.connect(clear_entry)
	%Cancel.pressed.connect(hide)
	%Save.pressed.connect(save_price)


func edit_price(index: int, product_name: String, price_cents: int, market_price_cents: int) -> void:
	product_index = index
	market_cents = market_price_cents
	product_title.text = product_name
	market_value.text = "Market value  $%.2f" % (market_cents / 100.0)
	entry = "%.2f" % (price_cents / 100.0)
	replace_on_input = true
	update_display()
	show()


func enter_key(key: String) -> void:
	if key == "⌫":
		entry = entry.left(-1)
	elif key == ".":
		if replace_on_input:
			entry = "0."
		elif not entry.contains("."):
			entry = ("0" if entry.is_empty() else entry) + "."
	elif replace_on_input or entry == "0":
		entry = key
	elif entry.length() < 6 and (not entry.contains(".") or entry.get_slice(".", 1).length() < 2):
		entry += key
	replace_on_input = false
	update_display()


func clear_entry() -> void:
	entry = ""
	replace_on_input = false
	update_display()


func update_display() -> void:
	price_display.text = "$" + ("0" if entry.is_empty() else entry)
	var difference := entered_price_cents() - market_cents
	if entry.is_empty():
		market_difference.text = ""
	elif difference == 0:
		market_difference.text = "At market value"
	else:
		var percent := ceili(absf(difference * 100.0 / market_cents))
		var direction := "over" if difference > 0 else "below"
		market_difference.text = "%d%% %s market" % [percent, direction]
	feedback.text = ""


func entered_price_cents() -> int:
	var parts := entry.split(".", true, 1)
	var cents := parts[0].to_int() * 100
	if parts.size() == 2:
		cents += parts[1].rpad(2, "0").to_int()
	return cents


func save_price() -> void:
	var cents := entered_price_cents()
	if cents < 1 or cents > MAX_PRICE_CENTS:
		feedback.text = "Enter $0.01 to $100.00."
		return
	hide()
	price_saved.emit(product_index, cents)
