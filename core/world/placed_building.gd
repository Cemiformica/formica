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
## Solo cintas que juntan (cruce con más de una entrada; sesión 33, D-241): **cola por boca**. Cada entrada guarda
## un ítem dentro del cruce, en su brazo, aunque no le toque entrar, para que las bocas no se vean vacías. Clave: lado
## SIN girar por el que entró (`PortData.PortSide`); valor: {"item": ItemData, "p": avance en su brazo (0 = borde)}.
## El ítem avanza hasta `belt_merge_point()` y espera ahí a que le toque pasar a la cola de la cinta (por turnos entre
## las bocas, con `in_turn`). Se guarda.
var belt_mouths: Dictionary[int, Dictionary] = {}
## Solo cintas que dividen (cruce con más de una salida; sesión 33, César): **cola por salida**. Cada salida tiene su
## brazo con su propia cola: al pasar el punto de reparto (`belt_wait_point()`), el de delante de la cola se va al
## brazo de la salida a la que le toca, aunque esa salida esté llena, y espera allí. Así, con todo lleno, se ve un
## ítem en cada brazo. Clave: lado SIN girar de la salida; valor: [{"item", "p" (avance en la casilla, de la
## entrada a la salida), "e" (lado sin girar por el que entró), "w" (adonde quería llegar en el último paso),
## "o" (lo que se pasó del final en el último paso)}], del de delante al último. Se guarda (sin "w" ni "o").
var belt_exits: Dictionary[int, Array] = {}
## Solo cintas con varias salidas o varias entradas: a qué conexión le toca (reparto por turnos, D-118). `in_turn`
## es, desde la sesión 33, el lado sin girar de la boca a la que le toca pasar (D-241). No se guardan.
var out_turn: int = 0
var in_turn: int = 0
## Máquinas: la receta que hace ahora (sesión 47). Casi siempre `data.recipe`; con varias (`data.recipes`) se elige en la
## ventana y se guarda.
var recipe: RecipeData = null
## Conexiones que salen de aquí y que entran aquí (las rellena `IslandState` al recalcularlas; no se
## guardan). Guardarlas en la construcción ahorra buscarlas en cada paso (rendimiento, C2b). No modificar.
var links_out: Array = []
var links_in: Array = []
## Solo taladores: casillas del área, calculadas una vez (la construcción no se mueve; B2.9).
## Talador (sesión 32, César): qué cosecha, para que por la salida no salgan cosas mezcladas. HARVEST_WOOD tala los
## árboles maduros de su área; HARVEST_FIBER, las matas de esparto maduras; HARVEST_RUSH (sesión 46, D-328), las matas de
## juncos maduras. Se elige en su ventana y se guarda. El valor es el id del ítem que sale por la salida.
const HARVEST_WOOD: StringName = &"wood"
const HARVEST_FIBER: StringName = &"fiber"
const HARVEST_RUSH: StringName = &"rush"
var harvest_target: StringName = HARVEST_WOOD
var _harvest_cells: Array[Vector2i] = []

## Solo extractores: ítem de la veta que tiene debajo la cabeza (lo pone `IslandState` al colocar o
## cargar; no se guarda) y el diccionario {ítem: 1} preparado una vez para no crearlo en cada paso.
var vein_item: ItemData = null
var vein_output: Dictionary[ItemData, int] = {}

## Solo generadores: fusible saltado. Una red está cortada si alguno de sus generadores lo tiene (D-068).
var fuse_tripped: bool = false

## Solo bombas (sesión 51): salidas de tubería conectadas ahora. Las pone `IslandState` al rehacer las redes de
## fluidos; no se guarda (sale de las tuberías).
var pump_outlets: int = 0
## Solo bombas (sesión 52, César: «el pozo sin energía no da agua»): ¿tiene energía ahora? `Simulation` lo pone en cada
## paso; sin energía (sin cable, sin generador, sobrecarga o fusible saltado) la bomba no da agua. No se guarda. Vale
## `true` hasta el primer paso de la simulación.
var pump_running: bool = true
## Con puertos de fluidos (sesión 51): cuáles tienen tubería o puerto delante, en el orden de `data.fluid_ports`. Lo pone
## `IslandState` con las redes de fluidos; no se guarda. La vista quita el tapón de los que están conectados.
var fluid_links: Array[bool] = []

## Solo parcelas de cultivo (sesión 48, abono): cargas de abono que le quedan. Lo que crece encima va `FERTILIZER_SPEED`
## veces más rápido y cada vez que algo madura (o una palmera da fruto) se gasta una. Abonar la llena (`IslandState.fertilize`).
const FERTILIZER_CHARGES: int = 3
const FERTILIZER_SPEED: float = 1.5
var fertilizer_charges: int = 0
## Solo parcelas (sesión 53, D-447): riego. Mientras un aspersor en marcha la cubre, `wet_time_left` se queda en WET_HOLD;
## sin él, baja hasta 0 (lo lleva `IslandState.step_nature`). Con tiempo de humedad, lo plantado crece WATERED_SPEED veces
## más rápido (se suma al abono: se multiplican). `wet_seen`: el chorro ya ha tocado la tierra (solo para el dibujo: la
## parcela se oscurece al primer contacto, no al encender el aspersor). No se guarda: al cargar, el aspersor la vuelve a mojar.
const WET_HOLD: float = 30.0
const WATERED_SPEED: float = 1.3
var wet_time_left: float = 0.0
var wet_seen: bool = false

