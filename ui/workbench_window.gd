class_name WorkbenchWindow
extends CanvasLayer
## Ventana del banco de trabajo (C1.5, D-067; rehecha en la sesión 25 con el diseño «A» que eligió César: en las
## ventanas manda lo que se hace, no la mochila). Tres columnas:
## - **Recetas:** tarjetas grandes con pestañas (Todo, Componentes, Herramientas). Cada una dice cuántas veces se
##   puede hacer con lo que llevas («×12») o «×0» en rojo si no llega para ninguna, y sale apagada.
## - **Fabricar:** la receta elegida en grande, lo que pide (lo que tienes / lo que hace falta, en verde o en
##   rojo), la cantidad con − / + / Máx, el botón Fabricar y lo que vas a recibir.
## - **Mochila compacta** (`PlayerInventoryPanel` con casillas pequeñas), que se maneja como siempre.
## Se fabrica **al instante** con lo del inventario del jugador, y mientras está abierta el banco se anima (D-095).
## E, Esc o el botón de cerrar la cierran. Las recetas son las de `BuildingData.crafting_recipes` del banco.
## Herramienta = el producto se coge en puño (`ItemData.HeldGrip.FIST`); lo demás, según `ItemData.category`
## (materiales, componentes o equipo; las mejoras van con el equipo). Sesión 56.
## Pulsar un ingrediente de la lista salta a su receta si se hace en este banco (con «Atrás» para volver); si no,
## pide abrir el libro de recetas en ese ítem (`book_requested`, lo conecta `GameHud`).
## Cada pulsación de Fabricar suena una vez (sesión 28, César): un golpe corto que se puede solapar si se pulsa
## muy deprisa, con un poco de variación de tono para que no canse.
## Mejoras (sesión 40): una receta con `upgrade` (el módulo de mochila) no da ítems; su tarjeta usa el nombre y el icono
## de la receta, se hace de una en una, cada módulo tiene su coste (`RecipeData.upgrade_levels`) y al fabricarla añade
## 8 casillas a la mochila. Un nivel sin coste sale bloqueado.
## Reciclar (sesión 57, César: «nada se pierde para siempre»): las recetas con `recycle` desmontan una herramienta y
## devuelven lo que costó. Solo salen en su pestaña, no en «Todo»; la tarjeta lleva su `name_key` («Desmontar
## mordedora») y el icono de la herramienta, y abajo se dice todo lo que se recupera.

## Se emite al pulsar un ingrediente que no se hace en este banco: el libro de recetas debe abrirse en él.
signal book_requested(item: ItemData)

const CARD_SIZE: Vector2 = Vector2(150, 124)
const CARD_ICON: float = 64.0
const COLUMNS: int = 2   # sesión 57: dos columnas, con las pestañas en vertical a la izquierda (como el catálogo)
## Filas de tarjetas a la vista; si hay más, la rejilla se desplaza.
const VISIBLE_ROWS: int = 3
const DETAIL_WIDTH: float = 290.0
const DETAIL_ICON: Vector2 = Vector2(88, 88)
## Columna de pestañas (sesión 57, César: en vertical a la izquierda, como el catálogo; en fila se salían de la pantalla).
const TAB_WIDTH: float = 170.0
const TAB_ICON: Vector2 = Vector2(36, 36)
const MAX_AMOUNT: int = 99
const CRAFT_SOUND: AudioStream = preload("res://assets/audio/craft_bench.wav")
const CRAFT_SOUND_DB: float = 2.0   # subido 6 dB (antes −4) a petición de César (sesión 36)
const CRAFT_PITCH_JITTER: float = 0.06   # ± variación de tono en cada golpe
## Pestañas: todo, materiales, componentes, herramientas, equipo y reciclar (en este orden, que es el de los botones).
enum Tab { ALL, MATERIALS, COMPONENTS, TOOLS, EQUIPMENT, RECYCLE }
const TAB_KEYS: Array[String] = ["TAB_ALL", "TAB_MATERIALS", "TAB_COMPONENTS", "TAB_TOOLS", "TAB_EQUIPMENT", "TAB_RECYCLE"]
const TAB_ONE_KEYS: Array[String] = ["", "TAB_MATERIALS_ONE", "TAB_COMPONENTS_ONE", "TAB_TOOLS_ONE", "TAB_EQUIPMENT_ONE",
		"TAB_RECYCLE_ONE"]
