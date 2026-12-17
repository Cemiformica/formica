class_name IslandState
extends RefCounted
## Estado de una isla en DATOS: su cuadrícula de ocupación y las construcciones colocadas.
## Existe aunque la isla no esté cargada en pantalla, así que `Simulation` puede hacerla producir.
## Para colocar o quitar se usa SIEMPRE esta clase (no la cuadrícula a mano): mantiene las dos cosas a la par.

## Se emite al colocar una construcción (la vista crea su pieza visible).
signal building_placed(building: PlacedBuilding)
## Se emite al quitar una construcción (la vista borra su pieza visible).
signal building_removed(building: PlacedBuilding)
## Se emite al tender o quitar cables (la vista los vuelve a dibujar).
signal cables_changed
## Se emite cuando cambia lo natural de una casilla: aparece, cambia de fase o desaparece (B2.7).
signal nature_changed(cell: Vector2i)
## Una parcela ha ganado o gastado abono (sesión 48): su vista enseña más o menos grumos.
signal fertilizer_changed(building_id: int)
## Se emite al añadir una veta (la vista crea su pieza visible). Las vetas nunca se quitan.
signal vein_added(origin: Vector2i)
## Cambió el agua de la isla (B3.7, D-094).
signal water_changed
## Estructuras por reparar (C4, D-115): se añadió una, se entregó algo a una pieza o se completó entera.
signal repair_site_added(origin: Vector2i)
signal repair_changed(origin: Vector2i, piece_index: int)
signal repair_completed(origin: Vector2i)
## Se abrió o se cerró una pieza de una estructura (la trampilla del refugio, C5.5).
signal repair_toggled(origin: Vector2i, piece_index: int)
## Se encendió o apagó una luz de una estructura (el candil, el fogón; C5.5, D-191).
signal repair_light_switched(origin: Vector2i, light_index: int)

## Qué casilla ocupa cada construcción. Se reconstruye al cargar a partir de las construcciones.
var grid: OccupancyGrid = OccupancyGrid.new()
## Id → construcción colocada.
var buildings: Dictionary[int, PlacedBuilding] = {}
## Conexiones entre puertos frente a frente (D-066). Cada una es un diccionario
## {"from": PlacedBuilding, "out": PortData, "to": PlacedBuilding, "in": PortData}.
## Se recalculan solo cuando algo cambia (colocar, quitar, cargar), no en cada paso.
var _links: Array[Dictionary] = []
## Construcciones a las que entra alguna conexión, en orden (las recorre `Simulation`, C2b).
## Cada construcción guarda además sus conexiones en `links_out` y `links_in`.
var _link_targets: Array[PlacedBuilding] = []
var _links_dirty: bool = true
var _dropping: bool = false
## Madera que dan los árboles (B2.7, D-057); la semilla depende de la especie (NatureState.SEED_ITEMS).
const TREE_WOOD: int = 4
## Probabilidad de resina al talar un pino a mano; se puede cambiar en las pruebas (sesión 43).
var resin_chance: float = NatureState.PINE_RESIN_CHANCE
const STUMP_WOOD: int = 1
## Rocas (B2.8, D-057): piedra que dan, cada cuánto aparece una y cuántas puede haber a la vez.
## Se recogen de una sola E y dan 1 de piedra (César, D-090); por eso aparecen más a menudo y caben
## más a la vez que antes (antes: 2 de piedra, cada 45 s, como mucho 12).
const ROCK_STONE: int = 1
const ROCK_SPAWN_TIME: float = 20.0
const MAX_ROCKS: int = 16
## Palos caídos (C3, César): se recogen con la E, como las rocas, y dan madera; así se puede empezar sin
## herramientas. Aparecen solos con su propio ritmo.
const STICKS_WOOD: int = 1   # como las rocas, 1 de piedra (César)
const STICKS_SPAWN_TIME: float = 30.0
const MAX_STICKS: int = 10
## Mata de esparto (sesión 32, D-184): fibra que da al cosecharla (a mano también 1 semilla) y al arrancarla.
const ESPARTO_FIBER: int = 2
const ESPARTO_UPROOT_FIBER: int = 1
## Mata de juncos (sesión 40, D-328): haces que da al cosecharla, esquejes (a mano) y lo que se aleja del agua dulce el
## esqueje plantado (provisional hasta que haya riego: en una parcela de cultivo libre se puede en cualquier sitio).
const RUSH_BUNDLES: int = 2
const RUSH_UPROOT_BUNDLES: int = 1
const RUSH_PLANT_WATER_REACH: int = 2

## Casillas de la isla donde pueden aparecer rocas. Vacío = no aparecen. Es parte de cómo es la isla
## (lo pone su escena), no de la partida, así que no se guarda.
var bounds: Rect2i = Rect2i()
## Plano de la isla (C5.3, D-155): suelo, alturas, agua y dónde se construye. Null en las islas sin plano
## (el sandbox, las pruebas): ahí se construye en cualquier casilla libre, como siempre. Como `bounds`, es
## parte de cómo es la isla y no se guarda (`WorldState` lo conserva al cargar).
var layout: IslandLayout = null
## Generador aleatorio de las rocas. Las pruebas le ponen una semilla fija para repetir el resultado.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Segundos desde la última roca que apareció (se guarda).
var _rock_timer: float = 0.0
## Segundos desde los últimos palos que aparecieron (se guarda). `spawn_sticks` = false los apaga (pruebas).
var _sticks_timer: float = 0.0
var spawn_sticks: bool = true

## Capa natural (B2.7): casilla → árbol o tocón. Bloquea construir. Se guarda con la isla.
var nature: Dictionary[Vector2i, NatureState] = {}
## Vetas (B3.7, D-090): esquina (x e y mínimas) → tipo. Ocupan 3×3 y nunca se agotan ni se quitan.
## Se guardan con la isla, porque al cargar se crea una isla nueva a partir de los datos.
var veins: Dictionary[Vector2i, VeinData] = {}
## Agua (canales y ríos, D-094): casilla → dirección en la que corre (un paso de la cuadrícula). Es
## terreno: bloquea construir (salvo lo que la necesita, como la rueda hidráulica), plantar y las rocas.
## Se puede vadear andando. Se guarda con la isla, como las vetas.
var water: Dictionary[Vector2i, Vector2i] = {}
## Casilla → esquina de la veta que la cubre (para preguntar rápido «¿hay veta aquí?»).
var _vein_cells: Dictionary[Vector2i, Vector2i] = {}
## Estructuras por reparar (C4, D-115): esquina → estructura. Ocupan sus casillas como el terreno (no se
## desmontan ni se mueven) y se guardan con la isla, con lo entregado a cada pieza.
var repair_sites: Dictionary[Vector2i, RepairSite] = {}
## Casilla → esquina de la estructura que la ocupa.
var _repair_cells: Dictionary[Vector2i, Vector2i] = {}

## Longitud máxima de un cable (m), entre los centros de las dos construcciones.
const MAX_CABLE_LENGTH: float = 12.0

## Cables de energía: pares de ids de construcción, siempre con x < y (D-068).
var cables: Array[Vector2i] = []
## Cables tensos (rectos); los demás cuelgan un poco. Solo cambia cómo se dibujan. Claves como en `cables`.
var taut_cables: Dictionary[Vector2i, bool] = {}
## Redes eléctricas: grupos unidos por cables. Se recalculan solo cuando algo cambia.
var _networks: Array[PowerNetwork] = []
var _network_by_id: Dictionary[int, PowerNetwork] = {}
var _networks_dirty: bool = true
## Redes de fluidos (sesión 51): grupos de tuberías y construcciones con puertos de fluidos que se tocan. Se recalculan
## solo cuando se coloca, quita o carga algo. Al recalcularlas se rehace la red eléctrica si cambia el consumo de
## algún pozo (gasta según las salidas conectadas).
var _fluid_networks: Array[FluidNetwork] = []
var _fluid_network_by_id: Dictionary[int, FluidNetwork] = {}
var _fluids_dirty: bool = true

## Siguiente id libre. Nunca se reutilizan ids, ni tras quitar ni tras cargar.
var _next_id: int = 1


## ¿Cabe una construcción de este tipo aquí? (casillas libres de construcciones, naturaleza y vetas)
## Extractores (D-090): la cabeza debe ir sobre una casilla del BORDE de una veta; el resto, fuera.
func can_place(data: BuildingData, origin: Vector2i, rotation: int = 0) -> bool:
	return placement_problem(data, origin, rotation) == ""


## Por qué no cabe aquí (clave de traducción), o "" si cabe. Lo usa el modo construcción para avisar.
func placement_problem(data: BuildingData, origin: Vector2i, rotation: int = 0) -> String:
	if data == null or not grid.can_place(origin, data.size, rotation):
		return "BUILD_NO_ROOM"
	var head := Vector2i(2147483647, 2147483647) # ninguna casilla
	if data.extract_time > 0.0:
		head = PlacedBuilding.head_cell_for(data, origin, rotation)
		if not is_vein_edge(head):
			return "BUILD_NEEDS_VEIN"
	# Rueda hidráulica (D-094): sus casillas de agua tienen que ser agua que corre a lo largo de su eje.
	var wet: Dictionary[Vector2i, bool] = {}
	if not data.water_cells.is_empty():
		var axis: Vector2i = GridMath.rotate_offset(Vector2i(0, 1), rotation)
		for local: Vector2i in data.water_cells:
			var cell: Vector2i = OccupancyGrid.local_to_cell(origin, data.size, rotation, local)
			var flow: Vector2i = water.get(cell, Vector2i.ZERO)
			if flow == Vector2i.ZERO or (flow != axis and flow != -axis):
				return "BUILD_NEEDS_WATER"
			wet[cell] = true
	# Con plano (C5.3, D-154): solo en las explanadas y, desde la sesión 31, también en el suelo natural casi plano
	# (`IslandLayout.can_build`), y entera en una sola altura (las casillas de agua de la rueda no cuentan: van sobre
	# el río).
	if layout != null:
		var first_level: int = IslandLayout.NO_LEVEL
		for cell: Vector2i in OccupancyGrid.footprint_cells(origin, data.size, rotation):
			if wet.has(cell):
				continue
			if not layout.can_build(cell):
				return "BUILD_NOT_BUILDABLE"
			if first_level == IslandLayout.NO_LEVEL:
				first_level = layout.level(cell)
			elif layout.level(cell) != first_level:
				return "BUILD_TWO_LEVELS"
	for cell: Vector2i in OccupancyGrid.footprint_cells(origin, data.size, rotation):
		if nature.has(cell) or (_vein_cells.has(cell) and cell != head) or (water.has(cell) and not wet.has(cell)) \
				or _repair_cells.has(cell) or (layout != null and layout.has_debris(cell)):   # o una roca caída (C5.4c)
			return "BUILD_NO_ROOM"
	return ""


