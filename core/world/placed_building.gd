class_name PlacedBuilding
extends RefCounted
## Una construcción concreta colocada en una isla (ESTADO, D-046). Su tipo es un `BuildingData`
## (contenido); aquí solo va lo que cambia en la partida: dónde está, cómo está girada y, si es
## máquina, qué tiene dentro y cuánto lleva del ciclo. El nodo que la muestra en pantalla vendrá en B2.4.

## Id único dentro de su isla (> 0). Es el mismo que usa la cuadrícula de ocupación.
var id: int
## Tipo de construcción.
var data: BuildingData
## Casilla de origen de la huella girada (ver `OccupancyGrid`).
var origin: Vector2i
## Cuartos de vuelta (0–3), sentido horario visto desde arriba.
var rotation: int
## Reflejada de norte a sur (tecla F en el modo construcción; ver `PortData`).
var flipped: bool
## Altura del suelo donde está (m; C5.3b): 0 abajo, 6 en la parte alta de Isla Alba. La pone `IslandState` al
## colocarla, soltarla o cargarla, a partir de su plano; no se guarda (sale del plano).
var ground_y: float = 0.0
## Solo cajas logísticas (D-093; C2b): combinación de entrada y salida (0–8, ver `BuildingData.ports_for`; tecla F).
var output_turn: int = 0
## Solo máquinas: entrada (admite los ingredientes de la receta) y salida (solo se saca).
## Almacenes: todo lo que guardan está en `output` (se mete y se saca de ahí).
var input: Inventory = null
var output: Inventory = null
## Solo máquinas: segundos que lleva el ciclo actual. Lo hace avanzar `Simulation` (B2.3b).
var progress: float = 0.0
## Solo cintas: ítems encima, del más adelantado (índice 0) al último, y su avance en la casilla
## (0 = acaba de entrar por detrás, 1 = listo para salir por delante). Los mueve `Simulation`.
var belt_items: Array[ItemData] = []
var belt_progress: Array[float] = []
## Lo que el ítem de delante se pasó del final en el último paso (en fracción de casilla). Al pasar a
## otra cinta empieza ahí, no en 0, para no perder ese trocito de tiempo en cada unión. No se guarda.
var belt_overflow: float = 0.0
## Solo cintas (C2b, D-118): lado SIN girar por el que entró cada ítem (`PortData.PortSide`; SOUTH = por
## detrás, EAST u WEST = por un costado). Lo usa la vista para dibujar la curva. No se guarda: al cargar,
## todos cuentan como entrados por detrás.
var belt_entries: Array[int] = []
## Solo cintas: hasta dónde quería llegar cada ítem en el último paso, sin el tope del de delante. Si el de
## delante sale en ese mismo paso, los de detrás recuperan lo que les frenó (ver `take_output`).
var _belt_wanted: Array[float] = []
## Margen para comparar avances (0,05 × 7 no da exactamente 0,35 con decimales).
const BELT_EPSILON: float = 0.0001
## Solo cintas con varias salidas o varias entradas: a qué conexión le toca (reparto por turnos, D-118).
## No se guardan.
var out_turn: int = 0
var in_turn: int = 0
## Conexiones que salen de aquí y que entran aquí (las rellena `IslandState` al recalcularlas; no se
## guardan). Guardarlas en la construcción ahorra buscarlas en cada paso (rendimiento, C2b). No modificar.
var links_out: Array = []
var links_in: Array = []
## Solo taladores: casillas del área, calculadas una vez (la construcción no se mueve; B2.9).
## Talador (sesión 32, César): qué cosecha, para que por la salida no salgan cosas mezcladas. HARVEST_WOOD tala los
## árboles maduros de su área; HARVEST_FIBER, las matas de esparto maduras. Se elige en su ventana y se guarda.
const HARVEST_WOOD: StringName = &"wood"
const HARVEST_FIBER: StringName = &"fiber"
var harvest_target: StringName = HARVEST_WOOD
var _harvest_cells: Array[Vector2i] = []