## Cuántos pasos recuerda «Atrás».
const HISTORY_LIMIT: int = 30

var _window: UiWindow
var _tabs: Array[PanelContainer] = []
var _tab_labels: Array[Label] = []
var _tab_counts: Array[Label] = []
var _tab_icons: Array[TextureRect] = []
var _tab: Tab = Tab.ALL
var _grid: GridContainer
var _cards: Array[UiCard] = []
var _detail_icon: TextureRect
var _detail_name: Label
var _detail_kind: Label
var _detail_can: Label
var _costs: UiCostList
var _amount_label: Label
var _craft: Button
var _yield_label: Label
var _view: BuildingView = null
var _recipes: Array[RecipeData] = []
## Recetas de la pestaña, en el orden de las tarjetas.
var _shown: Array[RecipeData] = []
var _selected: RecipeData = null
var _amount: int = 1
## Recetas por las que se ha pasado al pulsar ingredientes: {"recipe", "tab", "amount"}.
var _history: Array[Dictionary] = []
var _back: UiTabButton
var _craft_player: AudioStreamPlayer


func _ready() -> void:
	layer = 5
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_window = UiWindow.new()
	center.add_child(_window)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_window.content.add_child(row)
	row.add_child(_make_tabs_column())
	row.add_child(VSeparator.new())
	row.add_child(_make_recipes_column())
	row.add_child(VSeparator.new())
	row.add_child(_make_detail_column())
	row.add_child(VSeparator.new())
	row.add_child(PlayerInventoryPanel.new(true))
	_window.visible = false
	_craft_player = AudioStreamPlayer.new()
	_craft_player.stream = CRAFT_SOUND
	_craft_player.bus = &"SFX"
	_craft_player.volume_db = CRAFT_SOUND_DB
	_craft_player.max_polyphony = 4   # pulsando muy deprisa, cada golpe suena entero
	add_child(_craft_player)
	WindowManager.window_closed.connect(_on_window_closed)
	WorldState.player_inventory.changed.connect(_refresh)


func _make_recipes_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	column.add_child(head)
	var section := UiSection.new(tr("WINDOW_RECIPES"))
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(section)
	_back = UiTabButton.new("<  " + tr("BOOK_BACK"))
	_back.pressed.connect(_go_back)
	_back.visible = false
	head.add_child(_back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(COLUMNS * (CARD_SIZE.x + 8) + 10, VISIBLE_ROWS * (CARD_SIZE.y + 8))
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	return column


## Pestañas en vertical (como las categorías del catálogo): icono de su primera receta, nombre y cuántas recetas tiene.
func _make_tabs_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.add_child(UiSection.new(tr("CATALOG_CATEGORIES")))
	for tab: Tab in [Tab.ALL, Tab.MATERIALS, Tab.COMPONENTS, Tab.TOOLS, Tab.EQUIPMENT, Tab.RECYCLE]:
		var button := PanelContainer.new()
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.custom_minimum_size = Vector2(TAB_WIDTH, 0)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(line)
		var icon: TextureRect = SlotUI.make_icon_rect()
		icon.custom_minimum_size = TAB_ICON
		line.add_child(icon)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(texts)
		var title: Label = _make_label(tr(TAB_KEYS[tab]), 15, UiStyle.TEXT)
		texts.add_child(title)
		var count: Label = _make_label("", 11, UiStyle.SUBTLE)
		texts.add_child(count)
		button.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				_show_tab(tab))
		button.mouse_entered.connect(_style_tab.bind(tab, true))
		button.mouse_exited.connect(_style_tab.bind(tab, false))
		column.add_child(button)
		_tabs.append(button)
		_tab_labels.append(title)
		_tab_counts.append(count)
		_tab_icons.append(icon)
	return column


## La pestaña elegida, con el borde y el nombre en ámbar; las demás se iluminan con el ratón encima.
func _style_tab(tab: Tab, hover: bool) -> void:
	var active: bool = tab == _tab
	var lit: bool = active or hover
	_tabs[tab].add_theme_stylebox_override("panel", UiStyle.chamfered(UiCard.BG_LIT if lit else UiCard.BG,
			UiStyle.AMBER if active else (UiStyle.TITLE if hover else UiStyle.SLOT_EDGE), 2 if active else 1, 8, 7.0))
	_tab_labels[tab].add_theme_color_override("font_color", UiStyle.AMBER if active else UiStyle.TEXT)


