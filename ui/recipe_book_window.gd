class_name RecipeBookWindow
extends CanvasLayer
## Libro de recetas (sesión 48, César: «una especie de libro o ayuda que haga de JEI y explique claramente cómo hacer
## cada receta»). Se abre con L. A la izquierda, todos los ítems con un buscador; a la derecha, la ficha del elegido:
## - «Cómo se hace»: cómo se consigue si no sale (solo) de una receta (`ItemData.source_key`) y cada receta que lo da,
##   con la construcción donde se hace, lo que pide y da, el tiempo y cuánto da por minuto.
## - «Para qué sirve»: las recetas que lo gastan y las construcciones que lo piden para construirse.
## Clic en un ítem (en la lista o dentro de una receta) enseña cómo se hace; clic derecho, para qué sirve. Con cualquier
## ventana abierta, R y U sobre un ítem (una casilla del inventario, de una máquina…) abren el libro en ese ítem, como en
## JEI. «Atrás» (o Retroceso) vuelve a lo anterior. El tamaño es fijo: lo largo se desplaza dentro de cada columna.
## Los datos salen de `RecipeIndex`. Lo no descubierto (lo que nunca ha estado en la mochila, `WorldState.discovered_items`)
## sale como una silueta oscura con «???», también dentro de las recetas, y su ficha no enseña nada más.
## Paso 5 (sesión 48): en «Cómo se hace», la ruta completa (lo que hace falta en bruto para 1 unidad y por qué
## construcciones pasa) y, en cada receta, el botón «Construir» que pone su construcción en la mano (como el catálogo).
## Abajo, la ayuda con chapitas de tecla (César: el texto solo apenas se veía).

enum Mode { HOW, USES }

const LIST_SIZE: Vector2 = Vector2(300.0, 440.0)
const DETAIL_SIZE: Vector2 = Vector2(600.0, 440.0)
const LIST_COLUMNS: int = 5
const LIST_ICON: float = 50.0
const RECIPE_ICON: float = 38.0
const STATION_ICON: Vector2 = Vector2(28.0, 28.0)
const HISTORY_LIMIT: int = 50
## Metadato de los botones de ítem: el ítem que enseñan (así R y U los encuentran bajo el ratón).
const ITEM_META: StringName = &"recipe_book_item"
## Solo desarrollo: true enseña todos los ítems aunque no se hayan descubierto.
const SHOW_ALL: bool = false
## Color del icono de lo no descubierto: una silueta oscura.
const UNKNOWN_TINT: Color = Color(0.0, 0.0, 0.0, 0.85)
const UNKNOWN_NAME: String = "???"

var _window: UiWindow
var _search: LineEdit
var _list_buttons: Dictionary[ItemData, Button] = {}
var _head_icon: TextureRect
var _head_name: Label
var _back: UiTabButton
var _tab_how: UiTabButton
var _tab_uses: UiTabButton
var _scroll: ScrollContainer
var _entries: VBoxContainer
var _item: ItemData = null
var _mode: Mode = Mode.HOW
var _history: Array[Dictionary] = []
## Para «Construir»: lo pone `GameHud`. Sin él, no sale el botón.
var builder: BuildController = null