## ¿Está libre esta casilla para construir? Suelo construible del plano y nada encima: ni construcción, ni árbol o planta,
## ni veta, ni agua, ni estructura por reparar, ni roca caída. La usa la rejilla del modo construir (`BuildGridOverlay`).
func is_cell_free_to_build(cell: Vector2i) -> bool:
	if layout != null and (not layout.has_cell(cell) or not layout.can_build(cell) or layout.has_debris(cell)):
		return false
	return get_at(cell) == null and not nature.has(cell) and not _vein_cells.has(cell) and not water.has(cell) \
			and not _repair_cells.has(cell)


## Coloca una construcción. Devuelve la nueva `PlacedBuilding`, o null si no cabe.
## `turn`: solo cajas logísticas, lado de la salida (0 = recta, 1 = derecha, 2 = izquierda).
func place(data: BuildingData, origin: Vector2i, rotation: int = 0, flipped: bool = false, turn: int = 0) -> PlacedBuilding:
	if not can_place(data, origin, rotation) or not grid.place(_next_id, origin, data.size, rotation):
		return null
	var placed := PlacedBuilding.new(_next_id, data, origin, rotation, flipped, turn)
	placed.ground_y = ground_y_for(data, origin, rotation)
	if placed.is_extractor():
		placed.set_vein_item(vein_at(PlacedBuilding.head_cell_for(data, origin, rotation)).item)
	buildings[_next_id] = placed
	_next_id += 1
	_links_dirty = true
	_networks_dirty = true
	_fluids_dirty = true
	building_placed.emit(placed)
	return placed


## Solo para vistas previas (C2b: el fantasma de un tramo de cintas, en una isla de prueba que no se ve):
## pone una construcción SIN comprobar si cabe ni buscar su veta, y sin avisar a ninguna vista.
func add_for_preview(data: BuildingData, origin: Vector2i, rotation: int = 0, flipped: bool = false, turn: int = 0) -> PlacedBuilding:
	var placed := PlacedBuilding.new(_next_id, data, origin, rotation, flipped, turn)
	grid.place(_next_id, origin, data.size, rotation)
	buildings[_next_id] = placed
	_next_id += 1
	_links_dirty = true
	return placed


## Vuelve a poner una construcción que se había quitado para moverla (C2.5), la MISMA, con su id y todo lo
## que lleva dentro, en otro sitio y con otro giro. Devuelve false si ahí no cabe (y no la pone).
func drop(placed: PlacedBuilding, origin: Vector2i, rotation: int = 0, flipped: bool = false, turn: int = 0) -> bool:
	if placed == null or buildings.has(placed.id) or not can_place(placed.data, origin, rotation):
		return false
	if not grid.place(placed.id, origin, placed.data.size, rotation):
		return false
	placed.origin = origin
	placed.rotation = posmod(rotation, 4)
	placed.flipped = flipped and placed.data.can_flip()
	if placed.data.has_turns():
		placed.output_turn = posmod(turn, placed.data.turn_count())
	placed.moved()
	placed.ground_y = ground_y_for(placed.data, origin, rotation)
	if placed.is_extractor():
		placed.set_vein_item(vein_at(PlacedBuilding.head_cell_for(placed.data, origin, rotation)).item)
	buildings[placed.id] = placed
	_links_dirty = true
	_networks_dirty = true
	_fluids_dirty = true
	# La vista distingue soltar de construir (C2b): al soltar no hay efecto de construir.
	_dropping = true
	building_placed.emit(placed)
	_dropping = false
	return true


## ¿Se está avisando de una construcción que se SUELTA tras moverla (no de una nueva)? Solo es true
## mientras se emite `building_placed` desde `drop()`.
func is_dropping() -> bool:
	return _dropping


## Cables de una construcción (pares de ids), p. ej. para recuperarlos después de moverla.
func cables_of(id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cable: Vector2i in cables:
		if cable.x == id or cable.y == id:
			result.append(cable)
	return result


## Quita una construcción y libera sus casillas. Devuelve la que se quitó (para el reembolso), o null.
func remove(id: int) -> PlacedBuilding:
	if not buildings.has(id):
		return null
	var placed: PlacedBuilding = buildings[id]
	grid.remove(id)
	buildings.erase(id)
	var kept: Array[Vector2i] = []
	for cable: Vector2i in cables:
		if cable.x != id and cable.y != id:
			kept.append(cable)
		else:
			taut_cables.erase(cable)
	var had_cables: bool = kept.size() != cables.size()
	cables = kept
	_links_dirty = true
	_networks_dirty = true
	_fluids_dirty = true
	if had_cables:
		cables_changed.emit()
	building_removed.emit(placed)
	return placed


## Reembolso total de varias construcciones (C2.1): coste y contenido de todas. Ids que no existan, ignorados.
func refund_for(ids: Array[int]) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	for id: int in ids:
		var placed: PlacedBuilding = buildings.get(id, null)
		if placed == null:
			continue
		var refund: Dictionary[ItemData, int] = placed.get_refund()
		for item: ItemData in refund:
			result[item] = result.get(item, 0) + refund[item]
	return result


## Desmonta varias construcciones de una vez y mete el reembolso en `into` (D-089, D-033). Todo o nada:
## si el reembolso no cabe entero, no quita ninguna y devuelve false. Los cables se quitan con ellas.
func dismantle(ids: Array[int], into: Inventory) -> bool:
	for id: int in ids:
		if has_plant_on(id):
			return false   # una parcela con algo plantado (sesión 32): antes hay que quitarlo
	var refund: Dictionary[ItemData, int] = refund_for(ids)
	if not into.can_add_all(refund):
		return false
	for id: int in ids:
		remove(id)
	for item: ItemData in refund:
		into.add_item(item, refund[item])
	return true


## Construcción que ocupa esa casilla, o null.
func get_at(cell: Vector2i) -> PlacedBuilding:
	return buildings.get(grid.get_occupant(cell), null)


## Estado → datos para el guardado. La cuadrícula no se guarda: se recalcula al cargar.
func to_data() -> Dictionary:
	var list: Array = []
	for id: int in buildings:
		list.append(buildings[id].to_data())
	var cable_list: Array = []
	for cable: Vector2i in cables:
		# El tercer valor (1) solo aparece en los cables tensos; las partidas antiguas no lo tienen.
		cable_list.append([cable.x, cable.y, 1] if taut_cables.has(cable) else [cable.x, cable.y])
	var nature_list: Array = []
	for cell: Vector2i in nature:
		nature_list.append(nature[cell].to_data(cell))
	var vein_list: Array = []
	for vein_origin: Vector2i in veins:
		vein_list.append({"id": String(veins[vein_origin].id), "x": vein_origin.x, "y": vein_origin.y})
	var water_list: Array = []
	for cell: Vector2i in water:
		water_list.append([cell.x, cell.y, water[cell].x, water[cell].y])
	var repair_list: Array = []
	for site_origin: Vector2i in repair_sites:
		repair_list.append(repair_sites[site_origin].to_data())
	return {"next_id": _next_id, "buildings": list, "cables": cable_list, "nature": nature_list, "veins": vein_list,
			"water": water_list, "repair_sites": repair_list, "rock_timer": _rock_timer, "sticks_timer": _sticks_timer,
			"rush_placed": true}


## Datos del guardado → estado. Ignora con aviso lo dañado, lo desconocido y lo que se solape.
func load_data(data: Dictionary) -> void:
	_wild_esparto_pending = false   # la partida guardada ya trae sus matas
	grid = OccupancyGrid.new()
	buildings.clear()
	_links_dirty = true
	cables.clear()
	taut_cables.clear()
	nature.clear()
	veins.clear()
	_vein_cells.clear()
	repair_sites.clear()
	_repair_cells.clear()
	water.clear()
	# El agua y las vetas primero: son parte del terreno.
	var water_list: Variant = data.get("water", [])
	if water_list is Array:
		for entry: Variant in water_list:
			if entry is Array and entry.size() == 4:
				water[Vector2i(int(entry[0]), int(entry[1]))] = Vector2i(int(entry[2]), int(entry[3]))
			else:
				push_warning("IslandState: agua dañada ignorada: %s" % str(entry))
	water_changed.emit()
	# Las vetas primero: son parte del terreno, y las cabezas de los extractores van encima.
	var vein_list: Variant = data.get("veins", [])
	if vein_list is Array:
		for entry: Variant in vein_list:
			if not entry is Dictionary:
				push_warning("IslandState: veta dañada ignorada: %s" % str(entry))
				continue
			var vein_data: VeinData = Content.find_vein(StringName(str(entry.get("id", ""))))
			if vein_data == null or not add_vein(vein_data, Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))):
				push_warning("IslandState: veta desconocida o solapada ignorada: %s" % str(entry))
	# Las estructuras por reparar, también antes que las construcciones (C4).
	var repair_list: Variant = data.get("repair_sites", [])
	if repair_list is Array:
		for entry: Variant in repair_list:
			var site: RepairSite = RepairSite.from_data(entry) if entry is Dictionary else null
			if site == null or not _add_repair_site(site):
				push_warning("IslandState: estructura por reparar desconocida o solapada ignorada: %s" % str(entry))
	_rock_timer = clampf(float(data.get("rock_timer", 0.0)), 0.0, ROCK_SPAWN_TIME)
	_sticks_timer = clampf(float(data.get("sticks_timer", 0.0)), 0.0, STICKS_SPAWN_TIME)
	_networks_dirty = true
	_fluids_dirty = true
	var max_id: int = 0
	var list: Variant = data.get("buildings", [])
	if list is Array:
		for entry: Variant in list:
			if not entry is Dictionary:
				push_warning("IslandState: entrada dañada ignorada: %s" % str(entry))
				continue
			var placed: PlacedBuilding = PlacedBuilding.from_data(entry)
			if placed == null:
				continue
			if placed.id <= 0 or not grid.place(placed.id, placed.origin, placed.data.size, placed.rotation):
				push_warning("IslandState: construcción %d no válida o solapada, ignorada" % placed.id)
				continue
			placed.ground_y = ground_y_for(placed.data, placed.origin, placed.rotation)
			if placed.is_extractor():
				var vein: VeinData = vein_at(PlacedBuilding.head_cell_for(placed.data, placed.origin, placed.rotation))
				placed.set_vein_item(vein.item if vein != null else null) # sin veta debajo: no trabaja
			buildings[placed.id] = placed
			max_id = maxi(max_id, placed.id)
	_next_id = maxi(int(data.get("next_id", 1)), max_id + 1)
	var nature_list: Variant = data.get("nature", [])
	if nature_list is Array:
		for entry: Variant in nature_list:
			if not entry is Dictionary or not (entry.get("x") is float or entry.get("x") is int):
				push_warning("IslandState: naturaleza dañada ignorada: %s" % str(entry))
				continue
			var cell := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
			if int(entry.get("k", NatureState.Kind.TREE)) == NatureState.Kind.ROCK:
				if not add_rock(cell):
					push_warning("IslandState: roca en casilla ocupada ignorada: %s" % str(entry))
				continue
			if int(entry.get("k", NatureState.Kind.TREE)) == NatureState.Kind.STICKS:
				if not add_sticks(cell):
					push_warning("IslandState: palos en casilla ocupada ignorados: %s" % str(entry))
				continue
			if int(entry.get("k", NatureState.Kind.TREE)) == NatureState.Kind.ESPARTO:
				var esparto_stage: int = NatureState.Stage.MATURE if int(entry.get("s", NatureState.Stage.MATURE)) \
						== NatureState.Stage.MATURE else NatureState.Stage.STUMP
				if add_esparto(cell, esparto_stage as NatureState.Stage):
					nature[cell].timer = clampf(float(entry.get("t", 0.0)), 0.0, NatureState.ESPARTO_GROW_TIME)
				else:
					push_warning("IslandState: esparto en casilla ocupada ignorado: %s" % str(entry))
				continue
			if int(entry.get("k", NatureState.Kind.TREE)) == NatureState.Kind.RUSH:
				var rush_stage: int = NatureState.Stage.MATURE if int(entry.get("s", NatureState.Stage.MATURE)) \
						== NatureState.Stage.MATURE else NatureState.Stage.STUMP
				if add_rush(cell, rush_stage as NatureState.Stage):
					nature[cell].timer = clampf(float(entry.get("t", 0.0)), 0.0, NatureState.RUSH_GROW_TIME)
				else:
					push_warning("IslandState: junco en casilla ocupada ignorado: %s" % str(entry))
				continue
			var stage: int = clampi(int(entry.get("s", NatureState.Stage.MATURE)), 0, NatureState.Stage.MATURE)
			# Especie (C1.9); las partidas de antes no la guardaban y salen con la regla de los salvajes.
			var species := StringName(str(entry.get("sp", "")))
			if not NatureState.SEED_ITEMS.has(species):
				species = &""
			if add_tree(cell, stage as NatureState.Stage, species):
				# La palmera madura cuenta hasta dar dátiles (`DATE_FRUIT_TIME`); el resto de árboles, hasta la siguiente fase.
				nature[cell].timer = clampf(float(entry.get("t", 0.0)), 0.0, maxf(NatureState.STAGE_TIME, NatureState.DATE_FRUIT_TIME))
				if nature[cell].is_palm() and stage == NatureState.Stage.MATURE:
					nature[cell].fruit = bool(entry.get("f", false))
			else:
				push_warning("IslandState: árbol en casilla ocupada ignorado: %s" % str(entry))
	var cable_list: Variant = data.get("cables", [])
	if cable_list is Array:
		for entry: Variant in cable_list:
			if not entry is Array or entry.size() < 2 or entry.size() > 3 \
					or not add_cable(int(entry[0]), int(entry[1]), entry.size() == 3 and int(entry[2]) == 1):
				push_warning("IslandState: cable no válido ignorado: %s" % str(entry))
	# Las partidas de antes de los juncos (sesión 40) no traen matas: se ponen las del plano, una sola vez.
	if not bool(data.get("rush_placed", false)):
		place_layout_rush()


