extends Control

const Catalog := preload("res://retail_catalog.gd")
const AppIcon := preload("res://phone_app_icon.gd")

enum App { HOME, ORDER, UPGRADE, STAFF, SETTINGS }

const HOME_APPS := [
	{"id": App.ORDER, "title": "Order Stock", "color": Color("#C49E70"), "icon": AppIcon.Kind.ORDER},
	{"id": App.UPGRADE, "title": "Upgrade Shop", "color": Color("#8E9B7D"), "icon": AppIcon.Kind.UPGRADE},
	{"id": App.STAFF, "title": "Staff Portal", "color": Color("#BA8D99"), "icon": AppIcon.Kind.STAFF},
]
const PAGE_TITLES := ["PawPad", "Pet Shop Supplier", "Upgrade Shop", "Staff Portal", "Settings"]
const COCOA := Color("#5D5046")
const CREAM_COLOR := Color("#FFF6E8")
const WALLPAPER := Color("#D9C8AE")
const DEFAULT_REDUCE_MOTION := false
const DEFAULT_24_HOUR_CLOCK := false
const DEFAULT_MASTER_VOLUME := 100
const BRAND_GREEN := Color("#788769")
const WEBSITE_BACKGROUND := Color("#F0E6D5")
const PRODUCT_CARD := Color("#FAF3E7")
const HONEY := Color("#D6B58C")
const DUSTY_ROSE := Color("#C58F83")
const WEBSITE_BORDER := Color("#C9AB89")

@export var settings_path := "user://pawpad_settings.cfg"

@onready var shelf := $"../RetailShelf"
@onready var desk := $"../DaycareDesk"
@onready var phone: Button = $Phone
@onready var modal: ColorRect = $Modal

var scroll: ScrollContainer
var handset: PanelContainer
var wallpaper: Control
var storefront: PanelContainer
var store_scroll: ScrollContainer
var catalogue: VBoxContainer
var product_grid: GridContainer
var product_count: Label
var checkout: VBoxContainer
var checkout_items: VBoxContainer
var checkout_summary: Label
var orders_page: VBoxContainer
var orders_open := false
var cart_balance: Label
var cart_button: Button
var cart_link: Button
var cart_open := false
var app_stack: VBoxContainer
var app_header: HBoxContainer
var clock_text: Label
var balance_widget: Label
var heading: Label
var home: ScrollContainer
var home_content: VBoxContainer
var home_grid: GridContainer
var settings: ScrollContainer
var settings_rows: VBoxContainer
var staff: CenterContainer
var home_control: Button
var settings_control: Button
var app_transition: Tween
var app_icons: Array[Button] = []
var notifications: Dictionary[int, Panel] = {}
var reduce_motion := DEFAULT_REDUCE_MOTION
var use_24_hour_clock := DEFAULT_24_HOUR_CLOCK
var master_volume := DEFAULT_MASTER_VOLUME
var adjusting_volume := false
var mute_sound := false
var fullscreen := false
var previous_clock_minute := -1
var previous_wallet := -1
var previous_deliveries := -1
var previous_shop_level := -1
var previous_license_count := -1
var upgrade_filters: HBoxContainer
var upgrade_buttons: Dictionary[String, Button] = {}
var category_buttons: Dictionary[String, Button] = {}
var grid: GridContainer
var search: LineEdit
var totals: Label
var balance: Label
var order: Button
var status: Label
var category := "All"
var upgrade_section := "Licenses"
var active_app := App.HOME
var quantities := {}


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		reduce_motion = bool(config.get_value("appearance", "reduce_motion", DEFAULT_REDUCE_MOTION))
		use_24_hour_clock = bool(config.get_value("appearance", "24_hour_clock", DEFAULT_24_HOUR_CLOCK))
		master_volume = clampi(int(config.get_value("audio", "master_volume", DEFAULT_MASTER_VOLUME)), 0, 100)
		mute_sound = bool(config.get_value("audio", "muted", false))
		fullscreen = bool(config.get_value("display", "fullscreen", false))
	apply_audio()
	apply_display()
	build_webpage()
	resized.connect(fit_phone)
	fit_phone()
	phone.pressed.connect(open_page)
	set_process(false)


func is_open() -> bool:
	return modal.visible


func is_over_catalog(point: Vector2) -> bool:
	var area := store_scroll if active_app == App.ORDER else scroll
	return is_open() and area.visible and area.get_global_rect().has_point(point)


func scroll_catalog(delta: float) -> void:
	var area := store_scroll if active_app == App.ORDER else scroll
	area.get_v_scroll_bar().value -= delta


func open_page() -> void:
	modal.show()
	get_tree().call_group("shop_hud", "hide")
	fit_phone()
	open_app(App.HOME)
	refresh_status()
	set_process(true)


func close_page() -> void:
	modal.hide()
	set_process(false)
	get_tree().call_group("shop_hud", "show")


