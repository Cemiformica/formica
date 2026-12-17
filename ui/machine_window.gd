class_name MachineWindow
extends CanvasLayer

## Botón «Fundir» de un horno manual (sesión 57): la ventana se cierra y el jugador saca la sopladora.
## Ventana de una construcción (C1.3; tema en C2), con E. Sustituye al intercambio rápido.
## Desde la sesión 25, con el diseño de tres columnas del banco (César: en las ventanas manda lo que se hace):
## a la izquierda, lo que trabaja (entrada, progreso y salida, o el contenido de un almacén); en el centro, la
## información (receta, ritmo por minuto, estado de la red y el fusible), que no sale si no hay nada que decir
## (arcones); a la derecha, la mochila compacta. La barra se queda abajo en la pantalla.
## - Máquina (horno, carbonera…): entrada, progreso por celdas, salida y la receta con iconos.
## - Máquinas, extractores y taladores: lo que piden y dan por minuto (sesión 25, César, `UiRateRow`).
## - Extractor y talador: progreso y lo que guardan. El talador elige qué cosecha, madera o fibra (sesión 32).
## - Sesión 48 (César): la receta (o lo que cosecha el talador) se elige con un selector compacto (`UiOptionPicker`) y la
##   ventana tiene un tamaño fijo: al abrirla se mide con cada receta y se queda con el mayor, así no cambia al elegir.
## - Almacén (arcón, caja logística): su contenido.
## - Generador y poste: la red y, en los generadores, el botón para rearmar el fusible.
## Se maneja con clics, como el inventario. Mayús + clic manda lo del jugador a la entrada (o al almacén).
## E, Esc o el botón de cerrar la cierran.

const LEFT_WIDTH: float = 340.0
const INFO_WIDTH: float = 360.0   # si el ritmo del horno (dos entradas y dos salidas) no cabe, la columna se ensancha sola
const RECIPE_ICON: Vector2 = Vector2(28, 28)
## Talador y máquinas con varias recetas (sesión 45; sesión 48, todas las que se configuran): altura que se reserva para
## el estado, que sale (p. ej. «espera a que salga lo anterior») solo tras cambiar lo que hacen.
const STATUS_RESERVED_HEIGHT: float = 78.0
## Lo que puede cosechar el talador, en el orden del selector.
const HARVEST_TARGETS: Array[StringName] = [PlacedBuilding.HARVEST_WOOD, PlacedBuilding.HARVEST_FIBER, PlacedBuilding.HARVEST_RUSH]

var _window: UiWindow
var _input_box: VBoxContainer
var _input_grid: InventoryGrid
var _progress_box: VBoxContainer
var _progress: UiCellProgress
var _progress_label: Label
var _heat_box: VBoxContainer   # horno manual (sesión 57): calor y su estado
var _heat_bar: UiCellProgress
var _heat_label: Label
var _output_section: UiSection
var _output_box: VBoxContainer
var _output_grid: InventoryGrid
var _recipe_box: VBoxContainer
var _recipe_row: HBoxContainer
## Máquinas con varias recetas (sesión 47; selector desde la 48): solo se ve si la máquina tiene más de una.
var _recipe_picker: UiOptionPicker
var _recipe_options: Array[RecipeData] = []
var _rates_box: VBoxContainer
var _rates_row: UiRateRow
## Talador sin nada que producir (p. ej. esparto sin matas a su alcance): «0/min» con el icono de lo que cosecha, para que
## el apartado «Por minuto» no desaparezca y la ventana no cambie de tamaño (sesión 45).
var _rates_zero: HBoxContainer
var _rates_zero_icon: TextureRect
var _rates_zero_label: Label
var _status_box: VBoxContainer
var _status_row: HBoxContainer
var _status_hex: UiHex
var _status: Label
var _fuse_button: Button
var _blow_hint: Label   # horno manual (sesión 57): «Aviva las brasas con la sopladora»
## Talador (sesión 32): qué cosecha (madera, esparto o juncos), con un selector desde la sesión 48.
var _harvest_box: VBoxContainer
var _harvest_picker: UiOptionPicker
## Bombas (sesión 52, pozo): salidas conectadas, agua que dan y energía que gastan. Siempre las tres líneas, para que la
## ventana no cambie de tamaño al conectar o quitar tuberías.
var _pump_box: VBoxContainer
var _pump_outlets_label: Label
var _pump_flow_hex: UiHex
var _pump_flow_label: Label
var _pump_power_label: Label
## Riego (aspersor, sesión 53): parcelas regadas de las que tiene alrededor y lo que ganan.
var _spray_box: VBoxContainer
var _spray_plots_label: Label
var _spray_bonus_label: Label
## Columna de la información y su separador (se ocultan si no hay nada que enseñar).
var _info: VBoxContainer
var _info_separator: VSeparator
## Construcción que se está viendo.
var _view: BuildingView = null