## Conexiones actuales (las recalcula si algo cambió).
func get_links() -> Array[Dictionary]:
	if _links_dirty:
		_rebuild_links()
	return _links


## Lista vacía compartida (solo lectura) para un id que no existe.
const _NO_LINKS: Array = []


## Conexiones que salen de la construcción `id` (vacío si ninguna). No modificar la lista devuelta.
func get_links_from(id: int) -> Array:
	if _links_dirty:
		_rebuild_links()
	var placed: PlacedBuilding = buildings.get(id)
	return placed.links_out if placed != null else _NO_LINKS


## Conexiones que entran en la construcción `id` (vacío si ninguna). No modificar la lista devuelta.
func get_links_into(id: int) -> Array:
	if _links_dirty:
		_rebuild_links()
	var placed: PlacedBuilding = buildings.get(id)
	return placed.links_in if placed != null else _NO_LINKS


## Construcciones a las que entra alguna conexión. Lo recorre `Simulation` en cada paso. No modificar.
func get_link_targets() -> Array[PlacedBuilding]:
	if _links_dirty:
		_rebuild_links()
	return _link_targets


## Una salida conecta con una entrada si están frente a frente: la salida apunta a la casilla de la
## entrada y la entrada apunta a la casilla de la salida. Vale para máquina, cinta y máquina pegada.
## Cintas en L, T y X (C2b, D-118): los costados de una cinta son puertos flexibles que se conectan con
## un puerto FIJO de enfrente (salida fija → costado como entrada; costado como salida → entrada fija).
## Un costado nunca se conecta con otro costado: las cintas paralelas no se mezclan.
func _rebuild_links() -> void:
	_links.clear()
	_link_targets.clear()
	for placed: PlacedBuilding in buildings.values():
		placed.links_out = []
		placed.links_in = []
	for from: PlacedBuilding in buildings.values():
		for out_port: PortData in from.get_ports():
			if out_port.kind == PortData.Kind.OUTPUT:
				_try_link(from, out_port, true)
		for out_port: PortData in from.get_flexible_ports():
			if out_port.kind == PortData.Kind.OUTPUT:
				_try_link(from, out_port, false)
	_link_back_to_back()
	_order_link_targets()
	_links_dirty = false
	_return_orphan_mouths()


## Sesión 57 (César): si a una cinta que junta le quitan una entrada (por ejemplo, al mover la caja logística que la
## llenaba), el ítem que esperaba en esa boca ya no podría pasar y se quedaba flotando. Vuelve a la mochila. Lo mismo si la
## cinta deja de juntar (le queda una sola entrada): sus bocas se vacían, porque lo que entra ya no pasa por ellas.
func _return_orphan_mouths() -> void:
	for placed: PlacedBuilding in buildings.values():
		if not placed.is_belt() or placed.belt_mouths.is_empty():
			continue
		var linked: Dictionary[int, bool] = {}
		if placed.uses_belt_mouths():
			for link: Dictionary in placed.links_in:
				linked[(link["in"] as PortData).side] = true
		for side: int in placed.belt_mouths.keys():
			if linked.has(side):
				continue
			var item: ItemData = placed.belt_mouths[side]["item"]
			placed.belt_mouths.erase(side)
			if item != null and WorldState.player_inventory != null:
				WorldState.player_inventory.add_item(item, 1)


## Ordena `_link_targets` de abajo arriba (sesión 28): cada destino va antes que los que le dan. Así, en un paso,
## la cinta de delante suelta su ítem antes de que la de detrás intente pasarle el suyo, y no se pierde un paso en
## cada unión. Recorrido en profundidad sin recursión (las líneas largas tienen cientos de cintas); los bucles,
## en cualquier orden.
func _order_link_targets() -> void:
	var order: Array[PlacedBuilding] = []
	var seen: Dictionary[int, bool] = {}
	for first: PlacedBuilding in _link_targets:
		if seen.has(first.id):
			continue
		seen[first.id] = true
		var stack: Array[PlacedBuilding] = [first]
		var next_link: Array[int] = [0]
		while not stack.is_empty():
			var node: PlacedBuilding = stack[stack.size() - 1]
			var k: int = next_link[next_link.size() - 1]
			if k < node.links_out.size():
				next_link[next_link.size() - 1] = k + 1
				var after: PlacedBuilding = node.links_out[k]["to"]
				if not seen.has(after.id):
					seen[after.id] = true
					stack.append(after)
					next_link.append(0)
			else:
				stack.pop_back()
				next_link.pop_back()
				if not node.links_in.is_empty():
					order.append(node)
	_link_targets = order


## Traseras enfrentadas (C2b, como en Alchemy Factory: da igual hacia dónde mire la cinta de un cruce).
## Si una cinta recibe algo y su trasera da a la trasera de otra cinta que no recibe nada, le pasa los
## ítems por ahí. Si las dos reciben, o ninguna, no se unen.
func _link_back_to_back() -> void:
	for from: PlacedBuilding in buildings.values():
		if not from.is_belt() or from.links_in.is_empty() or _belt_back_used(from):
			continue
		var to: PlacedBuilding = get_at(_belt_back_cell(from))
		if to == null or to == from or not to.is_belt() or not to.links_in.is_empty() or _belt_back_used(to):
			continue
		if not is_equal_approx(to.ground_y, from.ground_y):
			continue
		if _belt_back_cell(to) != from.origin:
			continue
		for in_port: PortData in to.get_ports():
			if in_port.kind == PortData.Kind.INPUT:
				_add_link(from, PlacedBuilding.belt_back_output_port(), to, in_port)
				break


## Casilla que queda detrás de una cinta (las cintas son de 1×1).
func _belt_back_cell(belt: PlacedBuilding) -> Vector2i:
	return belt.origin + PortData.side_offset(PortData.transform_side(PortData.PortSide.SOUTH, belt.rotation, false))


## ¿Tiene ya la cinta alguna conexión por su trasera?
func _belt_back_used(belt: PlacedBuilding) -> bool:
	for link: Dictionary in belt.links_in:
		if (link["in"] as PortData).side == PortData.PortSide.SOUTH:
			return true
	for link: Dictionary in belt.links_out:
		if (link["out"] as PortData).side == PortData.PortSide.SOUTH:
			return true
	return false


## Busca enfrente de `out_port` una entrada que lo mire. Si la salida es fija, también vale un costado
## de cinta (`allow_flexible`); si la salida es un costado, solo una entrada fija.
func _try_link(from: PlacedBuilding, out_port: PortData, allow_flexible: bool) -> void:
	var out_cell: Vector2i = out_port.get_grid_cell(from.origin, from.data.size, from.rotation, from.flipped)
	var target_cell: Vector2i = out_port.get_target_cell(from.origin, from.data.size, from.rotation, from.flipped)
	var to: PlacedBuilding = get_at(target_cell)
	if to == null or to == from:
		return
	if not is_equal_approx(to.ground_y, from.ground_y):
		return   # las cintas no cambian de altura en el vertical slice (D-154)
	var candidates: Array[PortData] = []
	candidates.append_array(to.get_ports())
	if allow_flexible:
		candidates.append_array(to.get_flexible_ports())
	for in_port: PortData in candidates:
		if in_port.kind != PortData.Kind.INPUT:
			continue
		if in_port.get_grid_cell(to.origin, to.data.size, to.rotation, to.flipped) == target_cell \
				and in_port.get_target_cell(to.origin, to.data.size, to.rotation, to.flipped) == out_cell:
			_add_link(from, out_port, to, in_port)
			return


