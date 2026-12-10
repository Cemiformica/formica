extends Node
## Prueba del índice del libro de recetas (sesión 48), solo con los datos del catálogo (solo desarrollo).
## Ejecuta con F6 y mira la pestaña Salida: cada comprobación imprime OK o FALLO. Al final lista, como información, los
## ítems que no salen de ninguna receta (se consiguen talando, picando, recogiendo… y el libro los explicará aparte).

var _failures: int = 0


func _ready() -> void:
	RecipeIndex.rebuild()
	var ingot: ItemData = Content.find_item(&"copper_ingot")
	var ore: ItemData = Content.find_item(&"copper_ore")
	var stone: ItemData = Content.find_item(&"stone")
	var crushed_charcoal: ItemData = Content.find_item(&"crushed_charcoal")
	var resin: ItemData = Content.find_item(&"resin")
	var smelt: RecipeData = Content.find_recipe(&"smelt_copper")
	var resmelt: RecipeData = Content.find_recipe(&"resmelt_slag")
	var crush_charcoal: RecipeData = Content.find_recipe(&"crush_charcoal")
	var fertilizer: RecipeData = Content.find_recipe(&"make_fertilizer")
	var crush_stone: RecipeData = Content.find_recipe(&"crush_stone")
	var furnace: BuildingData = Content.find_building(&"furnace")
	var crusher: BuildingData = Content.find_building(&"crusher")
	var workbench: BuildingData = Content.find_building(&"workbench")
	_check("contenido: están los ítems, recetas y construcciones de la prueba", ingot != null and ore != null and stone != null
			and crushed_charcoal != null and resin != null and smelt != null and resmelt != null and crush_charcoal != null
			and fertilizer != null and crush_stone != null and furnace != null and crusher != null and workbench != null)

	# Cómo se hace
	var ingot_ways: Array[RecipeData] = RecipeIndex.ways_to_make(ingot)
	_check("el lingote de cobre sale de fundir mineral y de refundir escoria", ingot_ways.has(smelt) and ingot_ways.has(resmelt))
	_check("las dos recetas del lingote se hacen en el horno", _only_station(smelt, furnace) and _only_station(resmelt, furnace))
	var charcoal_ways: Array[RecipeData] = RecipeIndex.ways_to_make(crushed_charcoal)
	_check("el carbón triturado sale de la trituradora", charcoal_ways.size() == 1 and charcoal_ways[0] == crush_charcoal
			and _only_station(crush_charcoal, crusher))
	_check("la resina no sale de ninguna receta", RecipeIndex.ways_to_make(resin).is_empty())

	# Para qué sirve
	_check("el carbón triturado sirve para el abono, en el banco", RecipeIndex.uses_of(crushed_charcoal).has(fertilizer)
			and RecipeIndex.stations_of(fertilizer).has(workbench))
	_check("la piedra se tritura y la piden el horno y la trituradora", RecipeIndex.uses_of(stone).has(crush_stone)
			and RecipeIndex.buildings_using(stone).has(furnace) and RecipeIndex.buildings_using(stone).has(crusher))

	# Por minuto
	_check("fundir mineral: 7,5 lingotes y 15 de mineral por minuto", is_equal_approx(RecipeIndex.per_minute(smelt, ingot), 7.5)
			and is_equal_approx(RecipeIndex.per_minute(smelt, ore), 15.0))
	_check("por minuto de algo que la receta no usa: 0", RecipeIndex.per_minute(smelt, stone) == 0.0)

	# Ruta completa (paso 5): el abono pide en bruto 6 madera (por el carbón) y 1 esparto, y pasa por banco, trituradora
	# y carbonera; la escoria triturada sale de la escoria, que es un subproducto y cuenta como en bruto.
	var wood: ItemData = Content.find_item(&"wood")
	var fiber: ItemData = Content.find_item(&"fiber")
	var slag: ItemData = Content.find_item(&"slag")
	var kiln: BuildingData = Content.find_building(&"charcoal_kiln")
	var fertilizer_item: ItemData = Content.find_item(&"fertilizer")
	var fertilizer_route: Dictionary = RecipeIndex.route(fertilizer_item)
	var fertilizer_raw: Dictionary = fertilizer_route["raw"]
	var fertilizer_stations: Array = fertilizer_route["stations"]
	_check("ruta del abono: 6 madera y 1 esparto, nada más", fertilizer_raw.size() == 2
			and is_equal_approx(fertilizer_raw.get(wood, 0.0), 6.0) and is_equal_approx(fertilizer_raw.get(fiber, 0.0), 1.0))
	_check("ruta del abono: banco, trituradora y carbonera", fertilizer_stations.size() == 3 and fertilizer_stations[0] == workbench
			and fertilizer_stations.has(crusher) and fertilizer_stations.has(kiln))
	var ingot_raw: Dictionary = RecipeIndex.route(ingot)["raw"]
	_check("ruta del lingote: 2 mineral y 3 madera", is_equal_approx(ingot_raw.get(ore, 0.0), 2.0)
			and is_equal_approx(ingot_raw.get(wood, 0.0), 3.0))
	var slag_raw: Dictionary = RecipeIndex.route(Content.find_item(&"crushed_slag"))["raw"]
	_check("la escoria es subproducto: cuenta como en bruto", RecipeIndex.main_recipe(slag) == null
			and slag_raw.size() == 1 and is_equal_approx(slag_raw.get(slag, 0.0), 1.0))
	_check("lo que no se fabrica es su propia ruta", RecipeIndex.route(wood)["raw"].size() == 1
			and RecipeIndex.route(wood)["stations"].is_empty())

	# Todas las recetas tienen dónde hacerse
	var homeless: PackedStringArray = []
	for recipe: RecipeData in Content.CATALOG.recipes:
		if RecipeIndex.stations_of(recipe).is_empty():
			homeless.append(String(recipe.id))
	_check("todas las recetas del catálogo se hacen en alguna construcción %s" % str(homeless), homeless.is_empty())

	var raw: PackedStringArray = []
	for item: ItemData in Content.CATALOG.items:
		if RecipeIndex.ways_to_make(item).is_empty():
			raw.append(String(item.id))
	print("INFO  ítems sin receta (", raw.size(), "): ", ", ".join(raw))
	# Paso 2 (sesión 48): los que no salen de una receta dicen cómo se consiguen, con su texto traducido.
	var silent: PackedStringArray = []
	for item: ItemData in Content.CATALOG.items:
		if RecipeIndex.ways_to_make(item).is_empty() and (item.source_key == "" or tr(item.source_key) == item.source_key):
			silent.append(String(item.id))
	_check("los ítems sin receta dicen cómo se consiguen %s" % str(silent), silent.is_empty())

	if _failures == 0:
		print("--- Índice de recetas: TODO OK ---")
	else:
		print("--- Índice de recetas: %d FALLOS ---" % _failures)


## ¿Se hace `recipe` solo en `building`?
func _only_station(recipe: RecipeData, building: BuildingData) -> bool:
	var stations: Array[BuildingData] = RecipeIndex.stations_of(recipe)
	return stations.size() == 1 and stations[0] == building


func _check(label: String, condition: bool) -> void:
	if condition:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)