func open_app(app: App) -> void:
	var changed := active_app != app
	active_app = app
	heading.text = PAGE_TITLES[app]
	app_header.visible = app != App.HOME and app != App.ORDER
	wallpaper.visible = app != App.ORDER
	home.visible = app == App.HOME
	staff.visible = app == App.STAFF
	settings.visible = app == App.SETTINGS
	home_control.disabled = app == App.HOME
	settings_control.disabled = app == App.SETTINGS
	status.hide()
	if app != App.ORDER:
		search.release_focus()
	refresh_catalog()
	update_order()
	if changed:
		if is_instance_valid(app_transition):
			app_transition.kill()
		app_stack.modulate.a = 1.0
		if not reduce_motion and app != App.SETTINGS:
			app_stack.modulate.a = 0.55
			app_transition = create_tween()
			app_transition.tween_property(app_stack, "modulate:a", 1.0, 0.16)


func _process(_delta: float) -> void:
	refresh_status()


func refresh_status() -> void:
	var minutes: int = desk.shop_clock_minutes()
	if minutes != previous_clock_minute:
		previous_clock_minute = minutes
		var hour := floori(minutes / 60.0)
		clock_text.text = "%02d:%02d" % [hour, minutes % 60] if use_24_hour_clock else "%d:%02d" % [posmod(hour - 1, 12) + 1, minutes % 60]
	var wallet: int = shelf.shop_cash
	var deliveries: int = shelf.pending_orders.size()
	var level: int = shelf.shop_level()
	var owned_count: int = shelf.owned_licenses.size()
	if wallet != previous_wallet or deliveries != previous_deliveries or level != previous_shop_level or owned_count != previous_license_count:
		previous_wallet = wallet
		previous_deliveries = deliveries
		previous_shop_level = level
		previous_license_count = owned_count
		balance_widget.text = money(wallet)
		balance.text = "Shop cash  %s" % money(wallet)
		if active_app == App.ORDER and orders_open:
			refresh_orders()
		update_order()
		set_notification(App.ORDER, deliveries > 0)
		var license_available := false
		for license: Dictionary in Catalog.LICENSES:
			if license.id not in shelf.owned_licenses and level >= license.level and wallet >= license.price:
				license_available = true
				break
		set_notification(App.UPGRADE, license_available)


func set_notification(app: App, enabled: bool) -> void:
	if notifications.has(app):
		notifications[app].visible = enabled


func build_webpage() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(center)
	handset = PanelContainer.new()
	handset.add_theme_stylebox_override("panel", surface(Color("#5d5046"), Color("#8b6853"), 29, 9))
	center.add_child(handset)
	var phone_stack := VBoxContainer.new()
	phone_stack.add_theme_constant_override("separation", 4)
	handset.add_child(phone_stack)
	var speaker := Panel.new()
	speaker.custom_minimum_size = Vector2(56, 5)
	speaker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speaker.add_theme_stylebox_override("panel", surface(Color("#40352d"), Color("#40352d"), 4, 0))
	phone_stack.add_child(speaker)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", surface(WALLPAPER, Color("#B79F82"), 20, 10))
	phone_stack.add_child(page)
	wallpaper = icon_art(AppIcon.Kind.WALLPAPER, Vector2.ZERO)
	page.add_child(wallpaper)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	page.add_child(body)

	var status_bar := HBoxContainer.new()
	body.add_child(status_bar)
	clock_text = label("9:00", status_bar, 13)
	clock_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_bar.add_child(icon_art(AppIcon.Kind.STATUS, Vector2(59, 19)))

	app_stack = VBoxContainer.new()
	app_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_stack.add_theme_constant_override("separation", 5)
	body.add_child(app_stack)
	app_header = HBoxContainer.new()
	app_stack.add_child(app_header)
	heading = label("PawPad", app_header, 18)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	balance = label("", app_header)
	home = ScrollContainer.new()
	home.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	home.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	home.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_stack.add_child(home)
	var home_inset := MarginContainer.new()
	home_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_inset.add_theme_constant_override("margin_left", 10)
	home_inset.add_theme_constant_override("margin_right", 10)
	home.add_child(home_inset)
	home_content = VBoxContainer.new()
	home_content.add_theme_constant_override("separation", 13)
	home_inset.add_child(home_content)
	label("PawPad", home_content, 28)
	var widget := PanelContainer.new()
	widget.add_theme_stylebox_override("panel", surface(Color("#AAB495"), Color("#8E9B7D"), 18, 12))
	home_content.add_child(widget)
	var widget_items := HBoxContainer.new()
	widget_items.add_theme_constant_override("separation", 11)
	widget.add_child(widget_items)
	widget_items.add_child(icon_art(AppIcon.Kind.WALLET, Vector2(43, 43)))
	var wallet_text := VBoxContainer.new()
	wallet_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet_text.add_theme_constant_override("separation", 0)
	widget_items.add_child(wallet_text)
	label("Shop balance", wallet_text, 13)
	balance_widget = label(money(shelf.shop_cash), wallet_text, 24)
	balance_widget.add_theme_color_override("font_color", Color("#3E5544"))
	widget_items.add_child(icon_art(AppIcon.Kind.PAW, Vector2(50, 43)))
	home_grid = GridContainer.new()
	home_grid.columns = 3
	home_grid.add_theme_constant_override("h_separation", 8)
	home_grid.add_theme_constant_override("v_separation", 8)
	home_content.add_child(home_grid)
	for app: Dictionary in HOME_APPS:
		add_app_tile(app)
	staff = CenterContainer.new()
	staff.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_stack.add_child(staff)
	var coming_soon := label("Staff Portal is coming soon.", staff, 19)
	coming_soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_settings()
	build_storefront()
	upgrade_filters = HBoxContainer.new()
	app_stack.add_child(upgrade_filters)
	var upgrade_group := ButtonGroup.new()
	for section in ["Licenses", "Stockroom", "Shelves", "Expand"]:
		var chip := button(section, upgrade_filters)
		chip.toggle_mode = true
		chip.button_group = upgrade_group
		chip.button_pressed = section == upgrade_section
		chip.pressed.connect(select_upgrade.bind(section))
		upgrade_buttons[section] = chip
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 75
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_stack.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	status = label("", app_stack)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.hide()
	build_dock(body)
	open_app(App.HOME)