func _add_link(from: PlacedBuilding, out_port: PortData, to: PlacedBuilding, in_port: PortData) -> void:
	var link: Dictionary = {"from": from, "out": out_port, "to": to, "in": in_port}
	_links.append(link)
	from.links_out.append(link)
	if to.links_in.is_empty():
		_link_targets.append(to)
	to.links_in.append(link)


# --- Energía (B2.6a, D-068) ---

## Cables que ya tiene una construcción.
func cable_count(id: int) -> int:
	var count: int = 0
	for cable: Vector2i in cables:
		if cable.x == id or cable.y == id:
			count += 1
	return count


## Distancia entre los centros de dos construcciones (m).
func cable_length(a: int, b: int) -> float:
	var pa: PlacedBuilding = buildings[a]
	var pb: PlacedBuilding = buildings[b]
	# Con la diferencia de altura (C5.3b): un cable de la parte baja a la alta mide más.
	return GridMath.footprint_center(pa.origin, pa.data.size, pa.rotation, pa.ground_y).distance_to(
			GridMath.footprint_center(pb.origin, pb.data.size, pb.rotation, pb.ground_y))


## ¿Se puede tender un cable entre `a` y `b`? Las dos deben existir, admitir cables (tener toma), no estar ya
## unidas y estar a `MAX_CABLE_LENGTH` como mucho. Sin tope de cables por construcción (sesión 36, César).
func can_add_cable(a: int, b: int) -> bool:
	if a == b or not buildings.has(a) or not buildings.has(b):
		return false
	if cables.has(_cable_key(a, b)):
		return false
	if buildings[a].data.power_connections <= 0 or buildings[b].data.power_connections <= 0:
		return false
	return cable_length(a, b) <= MAX_CABLE_LENGTH + 0.001


## Clave de traducción del motivo por el que no se puede tender el cable ("" si sí se puede).
func cable_problem(a: int, b: int) -> String:
	if a == b or not buildings.has(a) or not buildings.has(b):
		return "CABLE_INVALID"
	if buildings[a].data.power_connections <= 0 or buildings[b].data.power_connections <= 0:
		return "CABLE_NO_CONNECTOR"
	if cables.has(_cable_key(a, b)):
		return "CABLE_ALREADY"
	if cable_length(a, b) > MAX_CABLE_LENGTH + 0.001:
		return "CABLE_TOO_FAR"
	return ""


## Tiende un cable, tenso (recto) o normal (con su comba). Devuelve false (y no toca nada) si no se puede.
func add_cable(a: int, b: int, taut: bool = false) -> bool:
	if not can_add_cable(a, b):
		return false
	var key: Vector2i = _cable_key(a, b)
	cables.append(key)
	if taut:
		taut_cables[key] = true
	else:
		taut_cables.erase(key)
	_networks_dirty = true
	cables_changed.emit()
	return true


## Quita un cable. Devuelve false si no existía.
func remove_cable(a: int, b: int) -> bool:
	var key: Vector2i = _cable_key(a, b)
	if not cables.has(key):
		return false
	cables.erase(key)
	taut_cables.erase(key)
	_networks_dirty = true
	cables_changed.emit()
	return true


## ¿Es tenso el cable entre `a` y `b`? (false también si no existe)
func is_cable_taut(a: int, b: int) -> bool:
	return taut_cables.has(_cable_key(a, b))


## Pone tenso o normal un cable que ya existe. Devuelve false si no existe.
func set_cable_taut(a: int, b: int, taut: bool) -> bool:
	var key: Vector2i = _cable_key(a, b)
	if not cables.has(key):
		return false
	if taut == taut_cables.has(key):
		return true
	if taut:
		taut_cables[key] = true
	else:
		taut_cables.erase(key)
	cables_changed.emit()
	return true


## Redes actuales (las recalcula si algo cambió).
func get_networks() -> Array[PowerNetwork]:
	if _networks_dirty:
		_rebuild_networks()
	return _networks


## Red de una construcción, o null si no admite cables.
func get_network(id: int) -> PowerNetwork:
	if _networks_dirty:
		_rebuild_networks()
	return _network_by_id.get(id, null)


## ¿Le llega energía a esta construcción? (está en una red con generadores, sin sobrecarga ni fusible saltado)
func is_powered(id: int) -> bool:
	var network: PowerNetwork = get_network(id)
	return network != null and network.is_powered()


func _cable_key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## Agrupa en redes las construcciones unidas por cables (búsqueda en anchura).
## Una construcción con conexiones pero sin cables forma una red ella sola.
func _rebuild_networks() -> void:
	if _fluids_dirty:
		_rebuild_fluid_networks()   # fija las salidas conectadas de los pozos, de las que depende su consumo
	_networks.clear()
	_network_by_id.clear()
	var neighbours: Dictionary[int, Array] = {}
	for cable: Vector2i in cables:
		if not neighbours.has(cable.x):
			neighbours[cable.x] = []
		if not neighbours.has(cable.y):
			neighbours[cable.y] = []
		neighbours[cable.x].append(cable.y)
		neighbours[cable.y].append(cable.x)
	for id: int in buildings:
		if buildings[id].data.power_connections <= 0 or _network_by_id.has(id):
			continue
		var network := PowerNetwork.new()
		var pending: Array[int] = [id]
		_network_by_id[id] = network
		while not pending.is_empty():
			var current: int = pending.pop_back()
			network.add(buildings[current])
			for other: int in neighbours.get(current, []):
				if not _network_by_id.has(other):
					_network_by_id[other] = network
					pending.append(other)
		_networks.append(network)
	_networks_dirty = false


# --- Fluidos (sesión 51, `Fluidos.md`) ---

## Redes de fluidos actuales (las recalcula si algo cambió).
func get_fluid_networks() -> Array[FluidNetwork]:
	if _fluids_dirty:
		_rebuild_fluid_networks()
	return _fluid_networks


## Red de fluidos de una construcción, o null si no está en ninguna (no es tubería ni tiene puertos de fluidos).
func get_fluid_network(id: int) -> FluidNetwork:
	if _fluids_dirty:
		_rebuild_fluid_networks()
	return _fluid_network_by_id.get(id, null)


## Agrupa en redes las tuberías y las construcciones con puertos de fluidos que se tocan (búsqueda en anchura). Dos
## tuberías vecinas se unen; un puerto de fluidos se une a la tubería que tiene delante o a otro puerto de fluidos que
## lo mira de frente. Cuenta de paso las salidas conectadas de cada construcción (`PlacedBuilding.pump_outlets`).
func _rebuild_fluid_networks() -> void:
	_fluid_networks.clear()
	_fluid_network_by_id.clear()
	_fluids_dirty = false
	var neighbours: Dictionary[int, Array] = {}
	var outlets: Dictionary[int, int] = {}
	for id: int in buildings:
		var placed: PlacedBuilding = buildings[id]
		if placed.data.is_pipe:
			for side: int in 4:
				var other: PlacedBuilding = get_at(placed.origin + PortData.side_offset(side as PortData.PortSide))
				# Solo por un extremo (sesión 51): el de esta tubería o el de la vecina.
				if other != null and other.data.is_pipe \
						and (placed.has_pipe_end(side) or other.has_pipe_end((side + 2) % 4)):
					_link_fluid(neighbours, id, other.id)
		var port_links: Array[bool] = []
		for port: PortData in placed.data.fluid_ports:
			var cell: Vector2i = port.get_grid_cell(placed.origin, placed.data.size, placed.rotation, placed.flipped)
			var side: PortData.PortSide = port.get_grid_side(placed.rotation, placed.flipped)
			var target: Vector2i = cell + PortData.side_offset(side)
			var other: PlacedBuilding = get_at(target)
			var linked: bool = other != null and other != placed \
					and (other.data.is_pipe or _faces_fluid_port(other, target, side))
			port_links.append(linked)
			if linked:
				_link_fluid(neighbours, id, other.id)
				outlets[id] = outlets.get(id, 0) + 1
		placed.fluid_links = port_links
	var power_changed: bool = false
	for id: int in buildings:
		var placed: PlacedBuilding = buildings[id]
		var connected: int = outlets.get(id, 0)
		if placed.pump_outlets != connected:
			placed.pump_outlets = connected
			power_changed = power_changed or placed.data.pump_flow > 0.0
		if (not placed.data.is_pipe and placed.data.fluid_ports.is_empty()) or _fluid_network_by_id.has(id):
			continue
		var network := FluidNetwork.new()
		var pending: Array[int] = [id]
		_fluid_network_by_id[id] = network
		while not pending.is_empty():
			var current: int = pending.pop_back()
			network.add(buildings[current])
			network.set_links(current, neighbours.get(current, []))
			for other_id: int in neighbours.get(current, []):
				if not _fluid_network_by_id.has(other_id):
					_fluid_network_by_id[other_id] = network
					pending.append(other_id)
		_fluid_networks.append(network)
	if power_changed:
		_networks_dirty = true   # un pozo gasta según sus salidas conectadas: la red eléctrica cambia


func _link_fluid(neighbours: Dictionary[int, Array], a: int, b: int) -> void:
	if not neighbours.has(a):
		neighbours[a] = []
	if not neighbours.has(b):
		neighbours[b] = []
	neighbours[a].append(b)
	neighbours[b].append(a)


## ¿Se abre el brazo de la tubería de `origin` hacia la casilla vecina `origin + offset`? Sí si ahí hay otra tubería o
## un puerto de fluidos que la mira de frente.
func pipe_opens_toward(origin: Vector2i, offset: Vector2i) -> bool:
	var own: PlacedBuilding = get_at(origin)
	return pipe_side_state(origin, offset, own.pipe_ends() if own != null else 0) != PIPE_SIDE_CLOSED


## Qué hay al lado de la tubería de `origin` hacia `offset` (lo usan la vista y el fantasma para elegir su forma):
## cerrado, otra tubería unida, el puerto de fluidos de una máquina que la mira o un extremo libre (ahí, tapa).
## `own_ends`: los extremos de la tubería (`PlacedBuilding.pipe_ends`); el fantasma pasa los suyos.
const PIPE_SIDE_CLOSED: int = 0
const PIPE_SIDE_PIPE: int = 1
const PIPE_SIDE_PORT: int = 2
const PIPE_SIDE_FREE: int = 3


func pipe_side_state(origin: Vector2i, offset: Vector2i, own_ends: int) -> int:
	var cell: Vector2i = origin + offset
	var side: int = PortData.PortSide.NORTH
	if offset.x > 0:
		side = PortData.PortSide.EAST
	elif offset.y > 0:
		side = PortData.PortSide.SOUTH
	elif offset.x < 0:
		side = PortData.PortSide.WEST
	var mine: bool = (own_ends & (1 << side)) != 0
	var other: PlacedBuilding = get_at(cell)
	if other == null:
		return PIPE_SIDE_FREE if mine else PIPE_SIDE_CLOSED
	if other.data.is_pipe:
		return PIPE_SIDE_PIPE if mine or other.has_pipe_end((side + 2) % 4) else PIPE_SIDE_CLOSED
	if _faces_fluid_port(other, cell, side as PortData.PortSide):
		return PIPE_SIDE_PORT
	return PIPE_SIDE_FREE if mine else PIPE_SIDE_CLOSED


