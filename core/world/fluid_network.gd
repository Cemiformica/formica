class_name FluidNetwork
extends RefCounted
## Una red de fluidos (sesión 51, `Fluidos.md` §3): construcciones unidas por tuberías. Como `PowerNetwork`, la crea
## `IslandState` y se rehace cuando cambia algo, así que no se guarda. Sin presión ni altura: solo suma lo que dan las
## bombas y lo que piden las máquinas, en litros por minuto. Una red lleva un solo fluido (`mixed` = hay dos).

const EPSILON: float = 0.0001

## Construcciones de la red.
var members: Array[PlacedBuilding] = []
## Fluido de la red (el de la primera construcción que tiene uno); null si ninguna lo tiene.
var fluid: FluidData = null
## Hay construcciones de fluidos distintos: la red no vale.
var mixed: bool = false
## Bombas de la red (para sumar lo que dan en cada consulta).
var _pumps: Array[PlacedBuilding] = []
## Litros por minuto que dan ahora las bombas: según sus salidas conectadas y solo las que tienen energía (sesión 52).
## Se calcula al consultarlo, porque la energía cambia sin que cambien las tuberías (fusible, cable, generador).
var supply: float:
	get:
		var total: float = 0.0
		for pump: PlacedBuilding in _pumps:
			total += pump.pump_supply()
		return total
## Litros por minuto que piden las máquinas conectadas.
var demand: float = 0.0
## Litros que caben en los depósitos de la red.
var capacity: float = 0.0
## Vecinas de cada construcción de la red (id → ids, sin repetir), para calcular el caudal de cada tubería.
var _links: Dictionary[int, Array] = {}
## Caudal con signo de cada unión (de, a) en L/min: positivo si el agua va de la primera a la segunda. Solo están las
## uniones cuyo sentido se puede saber (puentes de la red: si hay un bucle, no hay un único reparto).
var _edge_flow: Dictionary[Vector2i, float] = {}
var _flow_solved: bool = false
var _flow_supply: float = -1.0
var _flow_demand: float = -1.0
## Por debajo de esto (L/min) se cuenta como «no pasa nada».
const FLOW_ZERO: float = 0.01


## Añade una construcción a la red (lo usa `IslandState` al rehacer las redes).
func add(placed: PlacedBuilding) -> void:
	members.append(placed)
	var member_fluid: FluidData = placed.data.fluid
	if member_fluid != null:
		if fluid == null:
			fluid = member_fluid
		elif fluid != member_fluid:
			mixed = true
	if placed.data.pump_flow > 0.0:
		_pumps.append(placed)
	if placed.data.pump_flow <= 0.0:
		demand += placed.data.fluid_demand
	capacity += placed.data.tank_liters


## Guarda las vecinas de la construcción `id` (lo hace `IslandState` al rehacer las redes). Quita repetidas.
func set_links(id: int, others: Array) -> void:
	var unique: Array[int] = []
	for other: Variant in others:
		var other_id: int = other
		if other_id != id and not unique.has(other_id):
			unique.append(other_id)
	_links[id] = unique
	_flow_solved = false


## Litros por minuto que pasan de la construcción `from_id` a su vecina `to_id` (negativo: pasan al revés). Reparto de la red
## sin presión (sesión 53): cada bomba da lo que piden las máquinas (sin pasarse) y cada máquina recibe su parte según la
## satisfacción de la red. En una unión que es un puente de la red, el caudal es exacto (lo que cruza es lo que producen
## menos lo que gastan los de un lado). Si la unión forma parte de un bucle, el reparto no es único: devuelve NAN.
func flow_between(from_id: int, to_id: int) -> float:
	_ensure_flow()
	return _edge_flow.get(Vector2i(from_id, to_id), NAN)


## Calcula los caudales si cambiaron las uniones o lo que dan y piden las bombas y máquinas (la energía cambia sin que
## cambien las tuberías).
func _ensure_flow() -> void:
	var now_supply: float = supply
	if _flow_solved and is_equal_approx(now_supply, _flow_supply) and is_equal_approx(demand, _flow_demand):
		return
	_flow_solved = true
	_flow_supply = now_supply
	_flow_demand = demand
	_edge_flow.clear()
	if members.is_empty():
		return
	var pump_scale: float = minf(1.0, demand / now_supply) if now_supply > EPSILON else 0.0
	var share: float = satisfaction()
	var injection: Dictionary[int, float] = {}
	for placed: PlacedBuilding in members:
		if placed.data.pump_flow > 0.0:
			injection[placed.id] = placed.pump_supply() * pump_scale
		elif placed.data.fluid_demand > 0.0:
			injection[placed.id] = -placed.data.fluid_demand * share
	# Búsqueda en profundidad sin recursión: tiempo de entrada (disc), el más bajo al que se llega (low) y la suma de lo que
	# producen menos lo que gastan los del subárbol de cada construcción.
	var start: int = members[0].id
	var disc: Dictionary[int, int] = {start: 0}
	var low: Dictionary[int, int] = {start: 0}
	var parent: Dictionary[int, int] = {start: -1}
	var subtotal: Dictionary[int, float] = {start: injection.get(start, 0.0)}
	var next_index: Dictionary[int, int] = {}
	var stack: Array[int] = [start]
	var clock: int = 1
	while not stack.is_empty():
		var current: int = stack.back()
		var index: int = next_index.get(current, 0)
		var around: Array = _links.get(current, [])
		if index < around.size():
			next_index[current] = index + 1
			var other: int = around[index]
			if other == parent[current]:
				continue
			if disc.has(other):
				low[current] = mini(low[current], disc[other])
			else:
				parent[other] = current
				disc[other] = clock
				low[other] = clock
				clock += 1
				subtotal[other] = injection.get(other, 0.0)
				stack.append(other)
		else:
			stack.pop_back()
			var up: int = parent[current]
			if up == -1:
				continue
			low[up] = mini(low[up], low[current])
			subtotal[up] += subtotal[current]
			if low[current] > disc[up]:
				# Puente: lo que cruza hacia `up` es lo que sobra al otro lado.
				var carried: float = subtotal[current]
				if absf(carried) < FLOW_ZERO:
					carried = 0.0
				_edge_flow[Vector2i(current, up)] = carried
				_edge_flow[Vector2i(up, current)] = -carried


## ¿Es una red válida? (un solo fluido)
func is_valid() -> bool:
	return not mixed


## ¿Pide más de lo que dan las bombas?
func is_short() -> bool:
	return demand > supply + EPSILON


## Fracción de lo pedido que llega (0 a 1): las máquinas van a esa velocidad. Sin demanda, 1; red mezclada, 0.
func satisfaction() -> float:
	if mixed:
		return 0.0
	if demand <= EPSILON:
		return 1.0
	return minf(1.0, supply / demand)
