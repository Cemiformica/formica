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

	# 4c) Talador de juncos (sesión 46, D-328): con los juncos elegidos, cosecha las matas maduras, sin esqueje, y deja el resto.
	var rush_cutter: PlacedBuilding = island.place(cutter_data, Vector2i(70, 0))
	rush_cutter.harvest_target = PlacedBuilding.HARVEST_RUSH
	var rush_cells: Array[Vector2i] = rush_cutter.get_harvest_cells()
	island.add_rush(rush_cells[0])
	island.add_rush(rush_cells[1])
	island.add_esparto(rush_cells[2])
	var rush_solar: PlacedBuilding = island.place(solar_data, Vector2i(74, 0))
	island.add_cable(rush_solar.id, rush_cutter.id)
	Simulation.advance(6.0)
	_check("talador de juncos: 2 matas → 4 haces, sin fibra, esqueje ni madera", rush_cutter.output.get_total(rush_item) == 4
			and rush_cutter.output.get_total(fiber) == 0 and rush_cutter.output.get_total(rush_cutting) == 0
			and rush_cutter.output.get_total(wood) == 0)
	_check("deja los rebrotes y el esparto maduro", island.nature[rush_cells[0]].is_rush() and not island.nature[rush_cells[0]].is_ripe_rush()
			and island.nature[rush_cells[2]].is_ripe_esparto())
	var rush_cutter_copy: PlacedBuilding = PlacedBuilding.from_data(JSON.parse_string(JSON.stringify(rush_cutter.to_data())))
	_check("guarda que cosecha juncos", rush_cutter_copy != null and rush_cutter_copy.harvest_target == PlacedBuilding.HARVEST_RUSH)
	var rush_rates: Dictionary = rush_cutter.rates_per_minute(island)
	_check("ritmo del talador de juncos: sale el haz, no la madera", rush_rates["out"].has(rush_item) and not rush_rates["out"].has(wood))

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

	# 6) Resina del pino y palmera datilera (sesión 43).
	var resin: ItemData = Content.find_item(&"resin")
	var date: ItemData = Content.find_item(&"date")
	var date_seed: ItemData = Content.find_item(&"date_seed")
	_check("contenido: resina, dátil y semilla de palmera (que planta palmeras)", resin != null and date != null and date_seed != null
			and date_seed.plants_tree == NatureState.DATE_PALM and NatureState.SEED_ITEMS[NatureState.DATE_PALM] == &"date_seed")
	_check("resina: 49 % de probabilidad", is_equal_approx(NatureState.PINE_RESIN_CHANCE, 0.49)
			and is_equal_approx(island.resin_chance, 0.49))
	island.resin_chance = 1.0
	island.add_tree(Vector2i(52, 40), NatureState.Stage.MATURE, NatureState.PINE)
	var lucky: Dictionary[ItemData, int] = island.chop_tree(Vector2i(52, 40), true)
	_check("pino a mano con suerte: 4 de madera, 1 piña y 1 resina", lucky.get(wood, 0) == 4 and lucky.get(pine_cone, 0) == 1
			and lucky.get(resin, 0) == 1 and lucky.size() == 3)
	island.resin_chance = 0.0
	island.add_tree(Vector2i(54, 40), NatureState.Stage.MATURE, NatureState.PINE)
	_check("pino a mano sin suerte: sin resina", not island.chop_tree(Vector2i(54, 40), true).has(resin))
	island.resin_chance = 1.0
	island.add_tree(Vector2i(56, 40), NatureState.Stage.MATURE, NatureState.PINE)
	_check("pino con el talador: solo madera", _only(island.chop_tree(Vector2i(56, 40), false), wood, 4))
	island.add_tree(Vector2i(58, 40), NatureState.Stage.MATURE, NatureState.OAK)
	_check("el roble nunca da resina", not island.chop_tree(Vector2i(58, 40), true).has(resin))
	island.resin_chance = NatureState.PINE_RESIN_CHANCE
	var resin_count: int = 0
	var resin_trials: int = 600
	for _i: int in resin_trials:
		island.add_tree(Vector2i(50, 50), NatureState.Stage.MATURE, NatureState.PINE)
		if island.chop_tree(Vector2i(50, 50), true).has(resin):
			resin_count += 1
		island.uproot_stump(Vector2i(50, 50))
	_check("resina: ronda el 49 %% en %d pinos (%d)" % [resin_trials, resin_count],
			resin_count > resin_trials * 0.4 and resin_count < resin_trials * 0.58)   # en decimales (sesión 48: avisaba de división entera)

	var upland_pines: int = 0
	var low_pines: int = 0
	for x: int in 400:
		var zone_cell := Vector2i(x, 3)
		low_pines += 1 if NatureState.zoned_wild_species(zone_cell, false) == NatureState.PINE else 0
		upland_pines += 1 if NatureState.zoned_wild_species(zone_cell, true) == NatureState.PINE else 0
	_check("zonas: abajo ningún pino salvaje; arriba, algunos pero no todos", low_pines == 0 and upland_pines > 60 and upland_pines < 220)
	_check("palmera: se planta en cualquier suelo libre sin plano, y el roble también",
			island.can_plant_species(Vector2i(70, 8), NatureState.DATE_PALM) and island.can_plant_species(Vector2i(70, 8), NatureState.OAK))

	var palm := Vector2i(52, 44)
	island.add_tree(palm, NatureState.Stage.MATURE, NatureState.DATE_PALM)
	_check("palmera: madura, sin dátiles al principio y bloquea la casilla", island.nature[palm].is_palm() and island.nature[palm].is_mature_tree()
			and not island.nature[palm].has_ripe_fruit() and not island.can_place(crusher, palm))
	_check("sacudirla sin dátiles no da nada", island.shake_palm(palm).is_empty())
	Simulation.advance(NatureState.DATE_FRUIT_TIME - 1.0)
	_check("un segundo antes: aún sin dátiles", not island.nature[palm].has_ripe_fruit())
	Simulation.advance(1.0)
	_check("%d s: dátiles a punto" % int(NatureState.DATE_FRUIT_TIME), island.nature[palm].has_ripe_fruit())
	_check("sacudirla: solo dátiles y sigue en pie", _only(island.shake_palm(palm), date, NatureState.DATES_PER_HARVEST)
			and island.nature[palm].is_mature_tree() and not island.nature[palm].has_ripe_fruit())
	_check("sacudirla otra vez, enseguida: nada", island.shake_palm(palm).is_empty())
	Simulation.advance(NatureState.DATE_FRUIT_TIME)
	_check("vuelve a dar dátiles", island.nature[palm].has_ripe_fruit())
	var palm_gain: Dictionary[ItemData, int] = island.chop_tree(palm, true)
	_check("talada a mano con dátiles: 4 de madera (la de siempre), semilla y dátiles", palm_gain.get(wood, 0) == 4
			and palm_gain.get(date_seed, 0) == 1 and palm_gain.get(date, 0) == NatureState.DATES_PER_HARVEST and palm_gain.size() == 3)
	_check("queda un tocón de palmera sin dátiles", island.nature[palm].is_stump() and island.nature[palm].is_palm()
			and not island.nature[palm].fruit)
	Simulation.advance(NatureState.STAGE_TIME * 3.0)
	_check("rebrota y madura sin dátiles", island.nature[palm].is_mature_tree() and not island.nature[palm].has_ripe_fruit())
	var bare: Dictionary[ItemData, int] = island.chop_tree(palm, true)
	_check("talada sin dátiles: solo madera y semilla", bare.get(wood, 0) == 4 and bare.get(date_seed, 0) == 1 and bare.size() == 2)
	var cutter_palm := Vector2i(54, 44)
	island.add_tree(cutter_palm, NatureState.Stage.MATURE, NatureState.DATE_PALM)
	island.nature[cutter_palm].fruit = true
	_check("palmera con el talador: solo madera", _only(island.chop_tree(cutter_palm, false), wood, 4))
	island.add_tree(Vector2i(56, 44), NatureState.Stage.YOUNG, NatureState.DATE_PALM)
	Simulation.advance(NatureState.STAGE_TIME - 1.0)
	_check("la palmera joven no da dátiles ni se sacude", island.nature[Vector2i(56, 44)].stage == NatureState.Stage.YOUNG
			and island.shake_palm(Vector2i(56, 44)).is_empty() and not island.nature[Vector2i(56, 44)].fruit)

	# Guardar y cargar palmeras: con dátiles, madura contando y joven.
	var palm_a := Vector2i(52, 48)
	var palm_b := Vector2i(54, 48)
	var palm_c := Vector2i(56, 48)
	island.add_tree(palm_a, NatureState.Stage.MATURE, NatureState.DATE_PALM)
	island.nature[palm_a].fruit = true
	island.add_tree(palm_b, NatureState.Stage.MATURE, NatureState.DATE_PALM)
	island.add_tree(palm_c, NatureState.Stage.YOUNG, NatureState.DATE_PALM)
	Simulation.advance(30.0)
	var palm_restored := IslandState.new()
	palm_restored.load_data(JSON.parse_string(JSON.stringify(island.to_data())))
	var copy_a: NatureState = palm_restored.nature.get(palm_a, null)
	var copy_b: NatureState = palm_restored.nature.get(palm_b, null)
	var copy_c: NatureState = palm_restored.nature.get(palm_c, null)
	_check("cargada: la palmera con dátiles", copy_a != null and copy_a.is_palm() and copy_a.has_ripe_fruit())
	_check("cargada: la palmera madura que aún cuenta, con su tiempo", copy_b != null and copy_b.is_palm() and copy_b.is_mature_tree()
			and not copy_b.fruit and copy_b.timer > 0.0 and is_equal_approx(copy_b.timer, island.nature[palm_b].timer))
	_check("cargada: la palmera joven", copy_c != null and copy_c.is_palm() and copy_c.stage == NatureState.Stage.YOUNG)

	# 9) Abono (sesión 48): una parcela abonada hace crecer su brote 1,5 veces más rápido y gasta una carga al madurar;
	# la de al lado, sin abono, sigue a su ritmo. El abono se guarda con la parcela.
	var plot_data: BuildingData = Content.find_building(&"farm_plot")
	var fed_cell := Vector2i(40, 40)
	var plain_cell := Vector2i(42, 40)
	var fed: PlacedBuilding = island.place(plot_data, fed_cell)
	var plain: PlacedBuilding = island.place(plot_data, plain_cell)
	_check("abono: dos parcelas puestas", fed != null and plain != null)
	if fed != null and plain != null:
		island.add_tree(fed_cell, NatureState.Stage.SPROUT, NatureState.OAK)
		island.add_tree(plain_cell, NatureState.Stage.SPROUT, NatureState.OAK)
		_check("abono: fuera de una parcela no se puede", not island.can_fertilize(Vector2i(44, 40)))
		_check("abono: se abona y queda llena (no admite más)", island.fertilize(fed_cell)
				and fed.fertilizer_charges == PlacedBuilding.FERTILIZER_CHARGES and not island.can_fertilize(fed_cell))
		Simulation.advance(NatureState.STAGE_TIME * 2.0 / PlacedBuilding.FERTILIZER_SPEED + 1.0)
		_check("abono: el brote abonado ya es maduro y el otro no", island.nature[fed_cell].is_mature_tree()
				and not island.nature[plain_cell].is_mature_tree())
		_check("abono: al madurar gasta una carga", fed.fertilizer_charges == PlacedBuilding.FERTILIZER_CHARGES - 1
				and plain.fertilizer_charges == 0 and island.can_fertilize(fed_cell))
		var plot_restored := IslandState.new()
		plot_restored.load_data(JSON.parse_string(JSON.stringify(island.to_data())))
		var fed_copy: PlacedBuilding = plot_restored.get_at(fed_cell)
		var plain_copy: PlacedBuilding = plot_restored.get_at(plain_cell)
		_check("cargada: la parcela conserva su abono y la otra sigue sin él", fed_copy != null and plain_copy != null
				and fed_copy.fertilizer_charges == PlacedBuilding.FERTILIZER_CHARGES - 1 and plain_copy.fertilizer_charges == 0)
	# 9b) La semilla de dátil también se planta en una parcela libre (sesión 48, César), y no en una ocupada.
	var palm_plot: PlacedBuilding = island.place(plot_data, Vector2i(46, 40))
	_check("palmera: se puede plantar en una parcela libre", palm_plot != null
			and island.can_plant_species(Vector2i(46, 40), NatureState.DATE_PALM))
	_check("palmera: no en una parcela con algo plantado", not island.can_plant_species(fed_cell, NatureState.DATE_PALM))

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