## ¿Tiene `placed` un puerto de fluidos en la casilla `cell` que mira hacia el lado contrario a `side` (de frente al que mira
## hacia él)?
func _faces_fluid_port(placed: PlacedBuilding, cell: Vector2i, side: PortData.PortSide) -> bool:
	var opposite: PortData.PortSide = ((side + 2) % 4) as PortData.PortSide
	for port: PortData in placed.data.fluid_ports:
		if port.get_grid_cell(placed.origin, placed.data.size, placed.rotation, placed.flipped) == cell \
				and port.get_grid_side(placed.rotation, placed.flipped) == opposite:
			return true
	return false


# --- Naturaleza (B2.7, D-057, D-069) ---

## ¿Se puede plantar aquí? (no hay construcción, ni naturaleza, ni veta, ni agua; o es una parcela de cultivo libre,
## sesión 32). Lo usan el plano y la partida guardada; plantar a mano pide además césped (`can_plant_seed`).
func can_plant(cell: Vector2i) -> bool:
	return _is_free_ground(cell) or _is_free_plot(cell)


## Parcela de cultivo (sesión 32) de la casilla, o null.
func plot_at(cell: Vector2i) -> PlacedBuilding:
	var placed: PlacedBuilding = get_at(cell)
	return placed if placed != null and placed.data.plant_height > 0.0 else null


## ¿Hay una parcela de cultivo sin nada plantado en la casilla?
func _is_free_plot(cell: Vector2i) -> bool:
	return plot_at(cell) != null and not nature.has(cell)


## Altura del suelo donde se apoya lo que crece en la casilla: la tierra de la parcela, o el suelo.
func plant_ground(cell: Vector2i) -> float:
	var plot: PlacedBuilding = plot_at(cell)
	if plot != null:
		return plot.ground_y + plot.data.plant_height
	return ground_height(cell)


## ¿Tiene algo plantado encima? (una parcela con un árbol, un tocón o una mata: no se desmonta ni se mueve, sesión 32)
func has_plant_on(id: int) -> bool:
	var placed: PlacedBuilding = buildings.get(id, null)
	if placed == null or placed.data.plant_height <= 0.0:
		return false
	for cell: Vector2i in OccupancyGrid.footprint_cells(placed.origin, placed.data.size, placed.rotation):
		if nature.has(cell):
			return true
	return false


## Abono (sesión 48): ¿se puede abonar la casilla? Solo una parcela de cultivo a la que le falte alguna carga (se puede
## abonar con algo plantado encima o sin nada).
func can_fertilize(cell: Vector2i) -> bool:
	var plot: PlacedBuilding = plot_at(cell)
	return plot != null and plot.fertilizer_charges < PlacedBuilding.FERTILIZER_CHARGES


## Abona la parcela de la casilla: la llena de cargas. Devuelve false si no se puede (quien la llama gasta el abono).
func fertilize(cell: Vector2i) -> bool:
	if not can_fertilize(cell):
		return false
	var plot: PlacedBuilding = plot_at(cell)
	plot.fertilizer_charges = PlacedBuilding.FERTILIZER_CHARGES
	fertilizer_changed.emit(plot.id)
	return true


## ¿Hay en la casilla una construcción del grupo de unión `group` (sesión 32, `BuildingData.connect_group`)?
func joins_at(cell: Vector2i, group: StringName) -> bool:
	if group == &"":
		return false
	var placed: PlacedBuilding = get_at(cell)
	return placed != null and placed.data.connect_group == group


## Casillas con césped (sesión 32): 1 = césped. La calcula el terreno al dibujarse (`TerrainView._compute_lawn`), así que
## no se guarda. Vacía = aún no se sabe (pruebas sin vista, islas sin plano): entonces todo cuenta como césped.
var _lawn: PackedByteArray = PackedByteArray()


func set_lawn(mask: PackedByteArray) -> void:
	_lawn = mask
	if _wild_esparto_pending and not mask.is_empty():
		_wild_esparto_pending = false
		print("IslandState: %d matas de esparto salvajes" % place_wild_esparto())


## Matas de esparto salvajes (sesión 32, D-184): en una partida nueva, en cuanto se sabe dónde hay césped (lo calcula el
## terreno al dibujarse), se reparten en corros. Las partidas cargadas ya traen las suyas.
const WILD_ESPARTO_CLUMPS: int = 6
const WILD_ESPARTO_PER_CLUMP: Vector2i = Vector2i(3, 5)   # matas por corro (mínimo, máximo)
const WILD_ESPARTO_SPREAD: int = 2                        # radio del corro (casillas)
const WILD_ESPARTO_GAP: int = 14                          # distancia mínima entre corros
const WILD_ESPARTO_FIRST: Vector2i = Vector2i(5, 22)      # el primero, a esta distancia del portal (al empezar hace falta cuerda)
const WILD_ESPARTO_SEED: int = 3232                       # siempre los mismos sitios en cada partida nueva
var _wild_esparto_pending: bool = false


## Palmeras datileras salvajes (sesión 43, César): en una partida nueva, en grupitos sobre la arena seca de la playa
## (`IslandLayout.is_dry_beach`), apartadas del embarcadero y de las demás reparaciones y fuera de la tierra pisada.
## Dos palmeras nunca quedan pegadas (sus copas son anchas). Unas ya tienen dátiles, otras van contando y alguna es
## joven. Dónde tocar: estos valores.
const WILD_PALM_GROVES: int = 7
const WILD_PALM_PER_GROVE: Vector2i = Vector2i(2, 4)   # palmeras por grupo (mínimo, máximo)
const WILD_PALM_SPREAD: int = 3                        # radio del grupo (casillas)
const WILD_PALM_GAP: int = 10                          # distancia mínima entre grupos
const WILD_PALM_REPAIR_CLEAR: int = 3                  # casillas libres alrededor del embarcadero, el refugio…
const WILD_PALM_FRUIT_CHANCE: float = 0.6              # maduras que empiezan con dátiles
const WILD_PALM_YOUNG_CHANCE: float = 0.15             # en cada grupo, salvo la primera, alguna joven
const WILD_PALM_SEED: int = 4343                       # siempre los mismos sitios en cada partida nueva


## ¿Puede crecer aquí una palmera salvaje?
func _wild_palm_spot(cell: Vector2i) -> bool:
	if layout == null or not layout.is_dry_beach(cell) or not _is_free_ground(cell) or layout.wear(cell) > 0.2:
		return false
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var other := Vector2i(cell.x + dx, cell.y + dy)
			if nature.has(other) and nature[other].is_palm():
				return false
	for dy: int in range(-WILD_PALM_REPAIR_CLEAR, WILD_PALM_REPAIR_CLEAR + 1):
		for dx: int in range(-WILD_PALM_REPAIR_CLEAR, WILD_PALM_REPAIR_CLEAR + 1):
			if _repair_cells.has(Vector2i(cell.x + dx, cell.y + dy)):
				return false
	return true


## Reparte las palmeras salvajes en grupitos por la playa y devuelve cuántas puso (como `place_wild_esparto`).
func place_wild_palms() -> int:
	if layout == null:
		return 0
	var palm_rng := RandomNumberGenerator.new()
	palm_rng.seed = WILD_PALM_SEED
	var candidates: Array[Vector2i] = []
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			if _wild_palm_spot(Vector2i(x, y)):
				candidates.append(Vector2i(x, y))
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = palm_rng.randi_range(0, i)
		var swap: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var centers: Array[Vector2i] = []
	for spot: Vector2i in candidates:
		if centers.size() >= WILD_PALM_GROVES:
			break
		var apart: bool = true
		for other: Vector2i in centers:
			if Vector2(spot - other).length() < WILD_PALM_GAP:
				apart = false
				break
		if apart:
			centers.append(spot)
	var count: int = 0
	for center: Vector2i in centers:
		var wanted: int = palm_rng.randi_range(WILD_PALM_PER_GROVE.x, WILD_PALM_PER_GROVE.y)
		var spots: Array[Vector2i] = [center]
		for dy: int in range(-WILD_PALM_SPREAD, WILD_PALM_SPREAD + 1):
			for dx: int in range(-WILD_PALM_SPREAD, WILD_PALM_SPREAD + 1):
				if (dx != 0 or dy != 0) and palm_rng.randf() < 0.5:
					spots.append(center + Vector2i(dx, dy))
		var placed_here: int = 0
		for spot: Vector2i in spots:
			if placed_here >= wanted:
				break
			if not _wild_palm_spot(spot):
				continue
			var young: bool = placed_here > 0 and palm_rng.randf() < WILD_PALM_YOUNG_CHANCE
			var stage: NatureState.Stage = NatureState.Stage.YOUNG if young else NatureState.Stage.MATURE
			if not add_tree(spot, stage, NatureState.DATE_PALM):
				continue
			var state: NatureState = nature[spot]
			if young:
				state.timer = palm_rng.randf_range(0.0, NatureState.STAGE_TIME)
			elif palm_rng.randf() < WILD_PALM_FRUIT_CHANCE:
				state.fruit = true
			else:
				state.timer = palm_rng.randf_range(0.0, NatureState.DATE_FRUIT_TIME)   # cada una, a su ritmo
			nature_changed.emit(spot)
			placed_here += 1
			count += 1
	return count


## ¿Puede crecer aquí una mata salvaje? Césped libre que no estorbe al construir (fuera de lo construible).
func _wild_esparto_spot(cell: Vector2i) -> bool:
	return is_lawn(cell) and _is_free_ground(cell) and (layout == null or not layout.can_build(cell))