## Recetas de una pestaña (en «Todo» no salen las de reciclar).
func _recipes_of(tab: Tab) -> Array[RecipeData]:
	var result: Array[RecipeData] = []
	for recipe: RecipeData in _recipes:
		if (tab == Tab.ALL and not recipe.recycle) or _tab_of(recipe) == tab:
			result.append(recipe)
	return result


func _make_detail_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = DETAIL_WIDTH
	column.add_theme_constant_override("separation", 12)
	column.add_child(UiSection.new(tr("WINDOW_CRAFT")))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.chamfered(UiStyle.SLOT_BG, UiStyle.SLOT_EDGE, 1, 8, 8.0))
	head.add_child(frame)
	_detail_icon = SlotUI.make_icon_rect()
	_detail_icon.custom_minimum_size = DETAIL_ICON
	frame.add_child(_detail_icon)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info)
	_detail_name = _make_label("", 22, UiStyle.TITLE)
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail_name)
	_detail_kind = _make_label("", 13, UiStyle.SUBTLE)
	info.add_child(_detail_kind)
	_detail_can = _make_label("", 13, UiStyle.GREEN)
	info.add_child(_detail_can)
	_costs = UiCostList.new()
	_costs.clickable = true
	_costs.item_pressed.connect(_on_cost_pressed)
	column.add_child(_costs)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	# Cantidad: − / número / + / Máx
	var amount_row := HBoxContainer.new()
	amount_row.add_theme_constant_override("separation", 6)
	column.add_child(amount_row)
	var amount_text: Label = _make_label(tr("WINDOW_AMOUNT"), 14, UiStyle.SUBTLE)
	amount_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount_row.add_child(amount_text)
	amount_row.add_child(_small_button("-", _change_amount.bind(-1)))
	_amount_label = _make_label("1", 17, UiStyle.TEXT)
	_amount_label.custom_minimum_size = Vector2(40, 34)
	_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount_row.add_child(_amount_label)
	amount_row.add_child(_small_button("+", _change_amount.bind(1)))
	amount_row.add_child(_small_button(tr("WINDOW_MAX"), _set_max_amount))
	_craft = Button.new()
	_craft.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_craft.text = tr("WINDOW_CRAFT").to_upper()
	_craft.focus_mode = Control.FOCUS_NONE
	_craft.custom_minimum_size = Vector2(DETAIL_WIDTH, 48)
	_craft.add_theme_font_size_override("font_size", 20)
	_craft.add_theme_stylebox_override("normal", UiStyle.chamfered(Color8(110, 60, 34), UiStyle.AMBER, 2, 8))
	_craft.add_theme_stylebox_override("hover", UiStyle.chamfered(Color8(134, 74, 42), UiStyle.AMBER, 2, 8))
	_craft.add_theme_stylebox_override("pressed", UiStyle.chamfered(Color8(90, 49, 28), UiStyle.AMBER, 2, 8))
	_craft.add_theme_stylebox_override("disabled", UiStyle.chamfered(Color8(40, 31, 25), UiStyle.SLOT_EDGE, 1, 8))
	_craft.pressed.connect(_on_craft)
	column.add_child(_craft)
	_yield_label = _make_label("", 13, UiStyle.SUBTLE)
	_yield_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_yield_label)
	return column


func _small_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(38, 34)
	button.pressed.connect(action)
	return button


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # el texto ya va traducido
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Abre la ventana del banco que muestra `view`.
func open_for(view: BuildingView) -> void:
	_view = view
	_window.set_title(tr(view.placed.data.name_key), "%d × %d" % [view.placed.data.size.x, view.placed.data.size.y])
	_recipes = view.placed.data.crafting_recipes
	_selected = null
	_history.clear()
	_show_tab(_tab)
	WindowManager.open(_window)
	view.set_window_open(true)


func _unhandled_input(event: InputEvent) -> void:
	if WindowManager.is_showing(_window) and event.is_action_pressed("interact"):
		WindowManager.close()
		get_viewport().set_input_as_handled()
	elif WindowManager.is_showing(_window) and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_BACKSPACE:
		_go_back()
		get_viewport().set_input_as_handled()


