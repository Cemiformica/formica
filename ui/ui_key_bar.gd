class_name UiKeyBar
extends PanelContainer
## Barra de ayuda de teclas (sesión 48, César: el texto solo apenas se veía): chapitas ámbar con la tecla y, al lado, lo
## que hace. La usan el libro de recetas, el modo construcción y el modo desmontar, para que se lean igual en todas partes.
## Cada entrada es `[tecla, texto]`; con la tecla vacía es solo una nota («Llevando: Cinta»). Con `with_backdrop` lleva una
## franja oscura semitransparente detrás, para leerse sobre el mundo 3D. Solo se rehace al cambiar lo que dice
## (`set_entries` compara con lo anterior), así que se puede llamar cada fotograma.

const SEPARATION: int = 18

var _row: HBoxContainer
var _font_size: int
var _signature: String = ""


func _init(with_backdrop: bool = false, font_size: int = 14) -> void:
	_font_size = font_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if with_backdrop:
		var style: StyleBoxFlat = UiStyle.chamfered(Color(0.04, 0.04, 0.04, 0.72), UiStyle.SLOT_EDGE, 1, 6, 0.0)
		style.content_margin_left = 14.0
		style.content_margin_right = 14.0
		style.content_margin_top = 5.0
		style.content_margin_bottom = 5.0
		add_theme_stylebox_override("panel", style)
	else:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", SEPARATION)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)


## Pone las entradas `[tecla, texto]`. No hace nada si son las mismas que ya se enseñan.
func set_entries(entries: Array[PackedStringArray]) -> void:
	var signature: String = ""
	for entry: PackedStringArray in entries:
		signature += "\u0001".join(entry) + "\u0002"
	if signature == _signature:
		return
	_signature = signature
	for child: Node in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for entry: PackedStringArray in entries:
		_row.add_child(_make_entry(entry[0], entry[1]))


func _make_entry(key: String, text: String) -> Control:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 6)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if key != "":
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip_style: StyleBoxFlat = UiStyle.chamfered(UiTabButton.BG_ACTIVE, UiStyle.AMBER, 1, 4, 0.0)
		chip_style.content_margin_left = 7.0
		chip_style.content_margin_right = 7.0
		chip_style.content_margin_top = 2.0
		chip_style.content_margin_bottom = 2.0
		chip.add_theme_stylebox_override("panel", chip_style)
		chip.add_child(_label(key, _font_size - 1, UiStyle.AMBER))
		item.add_child(chip)
	item.add_child(_label(text, _font_size, UiStyle.TEXT))
	return item


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # el texto ya va traducido
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
