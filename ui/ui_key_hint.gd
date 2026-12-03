class_name UiKeyHint
extends Control
## Recordatorio de una tecla junto a la barra (sesión 40, César): un hexágono con las puntas a los lados, del naranja
## arcilla del emblema de la colonia, con un icono oscuro dibujado con vectores (como la hormiga del emblema)
## y la tecla en una chapita en la esquina de arriba del lado de fuera («Tab», «B»). La tecla sale de la configuración de
## controles (`InputLabels`), así que si se cambian las teclas, el recordatorio cambia solo.
## Mientras su modo está activo (`active`), el hexágono pasa a ámbar.
## El hexágono es algo más grande que las casillas, pero el control mide como ellas (`HINT_SIZE`) y se dibuja
## por fuera de sus bordes: así la barra no crece ni se mueve.
## Dónde tocar: `PLATE_RADIUS` para el tamaño, las constantes de color, y `_draw_backpack` y `_draw_blueprint`
## para los dibujos.

enum Icon { BACKPACK, BLUEPRINT }

const HINT_SIZE: Vector2 = Vector2(72, 60)   # alto de las casillas de la barra; ancho del hexágono
const PLATE_RADIUS: float = 36.0             # 72 px de punta a punta y 62 de alto: algo más que las casillas (60)
const KEY_FONT_SIZE: int = 12
const PLATE: Color = UiStyle.BORDER          # naranja arcilla del emblema
const PLATE_ACTIVE: Color = UiStyle.AMBER
const RIM: Color = UiStyle.BORDER_DARK
const INK: Color = Color8(28, 22, 18)        # marrón de la hormiga del emblema
const INK_LIGHT: Color = Color8(72, 46, 30)
const SHEET_BLUE: Color = Color8(58, 104, 160)   # hoja del plano (la tablilla del modo construcción, D-226)
const SHEET_LINE: Color = Color8(150, 196, 236)

var icon: Icon = Icon.BACKPACK
var action: StringName = &""
## Lado de la chapita con la tecla: -1 arriba a la izquierda, 1 arriba a la derecha (hacia fuera de la barra).
var key_side: float = -1.0
## El modo de esta tecla está en marcha: el hexágono pasa a ámbar.
var active: bool = false:
	set(value):
		if value != active:
			active = value
			queue_redraw()


func _init(p_icon: Icon = Icon.BACKPACK, p_action: StringName = &"", p_key_side: float = -1.0) -> void:
	icon = p_icon
	action = p_action
	key_side = p_key_side
	custom_minimum_size = HINT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var fill: Color = PLATE_ACTIVE if active else PLATE
	# Sombra, hexágono con borde oscuro y un filo de luz por dentro (acabado de juguete).
	draw_colored_polygon(UiStyle.hexagon(center + Vector2(2, 3), PLATE_RADIUS), Color(0, 0, 0, 0.35))
	var plate: PackedVector2Array = UiStyle.hexagon(center, PLATE_RADIUS)
	draw_colored_polygon(plate, fill)
	plate.append(plate[0])
	draw_polyline(plate, RIM, 2.5, true)
	var inner: PackedVector2Array = UiStyle.hexagon(center, PLATE_RADIUS - 4.0)
	inner.append(inner[0])
	draw_polyline(inner, Color(1, 1, 1, 0.22), 1.5, true)
	var s: float = PLATE_RADIUS / 24.0
	match icon:
		Icon.BACKPACK:
			_draw_backpack(center + Vector2(0, 1) * s, s, fill)
		Icon.BLUEPRINT:
			_draw_blueprint(center + Vector2(0, 1) * s, s, fill)
	_draw_key(center)


## Mochila: asa, cuerpo, solapa con hebilla y bolsillo hexagonal (los módulos de Mira son hexágonos).
func _draw_backpack(c: Vector2, s: float, fill: Color) -> void:
	draw_arc(c + Vector2(0, -8.5) * s, 4.0 * s, PI, TAU, 12, INK, 2.2 * s, true)
	draw_colored_polygon(_points(c, s, [Vector2(-8, -7), Vector2(8, -7), Vector2(10, -4), Vector2(10, 10),
			Vector2(8, 12), Vector2(-8, 12), Vector2(-10, 10), Vector2(-10, -4)]), INK)
	draw_colored_polygon(_points(c, s, [Vector2(-8, -7), Vector2(8, -7), Vector2(10, -4), Vector2(10, 1),
			Vector2(-10, 1), Vector2(-10, -4)]), INK_LIGHT)
	draw_rect(Rect2(c + Vector2(-1.5, -1) * s, Vector2(3, 4) * s), fill)
	draw_colored_polygon(UiStyle.hexagon(c + Vector2(0, 7) * s, 3.4 * s), fill.darkened(0.25))


## Plano: tablilla con la hoja azul y su cuadrícula, como el que Mira lleva en la mano al construir.
func _draw_blueprint(c: Vector2, s: float, fill: Color) -> void:
	draw_rect(Rect2(c + Vector2(-9, -11) * s, Vector2(18, 22) * s), INK)
	var sheet := Rect2(c + Vector2(-7, -8) * s, Vector2(14, 17) * s)
	draw_rect(sheet, SHEET_BLUE)
	for k: int in range(1, 4):
		var x: float = sheet.position.x + sheet.size.x * k / 4.0
		draw_line(Vector2(x, sheet.position.y), Vector2(x, sheet.end.y), Color(SHEET_LINE, 0.35), 1.0)
		var y: float = sheet.position.y + sheet.size.y * k / 4.0
		draw_line(Vector2(sheet.position.x, y), Vector2(sheet.end.x, y), Color(SHEET_LINE, 0.35), 1.0)
	# Una casita trazada en la hoja.
	var house: PackedVector2Array = _points(c, s, [Vector2(-4, 6), Vector2(-4, 0), Vector2(0, -4),
			Vector2(4, 0), Vector2(4, 6), Vector2(-4, 6)])
	draw_polyline(house, SHEET_LINE, maxf(1.0, 1.4 * s), true)
	# Pinza de la tablilla.
	draw_rect(Rect2(c + Vector2(-3.5, -12.5) * s, Vector2(7, 3) * s), fill.darkened(0.25))


## La tecla, en una chapita oscura sobre la esquina de arriba del lado de fuera.
func _draw_key(center: Vector2) -> void:
	var font: Font = get_theme_default_font()
	var text: String = InputLabels.action_text(action)
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY_FONT_SIZE).x
	var cap_size := Vector2(maxf(text_width + 12.0, 22.0), 18.0)
	# Sobre la esquina de arriba del lado de fuera (las esquinas de arriba están en ±R/2, -0,87 R).
	var cap_center: Vector2 = center + Vector2(key_side * PLATE_RADIUS * 0.6, -PLATE_RADIUS * 0.82)
	var cap := Rect2(cap_center - cap_size * 0.5, cap_size)
	var edge: Color = PLATE_ACTIVE if active else PLATE
	var style: StyleBoxFlat = UiStyle.chamfered(Color(UiStyle.SLOT_BG, 0.95), edge, 1, 5)
	draw_style_box(style, cap)
	var baseline: float = cap.position.y + (cap.size.y + font.get_ascent(KEY_FONT_SIZE) - font.get_descent(KEY_FONT_SIZE)) * 0.5
	draw_string(font, Vector2(cap.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x,
			KEY_FONT_SIZE, UiStyle.AMBER)


func _points(c: Vector2, s: float, list: Array[Vector2]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p: Vector2 in list:
		points.append(c + p * s)
	return points