## Rehace las tarjetas de la pestaña `tab` y elige la primera si la elegida no está en ella.
func _show_tab(tab: Tab) -> void:
	_tab = tab
	for t: int in _tabs.size():
		var recipes: Array[RecipeData] = _recipes_of(t as Tab)
		_tabs[t].visible = t == Tab.ALL or not recipes.is_empty()
		_tab_icons[t].texture = _recipe_icon(recipes[0]) if not recipes.is_empty() else null
		_tab_counts[t].text = tr("CRAFT_TAB_COUNT_ONE") if recipes.size() == 1 else tr("CRAFT_TAB_COUNT") % recipes.size()
		_style_tab(t as Tab, false)
	_shown = _recipes_of(tab)
	for card: UiCard in _cards:
		card.queue_free()
	_cards.clear()
	for recipe: RecipeData in _shown:
		var card := UiCard.new(CARD_SIZE, CARD_ICON)
		card.set_content(_recipe_icon(recipe), _recipe_name(recipe))
		card.pressed.connect(_select.bind(recipe))
		_grid.add_child(card)
		_cards.append(card)
	if not _shown.has(_selected):
		_selected = _shown[0] if not _shown.is_empty() else null
		_amount = 1
	_refresh()


func _select(recipe: RecipeData) -> void:
	if recipe != _selected:
		_selected = recipe
		_amount = 1
	_refresh()


func _change_amount(step: int) -> void:
	_amount = clampi(_amount + step, 1, 1 if _is_upgrade(_selected) else MAX_AMOUNT)
	_refresh()


## Máx: todas las que se pueden hacer con lo que llevas (al menos 1).
func _set_max_amount() -> void:
	if _selected != null:
		_amount = clampi(_craftable(_selected), 1, 1 if _is_upgrade(_selected) else MAX_AMOUNT)
	_refresh()


## Primer producto de la receta (el que le da nombre e icono).
func _product(recipe: RecipeData) -> ItemData:
	for item: ItemData in recipe.outputs:
		return item
	return null


## ¿Es una mejora (sin producto)?
func _is_upgrade(recipe: RecipeData) -> bool:
	return recipe != null and recipe.upgrade != &""


## Lo que pide la receta ahora: el módulo de mochila, el coste de su nivel.
func _inputs(recipe: RecipeData) -> Dictionary[ItemData, int]:
	if recipe.upgrade == &"backpack_module":
		return WorldState.backpack_module_cost(recipe.upgrade_levels)
	return recipe.inputs


## ¿Cabe otro módulo? (la mochila tiene sitio para 6)
func _upgrade_open(recipe: RecipeData) -> bool:
	return recipe.upgrade != &"backpack_module" or WorldState.backpack_modules() < WorldState.MAX_BACKPACK_MODULES


## ¿Cabe otro módulo pero su nivel aún no tiene coste? (llegará con los componentes de otras islas)
func _upgrade_locked(recipe: RecipeData) -> bool:
	return _upgrade_open(recipe) and _inputs(recipe).is_empty()


func _recipe_icon(recipe: RecipeData) -> Texture2D:
	if _is_upgrade(recipe):
		return recipe.icon
	if recipe.recycle:
		for item: ItemData in recipe.inputs:
			return item.icon   # la herramienta que se desmonta
	var product: ItemData = _product(recipe)
	return product.icon if product != null else null


## Pestaña a la que pertenece una receta: herramienta si se coge en puño, equipo si es una mejora, y si no, la
## categoría de su producto.
func _tab_of(recipe: RecipeData) -> Tab:
	if _is_upgrade(recipe):
		return Tab.EQUIPMENT
	if recipe.recycle:
		return Tab.RECYCLE
	if _is_tool(recipe):
		return Tab.TOOLS
	var item: ItemData = _product(recipe)
	if item == null:
		return Tab.COMPONENTS
	match item.category:
		ItemData.Category.MATERIAL:
			return Tab.MATERIALS
		ItemData.Category.EQUIPMENT:
			return Tab.EQUIPMENT
	return Tab.COMPONENTS