func build_storefront() -> void:
	storefront = PanelContainer.new()
	storefront.size_flags_vertical = Control.SIZE_EXPAND_FILL
	storefront.add_theme_stylebox_override("panel", surface(WEBSITE_BACKGROUND, WEBSITE_BORDER, 9, 4))
	app_stack.add_child(storefront)
	var website := VBoxContainer.new()
	website.add_theme_constant_override("separation", 4)
	storefront.add_child(website)

	var browser := HBoxContainer.new()
	website.add_child(browser)
	var back := website_button("←", browser)
	back.tooltip_text = "Back"
	back.pressed.connect(func():
		if cart_open or orders_open:
			show_catalogue()
		else:
			open_app(App.HOME)
	)
	var reload := website_button("↻", browser)
	reload.tooltip_text = "Refresh PawSupply"
	reload.pressed.connect(func():
		refresh_catalog()
		update_order()
	)
	var url := label("pawsupply.shop", browser, 14)
	url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	url.add_theme_stylebox_override("normal", surface(PRODUCT_CARD, WEBSITE_BORDER, 13, 6))
	var menu := MenuButton.new()
	menu.text = "⋯"
	menu.tooltip_text = "Browser menu"
	browser.add_child(menu)
	menu.get_popup().add_item("Refresh PawSupply", 0)
	menu.get_popup().add_item("Back to PawPad", 1)
	menu.get_popup().id_pressed.connect(func(id: int):
		if id == 0:
			reload.pressed.emit()
		else:
			open_app(App.HOME)
	)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	website_panel(website, header, BRAND_GREEN, 0, 7)
	var brand := HBoxContainer.new()
	header.add_child(brand)
	brand.add_child(icon_art(AppIcon.Kind.PAW, Vector2(24, 24)))
	var nameplate := label("PawSupply", brand, 19)
	nameplate.add_theme_color_override("font_color", PRODUCT_CARD)
	nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(icon_art(AppIcon.Kind.CART, Vector2(22, 22)))
	cart_link = storefront_link("0", brand)
	cart_link.tooltip_text = "View cart"
	cart_link.pressed.connect(show_checkout)
	var links := HBoxContainer.new()
	header.add_child(links)
	storefront_link("Home", links).pressed.connect(show_catalogue)
	storefront_link("My orders", links).pressed.connect(show_orders)

	store_scroll = ScrollContainer.new()
	store_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	store_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	store_scroll.custom_minimum_size.y = 36
	website.add_child(store_scroll)
	var store_pages := VBoxContainer.new()
	store_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store_scroll.add_child(store_pages)
	catalogue = VBoxContainer.new()
	catalogue.add_theme_constant_override("separation", 7)
	store_pages.add_child(catalogue)
	build_store_banner()
	var catalogue_heading := HBoxContainer.new()
	catalogue.add_child(catalogue_heading)
	label("Shop products", catalogue_heading, 17).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	product_count = label("", catalogue_heading, 12)
	search = LineEdit.new()
	search.placeholder_text = "Search catalogue…"
	search.custom_minimum_size.y = 34
	search.add_theme_stylebox_override("normal", surface(PRODUCT_CARD, WEBSITE_BORDER, 8, 6))
	search.text_changed.connect(func(_value: String): refresh_products())
	catalogue.add_child(search)
	var categories := HFlowContainer.new()
	catalogue.add_child(categories)
	var group := ButtonGroup.new()
	for name_on_chip in ["All", "Toys", "Food", "Accessories", "Grooming"]:
		var chip := website_button(name_on_chip, categories)
		chip.toggle_mode = true
		var chip_fill := Color("#E2D4BC")
		chip.custom_minimum_size = Vector2(24, 21)
		chip.add_theme_font_size_override("font_size", 11)
		chip.add_theme_stylebox_override("normal", surface(chip_fill, chip_fill, 12, 3))
		chip.add_theme_stylebox_override("hover", surface(chip_fill.lightened(0.13), chip_fill, 12, 3))
		chip.add_theme_stylebox_override("pressed", surface(BRAND_GREEN, BRAND_GREEN, 12, 3))
		chip.add_theme_stylebox_override("hover_pressed", chip.get_theme_stylebox("pressed"))
		chip.button_group = group
		chip.button_pressed = name_on_chip == category
		chip.pressed.connect(select_category.bind(name_on_chip))
		category_buttons[name_on_chip] = chip
	product_grid = GridContainer.new()
	product_grid.columns = 2
	product_grid.add_theme_constant_override("h_separation", 7)
	product_grid.add_theme_constant_override("v_separation", 7)
	catalogue.add_child(product_grid)

	checkout = VBoxContainer.new()
	checkout.add_theme_constant_override("separation", 8)
	store_pages.add_child(checkout)
	label("Checkout", checkout, 20)
	checkout_items = VBoxContainer.new()
	checkout.add_child(checkout_items)
	checkout_summary = label("", checkout, 14)
	orders_page = VBoxContainer.new()
	store_pages.add_child(orders_page)

	var cart_footer := HBoxContainer.new()
	website_panel(website, cart_footer, Color("#E1D3BC"), 0, 7)
	var cart_details := VBoxContainer.new()
	cart_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_footer.add_child(cart_details)
	totals = label("", cart_details, 12)
	cart_balance = label("", cart_details, 11)
	cart_button = website_button("View cart", cart_footer, true)
	cart_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cart_button.pressed.connect(show_checkout)
	order = website_button("Place order", cart_footer, true)
	order.pressed.connect(place_order)