## Hornos manuales (sesión 57, `BuildingData.manual_heat`): calor de 0 a 1. Sube al soplar (`blow`) y baja solo (`cool_down`).
## Por debajo de `HEAT_MIN_WORK` no funde; entre ese y `HEAT_IDEAL_FROM` funde más despacio; en la franja ideal (ancha, para
## poder alternar entre hornos, César) funde a su ritmo; por encima de `HEAT_IDEAL_TO` sigue fundiendo igual pero gasta más
## carbón (1 extra cada `OVERHEAT_BURN_TIME` segundos).
const HEAT_BLOW_RATE: float = 0.30
const HEAT_COOL_BASE: float = 0.035
const HEAT_COOL_EXTRA: float = 0.03
const HEAT_MIN_WORK: float = 0.30
const HEAT_IDEAL_FROM: float = 0.50
const HEAT_IDEAL_TO: float = 0.90
const HEAT_SLOWEST: float = 0.4
const OVERHEAT_BURN_TIME: float = 8.0
var heat: float = 0.0
## Cuándo se sopló por última vez (ms de `Time.get_ticks_msec`; sesión 57): la vista echa chispas mientras se sopla. No
## se guarda.
var last_blow_msec: int = -100000
var overheat_time: float = 0.0


func _init(p_id: int, p_data: BuildingData, p_origin: Vector2i, p_rotation: int = 0, p_flipped: bool = false,
		p_turn: int = 0) -> void:
	id = p_id
	data = p_data
	origin = p_origin
	rotation = posmod(p_rotation, 4)
	flipped = p_flipped
	if data.has_turns():
		output_turn = posmod(p_turn, data.turn_count())
	elif data.is_pipe:
		output_turn = posmod(p_turn, 3)   # tubería (sesión 51): recta o curva, ver `pipe_ends_for`
	if data.recipe != null:
		recipe = data.recipe
		# Casillas de entrada por función, iguales para todas las recetas (sesión 49, César): una para el combustible,
		# sea el que sea (`RecipeData.fuel`), y una por cada material de la receta (el 1.º, el 2.º…). Una máquina con
		# una sola entrada de material tiene una sola casilla aunque tenga varias recetas. Más una casilla por producto.
		var accepted: Array[ItemData] = []
		var material_filters: Array = []
		var fuel_filter: Array[ItemData] = []
		var output_slots: int = 1
		for option: RecipeData in selectable_recipes():
			var material_index: int = 0
			for ingredient: ItemData in option.inputs:
				if not accepted.has(ingredient):
					accepted.append(ingredient)
				if option.fuel == ingredient:
					if not fuel_filter.has(ingredient):
						fuel_filter.append(ingredient)
					# Si el combustible es lo único que lleva la receta (la hoguera: madera + madera, sesión 57), tiene también
					# su casilla de material: así la ventana enseña dos casillas, como las recetas de material + combustible.
					if option.inputs.size() > 1:
						continue
				while material_filters.size() <= material_index:
					var empty_filter: Array[ItemData] = []
					material_filters.append(empty_filter)
				var material_filter: Array[ItemData] = material_filters[material_index]
				if not material_filter.has(ingredient):
					material_filter.append(ingredient)
				material_index += 1
			output_slots = maxi(output_slots, option.outputs.size())
		var filters: Array = material_filters.duplicate()
		if not fuel_filter.is_empty():
			filters.append(fuel_filter)   # el combustible, siempre en la última casilla
		var any_item: Array[ItemData] = []
		input = Inventory.new(maxi(filters.size(), 1), accepted)
		input.slot_filters = filters
		output = Inventory.new(output_slots, any_item, false)
	elif is_harvester() or is_extractor():
		# Talador y extractor solo tienen salida: ahí dejan lo que sacan hasta que la cinta se lo lleva.
		var any_item: Array[ItemData] = []
		output = Inventory.new(1, any_item, false)
	elif is_storage():
		# Almacén (arcón o caja logística): admite cualquier ítem.
		var any_item: Array[ItemData] = []
		output = Inventory.new(data.storage_slots, any_item, true)


## Energía que da (+) o gasta (−) ahora, en puntos. Casi siempre `data.power`; una bomba gasta `pump_power` por cada
## salida de tubería conectada (sesión 51), así que su consumo cambia al conectar o quitar tuberías.
func power_draw() -> float:
	if data.pump_flow > 0.0:
		return -data.pump_power * pump_outlets
	return data.power


## Tuberías (sesión 51, César: «como las cintas»): sus dos extremos, como máscara de bits por lado de la cuadrícula
## (`1 << PortData.PortSide`). Delante, el lado al que mira (`rotation`); detrás, según `output_turn`: 0 = el lado
## contrario (recta), 1 = el de su derecha y 2 = el de su izquierda (curva). Una tubería solo se une con una vecina por
## un extremo, suyo o de la vecina: dos tramos paralelos no se tocan y uno que acaba contra otro hace una T.
func pipe_ends() -> int:
	return pipe_ends_for(rotation, output_turn) if data.is_pipe else 0


static func pipe_ends_for(p_rotation: int, turn: int) -> int:
	var front: int = posmod(p_rotation, 4)
	var back: int = (front + 2) % 4
	if turn == 1:
		back = (front + 1) % 4
	elif turn == 2:
		back = (front + 3) % 4
	return (1 << front) | (1 << back)


func has_pipe_end(side: int) -> bool:
	return (pipe_ends() & (1 << side)) != 0