## Solo extractores: ítem de la veta que tiene debajo la cabeza (lo pone `IslandState` al colocar o
## cargar; no se guarda) y el diccionario {ítem: 1} preparado una vez para no crearlo en cada paso.
var vein_item: ItemData = null
var vein_output: Dictionary[ItemData, int] = {}

## Solo generadores: fusible saltado. Una red está cortada si alguno de sus generadores lo tiene (D-068).
var fuse_tripped: bool = false


func _init(p_id: int, p_data: BuildingData, p_origin: Vector2i, p_rotation: int = 0, p_flipped: bool = false,
		p_turn: int = 0) -> void:
	id = p_id
	data = p_data
	origin = p_origin
	rotation = posmod(p_rotation, 4)
	flipped = p_flipped
	if data.output_turns:
		output_turn = posmod(p_turn, BuildingData.TURN_COUNT)
	if data.recipe != null:
		# Una casilla por ingrediente y otra por producto.
		var accepted: Array[ItemData] = []
		accepted.assign(data.recipe.inputs.keys())
		var any_item: Array[ItemData] = []
		input = Inventory.new(maxi(accepted.size(), 1), accepted)
		input.slot_items = accepted.duplicate()   # cada casilla, para su ingrediente (sesión 28)
		output = Inventory.new(maxi(data.recipe.outputs.size(), 1), any_item, false)
	elif is_harvester() or is_extractor():
		# Talador y extractor solo tienen salida: ahí dejan lo que sacan hasta que la cinta se lo lleva.
		var any_item: Array[ItemData] = []
		output = Inventory.new(1, any_item, false)
	elif is_storage():
		# Almacén (arcón o caja logística): admite cualquier ítem.
		var any_item: Array[ItemData] = []
		output = Inventory.new(data.storage_slots, any_item, true)


## Se ha movido a otro sitio (C2.5): olvida lo que dependía de dónde estaba.
func moved() -> void:
	_harvest_cells.clear()


## Todo lo que lleva dentro: entrada, salida o almacén, e ítems encima si es una cinta (C2.1).
func get_contents() -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = {}
	for inventory: Inventory in [input, output]:
		if inventory == null:
			continue
		for stack: ItemStack in inventory.slots:
			if stack != null:
				result[stack.item] = result.get(stack.item, 0) + stack.amount
	for item: ItemData in belt_items:
		if item != null:
			result[item] = result.get(item, 0) + 1
	return result


## Lo que devuelve al desmontarla (C2.1, D-089): su coste entero más lo que lleva dentro.
func get_refund() -> Dictionary[ItemData, int]:
	var result: Dictionary[ItemData, int] = get_contents()
	for item: ItemData in data.cost:
		result[item] = result.get(item, 0) + data.cost[item]
	return result


## Puertos de esta construcción, con la salida girada si es una caja logística (usar siempre esto en
## lugar de `data.ports`).
func get_ports() -> Array[PortData]:
	return data.ports_for(output_turn)


## Puertos de los costados de las cintas (C2b, D-118), en la casilla (0, 0) sin girar: entrada y salida
## al este y al oeste. Son «flexibles»: un costado solo se conecta con un puerto FIJO de enfrente (el
## frente o la trasera de otra cinta, o el puerto de una máquina), y eso decide si entra o sale. Dos
## costados nunca se conectan entre sí, así que dos cintas paralelas no se mezclan.
static var _belt_side_ports: Array[PortData] = []


static func belt_side_ports() -> Array[PortData]:
	if _belt_side_ports.is_empty():
		for kind: PortData.Kind in [PortData.Kind.INPUT, PortData.Kind.OUTPUT]:
			for side: PortData.PortSide in [PortData.PortSide.EAST, PortData.PortSide.WEST]:
				var port := PortData.new()
				port.kind = kind
				port.side = side
				_belt_side_ports.append(port)
	return _belt_side_ports