func build_store_banner() -> void:
	var promotion := HBoxContainer.new()
	website_panel(catalogue, promotion, HONEY, 9, 8)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	promotion.add_child(copy)
	label("YOUR WHOLESALE PARTNER", copy, 11)
	var slogan := label("Good things for little paws.", copy, 17)
	slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label("Stock up on their favourite things.", copy, 11).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var artwork := Control.new()
	artwork.custom_minimum_size = Vector2(90, 51)
	promotion.add_child(artwork)
	var treats := product_art(0, Vector2.ZERO)
	artwork.add_child(treats)
	treats.position = Vector2(36, 0)
	treats.size = Vector2(54, 51)
	var bone := product_art(1, Vector2.ZERO)
	artwork.add_child(bone)
	bone.position = Vector2(0, 14)
	bone.size = Vector2(62, 37)


func website_panel(parent: Control, content: Control, fill: Color, radius: int, padding: int) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", surface(fill, fill.darkened(0.11), radius, padding))
	parent.add_child(panel)
	panel.add_child(content)


func website_button(caption: String, parent: Control, primary := false) -> Button:
	var control := button(caption, parent)
	control.custom_minimum_size = Vector2(29, 28)
	control.add_theme_font_size_override("font_size", 13)
	var fill := BRAND_GREEN if primary else PRODUCT_CARD
	var text_color := PRODUCT_CARD if primary else COCOA
	control.add_theme_stylebox_override("normal", surface(fill, fill.darkened(0.12), 12, 5))
	control.add_theme_stylebox_override("hover", surface(fill.lightened(0.1), fill.darkened(0.12), 12, 5))
	for state in ["pressed", "hover_pressed"]:
		control.add_theme_stylebox_override(state, surface(BRAND_GREEN.darkened(0.28), BRAND_GREEN, 12, 5))
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		control.add_theme_color_override(state, text_color)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(state, PRODUCT_CARD)
	return control


func storefront_link(caption: String, parent: Control) -> Button:
	var link := website_button(caption, parent)
	link.flat = true
	link.custom_minimum_size = Vector2(0, 19)
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		link.add_theme_color_override(state, PRODUCT_CARD)
	link.add_theme_stylebox_override("hover", surface(BRAND_GREEN.darkened(0.12), BRAND_GREEN, 6, 3))
	return link


