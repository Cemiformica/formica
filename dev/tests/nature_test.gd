extends Node
## Prueba de árboles, esparto y talador (B2.7a; esparto en la sesión 32), solo en datos (solo desarrollo).
## Ejecuta con F6 y mira la pestaña Salida: cada comprobación imprime OK o FALLO.
##
## Plano: talador de 3×1 en (−1,0) (casillas x −1..1) mirando al norte (giro 0) → tala la arboleda de 3×3
## en x −1..1, y −3..−1.
## Placa solar 2×2 en (4,0) unida al talador con un cable. Árbol suelto para talar a mano en (8,8).

var _failures: int = 0


func _ready() -> void:
	var cutter_data: BuildingData = Content.find_building(&"tree_cutter")
	var solar_data: BuildingData = Content.find_building(&"solar_panel")
	var crusher: BuildingData = Content.find_building(&"crusher")
	var wood: ItemData = Content.find_item(&"wood")
	var seed_item: ItemData = Content.find_item(&"acorn")
	var pine_cone: ItemData = Content.find_item(&"pine_cone")
	_check("contenido: talador 3×1, área 3×3, sin reflejo, y semillas", cutter_data != null and cutter_data.size == Vector2i(3, 1)
			and cutter_data.harvest_area == Vector2i(3, 3) and not cutter_data.can_flip() and seed_item != null and pine_cone != null)
	_check("contenido: la bellota planta roble y la piña, pino", seed_item.plants_tree == NatureState.OAK
			and pine_cone.plants_tree == NatureState.PINE)

	Simulation.running = false
	WorldState.reset()
	var island: IslandState = WorldState.get_island(&"test_nature")

	# 1) Talar a mano: 4 de madera + 1 semilla, queda un tocón; arrancarlo da 1 y libera la casilla.
	island.add_tree(Vector2i(8, 8), NatureState.Stage.MATURE, NatureState.OAK)
	_check("no se construye sobre un árbol", not island.can_place(crusher, Vector2i(8, 8)))
	var gained: Dictionary[ItemData, int] = island.chop_tree(Vector2i(8, 8), true)
	_check("a mano: 4 de madera y 1 bellota (roble)", gained.get(wood, 0) == 4 and gained.get(seed_item, 0) == 1)
	_check("queda un tocón que bloquea", island.nature[Vector2i(8, 8)].is_stump() and not island.can_place(crusher, Vector2i(8, 8)))
	var root: Dictionary[ItemData, int] = island.uproot_stump(Vector2i(8, 8))
	_check("arrancar: 1 de madera y casilla libre", root.get(wood, 0) == 1 and island.can_place(crusher, Vector2i(8, 8)))

	# 1b) Especies (C1.9): el pino da piña; plantada, se queda su especie; los salvajes siguen la regla.
	island.add_tree(Vector2i(12, 8), NatureState.Stage.MATURE, NatureState.PINE)
	var pine_gain: Dictionary[ItemData, int] = island.chop_tree(Vector2i(12, 8), true)
	_check("pino a mano: 1 piña y ninguna bellota", pine_gain.get(pine_cone, 0) == 1 and not pine_gain.has(seed_item))
	_check("el tocón sigue siendo de pino", island.nature[Vector2i(12, 8)].species == NatureState.PINE)
	_check("plantar: no sobre otro árbol", not island.can_plant(Vector2i(12, 8)) and island.can_plant(Vector2i(14, 8)))
	var wild_ok: bool = true
	for x: int in range(30, 50):
		var wild_cell := Vector2i(x, 30)
		island.add_tree(wild_cell)
		wild_ok = wild_ok and island.nature[wild_cell].species == NatureState.wild_species(wild_cell)
	_check("salvajes: especie según su casilla", wild_ok)

	# 2) Rebrote: el tocón pasa a brote en una fase (STAGE_TIME) y a maduro en tres (180 s desde la sesión 32).
	var phase: float = NatureState.STAGE_TIME
	island.add_tree(Vector2i(10, 10), NatureState.Stage.STUMP)
	Simulation.advance(phase)
	_check("%d s: brote" % int(phase), island.nature[Vector2i(10, 10)].stage == NatureState.Stage.SPROUT)
	Simulation.advance(phase * 2.0 - 1.0)
	_check("un segundo antes: aún joven", island.nature[Vector2i(10, 10)].stage == NatureState.Stage.YOUNG)
	Simulation.advance(1.0)
	_check("%d s: maduro" % int(phase * 3.0), island.nature[Vector2i(10, 10)].is_mature_tree())

	# 2b) Mata de esparto (sesión 32): cosechar a mano da 2 fibra + 1 semilla y deja el rebrote, que madura en
	# ESPARTO_GROW_TIME; arrancarla con la barrena da 1 fibra y libera la casilla.
	var fiber: ItemData = Content.find_item(&"fiber")
	var esparto_seed: ItemData = Content.find_item(&"esparto_seed")
	var grow: float = NatureState.ESPARTO_GROW_TIME
	var mat_cell := Vector2i(16, 8)
	_check("esparto: se pone en casilla libre y bloquea", island.add_esparto(mat_cell) and not island.can_place(crusher, mat_cell)
			and not island.add_esparto(mat_cell) and not island.can_plant(mat_cell))
	_check("esparto: no es un árbol ni un tocón", not island.nature[mat_cell].is_mature_tree() and not island.nature[mat_cell].is_stump()
			and island.chop_tree(mat_cell, true).is_empty() and island.uproot_stump(mat_cell).is_empty())
	var mat_gain: Dictionary[ItemData, int] = island.harvest_esparto(mat_cell, true)
	_check("esparto a mano: 2 fibra y 1 semilla", mat_gain.get(fiber, 0) == 2 and mat_gain.get(esparto_seed, 0) == 1 and mat_gain.size() == 2)
	_check("queda el rebrote, que no se cosecha", island.nature[mat_cell].is_esparto() and not island.nature[mat_cell].is_ripe_esparto()
			and island.harvest_esparto(mat_cell, true).is_empty())
	Simulation.advance(grow - 1.0)
	_check("un segundo antes: aún rebrote", not island.nature[mat_cell].is_ripe_esparto())
	Simulation.advance(1.0)
	_check("%d s: madura otra vez" % int(grow), island.nature[mat_cell].is_ripe_esparto())
	_check("sin semilla (talador): solo 2 fibra", _only(island.harvest_esparto(mat_cell, false), fiber, 2))
	var mat_root: Dictionary[ItemData, int] = island.uproot_esparto(mat_cell)
	_check("arrancar el rebrote: 1 fibra y casilla libre", _only(mat_root, fiber, 1) and island.can_place(crusher, mat_cell)
			and island.esparto_count() == 0)

	# 2c) Mata de juncos (sesión 40): 2 haces + 1 esqueje a mano, rebrote que madura solo, arrancar da 1 haz.
	var rush_item: ItemData = Content.find_item(&"rush")
	var rush_cutting: ItemData = Content.find_item(&"rush_cutting")
	var rush_grow: float = NatureState.RUSH_GROW_TIME
	var rush_cell := Vector2i(24, 8)
	_check("contenido: el esqueje planta juncos", rush_item != null and rush_cutting != null and rush_cutting.plants_tree == NatureState.RUSH)
	_check("junco: se pone en casilla libre y bloquea", island.add_rush(rush_cell) and not island.can_place(crusher, rush_cell)
			and not island.add_rush(rush_cell) and not island.can_plant(rush_cell))
	_check("junco: ni árbol, ni esparto, ni tocón", island.nature[rush_cell].is_rush() and not island.nature[rush_cell].is_esparto()
			and not island.nature[rush_cell].is_mature_tree() and not island.nature[rush_cell].is_stump()
			and island.harvest_esparto(rush_cell, true).is_empty() and island.chop_tree(rush_cell, true).is_empty())
	var rush_gain: Dictionary[ItemData, int] = island.harvest_rush(rush_cell, true)
	_check("junco a mano: 2 haces y 1 esqueje", rush_gain.get(rush_item, 0) == 2 and rush_gain.get(rush_cutting, 0) == 1 and rush_gain.size() == 2)
	_check("queda el rebrote, que no se cosecha", island.nature[rush_cell].is_rush() and not island.nature[rush_cell].is_ripe_rush()
			and island.harvest_rush(rush_cell, true).is_empty())
	Simulation.advance(rush_grow - 1.0)
	_check("un segundo antes: aún rebrote", not island.nature[rush_cell].is_ripe_rush())
	Simulation.advance(1.0)
	_check("%d s: maduro otra vez" % int(rush_grow), island.nature[rush_cell].is_ripe_rush())
	_check("sin esqueje: solo 2 haces", _only(island.harvest_rush(rush_cell, false), rush_item, 2))
	_check("arrancar el rebrote: 1 haz y casilla libre", _only(island.uproot_rush(rush_cell), rush_item, 1)
			and island.can_place(crusher, rush_cell) and island.rush_count() == 0)
	_check("sin plano, el esqueje no se planta en cualquier suelo", not island.can_plant_species(Vector2i(28, 8), NatureState.RUSH)
			and island.can_plant_species(Vector2i(28, 8), NatureState.ESPARTO))
	island.add_rush(Vector2i(26, 8))
	island.add_rush(Vector2i(28, 8), NatureState.Stage.STUMP)
	Simulation.advance(20.0)   # rebrote a medio crecer, para el guardado
	_check("junco: dos matas", island.rush_count() == 2)
	# Las matas de esparto para el guardado van las últimas: las esperas de arriba las habrían madurado.
	island.add_esparto(Vector2i(18, 8))
	island.add_esparto(Vector2i(20, 8), NatureState.Stage.STUMP)
	Simulation.advance(30.0)   # rebrote a medio crecer, para el guardado
	_check("esparto: dos matas", island.esparto_count() == 2)

	# 3) El área del talador depende de su giro.
	var cutter: PlacedBuilding = island.place(cutter_data, Vector2i(-1, 0))
	var cells: Array[Vector2i] = cutter.get_harvest_cells()
	_check("área sin girar: justo delante de sus 3 casillas (norte)", cells.size() == 9 and cells.has(Vector2i(-1, -3))
			and cells.has(Vector2i(1, -1)) and not cells.has(Vector2i(0, 0)) and not cells.has(Vector2i(2, -1)))
	# Girado 90° en (20,0): ocupa x 20, y 0..2 y tala x 21..23, y 0..2 (al este).
	var turned := PlacedBuilding.new(99, cutter_data, Vector2i(20, 0), 1)
	var turned_cells: Array[Vector2i] = turned.get_harvest_cells()
	_check("área girada 90°: al este", turned_cells.size() == 9 and turned_cells.has(Vector2i(23, 0))
			and turned_cells.has(Vector2i(21, 2)) and not turned_cells.has(Vector2i(20, 1)) and not turned_cells.has(Vector2i(21, -1)))
	# Girado 180° en (40,0): ocupa x 40..42, y 0 y tala x 40..42, y 1..3 (al sur).
	var south := PlacedBuilding.new(98, cutter_data, Vector2i(40, 0), 2)
	var south_cells: Array[Vector2i] = south.get_harvest_cells()
	_check("área girada 180°: al sur", south_cells.has(Vector2i(40, 3)) and south_cells.has(Vector2i(42, 1)) and not south_cells.has(Vector2i(41, -1)))

	# 4) Arboleda de 9 árboles maduros delante del talador.
	for x: int in range(-1, 2):
		for y: int in range(-3, 0):
			island.add_tree(Vector2i(x, y))
	Simulation.advance(4.0)
	_check("sin energía: no tala", cutter.output.get_total(wood) == 0)

	var solar: PlacedBuilding = island.place(solar_data, Vector2i(4, 0))
	island.add_cable(solar.id, cutter.id)
	Simulation.advance(2.0)
	_check("con energía: tala uno en 2 s (4 de madera)", cutter.output.get_total(wood) == 4)
	Simulation.advance(16.0)
	_check("en 18 s, los 9 (36 de madera, sin semillas)", cutter.output.get_total(wood) == 36 and cutter.output.get_total(seed_item) == 0)
	var stumps: int = 0
	for cell: Vector2i in cells:
		if island.nature[cell].is_stump():
			stumps += 1
	_check("deja 9 tocones (no replanta: rebrotan solos)", stumps == 9)
	Simulation.advance(10.0)
	_check("sin maduros: espera", cutter.output.get_total(wood) == 36)

	# 4b) Talador de fibra (sesión 32): con la fibra elegida, cosecha las matas maduras y deja los árboles.
	var fiber_cutter: PlacedBuilding = island.place(cutter_data, Vector2i(60, 0))
	fiber_cutter.harvest_target = PlacedBuilding.HARVEST_FIBER
	var fiber_cells: Array[Vector2i] = fiber_cutter.get_harvest_cells()
	island.add_esparto(fiber_cells[0])
	island.add_esparto(fiber_cells[1])
	island.add_tree(fiber_cells[2])
	var fiber_solar: PlacedBuilding = island.place(solar_data, Vector2i(64, 0))
	island.add_cable(fiber_solar.id, fiber_cutter.id)
	Simulation.advance(6.0)
	_check("talador de fibra: 2 matas → 4 fibra, sin madera ni semillas", fiber_cutter.output.get_total(fiber) == 4
			and fiber_cutter.output.get_total(wood) == 0 and fiber_cutter.output.get_total(esparto_seed) == 0)
	_check("deja los rebrotes y el árbol", island.nature[fiber_cells[0]].is_esparto() and not island.nature[fiber_cells[0]].is_ripe_esparto()
			and island.nature[fiber_cells[2]].is_mature_tree())
	var fiber_copy: PlacedBuilding = PlacedBuilding.from_data(JSON.parse_string(JSON.stringify(fiber_cutter.to_data())))
	_check("guarda lo que cosecha", fiber_copy != null and fiber_copy.harvest_target == PlacedBuilding.HARVEST_FIBER)

	# 5) Guardar y cargar la naturaleza: fase y tiempo.
	var restored := IslandState.new()
	restored.load_data(JSON.parse_string(JSON.stringify(island.to_data())))
	var original: NatureState = island.nature[Vector2i(0, -2)]
	var copy: NatureState = restored.nature.get(Vector2i(0, -2), null)
	_check("cargada: fase y tiempo del árbol", copy != null and copy.stage == original.stage and is_equal_approx(copy.timer, original.timer))
	var pine_copy: NatureState = restored.nature.get(Vector2i(12, 8), null)
	_check("cargada: la especie", pine_copy != null and pine_copy.species == NatureState.PINE)
	var ripe_copy: NatureState = restored.nature.get(Vector2i(18, 8), null)
	var sprout_copy: NatureState = restored.nature.get(Vector2i(20, 8), null)
	_check("cargada: el esparto maduro y el rebrote con su tiempo", ripe_copy != null and ripe_copy.is_ripe_esparto()
			and sprout_copy != null and sprout_copy.is_esparto() and not sprout_copy.is_ripe_esparto()
			and is_equal_approx(sprout_copy.timer, island.nature[Vector2i(20, 8)].timer) and sprout_copy.timer > 0.0)
	var rush_ripe_copy: NatureState = restored.nature.get(Vector2i(26, 8), null)
	var rush_sprout_copy: NatureState = restored.nature.get(Vector2i(28, 8), null)
	_check("cargada: el junco maduro y el rebrote con su tiempo", rush_ripe_copy != null and rush_ripe_copy.is_ripe_rush()
			and rush_sprout_copy != null and rush_sprout_copy.is_rush() and not rush_sprout_copy.is_ripe_rush()
			and is_equal_approx(rush_sprout_copy.timer, island.nature[Vector2i(28, 8)].timer) and rush_sprout_copy.timer > 0.0)
	# Partida de antes de C1.9 (sin especie): sale con la regla de los salvajes.
	var old_data: Dictionary = JSON.parse_string(JSON.stringify(island.to_data()))
	for entry: Dictionary in old_data["nature"]:
		entry.erase("sp")
	var old_island := IslandState.new()
	old_island.load_data(old_data)
	var old_tree: NatureState = old_island.nature.get(Vector2i(12, 8), null)
	_check("partida antigua: especie de salvaje", old_tree != null and old_tree.species == NatureState.wild_species(Vector2i(12, 8)))

	WorldState.reset()
	Simulation.running = true
	if _failures == 0:
		print("--- Naturaleza y talador: TODO OK ---")
	else:
		print("--- Naturaleza y talador: %d FALLOS ---" % _failures)


## ¿Da solo `amount` de `item` y nada más?
func _only(gained: Dictionary[ItemData, int], item: ItemData, amount: int) -> bool:
	return gained.size() == 1 and gained.get(item, 0) == amount


func _check(label: String, condition: bool) -> void:
	if condition:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)