## Salida por la trasera de una cinta (C2b): solo la usa `IslandState` cuando dos cintas quedan trasera
## con trasera y una de ellas recibe algo (p. ej. la cinta de un cruce que mira hacia uno de sus lados).
static var _belt_back_output: PortData = null


static func belt_back_output_port() -> PortData:
	if _belt_back_output == null:
		_belt_back_output = PortData.new()
		_belt_back_output.kind = PortData.Kind.OUTPUT
		_belt_back_output.side = PortData.PortSide.SOUTH
	return _belt_back_output


## Puertos flexibles de esta construcción: los costados si es una cinta; ninguno si no.
func get_flexible_ports() -> Array[PortData]:
	if is_belt():
		return belt_side_ports()
	var none: Array[PortData] = []
	return none


## ¿Es un almacén? (arcón o caja logística, D-093)
func is_storage() -> bool:
	return data.storage_slots > 0


## ¿Es una máquina (tiene receta)?
func is_machine() -> bool:
	return data.recipe != null


## ¿Es un banco de trabajo? (fabrica a mano desde su ventana, C1.5)
func is_workbench() -> bool:
	return not data.crafting_recipes.is_empty()


## ¿Es una cinta?
func is_belt() -> bool:
	return data.belt_speed > 0.0


## ¿Es un extractor? (saca el ítem de la veta que tiene debajo, B3.7)
func is_extractor() -> bool:
	return data.extract_time > 0.0


## Solo extractores: fija el ítem de la veta de debajo (null = sin veta: no trabaja).
func set_vein_item(item: ItemData) -> void:
	vein_item = item
	vein_output.clear()
	if item != null:
		vein_output[item] = 1


## Casilla de la cuadrícula donde queda la cabeza de un extractor colocado así.
static func head_cell_for(p_data: BuildingData, p_origin: Vector2i, p_rotation: int) -> Vector2i:
	return OccupancyGrid.local_to_cell(p_origin, p_data.size, p_rotation, p_data.vein_cell)


## ¿Es un talador?
func is_harvester() -> bool:
	return data.harvest_area.x > 0 and data.harvest_area.y > 0


## Solo taladores: casillas del área que tala, delante de la construcción según su giro.
func get_harvest_cells() -> Array[Vector2i]:
	if _harvest_cells.is_empty():
		_harvest_cells = harvest_cells_for(data, origin, rotation)
	return _harvest_cells


