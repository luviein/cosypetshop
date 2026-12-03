extends Control

const FEE := 250
const PRODUCTS := [
	["Dog treats", "Food", 200],
	["Chew bone", "Toys", 300],
	["Squeaky plush toy", "Toys", 650, "🧸"], ["Tennis ball set", "Toys", 499, "🎾"],
	["Ceramic food bowl", "Accessories", 1100, "🥣"], ["Patterned collar", "Accessories", 750, "🎀"],
	["Nylon leash", "Accessories", 990, "🪢"], ["Gentle shampoo", "Grooming", 1200, "🧴"],
	["Catnip mouse", "Toys", 350, "🐭"], ["Sisal scratch post", "Accessories", 1899, "🪵"],
	["Grooming brush", "Grooming", 850, "🪮"], ["Cozy pet bed", "Accessories", 2500, "🛏️"],
	["Crunchy kitten bites", "Food", 550, "🐟"], ["Pet travel carrier", "Accessories", 2200, "🧺"],
	["Puppy biscuits", "Food", 475, "🍪"], ["Soft grooming towel", "Grooming", 725, "🧼"]
]

@onready var shelf := $"../RetailShelf"
@onready var phone: Button = $Phone
@onready var modal: ColorRect = $Modal

var scroll: ScrollContainer
var handset: PanelContainer
var filters: BoxContainer
var page_title: Label
var supplier_label: Label
var compact_brand: Label
var compact := false
var grid: GridContainer
var search: LineEdit
var totals: Label
var balance: Label
var order: Button
var status: Label
var category := "All"
var quantities: Array[int] = [0, 0]


func _ready() -> void:
	build_webpage()
	resized.connect(fit_phone)
	fit_phone()
	phone.pressed.connect(open_page)


func is_open() -> bool:
	return modal.visible


func is_over_catalog(point: Vector2) -> bool:
	return is_open() and scroll.get_global_rect().has_point(point)


func scroll_catalog(delta: float) -> void:
	scroll.get_v_scroll_bar().value -= delta


func open_page() -> void:
	modal.show()
	fit_phone()
	shelf.refresh_product_previews()
	status.hide()
	update_order()


func build_webpage() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(center)
	handset = PanelContainer.new()
	handset.add_theme_stylebox_override("panel", surface(Color("#59465f"), Color("#917596"), 29, 9))
	center.add_child(handset)
	var phone_stack := VBoxContainer.new()
	phone_stack.add_theme_constant_override("separation", 4)
	handset.add_child(phone_stack)
	var speaker := Panel.new()
	speaker.custom_minimum_size = Vector2(56, 5)
	speaker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speaker.add_theme_stylebox_override("panel", surface(Color("#312937"), Color("#312937"), 4, 0))
	phone_stack.add_child(speaker)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", surface(Color("#f4e5cd"), Color("#b48c70"), 20, 10))
	phone_stack.add_child(page)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	page.add_child(body)
	var browser := HBoxContainer.new()
	body.add_child(browser)
	var back := button("← Back", browser)
	back.pressed.connect(modal.hide)
	var address := label("🔒  petshopsupplier.example", browser, 13)
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.add_theme_stylebox_override("normal", surface(Color("#fff8ec"), Color("#dac6b5"), 15, 7))
	compact_brand = label("Pet Shop Supplier", browser, 16)
	compact_brand.hide()
	balance = label("", browser)
	page_title = label("Stock Order Portal", body, 23)
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	supplier_label = label("Pet Shop Supplier", body, 15)
	supplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	filters = BoxContainer.new()
	filters.vertical = true
	body.add_child(filters)
	search = LineEdit.new()
	search.placeholder_text = "Search products…"
	search.custom_minimum_size.y = 34
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_value: String): refresh_catalog())
	filters.add_child(search)
	var categories := HBoxContainer.new()
	var group := ButtonGroup.new()
	filters.add_child(categories)
	for name_on_chip in ["All", "Toys", "Food", "Accessories", "Grooming"]:
		var chip := button(name_on_chip, categories)
		chip.toggle_mode = true
		chip.button_group = group
		chip.button_pressed = name_on_chip == category
		chip.pressed.connect(select_category.bind(name_on_chip))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 75
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	status = label("", body)
	status.hide()
	var footer := HBoxContainer.new()
	body.add_child(footer)
	totals = label("", footer, 16)
	totals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order = button("Place order", footer)
	order.add_theme_stylebox_override("normal", surface(Color("#b6cda4"), Color("#829c76"), 9, 6))
	order.pressed.connect(place_order)
	refresh_catalog()


