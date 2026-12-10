class_name UiOptionPicker
extends HBoxContainer
## Selector compacto de una opción entre varias (sesión 48, César: con muchas recetas, la fila de pestañas llenaba la
## ventana de botones y la ensanchaba). Ocupa siempre lo mismo:  [<]  [icono] Nombre  [>].
## Las flechas pasan a la opción anterior o siguiente (dan la vuelta) y un clic en el centro abre una lista con todas,
## con su icono y la marcada. El nombre largo se corta con «…», así que nunca ensancha la ventana.
## Lo usan la ventana de máquina para las recetas y el talador para lo que cosecha.
## Uso: `var picker := UiOptionPicker.new(360.0)`, `picker.set_options([{"text": "...", "icon": textura}, ...])`,
## `picker.chosen.connect(...)` (recibe el índice elegido) y `picker.set_current(índice)` para marcar la actual.
## Dónde tocar: ARROW_WIDTH, ICON_WIDTH y la altura de `_init`.

## Se elige otra opción (con las flechas o con la lista). Quien lo usa la aplica y luego llama a `set_current`.
signal chosen(index: int)

const ARROW_WIDTH: float = 34.0
const ICON_WIDTH: int = 22

var _prev: Button
var _next: Button
var _main: UiTabButton
var _menu: PopupMenu
var _texts: PackedStringArray = []
var _icons: Array[Texture2D] = []
var _current: int = -1


func _init(width: float) -> void:
	custom_minimum_size = Vector2(width, 34)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 4)
	_prev = _make_arrow("<")
	_prev.pressed.connect(_step.bind(-1))
	add_child(_prev)
	_main = UiTabButton.new()
	_main.set_active(true)
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.clip_text = true   # el texto no cuenta para el ancho: así el selector mide siempre lo mismo
	_main.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_main.expand_icon = false
	_main.add_theme_constant_override("icon_max_width", ICON_WIDTH)
	_main.pressed.connect(_open_menu)
	add_child(_main)
	_next = _make_arrow(">")
	_next.pressed.connect(_step.bind(1))
	add_child(_next)
	_menu = PopupMenu.new()
	_menu.add_theme_constant_override("icon_max_width", ICON_WIDTH)
	_menu.add_theme_font_size_override("font_size", 14)
	_menu.add_theme_stylebox_override("panel", UiStyle.chamfered(UiTabButton.BG, UiStyle.BORDER, 1, 6, 6.0))
	_menu.add_theme_stylebox_override("hover", UiStyle.chamfered(UiTabButton.BG_ACTIVE, UiStyle.AMBER, 1, 4, 0.0))
	_menu.add_theme_color_override("font_color", UiStyle.TEXT)
	_menu.add_theme_color_override("font_hover_color", UiStyle.AMBER)
	_menu.id_pressed.connect(_on_menu_pressed)
	add_child(_menu)


func _make_arrow(label: String) -> Button:
	var button := UiTabButton.new(label)
	button.custom_minimum_size = Vector2(ARROW_WIDTH, 34)
	return button


## Las opciones, en orden: diccionarios con "text" (ya traducido) y, si hay, "icon".
func set_options(options: Array[Dictionary]) -> void:
	_texts.clear()
	_icons.clear()
	_menu.clear()
	for i: int in options.size():
		var text: String = options[i].get("text", "")
		var icon: Texture2D = options[i].get("icon", null)
		_texts.append(text)
		_icons.append(icon)
		if icon != null:
			_menu.add_icon_radio_check_item(icon, text, i)
		else:
			_menu.add_radio_check_item(text, i)
	var several: bool = options.size() > 1
	_prev.disabled = not several
	_next.disabled = not several
	_current = -1
	if not options.is_empty():
		set_current(0)


## Marca la opción actual (sin avisar con `chosen`).
func set_current(index: int) -> void:
	if index < 0 or index >= _texts.size() or index == _current:
		return
	_current = index
	_main.text = _texts[index]
	_main.icon = _icons[index]
	_main.tooltip_text = _texts[index]   # por si el nombre sale cortado
	for i: int in _menu.item_count:
		_menu.set_item_checked(i, i == index)


func _step(direction: int) -> void:
	if _texts.size() > 1:
		chosen.emit(posmod(_current + direction, _texts.size()))


func _on_menu_pressed(id: int) -> void:
	if id != _current:
		chosen.emit(id)


## La lista sale justo debajo del selector y con su mismo ancho.
func _open_menu() -> void:
	if _texts.size() <= 1:
		return
	var rect: Rect2 = get_global_rect()
	_menu.reset_size()
	_menu.popup(Rect2i(Vector2i(rect.position + Vector2(0.0, rect.size.y + 4.0)), Vector2i(int(rect.size.x), 0)))