func _ready() -> void:
	layer = 5
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_window = UiWindow.new(tr("BOOK_TITLE"))
	center.add_child(_window)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_window.content.add_child(row)
	# Izquierda: buscador y todos los ítems.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LIST_SIZE.x
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	_search = LineEdit.new()
	_search.placeholder_text = tr("BOOK_SEARCH")
	_search.clear_button_enabled = true
	_search.add_theme_font_size_override("font_size", 14)
	_search.text_changed.connect(_on_search)
	left.add_child(_search)
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(LIST_SIZE.x, LIST_SIZE.y - 44.0)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(list_scroll)
	var grid := GridContainer.new()
	grid.columns = LIST_COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	list_scroll.add_child(grid)
	for item: ItemData in Content.CATALOG.items:
		if item == null:
			continue
		var button: Button = _make_item_button(item, LIST_ICON)
		grid.add_child(button)
		_list_buttons[item] = button
	row.add_child(VSeparator.new())
	# Derecha: la ficha.
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = DETAIL_SIZE.x
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	right.add_child(head)
	_back = UiTabButton.new("<  " + tr("BOOK_BACK"))
	_back.pressed.connect(_go_back)
	head.add_child(_back)
	_head_icon = SlotUI.make_icon_rect()
	_head_icon.custom_minimum_size = Vector2(44.0, 44.0)
	head.add_child(_head_icon)
	_head_name = _label("", 20, UiStyle.TITLE)
	_head_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head_name.clip_text = true
	_head_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_head_name)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	right.add_child(tabs)
	_tab_how = UiTabButton.new(tr("BOOK_HOW"))
	_tab_how.pressed.connect(func() -> void: show_item(_item, Mode.HOW))
	tabs.add_child(_tab_how)
	_tab_uses = UiTabButton.new(tr("BOOK_USES"))
	_tab_uses.pressed.connect(func() -> void: show_item(_item, Mode.USES))
	tabs.add_child(_tab_uses)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(DETAIL_SIZE.x, DETAIL_SIZE.y - 96.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_entries = VBoxContainer.new()
	_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries.add_theme_constant_override("separation", 8)
	_scroll.add_child(_entries)
	_window.content.add_child(_make_hint_bar())
	_window.visible = false
	WindowManager.window_closed.connect(_on_window_closed)


func _on_window_closed(window: Control) -> void:
	if window == _window:
		_search.release_focus()


## Abre el libro (si no lo estaba) en `item`, enseñando cómo se hace o para qué sirve. Lo que se veía antes queda en el
## historial para «Atrás» (salvo con `remember` en false, que usa el propio «Atrás»).
func show_item(item: ItemData, mode: Mode = Mode.HOW, remember: bool = true) -> void:
	if item == null:
		return
	if remember and _item != null and (item != _item or mode != _mode):
		_history.append({"item": _item, "mode": _mode})
		if _history.size() > HISTORY_LIMIT:
			_history.pop_front()
	_item = item
	_mode = mode
	_search.release_focus()   # para que L, R, U y Retroceso vuelvan a funcionar tras escribir en el buscador
	if not WindowManager.is_showing(_window):
		WindowManager.open(_window)
	_refresh()


## L abre y cierra el libro; con una ventana abierta, R y U sobre un ítem lo abren en ese ítem; Retroceso, atrás.
## En `_input` para llegar antes que el resto (R gira en el modo construcción, pero solo sin ventanas abiertas).
func _input(event: InputEvent) -> void:
	if _typing():
		return   # escribiendo en el buscador: las letras son para él
	if event.is_action_pressed("toggle_recipe_book"):
		if WindowManager.is_showing(_window):
			WindowManager.close()
		elif _item != null:
			WindowManager.open(_window)
			_refresh()
		else:
			show_item(Content.CATALOG.items[0], Mode.HOW, false)
		get_viewport().set_input_as_handled()
		return
	if not WindowManager.is_open():
		return
	if event.is_action_pressed("recipe_show") or event.is_action_pressed("recipe_uses"):
		var hovered: ItemData = _hovered_item()
		if hovered != null:
			show_item(hovered, Mode.HOW if event.is_action_pressed("recipe_show") else Mode.USES)
			get_viewport().set_input_as_handled()
	elif WindowManager.is_showing(_window) and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_BACKSPACE:
		_go_back()
		get_viewport().set_input_as_handled()


func _typing() -> bool:
	return _search != null and _search.has_focus()


## El ítem que hay bajo el ratón: un botón de ítem del libro o una casilla con algo (inventario, máquina, arcón, barra).
func _hovered_item() -> ItemData:
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null:
		if control.has_meta(ITEM_META):
			return control.get_meta(ITEM_META) as ItemData
		if control is SlotUI:
			var slot := control as SlotUI
			if slot.inventory != null and slot.index < slot.inventory.slots.size() and slot.inventory.slots[slot.index] != null:
				return slot.inventory.slots[slot.index].item
			return null
		control = control.get_parent() as Control
	return null


func _go_back() -> void:
	if _history.is_empty():
		return
	var last: Dictionary = _history.pop_back()
	show_item(last["item"], last["mode"], false)


func _on_search(query: String) -> void:
	var wanted: String = _plain(query.strip_edges())
	for item: ItemData in _list_buttons:
		_list_buttons[item].visible = wanted == "" or (_known(item) and _plain(tr(item.name_key)).contains(wanted))


## Minúsculas y sin tildes, para que «carbon» encuentre «Carbón».
static func _plain(text: String) -> String:
	var result: String = text.to_lower()
	for pair: Array in [["á", "a"], ["à", "a"], ["é", "e"], ["è", "e"], ["í", "i"], ["ï", "i"], ["ó", "o"],
			["ò", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"], ["ç", "c"]]:
		result = result.replace(pair[0], pair[1])
	return result


func _refresh() -> void:
	var known: bool = _known(_item)
	_head_icon.texture = _item.icon
	_head_icon.modulate = Color.WHITE if known else UNKNOWN_TINT
	_head_name.text = tr(_item.name_key) if known else UNKNOWN_NAME
	_tab_how.set_active(_mode == Mode.HOW)
	_tab_uses.set_active(_mode == Mode.USES)
	_back.disabled = _history.is_empty()
	for item: ItemData in _list_buttons:
		_style_item_button(_list_buttons[item], item == _item)
		_show_known(_list_buttons[item], item)
	for child: Node in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	if not known:
		_entries.add_child(_note(tr("BOOK_UNKNOWN"), UiStyle.SUBTLE))
	elif _mode == Mode.HOW:
		var ways: Array[RecipeData] = RecipeIndex.ways_to_make(_item)
		if _item.source_key != "":
			_entries.add_child(UiSection.new(tr("BOOK_GATHER")))
			_entries.add_child(_note(tr(_item.source_key), UiStyle.TEXT))
		if not ways.is_empty():
			_entries.add_child(UiSection.new(tr("BOOK_RECIPES")))
		for recipe: RecipeData in ways:
			_entries.add_child(_recipe_entry(recipe))
		if RecipeIndex.main_recipe(_item) != null:
			_entries.add_child(UiSection.new(tr("BOOK_ROUTE")))
			_entries.add_child(_route_entry())
		if ways.is_empty() and _item.source_key == "":
			_entries.add_child(_note(tr("BOOK_NO_RECIPE"), UiStyle.SUBTLE))
	else:
		var uses: Array[RecipeData] = RecipeIndex.uses_of(_item)
		var buildings: Array[BuildingData] = RecipeIndex.buildings_using(_item)
		if not uses.is_empty():
			_entries.add_child(UiSection.new(tr("BOOK_RECIPES")))
		for recipe: RecipeData in uses:
			_entries.add_child(_recipe_entry(recipe))
		if not buildings.is_empty():
			_entries.add_child(UiSection.new(tr("BOOK_BUILD_COST")))
		for building: BuildingData in buildings:
			_entries.add_child(_building_entry(building))
		if uses.is_empty() and buildings.is_empty():
			_entries.add_child(_note(tr("BOOK_NO_USES"), UiStyle.SUBTLE))
	_scroll.scroll_vertical = 0


## Una receta: arriba, dónde se hace, el tiempo y cuánto da (o pide) por minuto del ítem de la ficha; debajo,
## «2 [mineral] + 1 [carbón] → 1 [lingote] + 1 [escoria]» con los ítems pulsables.
func _recipe_entry(recipe: RecipeData) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.chamfered(UiTabButton.BG, UiStyle.SLOT_EDGE, 1, 6, 10.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	var names: PackedStringArray = []
	for station: BuildingData in RecipeIndex.stations_of(recipe):
		var icon: TextureRect = SlotUI.make_icon_rect()
		icon.custom_minimum_size = STATION_ICON
		icon.texture = station.icon
		head.add_child(icon)
		names.append(tr(station.name_key))
	var title: String = " / ".join(names)
	if recipe.upgrade != &"":
		title = "%s: %s" % [tr("BOOK_UPGRADE"), tr(recipe.name_key)] if title == "" else \
				"%s  ·  %s: %s" % [title, tr("BOOK_UPGRADE"), tr(recipe.name_key)]
	var title_label: Label = _label(title, 14, UiStyle.TITLE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title_label)
	for station: BuildingData in RecipeIndex.stations_of(recipe):
		if _can_build(station):
			var build := UiTabButton.new(tr("BOOK_BUILD"))
			build.custom_minimum_size.y = 26.0
			build.tooltip_text = tr(station.name_key)
			build.pressed.connect(_build.bind(station))
			head.add_child(build)
	var info: String = "%s s" % str(snappedf(recipe.duration, 0.1))
	var rate: float = RecipeIndex.per_minute(recipe, _item)
	if rate > 0.0:
		info += "  ·  " + UiRateRow.rate_text(rate)
	head.add_child(_label(info, 13, UiStyle.SUBTLE))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	box.add_child(line)
	var inputs: Dictionary = recipe.inputs
	if recipe.upgrade != &"" and not recipe.upgrade_levels.is_empty() and recipe.upgrade_levels[0] != null:
		inputs = recipe.upgrade_levels[0].inputs   # la mejora: lo que pide su primer nivel
	_add_side(line, inputs)
	line.add_child(_label("  →  ", 15, UiStyle.TITLE))
	if not recipe.outputs.is_empty():
		_add_side(line, recipe.outputs)
	elif recipe.icon != null:
		var upgrade_icon: TextureRect = SlotUI.make_icon_rect()
		upgrade_icon.custom_minimum_size = Vector2(RECIPE_ICON, RECIPE_ICON)
		upgrade_icon.texture = recipe.icon
		line.add_child(upgrade_icon)
	return panel


func _add_side(line: HBoxContainer, items: Dictionary) -> void:
	var first: bool = true
	for item: ItemData in items:
		if not first:
			line.add_child(_label(" + ", 14, UiStyle.SUBTLE))
		first = false
		line.add_child(_label(str(items[item]), 14, UiStyle.TEXT))
		var button: Button = _make_item_button(item, RECIPE_ICON)
		_style_item_button(button, item == _item)
		_show_known(button, item)
		line.add_child(button)


## Ruta completa de 1 unidad del ítem: «En bruto: 6 [madera] + 1 [esparto]» y «Pasa por: [banco] [trituradora]…».
func _route_entry() -> Control:
	var route: Dictionary = RecipeIndex.route(_item)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.chamfered(UiTabButton.BG, UiStyle.SLOT_EDGE, 1, 6, 10.0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var raw_line := HBoxContainer.new()
	raw_line.add_theme_constant_override("separation", 4)
	box.add_child(raw_line)
	raw_line.add_child(_label(tr("BOOK_ROUTE_RAW"), 13, UiStyle.SUBTLE))
	var raw: Dictionary = route["raw"]
	var first: bool = true
	for item: ItemData in raw:
		if not first:
			raw_line.add_child(_label(" + ", 14, UiStyle.SUBTLE))
		first = false
		raw_line.add_child(_label(_amount_text(raw[item]), 14, UiStyle.TEXT))
		var button: Button = _make_item_button(item, RECIPE_ICON)
		_show_known(button, item)
		raw_line.add_child(button)
	var stations: Array = route["stations"]
	if not stations.is_empty():
		var station_line := HBoxContainer.new()
		station_line.add_theme_constant_override("separation", 6)
		box.add_child(station_line)
		station_line.add_child(_label(tr("BOOK_ROUTE_STATIONS"), 13, UiStyle.SUBTLE))
		for station: BuildingData in stations:
			var icon: TextureRect = SlotUI.make_icon_rect()
			icon.custom_minimum_size = STATION_ICON
			icon.texture = station.icon
			icon.tooltip_text = tr(station.name_key)
			icon.mouse_filter = Control.MOUSE_FILTER_PASS
			station_line.add_child(icon)
	return panel


## «6», «0,5», «1,33» (coma decimal en español y catalán).
static func _amount_text(amount: float) -> String:
	if absf(amount - roundf(amount)) < 0.01:
		return str(roundi(amount))
	var text: String = String.num(amount, 2)
	var locale: String = TranslationServer.get_locale()
	if locale.begins_with("es") or locale.begins_with("ca"):
		text = text.replace(".", ",")
	return text


## ¿Sale el botón «Construir» para esta construcción? Si hay quien construya y está en el catálogo sin bloquear.
func _can_build(station: BuildingData) -> bool:
	return builder != null and station.category != &"" and not WorldState.is_building_locked(station) \
			and Content.catalog_entries(station.category).has(station)


## «Construir»: cierra el libro y pone la construcción en la mano, en el modo construcción.
func _build(station: BuildingData) -> void:
	WindowManager.close()
	builder.pick(station)


## Ayuda de abajo: chapitas de tecla y lo que hace cada una (pieza común `UiKeyBar`).
func _make_hint_bar() -> Control:
	var bar := UiKeyBar.new()
	bar.set_entries([
		PackedStringArray([tr("INPUT_MOUSE_LEFT"), tr("BOOK_HOW")]),
		PackedStringArray([tr("INPUT_MOUSE_RIGHT"), tr("BOOK_USES")]),
		PackedStringArray([InputLabels.action_text(&"recipe_show") + " / " + InputLabels.action_text(&"recipe_uses"),
				tr("BOOK_HINT_ANY")]),
		PackedStringArray([tr("BOOK_KEY_BACKSPACE"), tr("BOOK_BACK")]),
	])
	return bar


## Una construcción que pide el ítem para construirse: su icono, su nombre y cuántos pide.
func _building_entry(building: BuildingData) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.chamfered(UiTabButton.BG, UiStyle.SLOT_EDGE, 1, 6, 8.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var icon: TextureRect = SlotUI.make_icon_rect()
	icon.custom_minimum_size = Vector2(RECIPE_ICON, RECIPE_ICON)
	icon.texture = building.icon
	row.add_child(icon)
	var name_label: Label = _label(tr(building.name_key), 14, UiStyle.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(_label("× %d" % building.cost.get(_item, 0), 14, UiStyle.SUBTLE))
	return panel


## Botón con el icono de un ítem: clic, cómo se hace; clic derecho, para qué sirve.
func _make_item_button(item: ItemData, side: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(side, side)
	button.icon = item.icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tr(item.name_key)
	button.set_meta(ITEM_META, item)
	_style_item_button(button, false)
	button.pressed.connect(show_item.bind(item, Mode.HOW))
	button.gui_input.connect(_on_item_button_input.bind(item, button))
	return button


func _on_item_button_input(event: InputEvent, item: ItemData, button: Button) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT:
		show_item(item, Mode.USES)
		button.accept_event()


## ¿Se enseña ya `item` en el libro?
func _known(item: ItemData) -> bool:
	return SHOW_ALL or WorldState.is_discovered(item)


## Icono normal y su nombre, o silueta y «???» si aún no se ha descubierto.
func _show_known(button: Button, item: ItemData) -> void:
	var known: bool = _known(item)
	var tint: Color = Color.WHITE if known else UNKNOWN_TINT
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, tint)
	button.tooltip_text = tr(item.name_key) if known else UNKNOWN_NAME


func _style_item_button(button: Button, selected: bool) -> void:
	var edge: Color = UiStyle.AMBER if selected else UiStyle.SLOT_EDGE
	var normal: StyleBoxFlat = UiStyle.slot_style(edge, 2 if selected else 1)
	normal.set_content_margin_all(4.0)
	var hover: StyleBoxFlat = UiStyle.slot_style(UiStyle.AMBER if selected else UiStyle.TITLE, 2)
	hover.set_content_margin_all(4.0)
	for state: String in ["normal", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	button.add_theme_stylebox_override("hover", hover)


func _note(text: String, color: Color) -> Label:
	var label: Label = _label(text, 14, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = DETAIL_SIZE.x - 30.0
	return label


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # el texto ya va traducido
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