func add_app_tile(app: Dictionary) -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 5)
	home_grid.add_child(cell)
	var tile := icon_button(app.title, app.icon, app.color, 82, 18, cell)
	app_icons.append(tile)
	tile.pressed.connect(open_app.bind(app.id))
	tile.resized.connect(func(): tile.pivot_offset = tile.size * 0.5)
	tile.mouse_entered.connect(animate_icon.bind(tile, 1.04))
	tile.mouse_exited.connect(animate_icon.bind(tile, 1.0))
	tile.button_down.connect(animate_icon.bind(tile, 0.95))
	tile.button_up.connect(animate_icon.bind(tile, 1.0))
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", surface(Color("#A95456"), CREAM_COLOR, 8, 0))
	tile.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -16
	dot.offset_top = 4
	dot.offset_right = -4
	dot.offset_bottom = 16
	dot.hide()
	notifications[app.id] = dot
	var app_name := label(app.title, cell, 14)
	app_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app_name.mouse_filter = Control.MOUSE_FILTER_IGNORE


func animate_icon(tile: Button, scale_factor: float) -> void:
	var previous: Variant = tile.get_meta("motion", false)
	if previous is Tween and previous.is_valid():
		previous.kill()
	if reduce_motion:
		tile.scale = Vector2.ONE
		return
	var motion := create_tween()
	tile.set_meta("motion", motion)
	motion.tween_property(tile, "scale", Vector2.ONE * scale_factor, 0.11).set_trans(Tween.TRANS_QUAD)


func icon_art(kind: int, minimum: Vector2) -> Control:
	var art := AppIcon.new()
	art.kind = kind
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = minimum
	art.resized.connect(art.queue_redraw)
	return art


func icon_button(caption: String, kind: int, tint: Color, side: int, radius: int, parent: Control) -> Button:
	var tile := button("", parent)
	tile.tooltip_text = caption
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.custom_minimum_size = Vector2.ONE * side
	tile.add_theme_stylebox_override("normal", surface(tint, tint.darkened(0.08), radius, 0))
	tile.add_theme_stylebox_override("hover", surface(tint.lightened(0.07), tint, radius, 0))
	tile.add_theme_stylebox_override("pressed", surface(tint.darkened(0.10), tint.darkened(0.13), radius, 0))
	tile.add_theme_stylebox_override("hover_pressed", tile.get_theme_stylebox("pressed"))
	tile.add_theme_stylebox_override("disabled", surface(tint.darkened(0.04), tint.darkened(0.12), radius, 0))
	var art := icon_art(kind, Vector2.ZERO)
	tile.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := 13.0 if side > 48 else 6.0
	art.offset_left = inset
	art.offset_top = inset
	art.offset_right = -inset
	art.offset_bottom = -inset
	return tile


func build_dock(parent: Control) -> void:
	var dock := PanelContainer.new()
	dock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dock.add_theme_stylebox_override("panel", surface(Color(0.96, 0.91, 0.81, 0.68), Color("#B8A080"), 16, 5))
	parent.add_child(dock)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 9)
	dock.add_child(tools)
	home_control = icon_button("Home", AppIcon.Kind.HOME, Color("#8E9B7D"), 34, 9, tools)
	home_control.pressed.connect(open_app.bind(App.HOME))
	settings_control = icon_button("Settings", AppIcon.Kind.SETTINGS, Color("#909C97"), 34, 9, tools)
	settings_control.pressed.connect(open_app.bind(App.SETTINGS))
	var exit := icon_button("Exit PawPad", AppIcon.Kind.EXIT, Color("#B88B81"), 34, 9, tools)
	exit.pressed.connect(close_page)
	var indicator := Panel.new()
	indicator.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	indicator.custom_minimum_size = Vector2(76, 3)
	indicator.add_theme_stylebox_override("panel", surface(COCOA, COCOA, 3, 0))
	parent.add_child(indicator)


