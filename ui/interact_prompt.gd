class_name InteractPrompt
extends CanvasLayer
## Indicación junto a la mira (sesión 32, César: la E se veía poco en el letrero de arriba). Debajo de la mira, una
## fila por cada cosa que se puede hacer con lo que miras: la tecla en una placa ámbar y la acción al lado
## («E Cosechar», «Clic Talar 2/4»). Si falta la herramienta, no se enseña nada al mirarlo; solo al hacer clic sale
## «Necesitas: barrena» en rojo: se queda NEEDS_TIME aunque se deje de mirar y luego se desvanece en NEEDS_FADE (César).
## Las filas aparecen con un fundido y un pequeño salto al mirar algo nuevo. Se oculta en el modo construcción y con una ventana abierta, como el letrero.
## «Mochila llena» (sesión 40, César): igual, en rojo bajo la mira, cuando lo que se recoge no cabe (`warn_full()`).
## Uso: `add_child(InteractPrompt.new())` y `set_player(player)`.
## Dónde tocar: GAP (distancia a la mira), los tamaños de letra y FADE_SPEED / POP.

const GAP: float = 30.0                 # px por debajo del centro de la pantalla
const KEY_FONT: int = 16
const ACTION_FONT: int = 18
const KEY_MIN: Vector2 = Vector2(30, 28)
const FADE_SPEED: float = 10.0
const POP: float = 0.12                 # cuánto crece al aparecer algo nuevo
const COLOR_KEY_TEXT: Color = Color8(40, 28, 16)
const NEEDS_TIME: float = 1.5           # segundos que dura «Necesitas…» tras el clic
const NEEDS_FADE: float = 0.4           # y lo que tarda en desvanecerse después

var _player: Player = null
var _box: VBoxContainer
var _target: Interactable = null
var _shown: float = 0.0
var _pop: float = 0.0
## Lo que se enseña ahora, para rehacer las filas solo si cambia.
var _rows_key: String = ""
## «Necesitas…» tras un clic sin la herramienta: su letrero (aparte de las filas) y hasta cuándo se ve entero (ms).
var _needs_label: Label
var _needs_until: int = 0

static var _instance: InteractPrompt = null


## Avisa bajo la mira de que la mochila está llena (lo llaman talar, picar y recoger cuando algo no cabe).
static func warn_full() -> void:
	if _instance != null and is_instance_valid(_instance):
		_instance._warn(_instance.tr("NOTICE_INVENTORY_FULL"))


func _warn(text: String) -> void:
	_needs_label.text = text
	_needs_until = Time.get_ticks_msec() + int(NEEDS_TIME * 1000.0)


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func set_player(player: Player) -> void:
	_player = player


func _ready() -> void:
	_instance = self
	layer = 4
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	add_child(_box)
	_needs_label = _label("", ACTION_FONT, UiStyle.RED, true)
	_needs_label.modulate.a = 0.0
	add_child(_needs_label)


func _process(delta: float) -> void:
	var target: Interactable = null
	if _player != null and not WindowManager.is_open() and not _player.build_controller.active \
			and is_instance_valid(_player.focused_interactable):
		target = _player.focused_interactable
	if target != null and Input.is_action_just_pressed(&"use_tool") and _lacks_tool(target):
		var needed: ItemData = Content.find_item(target.get_required_tool())
		_needs_label.text = tr("HINT_NEEDS_TOOL") % (tr(needed.name_key) if needed != null else String(target.get_required_tool()))
		_needs_until = Time.get_ticks_msec() + int(NEEDS_TIME * 1000.0)
	var rows: Array = _rows_for(target) if target != null else []
	if target != _target and not rows.is_empty():
		_pop = 1.0
	_target = target
	var key: String = str(rows)
	if key != _rows_key:
		_rows_key = key
		_rebuild(rows)
	_shown = move_toward(_shown, 1.0 if not rows.is_empty() else 0.0, FADE_SPEED * delta)
	_pop = move_toward(_pop, 0.0, FADE_SPEED * delta)
	_box.modulate.a = _shown
	var grow: float = 1.0 + POP * _pop
	_box.scale = Vector2(grow, grow)
	# Centrada bajo la mira, sea cual sea su ancho.
	_box.size = _box.get_combined_minimum_size()
	_box.pivot_offset = Vector2(_box.size.x * 0.5, 0.0)
	var below: Vector2 = get_viewport().get_visible_rect().size * 0.5 + Vector2(0.0, GAP)
	_box.position = below + Vector2(-_box.size.x * 0.5, 0.0)
	# «Necesitas…»: entero hasta `_needs_until` y luego se desvanece; debajo de las filas, o en su sitio si no hay.
	var left: float = float(_needs_until - Time.get_ticks_msec()) / 1000.0
	_needs_label.modulate.a = clampf(1.0 + left / NEEDS_FADE, 0.0, 1.0)
	_needs_label.size = _needs_label.get_combined_minimum_size()
	var under: float = (_box.size.y + 4.0) * _shown
	_needs_label.position = below + Vector2(-_needs_label.size.x * 0.5, under)


## Filas [tecla, texto, color] de lo que miras: la E, el clic (o la herramienta que falta) y la nota.
func _rows_for(target: Interactable) -> Array:
	var rows: Array = []
	var interact_key: String = target.get_interact_hint_key()
	if interact_key != "":
		rows.append([InputLabels.action_text(&"interact"), tr(interact_key), UiStyle.TEXT])
	var use_key: String = target.get_use_hint_key()
	if use_key != "":
		if not _lacks_tool(target):   # sin la herramienta, nada (el aviso sale al hacer clic, aparte)
			var text: String = tr(use_key)
			var progress: String = target.get_progress_text()
			if progress != "":
				text += "  " + progress
			rows.append([InputLabels.action_text(&"use_tool"), text, UiStyle.TEXT])
	var note: String = target.get_note_text()
	if note != "":
		rows.append(["", note, UiStyle.SUBTLE])
	return rows


## ¿Pide una herramienta que no se lleva en la mano?
func _lacks_tool(target: Interactable) -> bool:
	return target.get_required_tool() != &"" and _player != null and not _player.can_use_on(target)


func _rebuild(rows: Array) -> void:
	for child: Node in _box.get_children():
		child.queue_free()
	for row: Array in rows:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if row[0] != "":
			var plate := PanelContainer.new()
			plate.add_theme_stylebox_override("panel", UiStyle.chamfered(UiStyle.AMBER, UiStyle.BORDER_DARK, 1, 5, 6.0))
			plate.custom_minimum_size = KEY_MIN
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var key_label := _label(row[0], KEY_FONT, COLOR_KEY_TEXT, false)
			key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plate.add_child(key_label)
			line.add_child(plate)
		line.add_child(_label(row[1], ACTION_FONT, row[2], true))
		_box.add_child(line)


func _label(text: String, font_size: int, color: Color, outlined: bool) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED   # el texto ya va traducido
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outlined:
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