## Receta de este banco que da `item` (null si no se hace aquí).
func _recipe_for(item: ItemData) -> RecipeData:
	for recipe: RecipeData in _recipes:
		if not _is_upgrade(recipe) and not recipe.recycle and recipe.outputs.has(item):
			return recipe
	return null


## Pulsar un ingrediente: salta a su receta si se hace en este banco; si no, pide el libro de recetas.
func _on_cost_pressed(item: ItemData) -> void:
	var recipe: RecipeData = _recipe_for(item)
	if recipe == null:
		book_requested.emit(item)
		return
	if recipe == _selected:
		return
	if _selected != null:
		_history.append({"recipe": _selected, "tab": _tab, "amount": _amount})
		if _history.size() > HISTORY_LIMIT:
			_history.pop_front()
	_selected = recipe
	_amount = 1
	_show_tab(Tab.ALL)   # en «Todo» siempre está


## «Atrás»: vuelve a la receta anterior, en su pestaña y con su cantidad.
func _go_back() -> void:
	if _history.is_empty():
		return
	var last: Dictionary = _history.pop_back()
	_selected = last["recipe"]
	_show_tab(last["tab"])
	_amount = last["amount"]
	_refresh()


func _is_tool(recipe: RecipeData) -> bool:
	var item: ItemData = _product(recipe)
	return item != null and item.held_grip == ItemData.HeldGrip.FIST


## "Bobina de cobre" (o "Bobina de cobre ×2" si la receta da más de una).
func _recipe_name(recipe: RecipeData) -> String:
	if _is_upgrade(recipe) or (recipe.recycle and recipe.name_key != ""):
		return tr(recipe.name_key)
	for item: ItemData in recipe.outputs:
		var amount: int = recipe.outputs[item]
		return tr(item.name_key) if amount == 1 else "%s ×%d" % [tr(item.name_key), amount]
	return String(recipe.id)


## Cuántas veces se puede fabricar la receta con lo que lleva el jugador.
func _craftable(recipe: RecipeData) -> int:
	var inventory: Inventory = WorldState.player_inventory
	if _is_upgrade(recipe) and (not _upgrade_open(recipe) or _upgrade_locked(recipe)):
		return 0
	var inputs: Dictionary[ItemData, int] = _inputs(recipe)
	var times: int = 999
	for item: ItemData in inputs:
		@warning_ignore("integer_division")
		times = mini(times, inventory.get_total(item) / inputs[item])
	return mini(times, 1) if _is_upgrade(recipe) else times


## Tarjetas (cuántas se pueden hacer), detalle de la elegida, cantidad y botón.
func _refresh() -> void:
	if not is_instance_valid(_costs):
		return
	_back.visible = not _history.is_empty()
	for i: int in _cards.size():
		var can: int = _craftable(_shown[i])
		if _is_upgrade(_shown[i]):
			# El módulo que se haría («2/6»), o «6/6» en gris cuando la mochila ya está completa.
			var open: bool = _upgrade_open(_shown[i])
			_cards[i].set_badge("%d/%d" % [WorldState.backpack_modules() + (1 if open else 0), WorldState.MAX_BACKPACK_MODULES],
					UiStyle.GREEN if can > 0 else (UiStyle.RED if open and not _upgrade_locked(_shown[i]) else UiStyle.SUBTLE))
		else:
			_cards[i].set_badge("×%d" % can, UiStyle.GREEN if can > 0 else UiStyle.RED)
		_cards[i].set_dimmed(can == 0)
		_cards[i].set_selected(_shown[i] == _selected)
	var recipe: RecipeData = _selected
	if recipe == null:
		_detail_icon.texture = null
		_detail_name.text = ""
		_detail_kind.text = ""
		_detail_can.text = ""
		_costs.show_costs({}, null)
		_craft.disabled = true
		_yield_label.text = ""
		return
	if _is_upgrade(recipe):
		_refresh_upgrade(recipe)
		return
	var product: ItemData = _product(recipe)
	var can_make: int = _craftable(recipe)
	_detail_icon.texture = _recipe_icon(recipe)
	_detail_name.text = _recipe_name(recipe)
	_craft.text = tr("WINDOW_RECYCLE" if recipe.recycle else "WINDOW_CRAFT").to_upper()
	_detail_kind.text = tr(TAB_ONE_KEYS[_tab_of(recipe)])
	_detail_can.text = tr("CRAFT_CAN_MAKE") % can_make if can_make > 0 else tr("CRAFT_CANNOT_MAKE")
	_detail_can.add_theme_color_override("font_color", UiStyle.GREEN if can_make > 0 else UiStyle.RED)
	_costs.show_costs(recipe.inputs, WorldState.player_inventory, _amount)
	_amount_label.text = str(_amount)
	var outputs: Dictionary[ItemData, int] = {}
	for item: ItemData in recipe.outputs:
		outputs[item] = recipe.outputs[item] * _amount
	_craft.disabled = can_make < _amount or not WorldState.player_inventory.can_add_all(outputs)
	if recipe.recycle:
		# Todo lo que se recupera: «Recuperarás 1 × Lingote de hierro + 1 × Célula del Nexo».
		var parts: PackedStringArray = []
		for item: ItemData in recipe.outputs:
			parts.append("%d × %s" % [recipe.outputs[item] * _amount, tr(item.name_key)])
		_yield_label.text = tr("CRAFT_RECOVER") % " + ".join(parts)
	elif product != null:
		_yield_label.text = tr("CRAFT_YIELD") % [recipe.outputs[product] * _amount, tr(product.name_key)]