## Litros por minuto que da ahora una bomba (0 si no lo es, no tiene tuberías conectadas o no tiene energía).
func pump_supply() -> float:
	return data.pump_flow * pump_outlets if data.pump_flow > 0.0 and pump_running else 0.0


## Sopla `seconds` segundos las brasas de un horno manual: sube el calor (sesión 57). Sin combustible dentro no hay
## brasas que avivar y no sube (César); tampoco sin el resto de la receta (sesión 57, César: si no, el calor subía sin
## nada que fundir). Así nunca se gasta carbón en vacío.
func blow(seconds: float) -> void:
	if data.manual_heat and has_fuel() and has_materials():
		heat = minf(heat + HEAT_BLOW_RATE * seconds, 1.0)
		last_blow_msec = Time.get_ticks_msec()


## ¿Tiene dentro todo lo que pide su receta, aparte del combustible? (sesión 57)
func has_materials() -> bool:
	if input == null or recipe == null:
		return false
	for item: ItemData in recipe.inputs:
		if item != recipe.fuel and input.get_total(item) < recipe.inputs[item]:
			return false
	return true


## ¿Tiene combustible dentro para su receta? (las que no gastan combustible, siempre)
func has_fuel() -> bool:
	if input == null or recipe == null or recipe.fuel == null:
		return true
	return input.get_total(recipe.fuel) > 0


## Enfría un horno manual `dt` segundos: baja más deprisa cuanto más caliente está (sesión 57).
func cool_down(dt: float) -> void:
	if heat > 0.0:
		heat = maxf(heat - (HEAT_COOL_BASE + HEAT_COOL_EXTRA * heat) * dt, 0.0)


## Qué fracción de su ritmo funde un horno manual con el calor de ahora: 0 si está frío, `HEAT_SLOWEST` justo al empezar
## a fundir y 1 desde el principio de la franja ideal.
func heat_speed() -> float:
	if heat < HEAT_MIN_WORK:
		return 0.0
	if heat < HEAT_IDEAL_FROM:
		return lerpf(HEAT_SLOWEST, 1.0, (heat - HEAT_MIN_WORK) / (HEAT_IDEAL_FROM - HEAT_MIN_WORK))
	return 1.0


## Las recetas que se pueden elegir: `data.recipes` o, si no hay lista, solo la de `data.recipe` (sesión 47).
func selectable_recipes() -> Array[RecipeData]:
	if not data.recipes.is_empty():
		return data.recipes
	var single: Array[RecipeData] = [data.recipe]
	return single


## Cambia la receta que hace (sesión 47): vuelve a empezar el ciclo; lo que ya hay dentro se queda donde está. Devuelve
## false si no es una de sus recetas o ya hacía esa.
func set_recipe(new_recipe: RecipeData) -> bool:
	if new_recipe == null or new_recipe == recipe or not selectable_recipes().has(new_recipe):
		return false
	recipe = new_recipe
	progress = 0.0
	return true


## Saca de la entrada lo que la receta de ahora no usa y lo devuelve (sesión 49): con las casillas compartidas, lo que
## sobró de la receta anterior ocuparía la casilla del material nuevo. Quien lo llama decide dónde va (la mochila).
func take_unusable_input() -> Dictionary[ItemData, int]:
	var taken: Dictionary[ItemData, int] = {}
	if input == null or recipe == null:
		return taken
	for item: ItemData in input.accepted_items:
		if recipe.inputs.has(item):
			continue
		var amount: int = input.get_total(item)
		if amount > 0 and input.remove_item(item, amount):
			taken[item] = amount
	return taken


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
	for side: int in belt_mouths:
		var waiting: ItemData = belt_mouths[side]["item"]
		if waiting != null:
			result[waiting] = result.get(waiting, 0) + 1
	for side: int in belt_exits:
		for leaving: Dictionary in belt_exits[side]:
			var leaving_item: ItemData = leaving["item"]
			if leaving_item != null:
				result[leaving_item] = result.get(leaving_item, 0) + 1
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
		if uses_belt_mouths():
			return not belt_mouths.has(port.side) and _belt_arm_rear(port.side) >= _belt_spacing() - BELT_EPSILON
		if belt_items.size() >= data.belt_capacity:
			return false
		if belt_items.is_empty():
			return _belt_ceiling() >= -BELT_EPSILON
		return belt_progress[belt_progress.size() - 1] >= _belt_spacing() - BELT_EPSILON
	if is_machine():
		if not input.accepted_items.is_empty() and not input.accepted_items.has(item):
			return false
		if not recipe.inputs.has(item):
			return false   # con varias recetas, solo entra lo de la que hace ahora (sesión 47)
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
	if is_belt() and uses_belt_mouths():
		var limit: float = minf(belt_merge_point(), _belt_arm_rear(entry) - _belt_spacing())
		belt_mouths[entry] = {"item": item, "p": clampf(start, 0.0, maxf(limit, 0.0))}
	elif is_belt():
		var max_start: float = _belt_ceiling()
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
		# Cinta que divide (cola por salida): el de delante del brazo de esa salida.
		if belt_exits.has(port.side) or uses_exit_arms():
			var lane: Array = belt_exits.get(port.side, [])
			if not lane.is_empty() and float(lane[0]["p"]) >= 1.0 - BELT_EPSILON:
				return lane[0]["item"]
			return null
		if not belt_items.is_empty() and belt_progress[0] >= 1.0 - BELT_EPSILON:
			return belt_items[0]
		return null
	if output != null:
		for stack: ItemStack in output.slots:
			if stack != null and (port.item_filter == null or stack.item == port.item_filter):
				return stack.item
	return null