func build_settings() -> void:
	settings = ScrollContainer.new()
	settings.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_stack.add_child(settings)
	settings_rows = VBoxContainer.new()
	settings_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(settings_rows)

	var volume_label := label("Master volume  %d%%" % master_volume, settings_rows)
	var volume := HSlider.new()
	volume.max_value = 100
	volume.step = 1
	volume.value = master_volume
	volume.custom_minimum_size.y = 24
	volume.tooltip_text = "Master volume"
	settings_rows.add_child(volume)
	volume.value_changed.connect(func(value: float):
		master_volume = roundi(value)
		volume_label.text = "Master volume  %d%%" % master_volume
		apply_audio()
		if not adjusting_volume:
			save_settings()
	)
	volume.drag_started.connect(func(): adjusting_volume = true)
	volume.drag_ended.connect(func(changed: bool):
		adjusting_volume = false
		if changed:
			save_settings()
	)
	var mute := settings_toggle("Mute sound", mute_sound)
	mute.toggled.connect(func(enabled: bool):
		mute_sound = enabled
		apply_audio()
		save_settings()
	)
	var display: CheckButton
	if OS.has_feature("pc") and DisplayServer.get_name() != "headless":
		display = settings_toggle("Fullscreen", fullscreen)
		display.toggled.connect(func(enabled: bool):
			fullscreen = enabled
			apply_display()
			save_settings()
		)
	var motion := settings_toggle("Reduce motion", reduce_motion)
	var clock := settings_toggle("24-hour clock", use_24_hour_clock)
	motion.toggled.connect(func(enabled: bool): apply_settings(enabled, use_24_hour_clock))
	clock.toggled.connect(func(enabled: bool):
		apply_settings(reduce_motion, enabled)
	)
	var restore := button("Restore defaults", settings_rows)
	restore.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	restore.pressed.connect(func():
		master_volume = DEFAULT_MASTER_VOLUME
		mute_sound = false
		fullscreen = false
		volume.set_value_no_signal(master_volume)
		volume_label.text = "Master volume  %d%%" % master_volume
		mute.set_pressed_no_signal(mute_sound)
		if is_instance_valid(display):
			display.set_pressed_no_signal(fullscreen)
		apply_audio()
		apply_display()
		motion.set_pressed_no_signal(DEFAULT_REDUCE_MOTION)
		clock.set_pressed_no_signal(DEFAULT_24_HOUR_CLOCK)
		apply_settings(DEFAULT_REDUCE_MOTION, DEFAULT_24_HOUR_CLOCK)
	)


func settings_toggle(caption: String, enabled: bool) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = caption
	toggle.button_pressed = enabled
	var normal := surface(Color("#F0DFC4"), Color("#B79F82"), 9, 8)
	var hover := surface(Color("#F8E9D1"), Color("#A58B70"), 9, 8)
	for state in ["normal", "pressed"]:
		toggle.add_theme_stylebox_override(state, normal)
	for state in ["hover", "hover_pressed"]:
		toggle.add_theme_stylebox_override(state, hover)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(state, COCOA)
	settings_rows.add_child(toggle)
	return toggle


func apply_settings(motion_enabled: bool, clock_enabled: bool) -> void:
	if reduce_motion != motion_enabled:
		reduce_motion = motion_enabled
		for tile in app_icons:
			animate_icon(tile, 1.0)
	if use_24_hour_clock != clock_enabled:
		use_24_hour_clock = clock_enabled
		previous_clock_minute = -1
		refresh_status()
	save_settings()


func apply_audio() -> void:
	AudioServer.set_bus_volume_linear(0, master_volume / 100.0)
	AudioServer.set_bus_mute(0, mute_sound or master_volume == 0)


func apply_display() -> void:
	if OS.has_feature("pc") and DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "muted", mute_sound)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("appearance", "reduce_motion", reduce_motion)
	config.set_value("appearance", "24_hour_clock", use_24_hour_clock)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Could not save PawPad settings: %s" % error_string(error))


func fit_phone() -> void:
	var short_screen := size.y < 480.0 and size.x >= 610.0
	var width := minf(1040.0, size.x - 16.0) if short_screen else minf(474.0, size.x - 20.0)
	handset.custom_minimum_size = Vector2(width, maxf(0.0, size.y - 16.0))
	home_grid.columns = 3 if width >= 350.0 else 2
	fit_product_grid(width)


func fit_product_grid(handset_width: float) -> void:
	# Allow for the frame, page and storefront insets before the grid lays out.
	var available := handset_width - 46.0 - store_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if available >= 395:
		product_grid.columns = 4
	elif available >= 305:
		product_grid.columns = 3
	elif available >= 193:
		product_grid.columns = 2
	else:
		product_grid.columns = 1


func select_category(value: String) -> void:
	category = value
	category_buttons[value].button_pressed = true
	status.hide()
	refresh_products()


func select_upgrade(value: String) -> void:
	upgrade_section = value
	upgrade_buttons[value].button_pressed = true
	status.hide()
	refresh_catalog()


func refresh_catalog() -> void:
	storefront.visible = active_app == App.ORDER
	upgrade_filters.visible = active_app == App.UPGRADE
	scroll.visible = active_app == App.UPGRADE
	if storefront.visible:
		refresh_products()
		refresh_checkout()
		return
	if not scroll.visible:
		return
	scroll.scroll_vertical = 0
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	grid.columns = 1
	match upgrade_section:
		"Expand":
			add_expansion_listing()
		"Shelves":
			add_shelf_listing()
		"Stockroom":
			add_stockroom_listing()
		"Licenses":
			for license: Dictionary in Catalog.LICENSES:
				add_license_listing(license)


func refresh_products() -> void:
	for child in product_grid.get_children():
		product_grid.remove_child(child)
		child.queue_free()
	var query := search.text.strip_edges().to_lower()
	for index: int in shelf.unlocked_products():
		var item: Dictionary = shelf.products[index]
		if (category == "All" or category == item.category) and (query.is_empty() or item.name.to_lower().contains(query)):
			add_product(index, item)
	var count := product_grid.get_child_count()
	product_count.text = "%d product%s" % [count, "" if count == 1 else "s"]
	if count == 0:
		label("No products found", product_grid)


func show_catalogue() -> void:
	cart_open = false
	orders_open = false
	refresh_products()
	update_order()
	store_scroll.scroll_vertical = 0


func show_checkout() -> void:
	cart_open = true
	orders_open = false
	search.release_focus()
	refresh_checkout()
	update_order()
	store_scroll.scroll_vertical = 0


func show_orders() -> void:
	orders_open = true
	cart_open = false
	search.release_focus()
	refresh_orders()
	update_order()
	store_scroll.scroll_vertical = 0


func refresh_orders() -> void:
	for child in orders_page.get_children():
		orders_page.remove_child(child)
		child.queue_free()
	label("My orders", orders_page, 18)
	if shelf.pending_orders.is_empty():
		label("No deliveries on the way.", orders_page, 13)
	for delivery: Dictionary in shelf.pending_orders:
		var details := VBoxContainer.new()
		website_panel(orders_page, details, PRODUCT_CARD, 8, 6)
		label("On the way", details, 14)
		for index: int in delivery.units:
			label("%d × %s" % [delivery.units[index], shelf.products[index].name], details, 13)


func refresh_checkout() -> void:
	for child in checkout_items.get_children():
		checkout_items.remove_child(child)
		child.queue_free()
	if quantities.is_empty():
		label("Your cart is empty.", checkout_items)
	for index: int in quantities:
		var item: Dictionary = shelf.products[index]
		var row := HBoxContainer.new()
		website_panel(checkout_items, row, PRODUCT_CARD, 8, 6)
		row.add_child(product_art(index, Vector2(35, 34)))
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		label(item.name, details, 14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var line := label("", details, 12)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_quantity_controls(index, row, false, line)


func add_expansion_listing() -> void:
	var details := VBoxContainer.new()
	website_panel(grid, details, PRODUCT_CARD, 9, 9)
	var level: int = shelf.shop_expansion_level
	var maximum: int = shelf.EXPANSION_PRICES.size()
	label("Shop expansion", details, 18)
	label("Expansion %d of %d installed" % [level, maximum], details, 13)
	if level >= maximum:
		label("Both expansions are installed.", details, 14)
		return
	var description := label("Extend the sales floor by 2 metres and make room for two more retail shelves.", details, 14)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var price: int = shelf.EXPANSION_PRICES[level]
	var buy := button("Expand shop  %s" % money(price), details)
	buy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buy.disabled = shelf.shop_cash < price
	buy.pressed.connect(func():
		if shelf.buy_shop_expansion():
			status.text = "Shop expanded. Use Rearrange to set up the new floor space."
			status.show()
			refresh_catalog()
			update_order()
	)


func add_shelf_listing() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", surface(Color("#fff7e7"), Color("#b99a80"), 9, 7))
	grid.add_child(card)
	var row := HBoxContainer.new()
	card.add_child(row)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	label("Retail shelf", details, 17)
	var available: int = shelf.rack_capacity() - shelf.rack_frames.size()
	var open_slot: int = shelf.available_shelf_slot()
	var space_text := "%d more shelves can fit in this shop" % available
	if available > 0 and open_slot == -1:
		space_text = "Rearrange your shelves to free an installation spot."
	label(space_text, details)
	var buy := button("Buy shelf  %s" % money(shelf.SHELF_PRICE), row)
	buy.disabled = open_slot == -1 or shelf.shop_cash < shelf.SHELF_PRICE
	buy.pressed.connect(buy_extra_shelf)


func buy_extra_shelf() -> void:
	if shelf.buy_shelf():
		status.text = "New shelf installed in the shop."
		status.show()
		refresh_catalog()
		update_order()


func add_stockroom_listing() -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", surface(Color("#fff7e7"), Color("#b99a80"), 9, 7))
	grid.add_child(card)
	var row := HBoxContainer.new()
	card.add_child(row)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	label("Stockroom rack", details, 17)
	var description := label("Two racks display 12 product crates." if shelf.stockroom_expanded else "Add a second rack and display 12 product crates instead of 6.", details, 14)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if shelf.stockroom_expanded:
		label("Installed", details, 13)
		return
	var buy := button("Upgrade  %s" % money(shelf.STOCKROOM_UPGRADE_PRICE), row)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.disabled = shelf.shop_cash < shelf.STOCKROOM_UPGRADE_PRICE
	buy.pressed.connect(func():
		if shelf.buy_stockroom_upgrade():
			status.text = "Second rack installed in the stockroom."
			status.show()
			refresh_catalog()
			update_order()
	)


func add_license_listing(license: Dictionary) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", surface(Color("#fff7e7"), Color("#b99a80"), 9, 7))
	grid.add_child(card)
	var row := HBoxContainer.new()
	card.add_child(row)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	label(license.name, details, 17)
	var names := PackedStringArray()
	for product: Dictionary in license.products:
		names.append(product.name)
	var contents := label(" · ".join(names), details, 13)
	contents.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned: bool = license.id in shelf.owned_licenses
	var level_met: bool = shelf.shop_level() >= license.level
	var requirements := "Owned" if owned else "Level %d · %s" % [license.level, money(license.price)]
	label(requirements, details, 13)
	if not owned:
		var buy := button("Buy license", row)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = not level_met or shelf.shop_cash < license.price
		if not level_met:
			buy.text = "Locked"
		elif shelf.shop_cash < license.price:
			buy.text = "Need %s more" % money(license.price - shelf.shop_cash)
		buy.pressed.connect(func():
			if shelf.buy_license(license.id):
				status.text = "%s unlocked. Its four products are available to order." % license.name
				status.show()
				refresh_catalog()
				update_order()
		)


func add_product(index: int, item: Dictionary) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", surface(PRODUCT_CARD, WEBSITE_BORDER, 9, 5))
	product_grid.add_child(card)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 4)
	card.add_child(details)
	var preview := product_art(index, Vector2(0, 68))
	var tint := HONEY.lightened(0.26) if item.category == "Food" else BRAND_GREEN.lightened(0.57)
	website_panel(details, preview, tint, 7, 3)
	card.resized.connect(func(): preview.custom_minimum_size.y = clampf(card.size.x * 0.64, 62, 96))
	var category_name: String = item.category
	match category_name:
		"Food":
			category_name = "Food & treats"
		"Toys":
			category_name = "Pet toys"
	var category_label := label(category_name.to_upper(), details, 10)
	category_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var title := label(item.name, details, 13)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label(money(item.wholesale), details, 13)
	var availability := label("Per unit · In stock", details, 10)
	availability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_quantity_controls(index, details, true)


func product_art(index: int, minimum: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = shelf.product_thumbnail(index)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = minimum
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func add_quantity_controls(index: int, parent: Control, catalogue_card: bool, line: Label = null) -> void:
	var add: Button
	if catalogue_card:
		add = website_button("+ Add to cart", parent, true)
		add.add_theme_font_size_override("font_size", 11)
	var stepper := HBoxContainer.new()
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(stepper)
	var minus := website_button("−", stepper)
	var count := label("", stepper, 14)
	count.custom_minimum_size.x = 22
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plus := website_button("+", stepper)
	minus.custom_minimum_size.x = 23
	plus.custom_minimum_size.x = 23
	var sync := func():
		var amount: int = quantities.get(index, 0)
		count.text = str(amount)
		plus.disabled = amount >= 999
		if catalogue_card:
			add.visible = amount == 0
			stepper.visible = amount > 0
		else:
			var unit_price: int = shelf.products[index].wholesale
			line.text = "%s each · %s" % [money(unit_price), money(unit_price * amount)]
	sync.call()
	if catalogue_card:
		add.pressed.connect(change_quantity.bind(index, 1, sync))
	minus.pressed.connect(change_quantity.bind(index, -1, sync))
	plus.pressed.connect(change_quantity.bind(index, 1, sync))


func change_quantity(index: int, delta: int, sync: Callable) -> void:
	var amount := clampi(int(quantities.get(index, 0)) + delta, 0, 999)
	if amount == 0:
		quantities.erase(index)
	else:
		quantities[index] = amount
	if cart_open and amount == 0:
		refresh_checkout()
	else:
		sync.call()
	status.hide()
	update_order()


func subtotal() -> int:
	var cost := 0
	for index: int in quantities:
		cost += quantities[index] * int(shelf.products[index].wholesale)
	return cost


func update_order() -> void:
	var cost := subtotal()
	var delivery := Catalog.DELIVERY_FEE if cost > 0 else 0
	var items := 0
	for amount: int in quantities.values():
		items += amount
	totals.text = "YOUR CART · %d ITEM%s\n%s" % [items, "" if items == 1 else "S", money(cost + delivery if cart_open else cost)]
	cart_balance.text = "Available shop balance: %s" % money(shelf.shop_cash)
	cart_link.text = str(items)
	catalogue.visible = not cart_open and not orders_open
	checkout.visible = cart_open
	orders_page.visible = orders_open
	cart_button.visible = not cart_open
	order.visible = cart_open
	checkout_summary.text = "Subtotal  %s\nDelivery  %s\nTotal  %s\nAvailable shop balance  %s" % [money(cost), money(delivery), money(cost + delivery), money(shelf.shop_cash)]
	balance.text = "Shop cash  %s" % money(shelf.shop_cash)
	order.disabled = cost == 0 or cost + delivery > shelf.shop_cash


func place_order() -> void:
	if not shelf.queue_order(quantities):
		return
	quantities.clear()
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
