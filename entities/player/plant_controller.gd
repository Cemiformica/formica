class_name PlantController
extends Node3D
## Plantar con la mano (C1.9, César). Con una semilla elegida en la barra (bellota, piña, semilla de esparto o esqueje de junco), clic
## izquierdo sobre una casilla libre de suelo planta un brote de su especie (o un rebrote de esparto, sesión 32) y gasta
## una semilla. Mientras se lleva la
## semilla, su fantasma (el brote, verde si se puede y rojo si no) marca dónde caería. Solo en el césped (sesión 32,
## César): no sobre tierra pisada, arena, roca, agua, vetas, construcciones, rocas ni otros árboles
## (`IslandState.can_plant_seed`).
## Hijo del jugador: lo crea `Player`, que le pasa el clic izquierdo si se lleva una semilla (`try_plant`).
## Abono (sesión 48, César): con el abono en la mano, el clic lo echa en la parcela apuntada (`try_fertilize`), que queda
## abonada; el fantasma es el saquito, verde si se puede y rojo si no (no es parcela o ya está llena).

## Alcance de la mano para plantar (m).
const REACH: float = 4.0
const COLOR_OK: Color = Color(0.2, 0.9, 0.3, 0.45)
const COLOR_BAD: Color = Color(0.95, 0.2, 0.2, 0.45)
const FERTILIZER_ID: StringName = &"fertilizer"
## Polvo al echar el abono: pardo oscuro, como la tierra del saquito.
const FERTILIZER_DUST: Color = Color(0.3, 0.21, 0.14)

var player: Player

var _ghost: MeshInstance3D
var _ghost_species: StringName = &""
var _ok_material: StandardMaterial3D
var _bad_material: StandardMaterial3D
var _target_cell: Vector2i
var _can_plant: bool = false
var _can_fertilize: bool = false


func _ready() -> void:
	top_level = true # el fantasma se coloca en coordenadas del mundo
	_ghost = MeshInstance3D.new()
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost)
	_ok_material = _make_material(COLOR_OK)
	_bad_material = _make_material(COLOR_BAD)


## Semilla que se lleva en la mano (casilla elegida de la barra), o null.
func held_seed() -> ItemData:
	if player == null:
		return null
	var stack: ItemStack = WorldState.player_inventory.slots[player.held_slot]
	if stack == null or stack.item.plants_tree == &"":
		return null
	return stack.item


## Abono que se lleva en la mano (sesión 48), o null.
func held_fertilizer() -> ItemData:
	if player == null:
		return null
	var stack: ItemStack = WorldState.player_inventory.slots[player.held_slot]
	if stack == null or stack.item.id != FERTILIZER_ID:
		return null
	return stack.item


func _process(_delta: float) -> void:
	_can_plant = false
	_can_fertilize = false
	var seed_item: ItemData = null
	var fertilizer: ItemData = null
	if not player.in_tool_mode() and not WindowManager.is_open():
		seed_item = held_seed()
		if seed_item == null:
			fertilizer = held_fertilizer()
	if seed_item == null and fertilizer == null:
		_ghost.visible = false
		return
	var exclude: Array[RID] = [player.get_rid()] # el rayo no toca al propio jugador
	var hit: Dictionary = Aim.from_screen_center(get_viewport(), REACH, exclude)
	if hit.is_empty():
		_ghost.visible = false
		return
	var position_hit: Vector3 = hit["position"]
	_target_cell = GridMath.world_to_cell(position_hit)
	var island: IslandState = WorldState.get_island(player.build_controller.island_id)
	if fertilizer != null:
		# Vale apuntar a la parcela o a lo que crece encima: cuenta la casilla.
		_can_fertilize = island.can_fertilize(_target_cell)
		_show_fertilizer_ghost(fertilizer, GridMath.cell_center(_target_cell, island.plant_ground(_target_cell)))
		return
	var on_ground: bool = (hit["normal"] as Vector3).y > 0.7 # apuntando al suelo, no a una pared
	_can_plant = on_ground and island.can_plant_species(_target_cell, seed_item.plants_tree)
	_show_ghost(seed_item.plants_tree, GridMath.cell_center(_target_cell, position_hit.y if on_ground else 0.0))


## Clic izquierdo: planta un brote de la semilla en la casilla apuntada. Devuelve true si ha plantado.
func try_plant() -> bool:
	var seed_item: ItemData = held_seed()
	if seed_item == null or not _can_plant:
		return false
	var island: IslandState = WorldState.get_island(player.build_controller.island_id)
	var planted: bool = false
	if seed_item.plants_tree == NatureState.ESPARTO:
		planted = island.add_esparto(_target_cell, NatureState.Stage.STUMP)   # sale el rebrote, que madura solo
	elif seed_item.plants_tree == NatureState.RUSH:
		planted = island.add_rush(_target_cell, NatureState.Stage.STUMP)
	else:
		planted = island.add_tree(_target_cell, NatureState.Stage.SPROUT, seed_item.plants_tree)
	if not planted:
		return false
	WorldState.player_inventory.remove_item(seed_item, 1)
	DustPuff.spawn(get_parent(), _ghost.global_position + Vector3(0.0, 0.05, 0.0))
	return true


## Clic izquierdo con el abono: lo echa en la parcela apuntada y gasta uno. Devuelve true si ha abonado.
func try_fertilize() -> bool:
	var fertilizer: ItemData = held_fertilizer()
	if fertilizer == null or not _can_fertilize:
		return false
	var island: IslandState = WorldState.get_island(player.build_controller.island_id)
	if not island.fertilize(_target_cell):
		return false
	WorldState.player_inventory.remove_item(fertilizer, 1)
	DustPuff.spawn(get_parent(), GridMath.cell_center(_target_cell, island.plant_ground(_target_cell) + 0.05), FERTILIZER_DUST)
	return true


## Fantasma del abono: el saquito, apoyado en la tierra de la casilla.
func _show_fertilizer_ghost(fertilizer: ItemData, at: Vector3) -> void:
	if _ghost_species != FERTILIZER_ID:
		_ghost_species = FERTILIZER_ID
		_ghost.mesh = ItemModels.mesh_for(fertilizer)
	_ghost.material_override = _ok_material if _can_fertilize else _bad_material
	_ghost.global_position = at + Vector3(0.0, ItemModels.lift_for(fertilizer), 0.0)
	_ghost.scale = Vector3.ONE * 1.6
	_ghost.visible = _ghost.mesh != null


func _show_ghost(species: StringName, at: Vector3) -> void:
	if species != _ghost_species:
		_ghost_species = species
		if species == NatureState.ESPARTO:
			_ghost.mesh = TreeView.esparto_mesh("esparto_cut")
		elif species == NatureState.RUSH:
			_ghost.mesh = TreeView.esparto_mesh(TreeView.RUSH_SPROUT_PIECE)   # el rebrote de juncos (sesión 43)
		else:
			_ghost.mesh = TreeView.get_model_mesh(species, "sprout")
	_ghost.material_override = _ok_material if _can_plant else _bad_material
	_ghost.global_position = at
	_ghost.scale = Vector3.ONE
	_ghost.visible = _ghost.mesh != null


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