func fit_phone() -> void:
	var short_screen := size.y < 480.0 and size.x >= 650.0
	var width := minf(1040.0, size.x - 16.0) if short_screen else minf(474.0, size.x - 20.0)
	handset.custom_minimum_size = Vector2(width, maxf(0.0, size.y - 16.0))
	if compact != short_screen:
		compact = short_screen
		filters.vertical = not compact
		page_title.visible = not compact
		supplier_label.visible = not compact
		compact_brand.visible = compact
		refresh_catalog()
		if is_open():
			update_order()


func select_category(value: String) -> void:
	category = value
	refresh_catalog()


func refresh_catalog() -> void:
	scroll.scroll_vertical = 0
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var query := search.text.strip_edges().to_lower()
	for index in range(PRODUCTS.size()):
		var item: Array = PRODUCTS[index]
		if (category == "All" or category == item[1]) and (query.is_empty() or item[0].to_lower().contains(query)):
			add_product(index, item)
	if grid.get_child_count() == 0:
		label("No products found", grid)


func add_product(index: int, item: Array) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 69 if compact else 100
	card.add_theme_stylebox_override("panel", surface(Color("#fff7e7"), Color("#b99a80"), 9, 7))
	grid.add_child(card)
	var row := HBoxContainer.new()
	card.add_child(row)
	if index < quantities.size():
		var art := TextureRect.new()
		art.texture = shelf.product_previews[index].get_texture()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size.x = 70
		row.add_child(art)
	else:
		var art := label(item[3], row, 35)
		art.custom_minimum_size.x = 58
		art.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 1)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var title := label(item[0], details, 16)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var controls: Control = details
	if compact:
		controls = HBoxContainer.new()
		details.add_child(controls)
	label(money(item[2]), controls)
	if index >= quantities.size():
		label("Preview only", controls, 13)
		return
	var stepper := HBoxContainer.new()
	controls.add_child(stepper)
	var minus := button("−", stepper)
	var count := label(str(quantities[index]), stepper)
	count.custom_minimum_size.x = 30
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := button("+", stepper)
	minus.disabled = quantities[index] == 0
	minus.pressed.connect(change_quantity.bind(index, -1, count, minus))
	plus.pressed.connect(change_quantity.bind(index, 1, count, minus))


func change_quantity(index: int, delta: int, count: Label, minus: Button) -> void:
	quantities[index] = clampi(quantities[index] + delta, 0, 999)
	count.text = str(quantities[index])
	minus.disabled = quantities[index] == 0
	status.hide()
	update_order()


func subtotal() -> int:
	return quantities[0] * int(PRODUCTS[0][2]) + quantities[1] * int(PRODUCTS[1][2])


func update_order() -> void:
	var cost := subtotal()
	var delivery := FEE if cost > 0 else 0
	var summary := "%d items   ·   Subtotal %s   ·   Delivery %s   ·   Total %s" if compact else "%d items   ·   Subtotal %s\nDelivery %s   ·   Total %s"
	totals.text = summary % [
		quantities[0] + quantities[1], money(cost), money(delivery), money(cost + delivery)
	]
	balance.text = "Shop cash  %s" % money(shelf.shop_cash)
	order.disabled = cost == 0 or cost + delivery > shelf.shop_cash


func place_order() -> void:
	var cost := subtotal()
	if cost == 0 or not shelf.queue_order(quantities, cost + FEE):
		return
	quantities.fill(0)
	status.text = "Order placed. Delivery arrives in about 10 seconds."
	status.show()
	refresh_catalog()
	update_order()


func money(cents: int) -> String:
	return "$%.2f" % (cents / 100.0)


func label(value: String, parent: Control, font_size := 15) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_color_override("font_color", Color("#573e31"))
	item.add_theme_font_size_override("font_size", font_size)
	parent.add_child(item)
	return item


func button(value: String, parent: Control) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size = Vector2(38, 36)
	parent.add_child(item)
	return item


func surface(fill: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style
