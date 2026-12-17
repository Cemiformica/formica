class_name BlowerController
extends Node
## Sopladora (sesión 57, César): herramienta de la barra, como la mordedora y la barrena, para avivar las brasas de los
## hornos manuales (`BuildingData.manual_heat`, el horno de pozo). Hijo del jugador (lo crea `Player`).
## - Está activa mientras Mira la lleva en la mano (`ITEM_ID`) y no está construyendo ni desmontando.
## - Con el clic izquierdo mantenido, apuntando a un horno manual a `BLOW_RANGE` o menos, sopla: sube su calor
##   (`PlacedBuilding.blow`). Más lejos no llega el aire. El brazo y el motor los mueve `FirstPersonArm`, como con las
##   demás herramientas.
## - Con algún horno manual a `KEEP_RANGE` o menos, abajo enseña el panel del horno que se mira (`BlowerHud`) y la
##   tecla de soplar, a la izquierda de la pantalla. Lejos de los hornos no enseña nada.

## Id del ítem de la sopladora.
const ITEM_ID: StringName = &"blower"
## Distancia (m) a la que sopla: de los ojos al punto de las brasas que se mira.
const BLOW_RANGE: float = 2.0
## Distancia (m) en el suelo, del jugador al centro del horno, a la que se enseña el panel.
const KEEP_RANGE: float = 4.5
## Separación (px) del borde izquierdo de la pantalla.
const LEFT_MARGIN: int = 28

var player: Player
## ¿Lleva la sopladora en la mano (y no está en un modo de construir o desmontar)?
var active: bool = false
## Horno al que se sopla ahora (null si no se sopla).
var blowing: PlacedBuilding = null

var _layer: CanvasLayer
var _bar: UiKeyBar
var _hud: BlowerHud   # el horno que se mira: calor, ítems y progreso (sin abrir su ventana)


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	_layer.visible = false
	add_child(_layer)
	# A la izquierda, a media altura (César: en medio de la pantalla molestaba): el panel y debajo la tecla.
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", LEFT_MARGIN)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	_hud = BlowerHud.new()
	_hud.visible = false
	box.add_child(_hud)
	_bar = UiKeyBar.new(true, 14)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_bar)


func _physics_process(delta: float) -> void:
	active = player.held_tool_id() == ITEM_ID and not player.in_tool_mode()
	blowing = null
	var island: IslandState = WorldState.get_island(player.build_controller.island_id)
	if not active or island == null or not _furnace_nearby(island):
		_layer.visible = false
		return
	_layer.visible = true
	var aimed: PlacedBuilding = _aimed_furnace()
	var in_reach: bool = aimed != null and player.work_distance() <= BLOW_RANGE
	if in_reach and Input.is_action_pressed("use_tool") and Aim.pointer_ready() and not WindowManager.is_open():
		aimed.blow(delta)
		blowing = aimed
	_update_bar(aimed, in_reach)


## ¿Hay algún horno manual a `KEEP_RANGE` o menos?
func _furnace_nearby(island: IslandState) -> bool:
	var feet := Vector2(player.global_position.x, player.global_position.z)
	for placed: PlacedBuilding in island.buildings.values():
		if not placed.data.manual_heat:
			continue
		var center: Vector3 = GridMath.footprint_center(placed.origin, placed.data.size, placed.rotation, placed.ground_y)
		if feet.distance_to(Vector2(center.x, center.z)) <= KEEP_RANGE:
			return true
	return false


## Horno manual que se mira, o null.
func _aimed_furnace() -> PlacedBuilding:
	var view := player.focused_interactable as BuildingView
	if view == null or view.placed == null or not view.placed.data.manual_heat:
		return null
	return view.placed


func _update_bar(aimed: PlacedBuilding, in_reach: bool) -> void:
	var entries: Array[PackedStringArray] = [
		PackedStringArray([InputLabels.action_text(&"use_tool"), tr("BLOWER_HINT_BLOW")]),
	]
	# Sesión 57 (César: el texto blanco costaba de leer): el horno que se mira, en su panel (`BlowerHud`).
	_hud.visible = aimed != null and aimed.recipe != null
	if _hud.visible:
		_hud.show_for(aimed, in_reach)
	else:
		entries.append(PackedStringArray(["", tr("BLOWER_AIM")]))
	_bar.set_entries(entries)
