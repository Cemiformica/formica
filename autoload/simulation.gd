extends Node
## Autoload `Simulation`: hace avanzar el mundo a pasos fijos (D-046): energía, árboles, máquinas,
## taladores, cintas y conexiones. Recorre TODAS las islas de
## `WorldState`, estén o no cargadas en pantalla, así que una fábrica lejana sigue produciendo.
## Los nodos no hacen trabajar a las máquinas: solo muestran lo que hay en los datos.
## Se pausa con el árbol (`get_tree().paused`), como el resto del juego.

## Duración de un paso, en segundos de juego (10 pasos por segundo).
const TICK: float = 0.1
## Tope de pasos por fotograma: si el juego se atasca, la simulación no intenta recuperar todo de golpe.
const MAX_STEPS_PER_FRAME: int = 10
## Paso directo entre dos construcciones sin cinta (sesión 50, César: una caja logística pegada a una máquina lo metía
## todo de golpe): como mucho un ítem cada tanto, al ritmo de una cinta llena (90/min), en lugar de uno por paso (600/min).
const DIRECT_INTERVAL: float = 60.0 / 90.0
## Margen para comparar tiempos (0,1 × 30 no da exactamente 3,0 con decimales).
const EPSILON: float = 0.0001

## Si es false, la simulación no avanza sola (las pruebas usan `advance()` a mano).
var running: bool = true
## Pasos dados desde que arrancó el juego (para depurar y medir).
var tick_count: int = 0

var _accumulator: float = 0.0


func _process(delta: float) -> void:
	if not running:
		return
	_accumulator += delta
	var steps: int = 0
	while _accumulator >= TICK and steps < MAX_STEPS_PER_FRAME:
		var started: int = Time.get_ticks_usec()
		_step()
		PerfProbe.add(&"simulación", Time.get_ticks_usec() - started)   # medidor temporal (sesión 46)
		_accumulator -= TICK
		steps += 1
	if steps == MAX_STEPS_PER_FRAME:
		_accumulator = 0.0 # se descarta el retraso en vez de acumularlo


## Segundos de juego desde el último paso (0 ≤ x < TICK). Las vistas lo usan para dibujar suave
## lo que entre pasos se movería (p. ej. los ítems de las cintas), sin tocar los datos.
func time_since_step() -> float:
	return _accumulator


## Avanza `seconds` de golpe, sin esperar (pruebas, y más adelante el tiempo pasado fuera de una isla).
func advance(seconds: float) -> void:
	for _i: int in roundi(seconds / TICK):
		_step()


## Un paso de simulación para todo el mundo.
func _step() -> void:
	for island: IslandState in WorldState.islands.values():
		# 0) Energía: si una red con generadores pide más de lo que da, salta su fusible (D-068).
		for network: PowerNetwork in island.get_networks():
			if network.supply > 0.0 and network.is_overloaded() and not network.is_tripped():
				network.trip()
		# 1) Los árboles crecen y los tocones rebrotan (B2.7).
		island.step_nature(TICK)
		# 2) Máquinas y taladores trabajan (los eléctricos, solo con energía) y las cintas mueven sus ítems.
		for placed: PlacedBuilding in island.buildings.values():
			var has_power: bool = placed.data.power >= 0.0 or island.is_powered(placed.id)
			if placed.data.pump_flow > 0.0 or placed.data.spray_radius > 0:
				placed.pump_running = has_power   # sin energía, la bomba no da agua ni el aspersor gira (sesión 52)
			if placed.is_machine():
				if has_power:
					_step_machine(placed)
			elif placed.is_harvester():
				if has_power:
					_step_harvester(island, placed)
			elif placed.is_extractor():
				if has_power:
					_step_extractor(placed)
			elif placed.is_belt():
				placed.advance_belt(TICK)
		# 3) Conexiones, recorridas por destino: como mucho un ítem por conexión y paso. Una cinta con varias
		#    entradas (T o X que junta) tiene una boca por entrada (sesión 33, D-241): cada una recibe lo suyo y los
		#    turnos se reparten dentro de la cinta (`PlacedBuilding._advance_belt_mouths`).
		#    Solo se recorren los destinos que tienen conexiones (no todas las construcciones).
		for target: PlacedBuilding in island.get_link_targets():
			for link: Dictionary in target.links_in:
				_transfer(link)
	tick_count += 1


## Una máquina avanza si tiene los ingredientes y si TODO lo que va a producir cabe en la salida.
## Si no, espera sin perder el progreso. Al completar el ciclo consume y produce a la vez.
func _step_machine(placed: PlacedBuilding) -> void:
	var recipe: RecipeData = placed.recipe
	# Horno manual (sesión 57): el calor baja solo siempre; sin calor suficiente no avanza y, con calor, más despacio al principio.
	var speed: float = 1.0
	if placed.data.manual_heat:
		placed.cool_down(TICK)
		speed = placed.heat_speed()
	if not placed.input.has_items(recipe.inputs) or not placed.output_fits(recipe.outputs):
		return
	if speed <= 0.0:
		return
	placed.progress += TICK * speed
	if placed.progress + EPSILON >= recipe.duration:
		for item: ItemData in recipe.inputs:
			placed.input.remove_item(item, recipe.inputs[item])
		for item: ItemData in recipe.outputs:
			placed.output.add_item(item, recipe.outputs[item])
		placed.progress = 0.0
	# Pasarse de calor gasta más carbón (sesión 57). Va después de completar el ciclo para no quitar el carbón de una receta ya pagada.
	if placed.data.manual_heat:
		if placed.heat > PlacedBuilding.HEAT_IDEAL_TO:
			placed.overheat_time += TICK
			if placed.overheat_time + EPSILON >= PlacedBuilding.OVERHEAT_BURN_TIME:
				placed.overheat_time = 0.0
				if recipe.fuel != null and placed.input.get_total(recipe.fuel) > 0:
					placed.input.remove_item(recipe.fuel, 1)
		else:
			placed.overheat_time = 0.0


## Talador (B2.7, D-069): si en su área hay un árbol maduro y cabe la madera, avanza; al completar
## `harvest_time` tala el primero que encuentra (sin semilla) y deja la madera en su salida.
## El tocón rebrota solo, así que no hace falta replantar. Con la fibra elegida (sesión 32), lo mismo con las matas de
## esparto maduras: las cosecha (2 fibra, sin semilla) y queda el rebrote. Con los juncos (sesión 46, D-328), lo mismo con
## las matas de juncos maduras (2 haces, sin esqueje).
func _step_harvester(island: IslandState, placed: PlacedBuilding) -> void:
	var crop_id: StringName = placed.harvest_target
	var target: Vector2i = Vector2i.ZERO
	var found: bool = false
	for cell: Vector2i in placed.get_harvest_cells():
		if island.nature.has(cell) and _is_harvestable(island.nature[cell], crop_id):
			target = cell
			found = true
			break
	var crop: Dictionary[ItemData, int] = _crop_for(crop_id)
	if not found or not placed.output_fits(crop):
		return
	if placed.data.output_capacity > 0:
		for item: ItemData in crop:
			if placed.output.get_total(item) + crop[item] > placed.data.output_capacity:
				return # bandejas llenas (D-092): espera a que la cinta (o E) se lo lleve
	placed.progress += TICK
	if placed.progress + EPSILON >= placed.data.harvest_time:
		var gained: Dictionary[ItemData, int]
		if crop_id == PlacedBuilding.HARVEST_FIBER:
			gained = island.harvest_esparto(target, false)
		elif crop_id == PlacedBuilding.HARVEST_RUSH:
			gained = island.harvest_rush(target, false)
		else:
			gained = island.chop_tree(target, false)
		for item: ItemData in gained:
			placed.output.add_item(item, gained[item])
		placed.progress = 0.0


## Extractor (B3.7, D-090): si tiene veta debajo y cabe 1 ítem en la salida, avanza; cada
## `extract_time` segundos saca 1 ítem de la veta. Las vetas no se agotan.
func _step_extractor(placed: PlacedBuilding) -> void:
	if placed.vein_item == null or not placed.output_fits(placed.vein_output):
		return
	if placed.data.output_capacity > 0 and placed.output.get_total(placed.vein_item) >= placed.data.output_capacity:
		return # almacén lleno: espera a que la cinta (o E) lo vacíe
	placed.progress += TICK
	if placed.progress + EPSILON >= placed.data.extract_time:
		placed.output.add_item(placed.vein_item, 1)
		placed.progress = 0.0


## ¿Está lista para cosechar esta planta con lo que cosecha el talador (`crop_id`)?
func _is_harvestable(state: NatureState, crop_id: StringName) -> bool:
	if crop_id == PlacedBuilding.HARVEST_FIBER:
		return state.is_ripe_esparto()
	if crop_id == PlacedBuilding.HARVEST_RUSH:
		return state.is_ripe_rush()
	return state.is_mature_tree()


## Lo que da cada planta cosechada según lo que cosecha el talador.
func _crop_for(crop_id: StringName) -> Dictionary[ItemData, int]:
	if crop_id == PlacedBuilding.HARVEST_FIBER:
		return _esparto_fiber()
	if crop_id == PlacedBuilding.HARVEST_RUSH:
		return _rush_bundles()
	return _tree_wood()


## Madera que da un árbol talado, preparada una sola vez (B2.9: antes se creaba en cada paso).
var _tree_wood_cache: Dictionary[ItemData, int] = {}


func _tree_wood() -> Dictionary[ItemData, int]:
	if _tree_wood_cache.is_empty():
		_tree_wood_cache[Content.find_item(&"wood")] = IslandState.TREE_WOOD
	return _tree_wood_cache


## Fibra que da una mata de esparto cosechada por el talador (sesión 32), preparada una sola vez.
var _esparto_fiber_cache: Dictionary[ItemData, int] = {}


func _esparto_fiber() -> Dictionary[ItemData, int]:
	if _esparto_fiber_cache.is_empty():
		_esparto_fiber_cache[Content.find_item(&"fiber")] = IslandState.ESPARTO_FIBER
	return _esparto_fiber_cache


## Haces que da una mata de juncos cosechada por el talador (sesión 46), preparada una sola vez.
var _rush_bundles_cache: Dictionary[ItemData, int] = {}


func _rush_bundles() -> Dictionary[ItemData, int]:
	if _rush_bundles_cache.is_empty():
		_rush_bundles_cache[Content.find_item(&"rush")] = IslandState.RUSH_BUNDLES
	return _rush_bundles_cache


## Pasa un ítem de una salida a la entrada conectada, si hay algo listo y el destino lo acepta.
## Devuelve si lo pasó. Una cinta con varias salidas (T o X que divide) reparte por turnos dentro de la cinta, en
## sus brazos de salida (cola por salida, sesión 33): aquí cada brazo solo da a su conexión.
func _transfer(link: Dictionary) -> bool:
	var from: PlacedBuilding = link["from"]
	var to: PlacedBuilding = link["to"]
	# Sin cinta entre las dos (sesión 50): espera su turno. «wait» guarda lo que falta y, si se pasó un poco, lo que se
	# adelantó (como mucho un paso), para que la media salga exacta aunque los pasos sean de 0,1 s.
	var direct: bool = not from.is_belt() and not to.is_belt()
	if direct:
		var wait: float = float(link.get("wait", 0.0)) - TICK
		link["wait"] = maxf(wait, -TICK)
		if wait > 0.0:
			return false
	var item: ItemData = from.peek_output(link["out"])
	if item == null or not to.can_accept(item, link["in"]):
		return false
	# Dónde empieza en la cinta de destino: lo que se pasó del final de la anterior o, si esperaba, lo que habría
	# avanzado desde que se abrió el hueco (sesión 28: así la separación es exacta y una cinta llena da 90/min).
	var in_port: PortData = link["in"]
	var start: float = 0.0
	if to.is_belt():
		var overflow: float = from.belt_overflow_for(link["out"]) if from.is_belt() else 0.0
		start = overflow if overflow > 0.0 else to.belt_entry_slack(in_port.side)
	from.take_output(item, link["out"])
	to.accept(item, start, in_port.side)
	if direct:
		link["wait"] = float(link["wait"]) + DIRECT_INTERVAL
	return true