func _ready() -> void:
	layer = 5
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_window = UiWindow.new()
	center.add_child(_window)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL   # los separadores llegan hasta abajo (sesión 45)
	_window.content.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_WIDTH
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	# Entrada
	_input_box = VBoxContainer.new()
	_input_box.add_theme_constant_override("separation", 8)
	_input_box.add_child(UiSection.new(tr("WINDOW_INPUT")))
	_input_grid = InventoryGrid.new()
	_input_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_input_box.add_child(_input_grid)
	left.add_child(_input_box)
	# Progreso
	_progress_box = VBoxContainer.new()
	_progress = UiCellProgress.new()
	_progress.custom_minimum_size = Vector2(LEFT_WIDTH, 30)
	_progress_box.add_child(_progress)
	_progress_label = _make_label("", 12, UiStyle.SUBTLE)
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_box.add_child(_progress_label)
	left.add_child(_progress_box)
	# Calor (hornos manuales)
	_heat_box = VBoxContainer.new()
	_heat_bar = UiCellProgress.new()
	_heat_bar.custom_minimum_size = Vector2(LEFT_WIDTH, 30)
	_heat_box.add_child(_heat_bar)
	_heat_label = _make_label("", 12, UiStyle.SUBTLE)
	_heat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heat_box.add_child(_heat_label)
	_heat_box.visible = false
	left.add_child(_heat_box)
	# Salida o almacén
	_output_box = VBoxContainer.new()
	_output_box.add_theme_constant_override("separation", 8)
	_output_section = UiSection.new(tr("WINDOW_OUTPUT"))
	_output_box.add_child(_output_section)
	_output_grid = InventoryGrid.new()
	_output_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_output_box.add_child(_output_grid)
	left.add_child(_output_box)
	# Información, en el centro
	_info_separator = VSeparator.new()
	row.add_child(_info_separator)
	_info = VBoxContainer.new()
	_info.custom_minimum_size.x = INFO_WIDTH
	_info.add_theme_constant_override("separation", 14)
	row.add_child(_info)
	# Qué cosecha el talador
	_harvest_box = VBoxContainer.new()
	_harvest_box.add_theme_constant_override("separation", 8)
	_harvest_box.add_child(UiSection.new(tr("WINDOW_HARVEST")))
	_harvest_picker = UiOptionPicker.new(INFO_WIDTH)
	var harvest_options: Array[Dictionary] = []
	for target: StringName in HARVEST_TARGETS:
		var item: ItemData = Content.find_item(target)
		harvest_options.append({"text": tr(item.name_key) if item != null else String(target),
				"icon": item.icon if item != null else null})
	_harvest_picker.set_options(harvest_options)
	_harvest_picker.chosen.connect(func(index: int) -> void: _on_harvest_target(HARVEST_TARGETS[index]))
	_harvest_box.add_child(_harvest_picker)
	_info.add_child(_harvest_box)
	# Receta
	_recipe_box = VBoxContainer.new()
	_recipe_box.add_theme_constant_override("separation", 8)
	_recipe_box.add_child(UiSection.new(tr("WINDOW_RECIPE")))
	_recipe_picker = UiOptionPicker.new(INFO_WIDTH)
	_recipe_picker.chosen.connect(func(index: int) -> void: _on_recipe_chosen(_recipe_options[index]))
	_recipe_box.add_child(_recipe_picker)
	_recipe_row = HBoxContainer.new()
	_recipe_row.add_theme_constant_override("separation", 4)
	_recipe_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_recipe_box.add_child(_recipe_row)
	_info.add_child(_recipe_box)
	# Por minuto
	_rates_box = VBoxContainer.new()
	_rates_box.add_theme_constant_override("separation", 8)
	_rates_box.add_child(UiSection.new(tr("WINDOW_RATES")))
	_rates_row = UiRateRow.new(RECIPE_ICON, 14)
	_rates_box.add_child(_rates_row)
	_rates_zero = HBoxContainer.new()
	_rates_zero.alignment = BoxContainer.ALIGNMENT_CENTER
	_rates_zero.add_theme_constant_override("separation", 4)
	_rates_zero_icon = SlotUI.make_icon_rect()
	_rates_zero_icon.custom_minimum_size = RECIPE_ICON
	_rates_zero_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rates_zero.add_child(_rates_zero_icon)
	_rates_zero_label = _make_label("~" + UiRateRow.rate_text(0.0), 14, UiStyle.TEXT)
	_rates_zero.add_child(_rates_zero_label)
	_rates_zero.visible = false
	_rates_box.add_child(_rates_zero)
	_info.add_child(_rates_box)
	# Bombeo (pozo)
	_pump_box = VBoxContainer.new()
	_pump_box.add_theme_constant_override("separation", 8)
	_pump_box.add_child(UiSection.new(tr("WINDOW_PUMP")))
	_pump_outlets_label = _make_label("", 14, UiStyle.TEXT)
	_pump_box.add_child(_pump_outlets_label)
	var flow_row := HBoxContainer.new()
	flow_row.add_theme_constant_override("separation", 8)
	_pump_flow_hex = UiHex.new(UiStyle.TEXT, 12.0)
	flow_row.add_child(_pump_flow_hex)
	_pump_flow_label = _make_label("", 14, UiStyle.TEXT)
	flow_row.add_child(_pump_flow_label)
	_pump_box.add_child(flow_row)
	_pump_power_label = _make_label("", 14, UiStyle.SUBTLE)
	_pump_box.add_child(_pump_power_label)
	_info.add_child(_pump_box)
	# Riego (aspersor)
	_spray_box = VBoxContainer.new()
	_spray_box.add_theme_constant_override("separation", 8)
	_spray_box.add_child(UiSection.new(tr("WINDOW_SPRAY")))
	_spray_plots_label = _make_label("", 14, UiStyle.TEXT)
	_spray_box.add_child(_spray_plots_label)
	_spray_bonus_label = _make_label("", 14, UiStyle.SUBTLE)
	_spray_box.add_child(_spray_bonus_label)
	_info.add_child(_spray_box)
	# Estado
	_status_box = VBoxContainer.new()
	_status_box.add_theme_constant_override("separation", 8)
	_status_box.add_child(UiSection.new(tr("WINDOW_STATUS")))
	_info.add_child(_status_box)
	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override("separation", 8)
	_status_hex = UiHex.new(UiStyle.GREEN, 12.0)
	_status_row.add_child(_status_hex)
	_status = _make_label("", 14, UiStyle.GREEN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = INFO_WIDTH - 24.0
	_status_row.add_child(_status)
	_status_box.add_child(_status_row)
	_fuse_button = Button.new()
	_fuse_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fuse_button.text = tr("WINDOW_RESET_FUSE")
	_fuse_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fuse_button.pressed.connect(_on_reset_fuse)
	_info.add_child(_fuse_button)
	# Sesión 57 (César): la sopladora es una herramienta de la barra; la ventana solo recuerda cómo se funde.
	_blow_hint = _make_label(tr("WINDOW_SMELT_HINT"), 14, UiStyle.AMBER)
	_blow_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blow_hint.custom_minimum_size.x = INFO_WIDTH
	_blow_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_child(_blow_hint)
	# Mochila compacta a la derecha
	row.add_child(VSeparator.new())
	row.add_child(PlayerInventoryPanel.new(true))
	_window.visible = false
	WindowManager.window_closed.connect(_on_window_closed)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # el texto ya va traducido
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Abre la ventana de la construcción que muestra `view`. Las cintas no tienen ventana.
func open_for(view: BuildingView) -> void:
	var placed: PlacedBuilding = view.placed
	if placed == null or placed.is_belt():
		return
	_view = view
	_window.custom_minimum_size = Vector2.ZERO   # el tamaño que guarda `_process` vale solo para esta apertura
	_window.set_title(tr(placed.data.name_key), "%d × %d" % [placed.data.size.x, placed.data.size.y])
	var has_input: bool = placed.is_machine()
	var has_output: bool = placed.output != null
	_input_box.visible = has_input
	if has_input:
		_input_grid.setup(placed.input, 0, -1, mini(placed.input.get_slot_count(), 4))
	_output_box.visible = has_output
	if has_output:
		_output_section.set_text(tr("WINDOW_STORAGE") if placed.is_storage() else tr("WINDOW_OUTPUT"))
		# Almacenes en filas de 4 (arcón 4 × 4, caja logística 4 × 2); salidas de máquina, en una fila.
		_output_grid.setup(placed.output, 0, -1, 4 if placed.is_storage() else mini(placed.output.get_slot_count(), 5))
	_progress_box.visible = placed.is_machine() or placed.is_extractor() or placed.is_harvester()
	_harvest_box.visible = placed.is_harvester()
	_fuse_button.visible = placed.data.power > 0.0
	_heat_box.visible = placed.data.manual_heat
	_blow_hint.visible = placed.data.manual_heat
	_build_recipe_picker(placed)
	_build_recipe(placed.recipe if placed.is_machine() else null)
	_refresh()
	WindowManager.open(_window)
	view.set_window_open(true)
	_fit_window(placed)
	# Mayús + clic desde el inventario del jugador va a la entrada (o al almacén).
	if has_input:
		WindowManager.other_inventory = placed.input
	elif placed.is_storage():
		WindowManager.other_inventory = placed.output


## Selector de las recetas de una máquina que tiene varias (sesión 47; selector desde la 48). Con una sola, no sale.
## Cada receta con su nombre propio (`name_key`) o el de lo que da, y su icono propio o el de lo que da.
func _build_recipe_picker(placed: PlacedBuilding) -> void:
	_recipe_options.clear()
	_recipe_picker.visible = false
	if not placed.is_machine() or placed.selectable_recipes().size() <= 1:
		return
	_recipe_options = placed.selectable_recipes().duplicate()
	var options: Array[Dictionary] = []
	for option: RecipeData in _recipe_options:
		var product: ItemData = option.outputs.keys()[0] if not option.outputs.is_empty() else null
		var title: String = String(option.id)
		if option.name_key != "":
			title = tr(option.name_key)
		elif product != null:
			title = tr(product.name_key)
		var icon: Texture2D = option.icon
		if icon == null and product != null:
			icon = product.icon
		options.append({"text": title, "icon": icon})
	_recipe_picker.set_options(options)
	_recipe_picker.visible = true


## Tamaño fijo (sesión 48, César: «todas las ventanas de máquinas deben ser fijas y no cambiar de tamaño al cambiar su
## configuración»). Con la ventana ya abierta, se enseña un momento con cada receta (o cada cosa que cosecha el talador),
## se mide y la ventana se queda con el tamaño mayor. Todo pasa en el mismo fotograma, sin que se vea, y no cambia nada
## de la máquina: la receta o lo cosechado se devuelven a lo que eran.
## Las columnas también se fijan (César: al pasar a una receta más corta, la columna central encogía y la mochila se
## ensanchaba): la central se queda con el ancho de la receta más ancha.
func _fit_window(placed: PlacedBuilding) -> void:
	_info.custom_minimum_size.x = INFO_WIDTH
	var biggest: Vector2 = _window.get_combined_minimum_size()
	var info_width: float = _info.get_combined_minimum_size().x
	if placed.is_machine() and _recipe_options.size() > 1:
		var kept: RecipeData = placed.recipe
		for option: RecipeData in _recipe_options:
			placed.recipe = option   # solo para medir: no pasa por `set_recipe`, que reiniciaría el progreso
			_build_recipe(option)
			_refresh()
			biggest = biggest.max(_window.get_combined_minimum_size())
			info_width = maxf(info_width, _info.get_combined_minimum_size().x)
		placed.recipe = kept
		_build_recipe(kept)
	elif placed.is_harvester():
		var kept_target: StringName = placed.harvest_target
		for target: StringName in HARVEST_TARGETS:
			placed.harvest_target = target
			_refresh()
			biggest = biggest.max(_window.get_combined_minimum_size())
			info_width = maxf(info_width, _info.get_combined_minimum_size().x)
		placed.harvest_target = kept_target
	_refresh()
	_info.custom_minimum_size.x = info_width
	_window.custom_minimum_size = biggest.max(_window.get_combined_minimum_size())


## «2 [mineral] + 1 [carbón] → 1 [lingote] + 1 [escoria]» con los iconos de los ítems.
func _build_recipe(recipe: RecipeData) -> void:
	for child: Node in _recipe_row.get_children():
		_recipe_row.remove_child(child)   # fuera ya, para que `_fit_window` mida sin lo de antes (sesión 48)
		child.queue_free()
	_recipe_box.visible = recipe != null
	if recipe == null:
		return
	_add_recipe_side(recipe.inputs)
	_recipe_row.add_child(_make_label("  →  ", 15, UiStyle.TITLE))
	_add_recipe_side(recipe.outputs)


func _add_recipe_side(items: Dictionary) -> void:
	var first: bool = true
	for item: ItemData in items:
		if not first:
			_recipe_row.add_child(_make_label(" + ", 14, UiStyle.SUBTLE))
		first = false
		_recipe_row.add_child(_make_label(str(items[item]), 14, UiStyle.TEXT))
		var icon: TextureRect = SlotUI.make_icon_rect()
		icon.custom_minimum_size = RECIPE_ICON
		icon.texture = item.icon
		icon.tooltip_text = tr(item.name_key)
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		_recipe_row.add_child(icon)


func _process(_delta: float) -> void:
	if WindowManager.is_showing(_window):
		if not is_instance_valid(_view) or _view.placed == null:
			WindowManager.close() # la construcción ya no existe
			return
		_refresh()
		# Que la ventana no encoja mientras está abierta: crece si hace falta, pero no baja (sesión 45).
		_window.custom_minimum_size = _window.custom_minimum_size.max(_window.size)


func _unhandled_input(event: InputEvent) -> void:
	if WindowManager.is_showing(_window) and event.is_action_pressed("interact"):
		WindowManager.close()
		get_viewport().set_input_as_handled()


## Progreso y estado (energía, veta, red).
func _refresh() -> void:
	var placed: PlacedBuilding = _view.placed
	var island: IslandState = _view.island
	var has_rates: bool = _rates_row.show_for(placed, island)
	_rates_box.visible = has_rates
	_rates_zero.visible = false
	if placed.is_harvester() and not has_rates:
		# Talador sin nada que dar con lo que cosecha ahora: «~0/min» en lugar de quitar el apartado.
		var target: ItemData = Content.find_item(placed.harvest_target)
		_rates_zero_icon.texture = target.icon if target != null else null
		_rates_box.visible = true
		_rates_zero.visible = true
	var duration: float = 0.0
	if placed.is_machine():
		duration = placed.recipe.duration
	elif placed.is_extractor():
		duration = placed.data.extract_time
	elif placed.is_harvester():
		duration = placed.data.harvest_time
	var fraction: float = clampf(placed.progress / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	_progress.value = fraction
	_progress_label.text = "%d %%  ·  %s s" % [roundi(fraction * 100.0), str(snappedf(duration, 0.1))]
	var lines: PackedStringArray = []
	var ok: bool = true
	if placed.is_extractor() and placed.vein_item == null:
		lines.append(tr("BUILD_NEEDS_VEIN"))
		ok = false
	if placed.is_harvester():
		# Talador (sesión 32): una sola casilla de salida; tras cambiar lo que cosecha, espera a que salga lo anterior.
		for stack: ItemStack in placed.output.slots:
			if stack != null and stack.item.id != placed.harvest_target:
				lines.append(tr("WINDOW_HARVEST_WAIT"))
				ok = false
				break
	if placed.is_machine() and not placed.data.recipes.is_empty():
		# Varias recetas (sesión 47): tras cambiar de receta espera a que salga lo anterior, como el talador.
		for stack: ItemStack in placed.output.slots:
			if stack != null and not placed.recipe.outputs.has(stack.item):
				lines.append(tr("WINDOW_RECIPE_WAIT"))
				ok = false
				break
	var is_pump: bool = placed.data.pump_flow > 0.0
	_pump_box.visible = is_pump
	if is_pump:
		# Bomba (sesión 52): cuántas salidas tienen tubería, el agua que dan y la energía que gastan.
		_pump_outlets_label.text = tr("WINDOW_PUMP_OUTLETS") % [placed.pump_outlets, placed.data.fluid_ports.size()]
		_pump_flow_label.text = tr("WINDOW_PUMP_FLOW") % str(roundi(placed.pump_supply()))
		_pump_flow_hex.color = placed.data.fluid.color if placed.data.fluid != null else UiStyle.TEXT
		_pump_flow_hex.queue_redraw()
		_pump_power_label.text = tr("WINDOW_PUMP_POWER") % roundi(-placed.power_draw())
		if island != null:
			if placed.pump_outlets == 0:
				lines.append(tr("WINDOW_PUMP_NO_OUTLET"))
				ok = false
			else:
				var fluid_network: FluidNetwork = island.get_fluid_network(placed.id)
				if fluid_network != null:
					if fluid_network.mixed:
						lines.append(tr("WINDOW_FLUID_MIXED"))
						ok = false
					else:
						lines.append(tr("WINDOW_FLUID_NETWORK") % [roundi(fluid_network.supply), roundi(fluid_network.demand)])
						if fluid_network.is_short():
							lines.append(tr("WINDOW_FLUID_SHORT"))
							ok = false
	var is_spray: bool = placed.data.spray_radius > 0
	_spray_box.visible = is_spray
	if is_spray and island != null:
		# Aspersor (sesión 53): cuántas parcelas de alrededor están regadas y cuánto más deprisa crece lo plantado.
		var plots: Array[PlacedBuilding] = island.plots_in_spray(placed)
		var watered: int = 0
		for plot: PlacedBuilding in plots:
			if plot.wet_time_left > 0.0:
				watered += 1
		_spray_plots_label.text = tr("WINDOW_SPRAY_PLOTS") % [watered, plots.size()]
		_spray_bonus_label.text = tr("WINDOW_SPRAY_BONUS") % roundi((PlacedBuilding.WATERED_SPEED - 1.0) * 100.0)
		if plots.is_empty():
			lines.append(tr("WINDOW_SPRAY_NO_PLOTS"))
			ok = false
	if island != null and (placed.data.power != 0.0 or placed.data.power_connections > 0):
		var network: PowerNetwork = island.get_network(placed.id)
		if network != null:
			lines.append(tr("WINDOW_NETWORK") % [int(network.supply), int(network.demand)])
			if network.is_tripped():
				lines.append(tr("WINDOW_FUSE_TRIPPED"))
				ok = false
		if placed.data.power < 0.0 and not island.is_powered(placed.id) and (network == null or not network.is_tripped()):
			lines.append(tr("POWER_NO_POWER"))
			ok = false
	_status.text = "\n".join(lines)
	if placed.is_harvester() or _recipe_options.size() > 1 or is_pump or is_spray:
		# Talador, máquinas con varias recetas y bombas: el hueco del estado está siempre reservado (invisible si no hay nada que
		# decir), así la ventana no cambia de tamaño al cambiar lo que hacen.
		_status_box.visible = true
		_status_box.modulate.a = 1.0 if not lines.is_empty() else 0.0
		_status_box.custom_minimum_size.y = STATUS_RESERVED_HEIGHT
	else:
		_status_box.visible = not lines.is_empty()
		_status_box.modulate.a = 1.0
		_status_box.custom_minimum_size.y = 0.0
	var color: Color = UiStyle.GREEN if ok else UiStyle.RED
	_status.add_theme_color_override("font_color", color)
	_status_hex.color = color
	_status_hex.queue_redraw()
	if placed.is_harvester():
		_harvest_picker.set_current(HARVEST_TARGETS.find(placed.harvest_target))
	if placed.is_machine() and _recipe_options.size() > 1:
		_recipe_picker.set_current(_recipe_options.find(placed.recipe))
	if placed.data.manual_heat:
		# Horno manual (sesión 57): barra de calor y cómo está (frío, tibio, en su punto o demasiado caliente).
		_heat_bar.value = placed.heat
		var heat_key: String = "WINDOW_HEAT_COLD"
		if placed.heat > PlacedBuilding.HEAT_IDEAL_TO:
			heat_key = "WINDOW_HEAT_HOT"
		elif placed.heat >= PlacedBuilding.HEAT_IDEAL_FROM:
			heat_key = "WINDOW_HEAT_IDEAL"
		elif placed.heat >= PlacedBuilding.HEAT_MIN_WORK:
			heat_key = "WINDOW_HEAT_LOW"
		_heat_label.text = "%s %d %%  ·  %s" % [tr("WINDOW_HEAT"), roundi(placed.heat * 100.0), tr(heat_key)]
	var has_info: bool = _harvest_box.visible or _recipe_box.visible or _rates_box.visible or _status_box.visible \
			or _fuse_button.visible or _blow_hint.visible or _pump_box.visible or _spray_box.visible
	_info.visible = has_info
	_info_separator.visible = has_info


## Talador: cambia lo que cosecha (empieza el ciclo de nuevo). Lo ya guardado se queda hasta que salga.
func _on_harvest_target(target: StringName) -> void:
	if not is_instance_valid(_view) or _view.placed == null or _view.placed.harvest_target == target:
		return
	_view.placed.harvest_target = target
	_view.placed.progress = 0.0
	_refresh()


## Máquina con varias recetas: cambia la que hace (sesión 47). Lo que había en la entrada y la receta nueva no usa vuelve
## a la mochila (sesión 49: las casillas se comparten y estorbaría); si no cabe, se queda donde estaba.
func _on_recipe_chosen(chosen: RecipeData) -> void:
	if not is_instance_valid(_view) or _view.placed == null or not _view.placed.set_recipe(chosen):
		return
	var returned: Dictionary[ItemData, int] = _view.placed.take_unusable_input()
	for item: ItemData in returned:
		var left: int = WorldState.player_inventory.add_item(item, returned[item])
		if left > 0:
			_view.placed.input.add_item(item, left)
	_build_recipe(chosen)
	_refresh()


func _on_reset_fuse() -> void:
	if _view == null or _view.island == null:
		return
	var network: PowerNetwork = _view.island.get_network(_view.placed.id)
	if network != null:
		network.reset_fuse() # si sigue sobrecargada, volverá a saltar en el siguiente paso


func _on_window_closed(window: Control) -> void:
	if window == _window:
		if is_instance_valid(_view):
			_view.set_window_open(false)
		_view = null
