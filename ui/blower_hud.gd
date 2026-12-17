class_name BlowerHud
extends PanelContainer
## Panel de la sopladora (sesión 57, César: el texto blanco costaba de leer; con la sopladora en la mano la interfaz
## cambia). Va a la izquierda de la pantalla, a media altura (César: en medio molestaba), y enseña, del horno manual que
## se mira:
## - su nombre;
## - a la izquierda, un termómetro vertical que va del rojo oscuro (abajo) al amarillo (arriba), con la franja buena
##   recuadrada en verde y una aguja; a su lado, cómo está («Tibio», «En su punto»…) en su color y el %;
## - lo que tiene dentro (iconos y cantidades), una barra de progreso de la fundición y lo que ha salido;
## - un aviso en color si hace falta («Sin carbón», «Acércate más»).
## Lo rellena `BlowerController` cada paso con `show_for`.

const ICON: Vector2 = Vector2(30, 30)
## Ancho de la columna de la derecha (nombre, estado, ítems y progreso).
const INFO_WIDTH: float = 190.0

var _title: Label
var _gauge: HeatGauge
var _state: Label
var _inputs: HBoxContainer
var _outputs: HBoxContainer
var _progress: UiCellProgress
var _percent: Label
var _note: Label
## Receta cuyos ítems se enseñan (se rehacen los iconos solo al cambiar de horno o de receta).
var _shown_recipe: RecipeData = null
var _input_counts: Array[Label] = []
var _output_counts: Array[Label] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style: StyleBoxFlat = UiStyle.chamfered(Color(UiStyle.BACKGROUND, 0.92), UiStyle.BORDER, 2, 10, 0.0)
	style.content_margin_left = 14.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	# Termómetro vertical, a la izquierda.
	_gauge = HeatGauge.new()
	row.add_child(_gauge)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size.x = INFO_WIDTH
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	_title = _label(15, UiStyle.TITLE)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	var heat_label := _label(12, UiStyle.SUBTLE)
	heat_label.text = tr("WINDOW_HEAT")
	column.add_child(heat_label)
	_state = _label(16, UiStyle.TEXT)
	column.add_child(_state)
	column.add_child(HSeparator.new())
	# Dentro → progreso → fuera, de arriba abajo.
	_inputs = HBoxContainer.new()
	_inputs.add_theme_constant_override("separation", 10)
	_inputs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_inputs)
	_progress = UiCellProgress.new()
	_progress.custom_minimum_size = Vector2(INFO_WIDTH, 18)
	column.add_child(_progress)
	_percent = _label(12, UiStyle.SUBTLE)
	column.add_child(_percent)
	_outputs = HBoxContainer.new()
	_outputs.add_theme_constant_override("separation", 10)
	_outputs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_outputs)
	_note = _label(13, UiStyle.RED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = INFO_WIDTH
	column.add_child(_note)


## Enseña el horno `placed`. `in_reach`: si llega el aire desde donde se está.
func show_for(placed: PlacedBuilding, in_reach: bool) -> void:
	_title.text = tr(placed.data.name_key)
	_gauge.value = placed.heat
	var state_key: String = "WINDOW_HEAT_COLD"
	var state_color: Color = Color(0.55, 0.62, 0.7)
	if placed.heat > PlacedBuilding.HEAT_IDEAL_TO:
		state_key = "WINDOW_HEAT_HOT"
		state_color = UiStyle.RED
	elif placed.heat >= PlacedBuilding.HEAT_IDEAL_FROM:
		state_key = "WINDOW_HEAT_IDEAL"
		state_color = UiStyle.GREEN
	elif placed.heat >= PlacedBuilding.HEAT_MIN_WORK:
		state_key = "WINDOW_HEAT_LOW"
		state_color = UiStyle.AMBER
	_state.text = "%s  %d %%" % [tr(state_key), roundi(placed.heat * 100.0)]
	_state.add_theme_color_override("font_color", state_color)
	if placed.recipe != _shown_recipe:
		_build_items(placed.recipe)
	var k: int = 0
	for item: ItemData in placed.recipe.inputs:
		_input_counts[k].text = str(placed.input.get_total(item))
		k += 1
	k = 0
	for item: ItemData in placed.recipe.outputs:
		_output_counts[k].text = str(placed.output.get_total(item))
		k += 1
	var fraction: float = clampf(placed.progress / placed.recipe.duration, 0.0, 1.0) if placed.recipe.duration > 0.0 else 0.0
	_progress.value = fraction
	_percent.text = tr("BLOWER_SMELTING") % roundi(fraction * 100.0)
	_note.visible = true
	if not placed.has_fuel():
		_note.text = tr("BLOWER_NO_FUEL")
		_note.add_theme_color_override("font_color", UiStyle.RED)
	elif not placed.has_materials():
		_note.text = tr("BLOWER_NO_MATERIALS")
		_note.add_theme_color_override("font_color", UiStyle.AMBER)
	elif not in_reach:
		_note.text = tr("BLOWER_TOO_FAR")
		_note.add_theme_color_override("font_color", UiStyle.AMBER)
	else:
		_note.visible = false


func _build_items(recipe: RecipeData) -> void:
	_shown_recipe = recipe
	for box: HBoxContainer in [_inputs, _outputs]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_input_counts.clear()
	_output_counts.clear()
	for item: ItemData in recipe.inputs:
		_input_counts.append(_add_item(_inputs, item))
	for item: ItemData in recipe.outputs:
		_output_counts.append(_add_item(_outputs, item))


## Icono con su cantidad debajo; devuelve la etiqueta de la cantidad.
func _add_item(box: HBoxContainer, item: ItemData) -> Label:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 0)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item.icon != null:
		var icon: TextureRect = SlotUI.make_icon_rect()
		icon.texture = item.icon
		icon.custom_minimum_size = ICON
		cell.add_child(icon)
	else:
		var short := _label(13, item.color)
		short.text = SlotUI.short_name(item)
		short.custom_minimum_size = ICON
		short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		short.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(short)
	var count := _label(14, UiStyle.TEXT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(count)
	box.add_child(cell)
	return count


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Termómetro vertical: degradado del frío (abajo) al calor (arriba), la franja buena (de `HEAT_IDEAL_FROM` a
## `HEAT_IDEAL_TO`) recuadrada en verde, la marca de «empieza a fundir» (`HEAT_MIN_WORK`) y una aguja en el calor de ahora.
class HeatGauge:
	extends Control

	const COLD: Color = Color(0.16, 0.12, 0.11)
	const WARM: Color = Color(0.62, 0.16, 0.06)
	const HOT: Color = Color(1.0, 0.55, 0.12)
	const WHITE_HOT: Color = Color(1.0, 0.9, 0.55)
	## Margen a los lados para las puntas de la aguja.
	const SIDE: float = 7.0

	var value: float = 0.0:
		set(v):
			var clamped: float = clampf(v, 0.0, 1.0)
			if not is_equal_approx(clamped, value):
				value = clamped
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(34, 220)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func color_at(t: float) -> Color:
		if t < 0.4:
			return COLD.lerp(WARM, t / 0.4)
		if t < 0.8:
			return WARM.lerp(HOT, (t - 0.4) / 0.4)
		return HOT.lerp(WHITE_HOT, (t - 0.8) / 0.2)

	## Altura (px desde arriba) de un calor `t` (0 abajo, 1 arriba).
	func _y(t: float) -> float:
		return size.y * (1.0 - t)

	func _draw() -> void:
		var bar := Rect2(Vector2(SIDE, 0.0), Vector2(size.x - SIDE * 2.0, size.y))
		var steps: int = 48
		var h: float = bar.size.y / steps
		for k: int in steps:
			var t: float = (k + 0.5) / steps
			# Lo que aún no ha subido, apagado.
			var color: Color = color_at(t)
			if t > value:
				color = color.darkened(0.65)
			draw_rect(Rect2(bar.position.x, _y(float(k + 1) / steps), bar.size.x, h + 0.5), color)
		draw_rect(bar, UiStyle.SLOT_EDGE, false, 1.0)
		var top: float = _y(PlacedBuilding.HEAT_IDEAL_TO)
		var ideal := Rect2(Vector2(SIDE - 3.0, top), Vector2(bar.size.x + 6.0, _y(PlacedBuilding.HEAT_IDEAL_FROM) - top))
		draw_rect(ideal, UiStyle.GREEN, false, 2.0)
		var start_y: float = _y(PlacedBuilding.HEAT_MIN_WORK)
		draw_line(Vector2(SIDE - 2.0, start_y), Vector2(size.x - SIDE + 2.0, start_y), UiStyle.SUBTLE, 1.0)
		# Aguja: triángulos a los lados y una raya clara.
		var y: float = _y(value)
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color.WHITE, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, y - 5.0), Vector2(0.0, y + 5.0), Vector2(6.0, y)]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x, y - 5.0), Vector2(size.x, y + 5.0), Vector2(size.x - 6.0, y)]),
				Color.WHITE)
