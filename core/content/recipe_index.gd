class_name RecipeIndex
extends RefCounted
## Índice de recetas para el libro (sesión 48, César: «una especie de libro o ayuda que haga de JEI»). Sale todo del
## catálogo (`Content.CATALOG`), así que cada receta, máquina o construcción nueva aparece sola, sin tocar este script.
## Responde, para un ítem:
## - cómo se hace: las recetas que lo dan (`ways_to_make`) y en qué construcción se hace cada una (`stations_of`);
## - para qué sirve: las recetas que lo gastan (`uses_of`) y las construcciones que lo piden para construirse
##   (`buildings_using`);
## y cuánto pide o da una receta por minuto (`per_minute`). Y la ruta completa (`route`, sesión 48, paso 5): lo que hace
## falta en bruto para 1 unidad y por qué construcciones pasa.
## Se construye la primera vez que se pregunta y se comparte (es contenido, no cambia durante la partida).
## Las mejoras del banco (módulo de mochila) no dan ítems: cuentan como uso de lo que piden sus niveles.

static var _built: bool = false
## id del ítem → recetas que lo dan / que lo gastan.
static var _made_by: Dictionary[StringName, Array] = {}
static var _used_by: Dictionary[StringName, Array] = {}
## id del ítem → construcciones que lo piden en su coste.
static var _built_with: Dictionary[StringName, Array] = {}
## Receta → construcciones donde se hace (máquinas con `recipe` o `recipes`, el banco con `crafting_recipes`).
static var _stations: Dictionary[RecipeData, Array] = {}


## Recetas que dan `item`, en el orden del catálogo.
static func ways_to_make(item: ItemData) -> Array[RecipeData]:
	_ensure()
	var result: Array[RecipeData] = []
	result.assign(_made_by.get(item.id, []))
	return result


## Recetas que gastan `item` (también las mejoras del banco que lo piden en algún nivel).
static func uses_of(item: ItemData) -> Array[RecipeData]:
	_ensure()
	var result: Array[RecipeData] = []
	result.assign(_used_by.get(item.id, []))
	return result


## Construcciones que piden `item` para construirse.
static func buildings_using(item: ItemData) -> Array[BuildingData]:
	_ensure()
	var result: Array[BuildingData] = []
	result.assign(_built_with.get(item.id, []))
	return result


## Construcciones donde se hace `recipe` (vacío si ninguna la tiene: receta sin sitio, un error del contenido).
static func stations_of(recipe: RecipeData) -> Array[BuildingData]:
	_ensure()
	var result: Array[BuildingData] = []
	result.assign(_stations.get(recipe, []))
	return result


## Cuánto de `item` pide o da `recipe` por minuto, trabajando sin parar (0 si no lo usa o no tiene duración).
static func per_minute(recipe: RecipeData, item: ItemData) -> float:
	if recipe.duration <= 0.0:
		return 0.0
	var amount: int = recipe.outputs.get(item, recipe.inputs.get(item, 0))
	return amount * 60.0 / recipe.duration


## La receta principal de `item`: la primera que lo da como producto principal (su primera salida). Los subproductos
## (la escoria del horno) no tienen: se tratan como algo en bruto. Null si no hay.
static func main_recipe(item: ItemData) -> RecipeData:
	for recipe: RecipeData in ways_to_make(item):
		if not recipe.outputs.is_empty() and recipe.outputs.keys()[0] == item:
			return recipe
	return null


## Ruta completa para 1 unidad de `item`, siguiendo la receta principal de cada ingrediente hasta lo que no se fabrica:
## {"raw": {ItemData: cantidad (float)}, "stations": [BuildingData, en el orden en que aparecen]}. Si un ingrediente
## vuelve a salir en su propia cadena, se corta ahí y cuenta como en bruto (no hay bucles infinitos).
static func route(item: ItemData) -> Dictionary:
	var raw: Dictionary[ItemData, float] = {}
	var stations: Array[BuildingData] = []
	var path: Array[ItemData] = []
	_expand(item, 1.0, raw, stations, path)
	return {"raw": raw, "stations": stations}


static func _expand(item: ItemData, amount: float, raw: Dictionary[ItemData, float], stations: Array[BuildingData],
		path: Array[ItemData]) -> void:
	var recipe: RecipeData = main_recipe(item)
	if recipe == null or path.has(item):
		raw[item] = raw.get(item, 0.0) + amount
		return
	var here: Array[BuildingData] = stations_of(recipe)
	if not here.is_empty() and not stations.has(here[0]):
		stations.append(here[0])
	var made: float = float(recipe.outputs[item])
	path.append(item)
	for ingredient: ItemData in recipe.inputs:
		_expand(ingredient, amount * recipe.inputs[ingredient] / made, raw, stations, path)
	path.pop_back()


## Vuelve a leer el catálogo (las pruebas; en el juego basta con la primera vez).
static func rebuild() -> void:
	_made_by.clear()
	_used_by.clear()
	_built_with.clear()
	_stations.clear()
	var recipes: Array[RecipeData] = []
	for recipe: RecipeData in Content.CATALOG.recipes:
		if recipe != null and not recipes.has(recipe):
			recipes.append(recipe)
	for building: BuildingData in Content.CATALOG.buildings:
		if building == null:
			continue
		for item: ItemData in building.cost:
			_append(_built_with, item.id, building)
		var own: Array[RecipeData] = []
		if building.recipe != null:
			own.append(building.recipe)
		own.append_array(building.recipes)
		own.append_array(building.crafting_recipes)
		for recipe: RecipeData in own:
			if recipe == null:
				continue
			if not recipes.has(recipe):
				recipes.append(recipe)   # una receta que solo tiene su máquina también cuenta
			if not _stations.has(recipe):
				_stations[recipe] = []
			if not _stations[recipe].has(building):
				_stations[recipe].append(building)
	for recipe: RecipeData in recipes:
		for item: ItemData in recipe.outputs:
			_append(_made_by, item.id, recipe)
		for item: ItemData in recipe.inputs:
			_append(_used_by, item.id, recipe)
		for level: RecipeData in recipe.upgrade_levels:
			if level != null:
				for item: ItemData in level.inputs:
					_append(_used_by, item.id, recipe)
	_built = true


static func _ensure() -> void:
	if not _built:
		rebuild()


static func _append(index: Dictionary, id: StringName, value: Variant) -> void:
	if not index.has(id):
		index[id] = []
	if not index[id].has(value):
		index[id].append(value)
