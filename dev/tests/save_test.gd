extends Node
## Prueba de `WorldState` + `SaveSystem` (solo desarrollo). Ejecuta con F6 y mira la pestaña Salida.
## Usa un archivo de prueba propio, así que nunca toca la partida real. Los avisos amarillos son
## esperados: la prueba estropea el guardado a propósito.

const TEST_PATH: String = "user://test_save.json"

var _failures: int = 0


func _ready() -> void:
	_delete_test_files()
	var wood: ItemData = Content.find_item(&"wood")
	var crusher: BuildingData = Content.find_building(&"crusher")
	var inventory_ref: Inventory = WorldState.player_inventory

	# 1) Sin partida.
	_check("sin partida → SAVE_NONE", SaveSystem.load_game(TEST_PATH) == "SAVE_NONE")

	# 2) Guardar dos veces: la segunda deja la primera como copia.
	WorldState.reset()
	WorldState.player_inventory.add_item(wood, 30)
	WorldState.current_island = &"alba"
	WorldState.player_position = Vector3(1.5, 2.0, -3.0)
	WorldState.get_island(&"alba").place(crusher, Vector2i(3, 4), 2)
	_check("guardar 1", SaveSystem.save_game(TEST_PATH) == "SAVE_DONE")
	WorldState.player_inventory.remove_item(wood, 20) # quedan 10
	_check("guardar 2", SaveSystem.save_game(TEST_PATH) == "SAVE_DONE")
	_check("hay copia .bak", FileAccess.file_exists("user://test_save.bak.json"))

	# 3) Cargar sobre un estado distinto: vuelve lo guardado.
	WorldState.reset()
	_check("cargar → LOAD_DONE", SaveSystem.load_game(TEST_PATH) == "LOAD_DONE")
	_check("madera = 10", WorldState.player_inventory.get_total(wood) == 10)
	_check("isla", WorldState.current_island == &"alba")
	_check("posición", WorldState.player_position.is_equal_approx(Vector3(1.5, 2.0, -3.0)))
	var placed: PlacedBuilding = WorldState.get_island(&"alba").get_at(Vector2i(3, 4))
	_check("construcción de la isla", placed != null and placed.data == crusher and placed.rotation == 2)
	_check("mismo objeto de inventario", WorldState.player_inventory == inventory_ref)

	# 4) Principal dañada: se carga la copia (la de 30 de madera).
	_write(TEST_PATH, "{esto no es json")
	_check("dañada → LOAD_BACKUP", SaveSystem.load_game(TEST_PATH) == "LOAD_BACKUP")
	_check("madera de la copia = 30", WorldState.player_inventory.get_total(wood) == 30)

	# 5) Partida de una versión futura: no se carga y no toca el estado.
	_write(TEST_PATH, '{"version": 99, "world": {}}')
	DirAccess.remove_absolute("user://test_save.bak.json")
	_check("versión futura → LOAD_TOO_NEW", SaveSystem.load_game(TEST_PATH) == "LOAD_TOO_NEW")
	_check("estado intacto", WorldState.player_inventory.get_total(wood) == 30)

	# 6) Módulos de la mochila (sesión 40): se guardan con las casillas y una partida nueva vuelve a 1.
	WorldState.reset()
	var levels: Array[RecipeData] = Content.find_recipe(&"make_backpack_module").upgrade_levels
	var fabric: ItemData = Content.find_item(&"fabric")
	var iron: ItemData = Content.find_item(&"iron_ingot")
	_check("contenido: 3 niveles de módulo", levels.size() == 3)
	_check("empieza con 1 módulo; el 2.º pide tejido", WorldState.backpack_modules() == 1
			and WorldState.backpack_module_cost(levels).get(fabric, 0) == 4)
	_check("mejora: 2 módulos y 8 casillas más; el 3.º pide más tejido", WorldState.add_backpack_module()
			and WorldState.backpack_modules() == 2 and inventory_ref.get_slot_count() == WorldState.HOTBAR_SLOTS + 16
			and WorldState.backpack_module_cost(levels).get(fabric, 0) == 8)
	inventory_ref.slots[WorldState.HOTBAR_SLOTS + 12] = ItemStack.new(wood, 7)   # algo en el módulo nuevo
	_check("guardar con 2 módulos", SaveSystem.save_game(TEST_PATH) == "SAVE_DONE")
	WorldState.reset()
	_check("partida nueva: 1 módulo", WorldState.backpack_modules() == 1)
	_check("cargar: 2 módulos y lo del nuevo", SaveSystem.load_game(TEST_PATH) == "LOAD_DONE"
			and WorldState.backpack_modules() == 2 and WorldState.player_inventory.get_total(wood) == 7)
	WorldState.add_backpack_module()
	_check("el 4.º pide hierro", WorldState.backpack_module_cost(levels).get(iron, 0) == 6)
	WorldState.add_backpack_module()
	_check("el 5.º aún no tiene coste", WorldState.backpack_module_cost(levels).is_empty())
	for i: int in 2:
		WorldState.add_backpack_module()
	_check("como mucho 6 módulos", WorldState.backpack_modules() == WorldState.MAX_BACKPACK_MODULES
			and not WorldState.add_backpack_module())

	# 7) Ítems descubiertos (sesión 48, libro de recetas): lo que entra en la mochila queda descubierto y se guarda;
	# una partida nueva empieza sin nada.
	WorldState.reset()
	var stone: ItemData = Content.find_item(&"stone")
	_check("partida nueva: nada descubierto", not WorldState.is_discovered(wood) and WorldState.discovered_items.is_empty())
	WorldState.player_inventory.add_item(wood, 3)
	WorldState.player_inventory.remove_item(wood, 3)
	_check("la madera que pasó por la mochila queda descubierta", WorldState.is_discovered(wood)
			and not WorldState.is_discovered(stone))
	_check("guardar con la madera descubierta", SaveSystem.save_game(TEST_PATH) == "SAVE_DONE")
	WorldState.reset()
	_check("cargar: sigue descubierta aunque ya no esté en la mochila", SaveSystem.load_game(TEST_PATH) == "LOAD_DONE"
			and WorldState.is_discovered(wood) and not WorldState.is_discovered(stone))

	_delete_test_files()
	WorldState.reset()
	if _failures == 0:
		print("--- WorldState y SaveSystem: TODO OK ---")
	else:
		print("--- WorldState y SaveSystem: %d FALLOS ---" % _failures)


func _check(label: String, condition: bool) -> void:
	if condition:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _delete_test_files() -> void:
	for path: String in ["user://test_save.json", "user://test_save.bak.json", "user://test_save.json.tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