## Entrega una unidad de `item` (la que dio `peek_output()`). `port`: la salida por la que sale (en una cinta que
## divide, de qué brazo; sin él, de la cola).
func take_output(item: ItemData, port: PortData = null) -> void:
	if is_belt() and port != null and belt_exits.has(port.side) and not (belt_exits[port.side] as Array).is_empty():
		_take_from_exit(port.side)
	elif is_belt():
		belt_items.remove_at(0)
		belt_progress.remove_at(0)
		belt_entries.remove_at(0)
		belt_overflow = 0.0
		# Los de detrás se pararon en este paso detrás del que acaba de salir: avanzan lo que les faltó (sesión 28,
		# César: con 3 por casilla se perdía un paso en cada salida y la cinta llena no llegaba a 90/min).
		if _belt_wanted.size() == belt_progress.size() + 1:
			_belt_wanted.remove_at(0)
			_recover_belt_queue()
		_belt_wanted.clear()
	elif output != null:
		output.remove_item(item, 1)


## Los de la cola que se pararon en este paso avanzan lo que les faltó, hasta donde les deja el de delante (o el
## punto de reparto y los brazos, en una cinta que divide). Necesita `_belt_wanted` al día.
func _recover_belt_queue() -> void:
	var limit: float = _belt_ceiling()
	for i: int in belt_progress.size():
		belt_progress[i] = maxf(belt_progress[i], minf(_belt_wanted[i], limit))
		limit = belt_progress[i] - _belt_spacing()


## Sale el de delante del brazo `side` (cola por salida). Como en las uniones, los de detrás recuperan lo que les
## frenó este paso, y el de la cola que esperaba para ese brazo pasa ya en este paso: si no, se pierde un paso por
## ítem y una rama sola no llega a 90/min.
func _take_from_exit(side: int) -> void:
	var lane: Array = belt_exits[side]
	lane.remove_at(0)
	var limit: float = 1.0
	for leaving: Dictionary in lane:
		leaving["p"] = maxf(float(leaving["p"]), minf(float(leaving["w"]), limit))
		leaving["o"] = 0.0
		limit = float(leaving["p"]) - _belt_spacing()
	if lane.is_empty():
		belt_exits.erase(side)
	if uses_exit_arms() and _belt_wanted.size() == belt_progress.size():
		_assign_to_exit()
		_recover_belt_queue()


## Avanza los ítems de la cinta `dt` segundos. Ninguno adelanta al de delante (separación mínima)
## ni pasa del final (1,0): si el destino está lleno, la cinta se para y se llena hacia atrás.
func advance_belt(dt: float) -> void:
	# 1) Brazos de salida (cinta que divide): cada uno, como una cinta corta que acaba en su salida.
	for side: int in belt_exits:
		var limit: float = 1.0
		var first: bool = true
		for leaving: Dictionary in belt_exits[side]:
			var p: float = float(leaving["p"])
			var go: float = p + data.belt_speed * dt
			leaving["w"] = go
			leaving["o"] = maxf(0.0, go - 1.0) if first and p < 1.0 - BELT_EPSILON else 0.0
			leaving["p"] = maxf(p, minf(go, limit))
			limit = float(leaving["p"]) - _belt_spacing()
			first = false
	# 2) La cola.
	belt_overflow = 0.0
	# Solo cuenta si el de delante llega al final en este paso (si ya estaba parado allí, no se pasa).
	if not uses_exit_arms() and not belt_progress.is_empty() and belt_progress[0] < 1.0 - BELT_EPSILON:
		belt_overflow = maxf(0.0, belt_progress[0] + data.belt_speed * dt - 1.0)
	_belt_wanted.clear()
	for value: float in belt_progress:
		_belt_wanted.append(value + data.belt_speed * dt)
	belt_progress = predict_belt_progress(dt)
	# 3) Reparto a los brazos y 4) bocas de entrada.
	if uses_exit_arms():
		_assign_to_exit()
	if not belt_mouths.is_empty():
		_advance_belt_mouths(dt)


## Cola por salida: si el de delante de la cola ha llegado al punto de reparto, va al brazo de la salida a la que le
## toca (`out_turn`). Primero, las salidas que pueden recibirlo ya (una rama llena no para la cinta, D-118); si no
## puede ninguna, cualquier brazo con sitio, para que con todo lleno se vea un ítem esperando en cada brazo.
func _assign_to_exit() -> void:
	if belt_items.is_empty() or _belt_wanted.is_empty() or _belt_wanted[0] < belt_wait_point() - BELT_EPSILON:
		return
	var item: ItemData = belt_items[0]
	var count: int = links_out.size()
	var chosen: int = -1
	for need_accept: bool in [true, false]:
		for k: int in count:
			var index: int = (out_turn + k) % count
			var link: Dictionary = links_out[index]
			var target: PlacedBuilding = link["to"]
			var can_go: bool = not need_accept or target.can_accept(item, link["in"])
			if can_go and _exit_has_room((link["out"] as PortData).side, target, link["in"]):
				chosen = index
				break
		if chosen >= 0:
			break
	if chosen < 0:
		return
	var side: int = (links_out[chosen]["out"] as PortData).side
	if not belt_exits.has(side):
		belt_exits[side] = []
	var lane: Array = belt_exits[side]
	var limit: float = 1.0 if lane.is_empty() else float(lane[lane.size() - 1]["p"]) - _belt_spacing()
	var wanted: float = _belt_wanted[0]
	lane.append({"item": item, "p": clampf(wanted, belt_wait_point(), limit), "e": belt_entries[0], "w": wanted, "o": 0.0})
	belt_items.remove_at(0)
	belt_progress.remove_at(0)
	belt_entries.remove_at(0)
	_belt_wanted.remove_at(0)
	out_turn = (chosen + 1) % count


## ¿Cabe uno más en el brazo `side`? Dos como mucho (lo que cabe de la espera a la salida); un tercero solo si el de
## delante sale en este mismo paso, porque si no se quedaría en el brazo de entrada y taparía las otras salidas.
func _exit_has_room(side: int, target: PlacedBuilding, in_port: PortData) -> bool:
	var lane: Array = belt_exits.get(side, [])
	if lane.is_empty():
		return true
	if float(lane[lane.size() - 1]["p"]) < belt_wait_point() + _belt_spacing() - BELT_EPSILON:
		return false
	if lane.size() < 2:
		return true
	return lane.size() == 2 and float(lane[0]["p"]) >= 1.0 - BELT_EPSILON and target.can_accept(lane[0]["item"], in_port)


## Solo cintas: ¿divide (más de una salida conectada)? Entonces cada salida tiene su brazo (cola por salida).
func uses_exit_arms() -> bool:
	return is_belt() and links_out.size() > 1


## Solo cintas que dividen: avance en el que el de delante de la cola pasa a un brazo de salida. A dos separaciones del
## final (1/3 con 3 por casilla), para que no roce al segundo de un brazo lleno.
func belt_wait_point() -> float:
	return maxf(0.0, 1.0 - 2.0 * _belt_spacing())


## Hasta dónde puede llegar el de delante de la cola: el final (1), o en una cinta que divide, el punto de reparto; y
## siempre a una separación de los que hay en los brazos (pasan por el centro y el brazo de entrada). Si se quitó la
## salida de un brazo con ítems, los que ya pasaron del centro se quedan en él y no estorban.
func _belt_ceiling() -> float:
	var ceiling: float = belt_wait_point() if uses_exit_arms() else 1.0
	if belt_exits.is_empty():
		return ceiling
	var linked: Dictionary[int, bool] = {}
	for link: Dictionary in links_out:
		linked[(link["out"] as PortData).side] = true
	for side: int in belt_exits:
		for leaving: Dictionary in belt_exits[side]:
			if not linked.has(side) and float(leaving["p"]) >= 0.5:
				continue
			ceiling = minf(ceiling, float(leaving["p"]) - _belt_spacing())
	return ceiling


## Solo cintas: lo que se pasó del final el que sale por `port` (cola por salida: el de delante de su brazo).
func belt_overflow_for(port: PortData) -> float:
	if port != null and belt_exits.has(port.side):
		var lane: Array = belt_exits[port.side]
		if not lane.is_empty():
			return float(lane[0]["o"])
	return belt_overflow


## Solo cintas que dividen: lo que se ve en los brazos dentro de `dt` segundos, sin cambiar los datos (la vista):
## [{"item", "p", "entry", "exit"}]. `poke`: el de delante puede asomar por la salida mientras llega el paso.
func predict_belt_exits(dt: float, poke: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for side: int in belt_exits:
		var lane: Array = belt_exits[side]
		var limit: float = 1.0
		if poke and not lane.is_empty() and float(lane[0]["p"]) < 1.0:
			limit = 1.0 + data.belt_speed * Simulation.TICK
		for leaving: Dictionary in lane:
			var p: float = float(leaving["p"])
			var shown: float = maxf(p, minf(p + data.belt_speed * dt, limit))
			result.append({"item": leaving["item"], "p": shown, "entry": int(leaving["e"]), "exit": side})
			limit = shown - _belt_spacing()
	return result


## Cola por boca (D-241): los ítems de las bocas avanzan por su brazo hasta el punto de unión y, si en la cola de la
## cinta hay hueco detrás del último, pasa uno, por turnos entre las bocas que han llegado (si a la que le toca no ha
## llegado, pasa otra: una boca vacía no para el cruce). Entra donde estaría sin haber esperado, como en las uniones
## entre cintas, para no perder caudal.
func _advance_belt_mouths(dt: float) -> void:
	var merge: float = belt_merge_point()
	var wanted: Dictionary[int, float] = {}
	for side: int in belt_mouths:
		var mouth: Dictionary = belt_mouths[side]
		var go: float = float(mouth["p"]) + data.belt_speed * dt
		wanted[side] = go
		mouth["p"] = maxf(float(mouth["p"]), minf(go, minf(merge, _belt_arm_rear(side, false) - _belt_spacing())))
	while not belt_mouths.is_empty() and belt_items.size() < data.belt_capacity:
		var room: float = _belt_ceiling()
		if not belt_progress.is_empty():
			room = belt_progress[belt_progress.size() - 1] - _belt_spacing()
		if room < merge - BELT_EPSILON:
			return
		var chosen: int = -1
		for k: int in 4:
			var side: int = (in_turn + k) % 4
			if belt_mouths.has(side) and wanted[side] >= merge - BELT_EPSILON:
				chosen = side
				break
		if chosen < 0:
			return
		var item: ItemData = belt_mouths[chosen]["item"]
		belt_mouths.erase(chosen)
		belt_items.append(item)
		belt_progress.append(clampf(wanted[chosen], merge, room))
		belt_entries.append(chosen)
		_belt_wanted.append(wanted[chosen])
		in_turn = (chosen + 1) % 4


## Solo cintas: ¿junta (más de una entrada conectada)? Entonces cada entrada tiene su boca (D-241). Con ítems en las
## bocas, siguen pasando aunque se quite una entrada.
func uses_belt_mouths() -> bool:
	return is_belt() and links_in.size() > 1


## Solo cintas que juntan: avance en el que los ítems de las bocas esperan para pasar a la cola (D-241). Está a una
## separación del centro, para que el que espera no roce al que cruza por el centro: con 3 por casilla, a 1/6 del borde.
func belt_merge_point() -> float:
	return maxf(0.0, 0.5 - _belt_spacing())


## Lo más atrás que hay en el brazo del lado `side` (ítem de su boca o de la cola que entró por él y aún no ha pasado
## del centro), en avance desde el borde; 1 si no hay nada. Con `with_mouth` false, solo la cola.
func _belt_arm_rear(side: int, with_mouth: bool = true) -> float:
	var rear: float = 1.0
	if with_mouth and belt_mouths.has(side):
		rear = float(belt_mouths[side]["p"])
	for i: int in belt_items.size():
		if i < belt_entries.size() and belt_entries[i] == side and belt_progress[i] < rear:
			rear = belt_progress[i]
	for exit_side: int in belt_exits:
		for leaving: Dictionary in belt_exits[exit_side]:
			if int(leaving["e"]) == side and float(leaving["p"]) < rear:
				rear = float(leaving["p"])
	return rear


## Solo cintas que juntan: lo que se ve en las bocas dentro de `dt` segundos, sin cambiar los datos (la vista):
## [{"item", "p", "side"}], con el mismo tope que `_advance_belt_mouths` (no pasan del punto de unión).
func predict_belt_mouths(dt: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var merge: float = belt_merge_point()
	# Sesión 57 (César: los ítems daban saltitos al entrar en el cruce). Dos cosas, probadas con una réplica de la
	# simulación fotograma a fotograma: (1) el tope de cada boca se mide con la cola ya movida, como hace
	# `_advance_belt_mouths` (antes se medía con la cola de antes y el ítem se paraba y luego avanzaba de golpe); y (2) el que
	# va a pasar a la cola en el próximo paso no se para en el punto de unión: llega hasta el hueco que deja la cola.
	var queue_now: Array[float] = predict_belt_progress(dt)
	var passing: int = -1
	var room: float = merge
	if belt_items.size() < data.belt_capacity:
		var queue_next: Array[float] = predict_belt_progress(Simulation.TICK)
		var room_next: float = _belt_ceiling()
		if not queue_next.is_empty():
			room_next = queue_next[queue_next.size() - 1] - _belt_spacing()
		if room_next >= merge - BELT_EPSILON:
			for k: int in 4:
				var side: int = (in_turn + k) % 4
				if belt_mouths.has(side) and float(belt_mouths[side]["p"]) + data.belt_speed * Simulation.TICK >= merge - BELT_EPSILON:
					passing = side
					break
		if passing >= 0:
			room = _belt_ceiling()
			if not queue_now.is_empty():
				room = queue_now[queue_now.size() - 1] - _belt_spacing()
	for side: int in belt_mouths:
		var p: float = float(belt_mouths[side]["p"])
		var rear: float = _arm_rear_in(side, queue_now, belt_entries)
		for exit_side: int in belt_exits:
			for leaving: Dictionary in belt_exits[exit_side]:
				if int(leaving["e"]) == side and float(leaving["p"]) < rear:
					rear = float(leaving["p"])
		var cap: float = minf(merge, rear - _belt_spacing())
		if side == passing:
			cap = maxf(cap, room)
		var shown: float = maxf(p, minf(p + data.belt_speed * dt, cap))
		result.append({"item": belt_mouths[side]["item"], "p": shown, "side": side})
	return result


## Lo más atrás de la cola que entró por `side` (sin la boca), con los avances `queue` (en el orden de `entries`).
static func _arm_rear_in(side: int, queue: Array[float], entries: Array[int]) -> float:
	var rear: float = 1.0
	for i: int in mini(queue.size(), entries.size()):
		if entries[i] == side and queue[i] < rear:
			rear = queue[i]
	return rear


# --- Vista de las cintas (sesión 57): dónde dibujar cada ítem entre dos pasos sin saltos ---
# La vista adivina la posición entre pasos. Para no equivocarse, mira qué hará el próximo paso: si el de delante sale
# (llega al final y lo de después lo aceptará ya movido), los de detrás no se frenan tras él, porque la simulación los
# recupera al salir (`_recover_belt_queue`), y él asoma por la salida justo hasta donde entrará en lo de después. Si no
# sale, se para en el borde. La decisión no depende del momento del fotograma: se calcula una vez por paso.

## Paso para el que vale lo guardado en `_view_leaving` y `_view_poke`.
var _view_tick: int = -1
var _view_leaving: bool = false
var _view_poke: float = 0.0
## Hasta dónde se mira cinta abajo para decidir si el de delante sale (las líneas largas paran pronto: basta una cinta
## con hueco).
const VIEW_DEPTH: int = 12


## Avances para dibujar la cola de una cinta (sin brazos de salida) dentro de `dt` segundos.
func view_belt_progress(dt: float) -> Array[float]:
	if uses_exit_arms() or not belt_exits.is_empty():
		return predict_belt_progress(dt)   # las cintas que dividen, como siempre
	var result: Array[float] = _view_queue(dt, view_front_leaves())
	if not result.is_empty() and view_front_leaves():
		result[0] = maxf(belt_progress[0], minf(belt_progress[0] + data.belt_speed * dt, 1.0 + _view_poke))
	return result


## ¿Sale el de delante en el próximo paso? (guardado por paso)
func view_front_leaves() -> bool:
	if _view_tick != Simulation.tick_count:
		_view_tick = Simulation.tick_count
		_view_leaving = _front_leaves(0)
		_view_poke = _poke_room() if _view_leaving else 0.0
	return _view_leaving


## Cola dentro de `dt`, sin dejar que el de delante pase de 1; si sale, los de detrás no se frenan tras él.
func _view_queue(dt: float, leaving: bool) -> Array[float]:
	var result: Array[float] = []
	var limit: float = _belt_ceiling()
	for i: int in belt_progress.size():
		var current: float = belt_progress[i]
		var value: float = maxf(current, minf(current + data.belt_speed * dt, limit))
		result.append(value)
		limit = (_belt_ceiling() if leaving and i == 0 else value - _belt_spacing())
	return result


func _front_leaves(depth: int) -> bool:
	if belt_items.is_empty() or depth > VIEW_DEPTH or uses_exit_arms() or not belt_exits.is_empty():
		return false
	if belt_progress[0] + data.belt_speed * Simulation.TICK < 1.0 - BELT_EPSILON:
		return false
	for link: Dictionary in links_out:
		if (link["to"] as PlacedBuilding)._accepts_after_step(belt_items[0], link["in"], depth + 1):
			return true
	return false


## ¿Aceptará `item` por `port` después de moverse en el próximo paso? (los destinos avanzan antes de los traspasos)
func _accepts_after_step(item: ItemData, port: PortData, depth: int) -> bool:
	if not is_belt() or uses_exit_arms() or not belt_exits.is_empty():
		return can_accept(item, port)
	if port.item_filter != null and port.item_filter != item:
		return false
	var leaving: bool = _front_leaves(depth)
	var queue: Array[float] = _view_queue(Simulation.TICK, leaving)
	var entries: Array[int] = belt_entries.duplicate()
	if leaving and not queue.is_empty():
		queue.remove_at(0)
		entries.remove_at(0)
	if uses_belt_mouths():
		return not belt_mouths.has(port.side) and _arm_rear_in(port.side, queue, entries) >= _belt_spacing() - BELT_EPSILON
	if queue.size() >= data.belt_capacity:
		return false
	return queue.is_empty() or queue[queue.size() - 1] >= _belt_spacing() - BELT_EPSILON


## Cuánto asoma el de delante por la salida: lo que avanza en un paso, sin pasar del sitio donde entrará en lo de después
## (una boca o una cinta ocupadas lo dejan más atrás).
func _poke_room() -> float:
	var best: float = 0.0
	for link: Dictionary in links_out:
		var target: PlacedBuilding = link["to"]
		var port: PortData = link["in"]
		if not target.is_belt():
			best = maxf(best, data.belt_speed * Simulation.TICK)
			continue
		var leaving: bool = target._front_leaves(1)
		var queue: Array[float] = target._view_queue(Simulation.TICK, leaving)
		var entries: Array[int] = target.belt_entries.duplicate()
		if leaving and not queue.is_empty():
			queue.remove_at(0)
			entries.remove_at(0)
		var room: float = target._belt_ceiling()
		if target.uses_belt_mouths():
			room = minf(target.belt_merge_point(), _arm_rear_in(port.side, queue, entries) - target._belt_spacing())
		elif not queue.is_empty():
			room = queue[queue.size() - 1] - target._belt_spacing()
		best = maxf(best, minf(data.belt_speed * Simulation.TICK, room))
	return maxf(best, 0.0)


## Avance que tendrían los ítems de la cinta dentro de `dt` segundos, con las mismas reglas que
## `advance_belt`, pero SIN cambiar los datos. La vista lo usa para dibujarlos suaves entre pasos.
## `front_limit`: hasta dónde puede llegar el de delante (la vista deja que asome por la salida).
func predict_belt_progress(dt: float, front_limit: float = 1.0) -> Array[float]:
	var result: Array[float] = []
	var limit: float = front_limit
	if uses_exit_arms() or not belt_exits.is_empty():
		limit = minf(limit, _belt_ceiling())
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
##   de esparto (ESPARTO_FIBER cada ESPARTO_GROW_TIME) y, con juncos (sesión 46), las de junco (RUSH_BUNDLES cada
##   RUSH_GROW_TIME).
## Las cintas, con `belt_rate_per_minute()`. Lo demás (almacenes, postes, generadores), vacío.
func rates_per_minute(island: IslandState = null) -> Dictionary:
	var inputs: Dictionary = {}
	var outputs: Dictionary = {}
	var approx: bool = false
	if is_machine() and recipe.duration > 0.0:
		var cycles: float = 60.0 / recipe.duration
		for item: ItemData in recipe.inputs:
			inputs[item] = recipe.inputs[item] * cycles
		for item: ItemData in recipe.outputs:
			outputs[item] = recipe.outputs[item] * cycles
	elif is_extractor() and vein_item != null:
		outputs[vein_item] = 60.0 / data.extract_time
	elif is_harvester() and data.harvest_time > 0.0:
		var kind: NatureState.Kind = NatureState.Kind.TREE
		if harvest_target == HARVEST_FIBER:
			kind = NatureState.Kind.ESPARTO
		elif harvest_target == HARVEST_RUSH:
			kind = NatureState.Kind.RUSH
		var plants: int = data.harvest_area.x * data.harvest_area.y
		if island != null:
			plants = 0
			for cell: Vector2i in get_harvest_cells():
				var state: NatureState = island.nature.get(cell, null)
				if state != null and state.kind == kind:
					plants += 1
		var regrow: float = float(NatureState.Stage.MATURE - NatureState.Stage.STUMP) * NatureState.STAGE_TIME
		var each: int = IslandState.TREE_WOOD
		if harvest_target == HARVEST_FIBER:
			regrow = NatureState.ESPARTO_GROW_TIME
			each = IslandState.ESPARTO_FIBER
		elif harvest_target == HARVEST_RUSH:
			regrow = NatureState.RUSH_GROW_TIME
			each = IslandState.RUSH_BUNDLES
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
## `side`: lado sin girar por el que entra; en un cruce que junta cuenta lo que hay en ese brazo (D-241).
func belt_entry_slack(side: int = PortData.PortSide.SOUTH) -> float:
	if uses_belt_mouths():
		var rear: float = _belt_arm_rear(side)
		if rear >= 1.0:
			return 0.0
		return clampf(rear - _belt_spacing(), 0.0, data.belt_speed * Simulation.TICK)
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
	if data.has_turns() or data.is_pipe:
		result["turn"] = output_turn
	if is_machine():
		result["in"] = input.to_data()
	if output != null:
		result["out"] = output.to_data()
		result["progress"] = progress
	if is_machine() and not data.recipes.is_empty():
		result["recipe"] = String(recipe.id)
	if is_harvester():
		result["target"] = String(harvest_target)
	if data.power > 0.0:
		result["fuse"] = fuse_tripped
	if data.plant_height > 0.0 and fertilizer_charges > 0:
		result["fert"] = fertilizer_charges   # solo parcelas abonadas: las partidas antiguas no cambian
	if data.manual_heat and heat > 0.0:
		result["heat"] = snappedf(heat, 0.01)   # solo hornos manuales calientes (sesión 57)
	if is_belt():
		var items: Array = []
		for i: int in belt_items.size():
			items.append({"id": String(belt_items[i].id), "p": belt_progress[i]})
		result["belt"] = items
		if not belt_mouths.is_empty():
			var mouths: Array = []
			for side: int in belt_mouths:
				mouths.append({"id": String((belt_mouths[side]["item"] as ItemData).id), "p": belt_mouths[side]["p"], "s": side})
			result["mouths"] = mouths
		if not belt_exits.is_empty():
			var exits: Array = []
			for side: int in belt_exits:
				for leaving: Dictionary in belt_exits[side]:
					exits.append({"id": String((leaving["item"] as ItemData).id), "p": leaving["p"], "s": side, "e": leaving["e"]})
			result["exits"] = exits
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
		var saved_recipe: RecipeData = Content.find_recipe(StringName(str(entry.get("recipe", ""))))
		if saved_recipe != null:
			placed.set_recipe(saved_recipe)   # si ya no es una de sus recetas, se queda con la de siempre
		placed.input.load_data(_as_array(entry.get("in")))
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, placed.recipe.duration)
		if building_data.manual_heat:
			placed.heat = clampf(float(entry.get("heat", 0.0)), 0.0, 1.0)
	elif placed.is_harvester():
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, building_data.harvest_time)
		var saved_target: StringName = StringName(str(entry.get("target", "")))
		if saved_target == HARVEST_FIBER or saved_target == HARVEST_RUSH:
			placed.harvest_target = saved_target
	elif placed.is_extractor():
		placed.output.load_data(_as_array(entry.get("out")))
		placed.progress = clampf(float(entry.get("progress", 0.0)), 0.0, building_data.extract_time)
	elif placed.is_storage():
		placed.output.load_data(_as_array(entry.get("out")))
	placed.fuse_tripped = entry.get("fuse", false) == true
	if building_data.plant_height > 0.0:
		placed.fertilizer_charges = clampi(int(entry.get("fert", 0)), 0, FERTILIZER_CHARGES)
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
		for mouth_entry: Variant in _as_array(entry.get("mouths")):
			if not mouth_entry is Dictionary:
				continue
			var waiting: ItemData = Content.find_item(StringName(str(mouth_entry.get("id", ""))))
			var side: int = int(mouth_entry.get("s", -1))
			if waiting == null or side < 0 or side > 3:
				push_warning("PlacedBuilding: boca de cinta no válida en el guardado: %s" % str(mouth_entry))
				continue
			placed.belt_mouths[side] = {"item": waiting, "p": clampf(float(mouth_entry.get("p", 0.0)), 0.0, placed.belt_merge_point())}
		# Brazos de salida, en orden (del de delante al último de cada brazo).
		for exit_entry: Variant in _as_array(entry.get("exits")):
			if not exit_entry is Dictionary:
				continue
			var leaving_item: ItemData = Content.find_item(StringName(str(exit_entry.get("id", ""))))
			var exit_side: int = int(exit_entry.get("s", -1))
			if leaving_item == null or exit_side < 0 or exit_side > 3:
				push_warning("PlacedBuilding: brazo de salida no válido en el guardado: %s" % str(exit_entry))
				continue
			if not placed.belt_exits.has(exit_side):
				placed.belt_exits[exit_side] = []
			(placed.belt_exits[exit_side] as Array).append({"item": leaving_item,
					"p": clampf(float(exit_entry.get("p", 1.0)), 0.0, 1.0),
					"e": clampi(int(exit_entry.get("e", PortData.PortSide.SOUTH)), 0, 3), "w": 0.0, "o": 0.0})
	return placed


static func _as_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []
