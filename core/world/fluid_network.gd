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