## Reparte las matas salvajes en corros y devuelve cuántas puso. El primer corro, cerca del portal; los demás, separados
## entre sí. En cada corro, casi todas maduras y algún rebrote.
func place_wild_esparto() -> int:
	if layout == null or _lawn.is_empty():
		return 0
	var wild_rng := RandomNumberGenerator.new()
	wild_rng.seed = WILD_ESPARTO_SEED
	var candidates: Array[Vector2i] = []
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var spot := Vector2i(x, y)
			if _wild_esparto_spot(spot):
				candidates.append(spot)
	# Mezcla con la semilla fija (Array.shuffle usaría el azar global).
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = wild_rng.randi_range(0, i)
		var swap: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var centers: Array[Vector2i] = []
	var portal: Array[Vector2i] = layout.cells_of("P")
	if not portal.is_empty():
		for spot: Vector2i in candidates:
			var reach: float = Vector2(spot - portal[0]).length()
			if reach >= WILD_ESPARTO_FIRST.x and reach <= WILD_ESPARTO_FIRST.y:
				centers.append(spot)
				break
	for spot: Vector2i in candidates:
		if centers.size() >= WILD_ESPARTO_CLUMPS:
			break
		var apart: bool = true
		for other: Vector2i in centers:
			if Vector2(spot - other).length() < WILD_ESPARTO_GAP:
				apart = false
				break
		if apart:
			centers.append(spot)
	var count: int = 0
	for center: Vector2i in centers:
		var wanted: int = wild_rng.randi_range(WILD_ESPARTO_PER_CLUMP.x, WILD_ESPARTO_PER_CLUMP.y)
		var spots: Array[Vector2i] = [center]
		for dy: int in range(-WILD_ESPARTO_SPREAD, WILD_ESPARTO_SPREAD + 1):
			for dx: int in range(-WILD_ESPARTO_SPREAD, WILD_ESPARTO_SPREAD + 1):
				if (dx != 0 or dy != 0) and wild_rng.randf() < 0.5:
					spots.append(center + Vector2i(dx, dy))
		var placed_here: int = 0
		for spot: Vector2i in spots:
			if placed_here >= wanted:
				break
			if not _wild_esparto_spot(spot):
				continue
			var stage: NatureState.Stage = NatureState.Stage.MATURE
			if placed_here > 0 and wild_rng.randf() < 0.2:
				stage = NatureState.Stage.STUMP
			if add_esparto(spot, stage):
				if stage == NatureState.Stage.STUMP:
					nature[spot].timer = wild_rng.randf_range(0.0, NatureState.ESPARTO_GROW_TIME)   # cada rebrote, a su ritmo
				placed_here += 1
				count += 1
	return count


## ¿Hay césped en la casilla? Sin plano o sin máscara, sí.
func is_lawn(cell: Vector2i) -> bool:
	if layout == null or _lawn.is_empty():
		return true
	if cell.x < 0 or cell.y < 0 or cell.x >= layout.size.x or cell.y >= layout.size.y:
		return false
	return _lawn[cell.y * layout.size.x + cell.x] == 1


## ¿Se puede plantar aquí una semilla a mano? (César, sesión 32): casilla libre con césped, o una parcela libre.
func can_plant_seed(cell: Vector2i) -> bool:
	return _is_free_plot(cell) or (_is_free_ground(cell) and is_lawn(cell))


## ¿Se puede plantar aquí la semilla de la especie `species`? El esqueje de junco, junto al agua dulce o en una parcela
## libre; lo demás, como siempre (césped o parcela). Sin especie, la regla general.
func can_plant_species(cell: Vector2i, species: StringName) -> bool:
	if species == NatureState.RUSH:
		return can_plant_rush(cell)
	if species == NatureState.DATE_PALM:
		return can_plant_palm(cell)
	return can_plant_seed(cell)


## ¿Puede crecer aquí una palmera datilera? En arena seca (sesión 43, César): suelo libre de playa a
## `IslandLayout.PALM_SEA_CLEAR` casillas o más del agua. Sin plano, cualquier suelo libre (pruebas). Desde la sesión 48
## (César), también en una parcela de cultivo libre, como las demás semillas.
func can_plant_palm(cell: Vector2i) -> bool:
	if _is_free_plot(cell):
		return true
	if not _is_free_ground(cell):
		return false
	return layout == null or layout.is_dry_beach(cell)


## ¿Puede crecer aquí un esqueje de junco? Una parcela libre, o suelo libre a `RUSH_PLANT_WATER_REACH` casillas del agua dulce.
func can_plant_rush(cell: Vector2i) -> bool:
	if _is_free_plot(cell):
		return true
	return _is_free_ground(cell) and layout != null and layout.is_near_fresh_water(cell, RUSH_PLANT_WATER_REACH)


## Especie de un árbol salvaje en esta casilla (sesión 43): pinos solo en la ladera y la parte alta del plano; sin plano,
## la regla de siempre.
func _wild_species_at(cell: Vector2i) -> StringName:
	if layout == null:
		return NatureState.wild_species(cell)
	return NatureState.zoned_wild_species(cell, layout.height(cell) >= NatureState.UPLAND_HEIGHT)


## Planta un árbol en la fase indicada. `species` vacía = árbol salvaje (la especie la decide su casilla y su zona).
## Devuelve false si la casilla tiene una construcción o ya hay algo.
func add_tree(cell: Vector2i, stage: NatureState.Stage = NatureState.Stage.MATURE, species: StringName = &"") -> bool:
	if not can_plant(cell):
		return false
	if species == &"":
		species = _wild_species_at(cell)
	nature[cell] = NatureState.new(NatureState.Kind.TREE, stage, species)
	nature_changed.emit(cell)
	return true


## Tala un árbol maduro: queda un tocón (que rebrotará solo). Devuelve lo que da: 4 de madera (de cualquier especie) y,
## a mano, 1 semilla de su especie (bellota, piña o semilla de palmera, C1.9), 1 de resina con probabilidad
## `resin_chance` si es un pino y los dátiles si es una palmera con fruto (sesión 43, César). El talador solo da madera:
## la semilla, la resina y los dátiles se quedan sin dar. Diccionario vacío si ahí no hay un árbol maduro.
func chop_tree(cell: Vector2i, with_seed: bool) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_mature_tree():
		return result
	var state: NatureState = nature[cell]
	var had_fruit: bool = state.has_ripe_fruit()
	state.stage = NatureState.Stage.STUMP
	state.timer = 0.0
	state.fruit = false
	result[Content.find_item(&"wood")] = TREE_WOOD
	if with_seed:
		var seed_item: ItemData = Content.find_item(NatureState.SEED_ITEMS[state.species])
		if seed_item != null:
			result[seed_item] = 1
		if state.species == NatureState.PINE and randf() < resin_chance:
			var resin: ItemData = Content.find_item(&"resin")
			if resin != null:
				result[resin] = 1
		if had_fruit:
			var date: ItemData = Content.find_item(&"date")
			if date != null:
				result[date] = NatureState.DATES_PER_HARVEST
	nature_changed.emit(cell)
	return result


## Sacude una palmera con dátiles a punto: da `DATES_PER_HARVEST` y no se talla; los vuelve a dar pasado `DATE_FRUIT_TIME`.
## Diccionario vacío si ahí no hay una palmera con fruto.
func shake_palm(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].has_ripe_fruit():
		return result
	var date: ItemData = Content.find_item(&"date")
	if date == null:
		return result
	nature[cell].fruit = false
	nature[cell].timer = 0.0
	result[date] = NatureState.DATES_PER_HARVEST
	nature_changed.emit(cell)
	return result


## Arranca un tocón: da 1 de madera y libera la casilla. Diccionario vacío si ahí no hay un tocón.
func uproot_stump(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_stump():
		return result
	nature.erase(cell)
	result[Content.find_item(&"wood")] = STUMP_WOOD
	nature_changed.emit(cell)
	return result


## Pone una roca. Devuelve false si la casilla tiene una construcción o ya hay algo.
func add_rock(cell: Vector2i) -> bool:
	if not _is_free_ground(cell):
		return false
	nature[cell] = NatureState.new(NatureState.Kind.ROCK)
	nature_changed.emit(cell)
	return true


## Recoge una roca: da `ROCK_STONE` de piedra y libera la casilla. Diccionario vacío si ahí no hay una roca.
func mine_rock(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_rock():
		return result
	nature.erase(cell)
	result[Content.find_item(&"stone")] = ROCK_STONE
	nature_changed.emit(cell)
	return result


## Pone unos palos caídos. Devuelve false si la casilla tiene una construcción o ya hay algo.
func add_sticks(cell: Vector2i) -> bool:
	if not _is_free_ground(cell):
		return false
	nature[cell] = NatureState.new(NatureState.Kind.STICKS)
	nature_changed.emit(cell)
	return true


## Recoge unos palos: da `STICKS_WOOD` de madera y libera la casilla. Vacío si ahí no hay palos.
func pick_sticks(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_sticks():
		return result
	nature.erase(cell)
	result[Content.find_item(&"wood")] = STICKS_WOOD
	nature_changed.emit(cell)
	return result


## Pone una mata de esparto (madura o rebrote, sesión 32). Devuelve false si la casilla no está libre.
func add_esparto(cell: Vector2i, stage: NatureState.Stage = NatureState.Stage.MATURE) -> bool:
	if not can_plant(cell):
		return false
	nature[cell] = NatureState.new(NatureState.Kind.ESPARTO, stage)
	nature_changed.emit(cell)
	return true


## Pone una mata de juncos (madura o rebrote, sesión 40). Devuelve false si la casilla no está libre.
func add_rush(cell: Vector2i, stage: NatureState.Stage = NatureState.Stage.MATURE) -> bool:
	if not can_plant(cell):
		return false
	nature[cell] = NatureState.new(NatureState.Kind.RUSH, stage)
	nature_changed.emit(cell)
	return true


## Cosecha una mata de juncos madura: da `RUSH_BUNDLES` haces y, a mano, 1 esqueje. Queda el rebrote, que madura solo.
## Vacío si ahí no hay una mata madura.
func harvest_rush(cell: Vector2i, with_cutting: bool = true) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_ripe_rush():
		return result
	nature[cell].stage = NatureState.Stage.STUMP
	nature[cell].timer = 0.0
	result[Content.find_item(&"rush")] = RUSH_BUNDLES
	if with_cutting:
		result[Content.find_item(&"rush_cutting")] = 1
	nature_changed.emit(cell)
	return result


## Arranca una mata de juncos (madura o rebrote) con la barrena: da `RUSH_UPROOT_BUNDLES` haz y libera la casilla.
func uproot_rush(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_rush():
		return result
	nature.erase(cell)
	result[Content.find_item(&"rush")] = RUSH_UPROOT_BUNDLES
	nature_changed.emit(cell)
	return result


## Matas de juncos que hay ahora en la isla (maduras y rebrotes).
func rush_count() -> int:
	var count: int = 0
	for state: NatureState in nature.values():
		if state.is_rush():
			count += 1
	return count


## Pone las matas de juncos que dice el plano (las casillas junto al agua dulce, `IslandLayout.reed_cells`), todas
## maduras. Devuelve cuántas puso. En partida nueva y al cargar una partida de antes de los juncos.
func place_layout_rush() -> int:
	if layout == null:
		return 0
	var count: int = 0
	for reed_cell: Vector2i in layout.reed_cells:
		if add_rush(reed_cell):
			count += 1
	return count


## Cosecha una mata madura: da `ESPARTO_FIBER` de fibra y, a mano, 1 semilla de esparto (el talador no da semilla, como
## con los árboles). Queda el rebrote, que vuelve a madurar solo. Vacío si ahí no hay una mata madura.
func harvest_esparto(cell: Vector2i, with_seed: bool) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_ripe_esparto():
		return result
	nature[cell].stage = NatureState.Stage.STUMP
	nature[cell].timer = 0.0
	result[Content.find_item(&"fiber")] = ESPARTO_FIBER
	if with_seed:
		result[Content.find_item(&"esparto_seed")] = 1
	nature_changed.emit(cell)
	return result


## Arranca una mata de esparto (madura o rebrote) con la barrena: da `ESPARTO_UPROOT_FIBER` de fibra y libera la casilla.
func uproot_esparto(cell: Vector2i) -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	if not nature.has(cell) or not nature[cell].is_esparto():
		return result
	nature.erase(cell)
	result[Content.find_item(&"fiber")] = ESPARTO_UPROOT_FIBER
	nature_changed.emit(cell)
	return result


## Matas de esparto que hay ahora en la isla (maduras y rebrotes).
func esparto_count() -> int:
	var count: int = 0
	for state: NatureState in nature.values():
		if state.is_esparto():
			count += 1
	return count


## Palos que hay ahora en la isla.
func sticks_count() -> int:
	var count: int = 0
	for state: NatureState in nature.values():
		if state.is_sticks():
			count += 1
	return count


## ¿Casilla de suelo libre (sin naturaleza, construcción, veta ni agua)?
func _is_free_ground(cell: Vector2i) -> bool:
	if layout != null and (not layout.is_land(cell) or layout.is_steep(cell) or layout.has_debris(cell)):
		return false   # mar, agua, cascada, una roca modelada del plano o demasiado empinada
	return not nature.has(cell) and grid.get_occupant(cell) == 0 and not _vein_cells.has(cell) and not water.has(cell) \
			and not _repair_cells.has(cell)


## Suelo para un tramo de barandilla: tierra libre, aunque sea empinada o el pie de una pared.
func _is_fence_ground(cell: Vector2i) -> bool:
	return (layout == null or layout.is_land(cell)) and not nature.has(cell) and grid.get_occupant(cell) == 0 \
			and not _vein_cells.has(cell) and not water.has(cell) and not _repair_cells.has(cell)


## Suelo para una pasarela (sesión 29): tierra o agua del río o del lago, libre; ni cascada ni, salvo `allow_sea`, mar. Un
## objeto que tapa la casilla (`SOLID_FEATURES`) solo vale si es `allowed_char` (el embarcadero, sobre sus casillas `E`).
func _is_bridge_ground(cell: Vector2i, allow_sea: bool = false, allowed_char: String = "") -> bool:
	if layout != null:
		var g: IslandLayout.Ground = layout.ground(cell)
		var ch: String = layout.char_at(cell)
		if (g == IslandLayout.Ground.SEA and not allow_sea) or g == IslandLayout.Ground.FALL \
				or (IslandLayout.SOLID_FEATURES.contains(ch) and ch != allowed_char):
			return false
	return not nature.has(cell) and grid.get_occupant(cell) == 0 and not _vein_cells.has(cell) \
			and not _repair_cells.has(cell)


## ¿Puede aparecer aquí una roca o unos palos? Suelo libre y, con plano, donde el plano lo permite (no en el
## rellano mirador, C5.3).
## Intentos al azar para encontrar sitio a una roca o unos palos en una isla con plano.
const SPAWN_ATTEMPTS: int = 64


func _can_spawn(cell: Vector2i) -> bool:
	return _is_free_ground(cell) and (layout == null or layout.can_spawn(cell))


## Una casilla libre al azar dentro de `bounds`, o (-1, -1) si no queda ninguna.
func _random_free_cell() -> Vector2i:
	# Con plano (C5.3d), probar casillas al azar de las que el plano permite: recorrer las 14.000 casillas de Isla
	# Alba en cada roca daba tirones.
	if layout != null:
		var candidates: Array[Vector2i] = layout.spawn_cells
		if candidates.is_empty():
			return Vector2i(-1, -1)
		for attempt: int in SPAWN_ATTEMPTS:
			var cell: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
			if _can_spawn(cell):
				return cell
		return Vector2i(-1, -1)
	var free_cells: Array[Vector2i] = []
	for x: int in range(bounds.position.x, bounds.end.x):
		for y: int in range(bounds.position.y, bounds.end.y):
			if _can_spawn(Vector2i(x, y)):
				free_cells.append(Vector2i(x, y))
	if free_cells.is_empty():
		return Vector2i(-1, -1)
	return free_cells[rng.randi_range(0, free_cells.size() - 1)]


## Rocas que hay ahora en la isla.
func rock_count() -> int:
	var count: int = 0
	for state: NatureState in nature.values():
		if state.is_rock():
			count += 1
	return count


## Parcelas que riega un aspersor: las de su cuadrado de `spray_radius` casillas alrededor (sin repetir).
func plots_in_spray(sprinkler: PlacedBuilding) -> Array[PlacedBuilding]:
	var found: Array[PlacedBuilding] = []
	var radius: int = sprinkler.data.spray_radius
	for dx: int in range(-radius, radius + 1):
		for dy: int in range(-radius, radius + 1):
			if dx == 0 and dy == 0:
				continue
			var other: PlacedBuilding = get_at(sprinkler.origin + Vector2i(dx, dy))
			if other != null and other.data.plant_height > 0.0 and not found.has(other):
				found.append(other)
	return found


## Riego (sesión 53, D-447): las parcelas que cubre un aspersor en marcha (su cuadrado de `spray_radius` casillas alrededor)
## se quedan con WET_HOLD s de humedad; las demás la van perdiendo.
func _step_watering(dt: float) -> void:
	var sprinklers: Array[PlacedBuilding] = []
	var plots: Array[PlacedBuilding] = []
	for placed: PlacedBuilding in buildings.values():
		if placed.data.spray_radius > 0 and placed.pump_running:
			sprinklers.append(placed)
		elif placed.data.plant_height > 0.0:
			plots.append(placed)
	for plot: PlacedBuilding in plots:
		var covered: bool = false
		for sprinkler: PlacedBuilding in sprinklers:
			var gap: Vector2i = (plot.origin - sprinkler.origin).abs()
			if maxi(gap.x, gap.y) <= sprinkler.data.spray_radius:
				covered = true
				break
		if covered:
			plot.wet_time_left = PlacedBuilding.WET_HOLD
		else:
			plot.wet_time_left = maxf(0.0, plot.wet_time_left - dt)
			if plot.wet_time_left == 0.0:
				plot.wet_seen = false


## Hace crecer los árboles y rebrotar los tocones `dt` segundos, y cada `ROCK_SPAWN_TIME` hace aparecer
## una roca en una casilla libre al azar dentro de `bounds` (si hay menos de `MAX_ROCKS`). Lo llama `Simulation`.
func step_nature(dt: float) -> void:
	_step_watering(dt)
	for cell: Vector2i in nature:
		var state: NatureState = nature[cell]
		# Abono (sesión 48): solo se busca la parcela de lo que aún crece (o de la palmera que cuenta para dar fruto).
		var plot: PlacedBuilding = null
		if (state.kind == NatureState.Kind.TREE or state.is_mat()) and (state.stage != NatureState.Stage.MATURE or state.is_palm()):
			plot = plot_at(cell)
		var fertilized: bool = plot != null and plot.fertilizer_charges > 0
		var speed: float = PlacedBuilding.FERTILIZER_SPEED if fertilized else 1.0
		if plot != null and plot.wet_time_left > 0.0:
			speed *= PlacedBuilding.WATERED_SPEED   # regada (sesión 53)
		if state.grow(dt * speed):
			nature_changed.emit(cell)
			if fertilized and state.stage == NatureState.Stage.MATURE:   # ha madurado o ha dado fruto: gasta una carga
				plot.fertilizer_charges -= 1
				fertilizer_changed.emit(plot.id)
	if not bounds.has_area():
		return
	if spawn_sticks:
		_sticks_timer += dt
		if _sticks_timer + 0.0001 >= STICKS_SPAWN_TIME:
			_sticks_timer = 0.0
			if sticks_count() < MAX_STICKS:
				var stick_cell: Vector2i = _random_free_cell()
				if stick_cell != Vector2i(-1, -1):
					add_sticks(stick_cell)
	_rock_timer += dt
	if _rock_timer + 0.0001 < ROCK_SPAWN_TIME:
		return
	_rock_timer = 0.0
	if rock_count() >= MAX_ROCKS:
		return
	var rock_cell: Vector2i = _random_free_cell()
	if rock_cell != Vector2i(-1, -1):
		add_rock(rock_cell)


# --- Vetas (B3.7, D-090) ---

## Pone una veta de 3×3 con su esquina en `origin`. Devuelve false si alguna casilla tiene una
## construcción, algo natural u otra veta.
func add_vein(data: VeinData, origin: Vector2i) -> bool:
	if data == null:
		return false
	var cells: Array[Vector2i] = vein_cells(origin)
	for cell: Vector2i in cells:
		if not _is_free_ground(cell):
			return false
	veins[origin] = data
	for cell: Vector2i in cells:
		_vein_cells[cell] = origin
	vein_added.emit(origin)
	return true


# --- Agua (B3.7, D-094) ---

## Añade agua que corre hacia `flow` (p. ej. Vector2i(0, 1): hacia el sur) en las casillas libres de
## `cells` (las ocupadas por construcciones, naturaleza o vetas se saltan). Devuelve cuántas añadió.
func add_water(cells: Array[Vector2i], flow: Vector2i) -> int:
	var added: int = 0
	for cell: Vector2i in cells:
		if not _is_free_ground(cell):
			continue
		water[cell] = flow
		added += 1
	if added > 0:
		water_changed.emit()
	return added


## ¿Hay agua en esa casilla?
func is_water(cell: Vector2i) -> bool:
	return water.has(cell)


## Veta que cubre esa casilla, o null.
func vein_at(cell: Vector2i) -> VeinData:
	if not _vein_cells.has(cell):
		return null
	return veins[_vein_cells[cell]]


## ¿Es esa casilla del BORDE de una veta? (las 8 que admiten la cabeza de un extractor; la central, no)
func is_vein_edge(cell: Vector2i) -> bool:
	if not _vein_cells.has(cell):
		return false
	return cell - _vein_cells[cell] != Vector2i(1, 1)


## Las 9 casillas de una veta con esquina en `origin`.
static func vein_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in VeinData.SIZE:
		for y: int in VeinData.SIZE:
			cells.append(origin + Vector2i(x, y))
	return cells


## Casillas en las que no crece el césped 3D (C5.6): las de las construcciones y las de las estructuras por reparar,
## menos las barandillas (van sobre la hierba, César).
func grass_blocked_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = grid.occupied_cells()
	for cell: Vector2i in _repair_cells:
		if repair_sites[_repair_cells[cell]].data.purpose != FenceBuilder.PURPOSE:
			cells.append(cell)
	return cells


# --- Estructuras por reparar (C4, D-115) ---

## Pone una estructura por reparar, sin nada entregado. Devuelve la estructura, o null si alguna de sus
## casillas no está libre (construcción, naturaleza, veta, agua u otra estructura).
func add_repair_site(data: RepairSiteData, origin: Vector2i, rotation: int = 0) -> RepairSite:
	if data == null:
		return null
	var site := RepairSite.new(data, origin, rotation)
	return site if _add_repair_site(site) else null


func _add_repair_site(site: RepairSite) -> bool:
	if repair_sites.has(site.origin):
		return false
	var cells: Array[Vector2i] = site.cells()
	# La barandilla va justo en el filo, en casillas que cuentan como empinadas (tocan el acantilado): basta con que
	# sean tierra y estén libres (C5.6b). La escala y su contrafuerte, igual: van sobre la pared. La pasarela del vado va
	# sobre el río (sesión 29): también vale el agua.
	var fence: bool = site.data.purpose == FenceBuilder.PURPOSE or site.data.purpose == LadderBuilder.PURPOSE
	# El embarcadero (sesión 29) sale de sus casillas `E` del plano (que tapan la tierra) hacia el río y el mar.
	var bridge: bool = site.data.purpose == BridgeBuilder.PURPOSE
	var dock: bool = site.data.purpose == DockBuilder.PURPOSE
	for cell: Vector2i in cells:
		var ok: bool
		if dock:
			ok = _is_bridge_ground(cell, true, DockBuilder.DOCK_CHAR)
		elif bridge:
			ok = _is_bridge_ground(cell)
		else:
			ok = _is_fence_ground(cell) if fence else _is_free_ground(cell)
		if not ok:
			return false
	repair_sites[site.origin] = site
	for cell: Vector2i in cells:
		_repair_cells[cell] = site.origin
	repair_site_added.emit(site.origin)
	return true


## Estructura por reparar que ocupa esa casilla, o null.
func repair_site_at(cell: Vector2i) -> RepairSite:
	if not _repair_cells.has(cell):
		return null
	return repair_sites[_repair_cells[cell]]


## Entrega a la pieza `piece_index` de la estructura que ocupa `cell` lo que le falte y haya en `from`.
## Devuelve cuántas unidades entregó (0 = nada). Avisa con `repair_changed` y, si con esto queda
## completa, con `repair_completed` (una sola vez).
func deliver_repair(cell: Vector2i, piece_index: int, from: Inventory) -> int:
	var site: RepairSite = repair_site_at(cell)
	if site == null or site.is_complete():
		return 0
	var given: int = site.deliver(piece_index, from)
	if given > 0:
		repair_changed.emit(site.origin, piece_index)
		if site.is_complete():
			site.light_on_complete()   # el candil se enciende solo la primera vez (D-188)
			repair_completed.emit(site.origin)
	return given


## Abre o cierra la pieza `piece_index` de la estructura que ocupa `cell` (solo si es de las que se abren y está
## completa). Avisa con `repair_toggled`. Devuelve false si no se pudo.
func toggle_repair_piece(cell: Vector2i, piece_index: int) -> bool:
	var site: RepairSite = repair_site_at(cell)
	if site == null or not site.can_toggle(piece_index):
		return false
	site.opened[piece_index] = not site.opened[piece_index]
	repair_toggled.emit(site.origin, piece_index)
	return true


## Enciende o apaga la luz `light_index` de la estructura que ocupa `cell` (solo con la estructura completa). Al
## encender, si la luz gasta combustible (`RepairLightData.fuel`), lo saca de `from` y, si no lo hay, no se enciende.
## Avisa con `repair_light_switched`. Devuelve false si no se pudo.
func switch_repair_light(cell: Vector2i, light_index: int, from: Inventory = null) -> bool:
	var site: RepairSite = repair_site_at(cell)
	if site == null or not site.can_switch_light(light_index):
		return false
	var turning_on: bool = not site.lit[light_index]
	var fuel: Dictionary[ItemData, int] = site.data.lights[light_index].fuel
	if turning_on and not fuel.is_empty():
		if from == null:
			return false
		for item: ItemData in fuel:
			if from.get_total(item) < fuel[item]:
				return false
		for item: ItemData in fuel:
			from.remove_item(item, fuel[item])
	site.lit[light_index] = turning_on
	repair_light_switched.emit(site.origin, light_index)
	return true


# --- Plano de la isla (C5.3, D-155) ---

## Barandillas del plano por poner ({"data", "origin"}, `FenceBuilder.build`).
var _layout_fences: Array[Dictionary] = []
## Escalas del plano por poner (lo mismo, `LadderBuilder.build`; C5.6b, sesión 27).
var _layout_ladders: Array[Dictionary] = []
## Pasarelas de los vados por poner (lo mismo, `BridgeBuilder.build`; C5.6b, sesión 29).
var _layout_bridges: Array[Dictionary] = []
## Embarcaderos en ruinas por poner (lo mismo, `DockBuilder.build`; sesión 29). Sin piezas en el vertical slice.
var _layout_docks: Array[Dictionary] = []

## Pone el plano de la isla: sus límites pasan a ser los del plano y su agua (ríos, lago, remanso, pozas) se
## añade a la cuadrícula. La naturaleza, las vetas y lo demás del plano se ponen aparte (C5.3c).
func apply_layout(p_layout: IslandLayout) -> void:
	layout = p_layout
	_layout_fences.clear()
	_layout_ladders.clear()
	_layout_bridges.clear()
	_layout_docks.clear()
	if layout == null:
		return
	bounds = Rect2i(Vector2i.ZERO, layout.size)
	# Las barandillas del plano (C5.6b): se hacen ya, para que el guardado las encuentre; se ponen en
	# `populate_from_layout` (partida nueva) o llegan con la partida guardada.
	_layout_fences = FenceBuilder.build(self)
	_layout_ladders = LadderBuilder.build(self)
	_layout_bridges = BridgeBuilder.build(self)
	_layout_docks = DockBuilder.build(self)
	var added: bool = false
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell := Vector2i(x, y)
			var flow: Variant = layout.water_flow(cell)
			if flow != null and not water.has(cell):
				water[cell] = flow
				added = true
	if added:
		water_changed.emit()


## Altura del suelo de una construcción (pública: el fantasma de construir la usa para ponerse justo donde quedará,
## C5.3d): la de su primera casilla (todas están a la misma, salvo el agua de la
## rueda, que va al nivel de abajo igualmente).
func ground_y_for(data: BuildingData, origin: Vector2i, rotation: int) -> float:
	for cell: Vector2i in OccupancyGrid.footprint_cells(origin, data.size, rotation):
		if not water.has(cell):
			return build_height(cell)
	return ground_height(origin)


## Altura a la que va una construcción en esta casilla: la de su suelo y, en el suelo natural casi plano (sesión 31),
## la de su nivel (0, 3, 6 o 9 m, como las explanadas), así todo lo de una misma altura se une.
func build_height(cell: Vector2i) -> float:
	if layout != null and layout.is_natural_build(cell):
		return layout.build_height(cell)
	return ground_height(cell)


## Altura del suelo de una casilla (m): 0 abajo, `IslandLayout.LEVEL_HEIGHT` arriba, y en la ladera la que
## tenga en ese punto. En el agua, la de su superficie (lo que se pone encima, como la rueda, va ahí). Sin
## plano, siempre 0.
func ground_height(cell: Vector2i) -> float:
	if layout == null:
		return 0.0
	match layout.ground(cell):
		IslandLayout.Ground.WATER:
			return IslandLayout.LEVEL_HEIGHT if layout.level(cell) == IslandLayout.HIGH_LEVEL else 0.0
		IslandLayout.Ground.SEA:
			return 0.0
	return layout.surface_height(cell)   # la del terreno dibujado: nada flota ni queda enterrado


## Pone en la isla lo que dice su plano (C5.3c), para una PARTIDA NUEVA (al cargar, todo viene del guardado):
## árboles maduros en las arboledas (`T`) y los salvajes (`t`) (no en casillas demasiado empinadas), la veta de malaquita (`M`, su esquina es la
## casilla `M` de arriba a la izquierda), la veta de piedra (`S`, igual; C5.7, sesión 58) y el refugio (`R`, por
## reparar, C5.5). El portal llega después (C6). Devuelve cuántos árboles ha puesto.
func populate_from_layout() -> int:
	if layout == null:
		return 0
	var malachite: VeinData = Content.find_vein(&"malachite_vein")
	for vein_origin: Vector2i in _block_origins(layout.cells_of("M")):
		if not add_vein(malachite, vein_origin):
			push_warning("IslandState: la veta del plano en %s no cabe" % vein_origin)
	var stone_vein: VeinData = Content.find_vein(&"stone_vein")
	for vein_origin: Vector2i in _block_origins(layout.cells_of("S")):
		if not add_vein(stone_vein, vein_origin):
			push_warning("IslandState: la veta de piedra del plano en %s no cabe" % vein_origin)
	var shelter: RepairSiteData = Content.find_repair_site(&"shelter")
	for shelter_origin: Vector2i in _block_origins(layout.cells_of("R")):
		if add_repair_site(shelter, shelter_origin) == null:
			push_warning("IslandState: el refugio del plano en %s no cabe" % shelter_origin)
	for fence: Dictionary in _layout_fences:
		if add_repair_site(fence["data"], fence["origin"]) == null:
			push_warning("IslandState: la barandilla %s del plano no cabe" % fence["data"].id)
	for ladder: Dictionary in _layout_ladders:
		if add_repair_site(ladder["data"], ladder["origin"]) == null:
			push_warning("IslandState: la escala %s del plano no cabe" % ladder["data"].id)
	for bridge: Dictionary in _layout_bridges:
		if add_repair_site(bridge["data"], bridge["origin"]) == null:
			push_warning("IslandState: la pasarela %s del plano no cabe" % bridge["data"].id)
	for dock: Dictionary in _layout_docks:
		if add_repair_site(dock["data"], dock["origin"]) == null:
			push_warning("IslandState: el embarcadero %s del plano no cabe" % dock["data"].id)
	var trees: int = 0
	for ch: String in ["T", "t"]:
		for cell: Vector2i in layout.cells_of(ch):
			if add_tree(cell):
				trees += 1
	_wild_esparto_pending = true   # las matas de esparto, cuando el terreno diga dónde hay césped (`set_lawn`)
	place_layout_rush()
	place_wild_palms()   # después del embarcadero y las demás reparaciones: se apartan de ellas
	return trees


## Esquinas de los bloques de un objeto del plano: las casillas que no tienen otra igual a su izquierda ni
## encima (una veta de 3 × 3 da una sola).
static func _block_origins(cells: Array[Vector2i]) -> Array[Vector2i]:
	var marked: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		marked[cell] = true
	var result: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if not marked.has(cell + Vector2i.LEFT) and not marked.has(cell + Vector2i.UP):
			result.append(cell)
	return result
