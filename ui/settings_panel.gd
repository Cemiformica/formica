class_name SettingsPanel
extends CanvasLayer
## Panel provisional de opciones gráficas y volúmenes (B5.3, B5.4). Se abre y cierra con F10 (`toggle_settings`) o se cierra
## con Esc, como ventana de `WindowManager` (C1.1). Cada cambio se aplica y se guarda al momento (autoload `Settings`). En la fase C irá dentro del
## menú de pausa. Para añadir una opción: una línea en `_build()` con `_add_row()`.

var _panel: UiWindow
## Desplegable de cada opción: nombre de la opción → OptionButton.
var _buttons: Dictionary[StringName, OptionButton] = {}
## Barra de cada opción de mando y su etiqueta con el valor (sesión 42).
var _sliders: Dictionary[StringName, HSlider] = {}
var _slider_values: Dictionary[StringName, Label] = {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_panel.visible = false
	WindowManager.window_opened.connect(_on_window_opened)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_settings"):
		WindowManager.toggle(_panel)
		get_viewport().set_input_as_handled()


func _on_window_opened(window: Control) -> void:
	if window == _panel:
		_refresh()


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = UiWindow.new(tr("SETTINGS_TITLE")) # marco del tema (C2)
	center.add_child(_panel)
	var column: VBoxContainer = _panel.content
	column.add_theme_constant_override("separation", 12)
	column.add_child(UiSection.new(tr("SETTINGS_GRAPHICS")))
	var grid: GridContainer = _make_grid()
	column.add_child(grid)
	_add_row(grid, &"fullscreen", "SETTINGS_WINDOW_MODE", [tr("SETTINGS_WINDOWED"), tr("SETTINGS_FULLSCREEN")])
	_add_row(grid, &"vsync", "SETTINGS_VSYNC", [tr("SETTINGS_OFF"), tr("SETTINGS_ON")])
	_add_row(grid, &"msaa", "SETTINGS_MSAA", [tr("SETTINGS_OFF"), "2x", "4x", "8x"])
	_add_row(grid, &"smaa", "SETTINGS_SMAA", [tr("SETTINGS_OFF"), tr("SETTINGS_ON")])
	_add_row(grid, &"shadow_quality", "SETTINGS_SHADOWS", [tr("SETTINGS_LOW"), tr("SETTINGS_MEDIUM"), tr("SETTINGS_HIGH")])
	_add_row(grid, &"render_scale", "SETTINGS_RENDER_SCALE", ["50 %", "75 %", "100 %"])
	# Provisional (sesión 64): árboles de Vegetación 2.0 para compararlos con los de siempre en Isla Alba.
	_add_row(grid, &"veg2_trees", "Vegetación 2.0 (prueba)", [tr("SETTINGS_OFF"), tr("SETTINGS_ON")])
	column.add_child(UiSection.new(tr("SETTINGS_AUDIO")))
	grid = _make_grid()
	column.add_child(grid)
	var volumes: Array = []
	for step: int in Settings.VOLUME_STEPS + 1:
		volumes.append("%d %%" % (step * 10))
	_add_row(grid, &"music_volume", "SETTINGS_MUSIC_VOLUME", volumes)
	_add_row(grid, &"sfx_volume", "SETTINGS_SFX_VOLUME", volumes)
	_add_row(grid, &"ambient_volume", "SETTINGS_AMBIENT_VOLUME", volumes)
	column.add_child(UiSection.new(tr("SETTINGS_CONTROLS")))
	grid = _make_grid()
	column.add_child(grid)
	_add_slider(grid, &"mouse_sensitivity_percent", "SETTINGS_MOUSE_SENSITIVITY", Settings.MOUSE_SENS_MIN, Settings.MOUSE_SENS_MAX, Settings.MOUSE_SENS_STEP)
	var hint := _make_label("SETTINGS_CLOSE_HINT")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	column.add_child(hint)


func _make_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


## Una fila: nombre traducido y desplegable. Las opciones de sí/no usan el índice 0 = no, 1 = sí.
func _add_row(grid: GridContainer, option: StringName, label_key: String, choices: Array) -> void:
	grid.add_child(_make_label(label_key))
	var button := OptionButton.new()
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # los textos ya van traducidos
	button.custom_minimum_size.x = 180.0
	for choice: Variant in choices:
		button.add_item(str(choice))
	button.item_selected.connect(_on_item_selected.bind(option))
	grid.add_child(button)
	_buttons[option] = button


## Una fila con barra: nombre traducido, barra y el valor en %. El valor se guarda como porcentaje entero.
func _add_slider(grid: GridContainer, option: StringName, label_key: String, min_step: int, max_step: int, step_size: int) -> void:
	grid.add_child(_make_label(label_key))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.min_value = min_step
	slider.max_value = max_step
	slider.step = float(step_size)
	slider.custom_minimum_size = Vector2(130.0, 0.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider_changed.bind(option))
	row.add_child(slider)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 48.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	grid.add_child(row)
	_sliders[option] = slider
	_slider_values[option] = value_label


func _make_label(key: String) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = tr(key)
	return label


## Pone cada desplegable en el valor actual de `Settings`.
func _refresh() -> void:
	for option: StringName in _buttons:
		var value: Variant = Settings.get(option)
		_buttons[option].select(int(value))
	for option: StringName in _sliders:
		var step: int = int(Settings.get(option))
		_sliders[option].set_value_no_signal(step)   # sin señal: no se vuelve a guardar al abrir
		_show_slider_value(option, step)


func _on_slider_changed(value: float, option: StringName) -> void:
	Settings.set_option(option, int(value))
	_show_slider_value(option, int(value))


func _show_slider_value(option: StringName, step: int) -> void:
	_slider_values[option].text = "%d %%" % step


func _on_item_selected(index: int, option: StringName) -> void:
	var current: Variant = Settings.get(option)
	# Las opciones de sí o no guardan un bool; las demás, el número de la lista.
	var value: Variant = index
	if current is bool:
		value = bool(index)
	Settings.set_option(option, value)