## Detalle de una mejora: el módulo que se hará («Módulo 2 de 6»), su coste de ahora y las casillas que da.
func _refresh_upgrade(recipe: RecipeData) -> void:
	_amount = 1
	_craft.text = tr("WINDOW_CRAFT").to_upper()
	var open: bool = _upgrade_open(recipe)
	var can_make: int = _craftable(recipe)
	_detail_icon.texture = recipe.icon
	_detail_name.text = tr(recipe.name_key)
	_detail_kind.text = tr("CRAFT_UPGRADE")
	var locked: bool = _upgrade_locked(recipe)
	if not open or locked:
		_detail_can.text = tr("CRAFT_MODULE_MAX") if not open else tr("CRAFT_MODULE_LOCKED") % (WorldState.backpack_modules() + 1)
		_detail_can.add_theme_color_override("font_color", UiStyle.SUBTLE)
	else:
		_detail_can.text = tr("CRAFT_MODULE_NEXT") % [WorldState.backpack_modules() + 1, WorldState.MAX_BACKPACK_MODULES]
		_detail_can.add_theme_color_override("font_color", UiStyle.GREEN if can_make > 0 else UiStyle.RED)
	_costs.show_costs(_inputs(recipe) if open else {}, WorldState.player_inventory, 1)
	_amount_label.text = "1"
	_craft.disabled = can_make < 1
	_yield_label.text = tr("CRAFT_MODULE_YIELD") % WorldState.BACKPACK_MODULE_SLOTS if open and not locked else ""


## Fabrica al instante: quita los ingredientes y da los productos, tantas veces como diga la cantidad.
func _on_craft() -> void:
	var recipe: RecipeData = _selected
	if recipe == null or _craftable(recipe) < _amount:
		return
	var inventory: Inventory = WorldState.player_inventory
	if _is_upgrade(recipe):
		var cost: Dictionary[ItemData, int] = _inputs(recipe)
		if recipe.upgrade == &"backpack_module" and not cost.is_empty() and WorldState.add_backpack_module():
			for item: ItemData in cost:
				inventory.remove_item(item, cost[item])
			_craft_player.pitch_scale = randf_range(1.0 - CRAFT_PITCH_JITTER, 1.0 + CRAFT_PITCH_JITTER)
			_craft_player.play()
		_refresh()
		return
	for item: ItemData in recipe.inputs:
		inventory.remove_item(item, recipe.inputs[item] * _amount)
	for item: ItemData in recipe.outputs:
		var left: int = inventory.add_item(item, recipe.outputs[item] * _amount)
		if left > 0:
			push_warning("WorkbenchWindow: no cabían %d de %s" % [left, item.id])
	_craft_player.pitch_scale = randf_range(1.0 - CRAFT_PITCH_JITTER, 1.0 + CRAFT_PITCH_JITTER)
	_craft_player.play()
	_refresh()


func _on_window_closed(window: Control) -> void:
	if window == _window:
		if is_instance_valid(_view):
			_view.set_window_open(false)
		_view = null