## Casillas del área de tala de un tipo de construcción colocado en `p_origin` con `p_rotation`
## (también la usa el fantasma del modo construcción). El área queda centrada a lo ancho de la huella y
## pegada por delante (sin girar, "delante" es el norte: filas locales negativas). Vale para el talador de
## 3×1 (área justo delante de sus tres casillas) y para uno de 1×1 (área centrada). Gira igual que los
## puertos, con `OccupancyGrid.local_to_cell()`.
static func harvest_cells_for(p_data: BuildingData, p_origin: Vector2i, p_rotation: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var w: int = p_data.harvest_area.x
	var h: int = p_data.harvest_area.y
	var left: int = floori((p_data.size.x - w) / 2.0)
	for dx: int in w:
		for dy: int in h:
			var local: Vector2i = Vector2i(left + dx, -1 - dy)
			cells.append(OccupancyGrid.local_to_cell(p_origin, p_data.size, p_rotation, local))
	return cells


## ¿Cabe en la salida todo esto? Camino rápido para un solo tipo de ítem (lo normal), sin copias:
## suma el hueco de las pilas de ese ítem y de las casillas vacías. Con varios tipos usa
## `Inventory.can_add_all()`, que simula sobre una copia y es exacto (B2.9).
func output_fits(items: Dictionary[ItemData, int]) -> bool:
	if items.size() != 1:
		return output.can_add_all(items)
	var item: ItemData = items.keys()[0]
	var needed: int = items[item]
	for stack: ItemStack in output.slots:
		if stack == null:
			needed -= item.max_stack
		elif stack.item == item:
			needed -= stack.space_left()
		if needed <= 0:
			return true
	return needed <= 0


# --- Logística (B2.5): lo usa `Simulation` con las conexiones de `IslandState` ---

## ¿Puede recibir ahora `item` por su puerto de entrada `port`?
## Máquina: lo acepta su receta y cabe. Cinta: hay hueco a la entrada.
func can_accept(item: ItemData, port: PortData) -> bool:
	if port.item_filter != null and port.item_filter != item:
		return false
	if is_belt():
		if belt_items.size() >= data.belt_capacity:
			return false
		return belt_items.is_empty() or belt_progress[belt_progress.size() - 1] >= _belt_spacing() - BELT_EPSILON
	if is_machine():
		if not input.accepted_items.is_empty() and not input.accepted_items.has(item):
			return false
		var one: Dictionary[ItemData, int] = {item: 1}
		return input.can_add_all(one)
	if is_storage():
		var unit: Dictionary[ItemData, int] = {item: 1}
		return output.can_add_all(unit)
	return false


## Recibe una unidad de `item`. Llamar solo si `can_accept()` dio true.
## Cinta: el ítem entra en `start` (lo que se pasó en la cinta anterior), sin acercarse al de delante.
## `entry`: lado sin girar por el que entra (`PortData.PortSide`; por defecto, por detrás).
func accept(item: ItemData, start: float = 0.0, entry: int = PortData.PortSide.SOUTH) -> void:
	if is_belt():
		var max_start: float = 1.0
		if not belt_progress.is_empty():
			max_start = belt_progress[belt_progress.size() - 1] - _belt_spacing()
		belt_items.append(item)
		belt_progress.append(clampf(start, 0.0, maxf(max_start, 0.0)))
		belt_entries.append(entry)
		_belt_wanted.append(belt_progress[belt_progress.size() - 1])
	elif is_machine():
		input.add_item(item, 1)
	elif is_storage():
		output.add_item(item, 1)


## Ítem que puede salir ahora por el puerto de salida `port`, o null si ninguno.
## Máquina: el primero de la salida que pase el filtro del puerto. Cinta: el de delante, si ha llegado al final.
func peek_output(port: PortData) -> ItemData:
	if is_belt():
		if not belt_items.is_empty() and belt_progress[0] >= 1.0 - BELT_EPSILON:
			return belt_items[0]
		return null
	if output != null:
		for stack: ItemStack in output.slots:
			if stack != null and (port.item_filter == null or stack.item == port.item_filter):
				return stack.item
	return null


## Entrega una unidad de `item` (la que dio `peek_output()`).
func take_output(item: ItemData) -> void:
	if is_belt():
		belt_items.remove_at(0)
		belt_progress.remove_at(0)
		belt_entries.remove_at(0)
		belt_overflow = 0.0
		# Los de detrás se pararon en este paso detrás del que acaba de salir: avanzan lo que les faltó (sesión 28,
		# César: con 3 por casilla se perdía un paso en cada salida y la cinta llena no llegaba a 90/min).
		if _belt_wanted.size() == belt_progress.size() + 1:
			_belt_wanted.remove_at(0)
			var limit: float = 1.0
			for i: int in belt_progress.size():
				belt_progress[i] = maxf(belt_progress[i], minf(_belt_wanted[i], limit))
				limit = belt_progress[i] - _belt_spacing()
		_belt_wanted.clear()
	elif output != null:
		output.remove_item(item, 1)


## Avanza los ítems de la cinta `dt` segundos. Ninguno adelanta al de delante (separación mínima)
## ni pasa del final (1,0): si el destino está lleno, la cinta se para y se llena hacia atrás.
func advance_belt(dt: float) -> void:
	belt_overflow = 0.0
	# Solo cuenta si el de delante llega al final en este paso (si ya estaba parado allí, no se pasa).
	if not belt_progress.is_empty() and belt_progress[0] < 1.0 - BELT_EPSILON:
		belt_overflow = maxf(0.0, belt_progress[0] + data.belt_speed * dt - 1.0)
	_belt_wanted.clear()
	for value: float in belt_progress:
		_belt_wanted.append(value + data.belt_speed * dt)
	belt_progress = predict_belt_progress(dt)


## Avance que tendrían los ítems de la cinta dentro de `dt` segundos, con las mismas reglas que
## `advance_belt`, pero SIN cambiar los datos. La vista lo usa para dibujarlos suaves entre pasos.
## `front_limit`: hasta dónde puede llegar el de delante (la vista deja que asome por la salida).
func predict_belt_progress(dt: float, front_limit: float = 1.0) -> Array[float]:
	var result: Array[float] = []
	var limit: float = front_limit
	for i: int in belt_items.size():
		var current: float = belt_progress[i]
		var value: float = maxf(current, minf(current + data.belt_speed * dt, limit))
		result.append(value)
		limit = value - _belt_spacing()
	return result


## Ritmo por minuto trabajando sin parar (sesión 25, César), sin contar esperas (falta de entrada, salida llena o
## sin energía): {"in": {ItemData: float}, "out": {ItemData: float}, "approx": bool}.
## - Máquina: su receta × 60 / la duración del ciclo.
## - Extractor: 1 ítem de su veta cada `extract_time`.
## - Talador (`approx`): la madera de los árboles de su área al ritmo al que rebrotan (cada uno da TREE_WOOD cada
##   ciclo de tocón a maduro, más lo que tarda en talarlo), sin pasar de un árbol por `harvest_time`. Con `island`
##   cuenta los árboles que hay ahora; sin ella, el área llena. Si cosecha fibra (sesión 32), lo mismo con las matas
##   de esparto (ESPARTO_FIBER cada ESPARTO_GROW_TIME).
## Las cintas, con `belt_rate_per_minute()`. Lo demás (almacenes, postes, generadores), vacío.
func rates_per_minute(island: IslandState = null) -> Dictionary:
	var inputs: Dictionary = {}
	var outputs: Dictionary = {}
	var approx: bool = false
	if is_machine() and data.recipe.duration > 0.0:
		var cycles: float = 60.0 / data.recipe.duration
		for item: ItemData in data.recipe.inputs:
			inputs[item] = data.recipe.inputs[item] * cycles
		for item: ItemData in data.recipe.outputs:
			outputs[item] = data.recipe.outputs[item] * cycles
	elif is_extractor() and vein_item != null:
		outputs[vein_item] = 60.0 / data.extract_time
	elif is_harvester() and data.harvest_time > 0.0:
		var fiber: bool = harvest_target == HARVEST_FIBER
		var kind: NatureState.Kind = NatureState.Kind.ESPARTO if fiber else NatureState.Kind.TREE
		var plants: int = data.harvest_area.x * data.harvest_area.y
		if island != null:
			plants = 0
			for cell: Vector2i in get_harvest_cells():
				var state: NatureState = island.nature.get(cell, null)
				if state != null and state.kind == kind:
					plants += 1
		var regrow: float = float(NatureState.Stage.MATURE - NatureState.Stage.STUMP) * NatureState.STAGE_TIME
		var each: int = IslandState.TREE_WOOD
		if fiber:
			regrow = NatureState.ESPARTO_GROW_TIME
			each = IslandState.ESPARTO_FIBER
		var per_minute: float = minf(plants * each * 60.0 / (regrow + data.harvest_time), each * 60.0 / data.harvest_time)
		var product: ItemData = Content.find_item(harvest_target)
		if product != null and per_minute > 0.0:
			outputs[product] = per_minute
			approx = true
	return {"in": inputs, "out": outputs, "approx": approx}


## Solo cintas: ítems por minuto que caben que pasen (velocidad × ítems por casilla).
func belt_rate_per_minute() -> float:
	return data.belt_speed * data.belt_capacity * 60.0


## Solo cintas: dónde empieza un ítem que entra y estaba esperando (en la salida de una máquina o al final de otra
## cinta parada). El hueco se abrió durante el paso, cuando el último pasó de la separación mínima, así que entra
## lo que habría avanzado desde entonces (como mucho, un paso). Vacía: al principio.
func belt_entry_slack() -> float:
	if belt_progress.is_empty():
		return 0.0
	return clampf(belt_progress[belt_progress.size() - 1] - _belt_spacing(), 0.0, data.belt_speed * Simulation.TICK)


## Distancia mínima entre dos ítems de la cinta (en fracción de casilla).
func _belt_spacing() -> float:
	return 1.0 / data.belt_capacity


## Estado → datos simples para el guardado (JSON). El tipo se guarda por id ("crusher").
func to_data() -> Dictionary:
	var result: Dictionary = {
		"id": id,
		"type": String(data.id),
		"x": origin.x,
		"y": origin.y,
		"r": rotation,
		"flip": flipped,
	}
	if data.output_turns:
		result["turn"] = output_turn
	if is_machine():
		result["in"] = input.to_data()
	if output != null:
		result["out"] = output.to_data()
		result["progress"] = progress
	if is_harvester():
		result["target"] = String(harvest_target)
	if data.power > 0.0:
		result["fuse"] = fuse_tripped
	if is_belt():
		var items: Array = []
		for i: int in belt_items.size():
			items.append({"id": String(belt_items[i].id), "p": belt_progress[i]})
		result["belt"] = items
	return result


## Datos del guardado → construcción nueva. Devuelve null (con aviso) si el tipo no existe o faltan datos.
static func from_data(entry: Dictionary) -> PlacedBuilding:
	for key: String in ["id", "x", "y"]:
		if not (entry.get(key) is float or entry.get(key) is int):
			push_warning("PlacedBuilding: falta '%s' en el guardado: %s" % [key, str(entry)])
			return null
	var building_data: BuildingData = Content.find_building(StringName(str(entry.get("type", ""))))
	if building_data == null:
		push_warning("PlacedBuilding: tipo de construcción desconocido: '%s'" % entry.get("type", ""))
		return null
	var placed := PlacedBuilding.new(int(entry["id"]), building_data,
			Vector2i(int(entry["x"]), int(entry["y"])), int(entry.get("r", 0)), entry.get("flip", false) == true,
			int(entry.get("turn", 0)))
	if placed.is_machine():
		placed.input.load_data(_as_array(entry.get("in")))
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, building_data.recipe.duration)
	elif placed.is_harvester():
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, building_data.harvest_time)
		if str(entry.get("target", "")) == String(HARVEST_FIBER):
			placed.harvest_target = HARVEST_FIBER
	elif placed.is_extractor():
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, building_data.extract_time)
	elif placed.is_storage():
		placed.output.load_data(_as_array(entry.get("out")))
	placed.fuse_tripped = entry.get("fuse", false) == true
	if placed.is_belt():
		for belt_entry: Variant in _as_array(entry.get("belt")):
			if not belt_entry is Dictionary or placed.belt_items.size() >= building_data.belt_capacity:
				continue
			var item: ItemData = Content.find_item(StringName(str(belt_entry.get("id", ""))))
			if item == null:
				push_warning("PlacedBuilding: ítem desconocido en una cinta: '%s'" % belt_entry.get("id", ""))
				continue
			placed.belt_items.append(item)
			placed.belt_progress.append(clampf(float(belt_entry.get("p", 0.0)), 0.0, 1.0))
			placed.belt_entries.append(PortData.PortSide.SOUTH)
	return placed


static func _as_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []
