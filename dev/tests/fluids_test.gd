extends Node
## Prueba de la red de fluidos y del consumo de las bombas (sesión 51), solo en datos (solo desarrollo).
## Ejecuta con F6 y mira la pestaña Salida: cada comprobación imprime OK o FALLO.
## Todo se crea aquí: aún no hay pozo ni tuberías en el catálogo.

var _failures: int = 0


func _ready() -> void:
	var water := FluidData.new()
	water.id = &"water"
	var clean := FluidData.new()
	clean.id = &"clean_water"

	var well := BuildingData.new()
	well.id = &"test_well"
	well.fluid = water
	well.pump_flow = 8.0
	well.pump_power = 1.0
	well.power = -1.0
	well.power_connections = 1
	var mixer := BuildingData.new()
	mixer.id = &"test_mixer"
	mixer.fluid = water
	mixer.fluid_demand = 20.0
	var tank := BuildingData.new()
	tank.id = &"test_tank"
	tank.fluid = water
	tank.tank_liters = 500.0
	var clean_well := BuildingData.new()
	clean_well.id = &"test_clean_well"
	clean_well.fluid = clean
	clean_well.pump_flow = 8.0
	clean_well.pump_power = 1.0
	clean_well.power = -1.0
	var generator := BuildingData.new()
	generator.id = &"test_generator"
	generator.power = 4.0
	generator.power_connections = 1
	var consumer := BuildingData.new()
	consumer.id = &"test_consumer"
	consumer.power = -2.0

	# Puertos de fluidos (sesión 51, paso 3): el pozo tiene 8 (2 por lado); la máquina y el depósito, uno al oeste.
	well.size = Vector2i(2, 2)
	well.fluid_ports = _well_ports()
	clean_well.size = Vector2i(2, 2)
	clean_well.fluid_ports = _well_ports()
	mixer.fluid_ports = _west_port()
	tank.fluid_ports = _west_port()
	var pipe := BuildingData.new()
	pipe.id = &"test_pipe"
	pipe.is_pipe = true

	# 1) El pozo da y gasta según sus salidas conectadas.
	var w: PlacedBuilding = PlacedBuilding.new(1, well, Vector2i.ZERO)
	_check("pozo sin tuberías: ni da ni gasta", is_zero_approx(w.pump_supply()) and is_zero_approx(w.power_draw()))
	w.pump_outlets = 1
	_check("1 salida: 8 L/min y 1 de energía", is_equal_approx(w.pump_supply(), 8.0) and is_equal_approx(w.power_draw(), -1.0))
	w.pump_outlets = 8
	_check("8 salidas: 64 L/min y 8 de energía", is_equal_approx(w.pump_supply(), 64.0) and is_equal_approx(w.power_draw(), -8.0))
	var c: PlacedBuilding = PlacedBuilding.new(2, consumer, Vector2i(5, 5))
	_check("lo que no es bomba sigue con su `power`", is_equal_approx(c.power_draw(), -2.0) and is_zero_approx(c.pump_supply()))

	# 2) Red con pozo, máquina y depósito: suma caudal, demanda y litros.
	w.pump_outlets = 3
	var net := FluidNetwork.new()
	net.add(w)
	net.add(PlacedBuilding.new(3, mixer, Vector2i(3, 0)))
	net.add(PlacedBuilding.new(4, tank, Vector2i(4, 0)))
	_check("red: 24 L/min, pide 20, caben 500", is_equal_approx(net.supply, 24.0) and is_equal_approx(net.demand, 20.0)
			and is_equal_approx(net.capacity, 500.0))
	_check("red: agua cruda y válida", net.fluid == water and net.is_valid())
	_check("red: llega todo lo pedido", not net.is_short() and is_equal_approx(net.satisfaction(), 1.0))

	# 3) Falta agua: la máquina recibe solo una parte.
	w.pump_outlets = 1
	var short := FluidNetwork.new()
	short.add(w)
	short.add(PlacedBuilding.new(3, mixer, Vector2i(3, 0)))
	_check("falta: 8 de 20 es el 40 %", short.is_short() and is_equal_approx(short.satisfaction(), 0.4))
	var no_demand := FluidNetwork.new()
	no_demand.add(PlacedBuilding.new(5, tank, Vector2i(9, 9)))
	_check("sin demanda: satisfacción 1", is_equal_approx(no_demand.satisfaction(), 1.0) and is_zero_approx(no_demand.supply))

	# 4) Dos fluidos distintos en una red: no vale.
	var cw: PlacedBuilding = PlacedBuilding.new(6, clean_well, Vector2i(7, 7))
	cw.pump_outlets = 2
	var mixed_net := FluidNetwork.new()
	mixed_net.add(w)
	mixed_net.add(cw)
	_check("mezcla: red no válida y sin agua", mixed_net.mixed and not mixed_net.is_valid() and is_zero_approx(mixed_net.satisfaction()))

	# 5) Red eléctrica: el pozo gasta tantos puntos como salidas conectadas y puede sobrecargar al generador.
	var gen: PlacedBuilding = PlacedBuilding.new(7, generator, Vector2i(20, 0))
	w.pump_outlets = 3
	var power := PowerNetwork.new()
	power.add(gen)
	power.add(w)
	_check("energía: 3 salidas gastan 3 de 4", is_equal_approx(power.demand, 3.0) and power.is_powered())
	w.pump_outlets = 5
	var overloaded := PowerNetwork.new()
	overloaded.add(gen)
	overloaded.add(w)
	_check("energía: 5 salidas (5 de 4) sobrecargan", is_equal_approx(overloaded.demand, 5.0) and overloaded.is_overloaded())
	var plain := PowerNetwork.new()
	plain.add(gen)
	plain.add(c)
	_check("energía: un consumidor normal sigue contando su `power`", is_equal_approx(plain.demand, 2.0))

	# 6) En una isla: pozo (0,0)–(1,1), tuberías A (2,0) y B (3,0) y la máquina en (4,0) mirando a B.
	var island := IslandState.new()
	var iw: PlacedBuilding = island.place(well, Vector2i(0, 0))
	var pa: PlacedBuilding = island.place(pipe, Vector2i(2, 0), 1)   # tramo este-oeste (sesión 51: se unen por los extremos)
	var pb: PlacedBuilding = island.place(pipe, Vector2i(3, 0), 1)
	var im: PlacedBuilding = island.place(mixer, Vector2i(4, 0))
	_check("isla: coloca pozo, tuberías y máquina", iw != null and pa != null and pb != null and im != null)
	var fnet: FluidNetwork = island.get_fluid_network(iw.id)
	_check("isla: pozo, dos tuberías y máquina en una red", fnet != null and fnet.members.size() == 4
			and island.get_fluid_network(im.id) == fnet and island.get_fluid_networks().size() == 1)
	_check("isla: 1 salida conectada, 8 L/min para 20", iw.pump_outlets == 1 and is_equal_approx(fnet.supply, 8.0)
			and is_equal_approx(fnet.demand, 20.0) and is_equal_approx(fnet.satisfaction(), 0.4))
	var pc: PlacedBuilding = island.place(pipe, Vector2i(-1, 1))   # al oeste de la casilla (0,1): segunda salida
	fnet = island.get_fluid_network(iw.id)
	_check("isla: una tubería más en otro lado, 2 salidas y 16 L/min", iw.pump_outlets == 2 and is_equal_approx(fnet.supply, 16.0)
			and fnet.members.size() == 5)
	var lone: PlacedBuilding = island.place(pipe, Vector2i(10, 10))
	_check("isla: tubería suelta, red aparte sin agua", island.get_fluid_network(lone.id) != fnet
			and is_zero_approx(island.get_fluid_network(lone.id).supply))

	# 6b) Energía: el consumo del pozo sigue a sus salidas conectadas, también al quitar una tubería.
	var island_gen: PlacedBuilding = island.place(generator, Vector2i(6, 3))
	_check("isla: cable del generador al pozo", island.add_cable(island_gen.id, iw.id))
	_check("energía isla: 2 salidas gastan 2 de 4", is_equal_approx(island.get_network(iw.id).demand, 2.0) and island.is_powered(iw.id))
	island.remove(pc.id)
	_check("energía isla: al quitar una tubería gasta 1 y da 8 L/min", is_equal_approx(island.get_network(iw.id).demand, 1.0)
			and iw.pump_outlets == 1 and is_equal_approx(island.get_fluid_network(iw.id).supply, 8.0))
	island.remove(pb.id)
	_check("isla: sin B, la máquina queda aparte", island.get_fluid_network(im.id) != island.get_fluid_network(iw.id)
			and is_zero_approx(island.get_fluid_network(im.id).supply) and island.get_fluid_network(iw.id).members.size() == 2)

	# 7) Dos pozos de fluidos distintos en la misma tubería: red mezclada.
	var mix_island := IslandState.new()
	var w1: PlacedBuilding = mix_island.place(well, Vector2i(0, 0))
	var mp: PlacedBuilding = mix_island.place(pipe, Vector2i(2, 0))
	var w2: PlacedBuilding = mix_island.place(clean_well, Vector2i(3, 0))
	var mnet: FluidNetwork = mix_island.get_fluid_network(mp.id)
	_check("mezcla en isla: agua cruda y depurada en una red", w1 != null and w2 != null and mnet.mixed and w1.pump_outlets == 1
			and w2.pump_outlets == 1 and is_zero_approx(mnet.satisfaction()))

	# 8) Puerto contra puerto, sin tubería: el pozo y un depósito pegados; y un puerto girado.
	var direct := IslandState.new()
	var dw: PlacedBuilding = direct.place(well, Vector2i(0, 0))
	var dt: PlacedBuilding = direct.place(tank, Vector2i(2, 0))
	var direct_net: FluidNetwork = direct.get_fluid_network(dw.id)   # recalcula las redes y las salidas del pozo
	_check("directo: el depósito pegado al pozo, de frente", dw.pump_outlets == 1 and direct.get_fluid_network(dt.id) == direct_net
			and is_equal_approx(direct_net.capacity, 500.0))
	var turned := IslandState.new()
	var tm: PlacedBuilding = turned.place(mixer, Vector2i(6, 6), 2)   # girada media vuelta: su puerto mira al este
	var tp: PlacedBuilding = turned.place(pipe, Vector2i(7, 6))
	_check("girada: el puerto sigue al giro", turned.get_fluid_network(tm.id) == turned.get_fluid_network(tp.id) and turned.get_fluid_network(tm.id).members.size() == 2)
	var wrong := IslandState.new()
	var wm: PlacedBuilding = wrong.place(mixer, Vector2i(6, 6))
	wrong.place(pipe, Vector2i(7, 6))   # al este, pero el puerto mira al oeste
	_check("sin girar: la tubería del lado contrario no se une", wrong.get_fluid_network(wm.id).members.size() == 1)

	# 9) Extremos (sesión 51, como las cintas): dos tuberías paralelas no se unen; una que acaba contra otra, sí (T).
	var ends_island := IslandState.new()
	var e1: PlacedBuilding = ends_island.place(pipe, Vector2i(0, 0))      # norte-sur
	var e2: PlacedBuilding = ends_island.place(pipe, Vector2i(1, 0))      # norte-sur, al lado
	_check("extremos: paralelas, redes distintas", ends_island.get_fluid_network(e1.id) != ends_island.get_fluid_network(e2.id))
	var t_island := IslandState.new()
	var t1: PlacedBuilding = t_island.place(pipe, Vector2i(0, 0))         # norte-sur
	var t2: PlacedBuilding = t_island.place(pipe, Vector2i(1, 0), 3)      # este-oeste: su extremo oeste toca a t1
	_check("extremos: T, misma red", t_island.get_fluid_network(t1.id) == t_island.get_fluid_network(t2.id))
	_check("extremos: curva (entra por la derecha)", PlacedBuilding.pipe_ends_for(0, 1) == ((1 << 0) | (1 << 1))
			and PlacedBuilding.pipe_ends_for(1, 0) == ((1 << 1) | (1 << 3)))
	var saved := IslandState.new()
	var bent: PlacedBuilding = saved.place(pipe, Vector2i(5, 5), 2, false, 2)
	var data_dict: Dictionary = bent.to_data()
	_check("extremos: la curva se guarda", int(data_dict.get("turn", -1)) == 2)

	if _failures == 0:
		print("--- Fluidos: TODO OK ---")
	else:
		print("--- Fluidos: %d FALLOS ---" % _failures)


func _check(label: String, condition: bool) -> void:
	if condition:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)


## Puerto de fluidos sencillo para las pruebas.
func _port(cell: Vector2i, side: PortData.PortSide) -> PortData:
	var port := PortData.new()
	port.cell = cell
	port.side = side
	return port


func _west_port() -> Array[PortData]:
	var ports: Array[PortData] = [_port(Vector2i.ZERO, PortData.PortSide.WEST)]
	return ports


## Los 8 puertos de un pozo de 2 × 2: dos por lado, uno por casilla de cada lado.
func _well_ports() -> Array[PortData]:
	var ports: Array[PortData] = [
		_port(Vector2i(0, 0), PortData.PortSide.NORTH), _port(Vector2i(1, 0), PortData.PortSide.NORTH),
		_port(Vector2i(0, 1), PortData.PortSide.SOUTH), _port(Vector2i(1, 1), PortData.PortSide.SOUTH),
		_port(Vector2i(0, 0), PortData.PortSide.WEST), _port(Vector2i(0, 1), PortData.PortSide.WEST),
		_port(Vector2i(1, 0), PortData.PortSide.EAST), _port(Vector2i(1, 1), PortData.PortSide.EAST),
	]
	return ports
