extends Node
## Prueba de `Simulation` con dos trituradoras solo en datos (solo desarrollo).
## Ejecuta con F6 y mira la pestaña Salida: cada comprobación imprime OK o FALLO.
## La isla de prueba nunca se carga en pantalla: las máquinas producen igual.
## Tarda 1 segundo en terminar (el bloque 4 espera en tiempo real).

var _failures: int = 0


func _ready() -> void:
	# Desde la sesión 47 la trituradora gasta energía: aquí se prueba sin red, con una copia que no la necesita.
	var crusher: BuildingData = Content.find_building(&"crusher").duplicate() as BuildingData
	crusher.power = 0.0
	var stone: ItemData = Content.find_item(&"stone")
	var gravel: ItemData = Content.find_item(&"gravel")

	Simulation.running = false # aquí mandamos nosotros con advance()
	WorldState.reset()
	var island: IslandState = WorldState.get_island(&"test_island")
	var m1: PlacedBuilding = island.place(crusher, Vector2i(0, 0))
	var m2: PlacedBuilding = island.place(crusher, Vector2i(2, 0))
	m1.input.add_item(stone, 20)
	m2.input.add_item(stone, 5)

	# 1) 30 s a 3 s por ciclo = 10 ciclos. m2 se queda sin piedra a los 5.
	Simulation.advance(30.0)
	_check("m1: 10 de grava", m1.output.get_total(gravel) == 10)
	_check("m1: quedan 10 de piedra", m1.input.get_total(stone) == 10)
	_check("m2: 5 de grava y sin piedra", m2.output.get_total(gravel) == 5 and m2.input.get_total(stone) == 0)
	_check("m2: parada sin progreso", m2.progress == 0.0)

	# 2) Medio ciclo: el progreso se queda a medias y aún no hay grava nueva.
	Simulation.advance(1.5)
	_check("m1: progreso 1,5 s", is_equal_approx(m1.progress, 1.5))
	_check("m1: sigue con 10 de grava", m1.output.get_total(gravel) == 10)

	# 3) Salida llena: la máquina se para y no gasta piedra.
	var m3: PlacedBuilding = island.place(crusher, Vector2i(4, 0))
	m3.output.add_item(gravel, gravel.max_stack)
	m3.input.add_item(stone, 5)
	Simulation.advance(10.0)
	_check("salida llena: no gasta piedra", m3.input.get_total(stone) == 5)
	_check("salida llena: no avanza", m3.progress == 0.0)
	m3.output.remove_item(gravel, 1) # hueco para 1
	Simulation.advance(3.0)
	_check("con hueco: produce 1", m3.output.get_total(gravel) == gravel.max_stack and m3.input.get_total(stone) == 4)

	# 4) En tiempo real: en 1 s da unos 10 pasos sola.
	var before: int = Simulation.tick_count
	Simulation.running = true
	await get_tree().create_timer(1.0).timeout
	var steps: int = Simulation.tick_count - before
	_check("tiempo real: ~10 pasos en 1 s (%d)" % steps, steps >= 8 and steps <= 12)

	# 5) Varias recetas (sesión 47): receta elegible, entrada que solo admite lo de la actual, guardado.
	Simulation.running = false
	var slag: ItemData = Content.find_item(&"slag")
	var second := RecipeData.new()   # receta de prueba: 2 escoria → 1 piedra en 4 s
	second.id = &"test_crush_slag"
	second.inputs = {slag: 2}
	second.outputs = {stone: 1}
	second.duration = 4.0
	var multi: BuildingData = crusher.duplicate() as BuildingData
	multi.id = &"test_multi_crusher"
	multi.recipe = crusher.recipe
	multi.recipes = [crusher.recipe, second]
	multi.ports = []   # sin puertos: solo se prueba la receta
	Content._buildings_by_id[multi.id] = multi
	Content._recipes_by_id[second.id] = second
	var mm: PlacedBuilding = island.place(multi, Vector2i(8, 0))
	_check("multi: empieza con la primera receta", mm != null and mm.recipe == crusher.recipe)
	_check("multi: una sola casilla de material compartida por todas las recetas (sesión 49)", mm.input.get_slot_count() == 1)
	var any_port := PortData.new()
	_check("multi: admite piedra y no escoria", mm.can_accept(stone, any_port) and not mm.can_accept(slag, any_port))
	mm.input.add_item(stone, 3)
	Simulation.advance(3.0)
	_check("multi: hace grava con la primera", mm.output.get_total(gravel) == 1)
	_check("multi: no cambia a una receta que no es suya", not mm.set_recipe(RecipeData.new()))
	mm.progress = 1.0
	_check("multi: cambia de receta y reinicia el ciclo", mm.set_recipe(second) and mm.recipe == second and mm.progress == 0.0)
	_check("multi: con piedra dentro de la única casilla, aún no cabe la escoria", not mm.can_accept(slag, any_port))
	var returned: Dictionary[ItemData, int] = mm.take_unusable_input()   # como hace la ventana al cambiar de receta
	_check("multi: al cambiar, la piedra que sobraba sale de la entrada", returned.get(stone, 0) == 2 and mm.input.get_total(stone) == 0)
	_check("multi: ahora admite escoria y no piedra", mm.can_accept(slag, any_port) and not mm.can_accept(stone, any_port))
	mm.input.add_item(slag, 4)
	Simulation.advance(4.0)
	_check("multi: con la grava de antes en la única casilla de salida, espera sin gastar escoria", mm.output.get_total(gravel) == 1 and mm.input.get_total(slag) == 4 and mm.progress == 0.0)
	mm.output.remove_item(gravel, 1)   # vaciar la salida, como pide la ventana
	Simulation.advance(8.0)
	_check("multi: 2 ciclos de la segunda: 2 de piedra y sin escoria", mm.output.get_total(stone) == 2 and mm.input.get_total(slag) == 0)
	var saved: Dictionary = mm.to_data()
	_check("multi: guarda su receta", saved.get("recipe") == "test_crush_slag")
	var loaded: PlacedBuilding = PlacedBuilding.from_data(saved)
	_check("multi: al cargar vuelve con su receta", loaded != null and loaded.recipe == second)
	var single: BuildingData = crusher.duplicate() as BuildingData
	single.recipes = []   # la trituradora real tiene tres recetas desde la sesión 48
	var plain: PlacedBuilding = island.place(single, Vector2i(12, 0))
	_check("una receta: sin clave 'recipe' en el guardado y sin pestañas", not plain.to_data().has("recipe") and plain.selectable_recipes().size() == 1)
	var real: PlacedBuilding = island.place(crusher, Vector2i(20, 0))
	_check("trituradora real: una sola casilla de entrada con sus tres recetas", real != null and real.selectable_recipes().size() == 3 and real.input.get_slot_count() == 1)

	# 6) Casillas por función (sesión 49, César): horno con una casilla de material y una de combustible.
	var ore: ItemData = Content.find_item(&"copper_ore")
	var charcoal: ItemData = Content.find_item(&"charcoal")
	var crushed_slag: ItemData = Content.find_item(&"crushed_slag")
	var resmelt: RecipeData = Content.find_recipe(&"resmelt_slag")
	var furnace: PlacedBuilding = island.place(Content.find_building(&"furnace"), Vector2i(16, 0))
	_check("horno: se coloca", furnace != null)
	if furnace != null:
		_check("horno: dos casillas de entrada (material y combustible)", furnace.input.get_slot_count() == 2)
		furnace.input.add_item(charcoal, 10)
		furnace.input.add_item(ore, 5)
		_check("horno: el mineral va a la casilla de material", furnace.input.slots[0] != null and furnace.input.slots[0].item == ore)
		_check("horno: el carbón va a la casilla del combustible", furnace.input.slots[1] != null and furnace.input.slots[1].item == charcoal)
		var unit: Dictionary[ItemData, int] = {crushed_slag: 1}
		_check("horno: la escoria triturada no cabe mientras queda mineral en la casilla", not furnace.input.can_add_all(unit))
		_check("horno: al cambiar a refundir, sale el mineral y se queda el carbón",
				furnace.set_recipe(resmelt) and furnace.take_unusable_input().get(ore, 0) == 5 and furnace.input.get_total(charcoal) == 10)
		_check("horno: ahora cabe la escoria triturada", furnace.input.can_add_all(unit))
	Content._buildings_by_id.erase(multi.id)
	Content._recipes_by_id.erase(second.id)

	WorldState.reset()
	if _failures == 0:
		print("--- Simulation: TODO OK ---")
	else:
		print("--- Simulation: %d FALLOS ---" % _failures)


func _check(label: String, condition: bool) -> void:
	if condition:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)
