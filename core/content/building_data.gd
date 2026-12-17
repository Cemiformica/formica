class_name BuildingData
extends Resource
## Definición de un tipo de construcción (contenido). Las construcciones colocadas son estado aparte.

## Identificador estable y único (se usará en el guardado).
@export var id: StringName = &""
## Clave de traducción del nombre visible.
@export var name_key: String = ""
## Icono del catálogo y de la barra de construcción (C2.3, `art/tools/render_building_icons.py`).
@export var icon: Texture2D
## Categoría del catálogo (Q): &"power", &"production", &"logistics" o &"storage". Vacía = no sale en el
## catálogo (piezas de prueba como la trituradora).
@export var category: StringName = &""
## Bloqueada hasta la progresión (D-115): sale en el catálogo con candado y no se puede coger.
@export var locked: bool = false
## Hace falta aprender su plano reparando algo (sesión 30, patrón «reparar para aprender a construir», D-186): hasta
## entonces sale en el catálogo con candado. Qué estructura lo enseña lo dice `RepairSiteData.unlocks`.
@export var needs_blueprint: bool = false
## Clave de traducción de la pista que sale en el catálogo mientras no se tenga el plano («Repara la escala de la
## cascada»). Vacía = la pista genérica `CATALOG_NEEDS_BLUEPRINT`.
@export var blueprint_hint_key: String = ""
## De qué suenan las pisadas encima (sesión 28): &"metal", &"wood", &"stone"… (ver `Footsteps.SURFACES`).
@export var footstep_surface: StringName = &"metal"
## Escena que se instancia al construir. Su origen debe estar en el centro de la base.
@export var scene: PackedScene
## Tamaño en casillas de la cuadrícula (X, Z).
@export var size: Vector2i = Vector2i.ONE
## Altura en metros enteros (colisión y enganche del cable por defecto; guía de arte §7: 1, 2 o 3).
## 0 = altura provisional de la pieza sin modelo (caja de 1 m, poste de 2 m, losa de 0,5 m).
@export_range(0, 3) var height: int = 0
## Coste: qué ítems y cuántos de cada uno.
@export var cost: Dictionary[ItemData, int] = {}
## Receta fija si es una máquina (vacío = no es máquina: caja, cinta, generador…).
@export var recipe: RecipeData
## Máquinas con varias recetas (sesión 47, trituradora: piedra, escoria, carbón): todas las que se pueden elegir en su
## ventana, con pestañas. `recipe` es la que hace al colocarla (la primera de la lista). Vacío = una sola receta, la
## de `recipe`. Con varias recetas, los puertos de salida no deben llevar filtro de ítem.
@export var recipes: Array[RecipeData] = []
## Banco de trabajo (C1.5): recetas que se fabrican a mano desde su ventana, al instante y de 1 en 1 con
## selector de cantidad (D-067). Con recetas aquí, la construcción no es una máquina (sin `recipe`).
@export var crafting_recipes: Array[RecipeData] = []
## Solo cintas: velocidad en casillas por segundo. 0 = no es una cinta.
@export var belt_speed: float = 0.0
## Solo cintas: ítems que caben a la vez en una casilla.
@export_range(1, 8) var belt_capacity: int = 2
## Solo taladores: tamaño del área que tala, justo DELANTE de la construcción (ancho × fondo,
## sin girar), centrada a lo ancho. (0, 0) = no tala. El talador del vertical slice es de 3×1 y tala
## el 3×3 que tiene delante (D-057, D-069, D-092).
@export var harvest_area: Vector2i = Vector2i.ZERO
## Solo taladores: segundos que tarda en talar un árbol maduro.
@export var harvest_time: float = 2.0
## Solo extractores (B3.7, D-090): segundos que tarda en sacar 1 ítem de la veta. 0 = no es extractor.
@export var extract_time: float = 0.0
## Solo extractores: casilla LOCAL (sin girar; 0,0 = noroeste) de la cabeza, que debe ir sobre una
## casilla del BORDE de una veta. El resto de la huella (la cola) queda fuera de la veta.
@export var vein_cell: Vector2i = Vector2i.ZERO
## Extractores y taladores: cuántos ítems caben en su almacén (se para al llenarse). 0 = lo que quepa en
## la salida (una pila entera). El extractor guarda 10 (César: «no demasiado alto»); el talador, 40 de
## madera, las 10 plazas de sus bandejas (D-092).
@export_range(0, 999) var output_capacity: int = 0
## Color del humo de sus «smoke_origin…» mientras trabaja (B3.7): casi negro el horno (carbón), blanco
## grisáceo la carbonera (vapor y madera, como en las carboneras reales). El humo se aclara al subir.
@export var smoke_color: Color = Color(0.12, 0.11, 0.1)
## Hornos manuales (sesión 57, César: el horno de pozo): no usan energía; hay que soplar las brasas con la sopladora para
## subir su calor, y el calor baja solo poco a poco. Solo funden mientras tengan calor suficiente (ver `PlacedBuilding.heat`).
@export var manual_heat: bool = false
## Solo cajas logísticas (B3.7, D-093; C2b): F no refleja, sino que recorre las 9 combinaciones de entrada
## (detrás, derecha, izquierda) y salida (recta, derecha, izquierda), dibujo de César. `turn` = entrada × 3 +
## salida; los tres primeros son los de antes (entrada detrás). La entrada y la salida son los puertos de tipo
## entrada y salida de `ports` (sin girar: entrada al sur, salida al norte).
@export var output_turns: bool = false
## Variantes de puertos con F (sesión 50, ensambladora E2/E3): la variante 1 añade estos puertos a los de `ports`; la 0
## solo tiene los de `ports`. Se guarda en `PlacedBuilding.output_turn`, como la combinación de la caja logística, así que
## se guarda, se mueve y se copia igual. Vacío = sin variantes. No se combina con `output_turns`.
@export var extra_ports: Array[PortData] = []
## Prefijo de las piezas del modelo que solo se ven en la variante 1 (la ensambladora: «input_mid», la entrada central).
@export var extra_ports_nodes: String = ""
## Construcción (id) a la que pasa F en el modo construir cuando esta ya no tiene más variantes propias (sesión 50,
## César): el constructor pasa a la ensambladora y la ensambladora, tras E3, vuelve al constructor. Son construcciones
## distintas (cada una con su tamaño); esto solo cambia lo que se lleva en la mano. Va por id y no por referencia para que
## dos recursos que se apuntan entre sí no se carguen en bucle. Vacío = F no cambia de construcción.
@export var flip_next: StringName = &""
## Rueda hidráulica (D-094): casillas locales (sin girar) que tienen que ser AGUA QUE CORRE a lo largo
## del eje Y local (norte-sur sin girar). El resto de la huella, tierra. Vacío = no necesita agua.
@export var water_cells: Array[Vector2i] = []
## Unión con las vecinas (sesión 32, César; primero la parcela, después paredes, muros, ventanas, escaleras y tejados):
## las construcciones del mismo grupo que se tocan por un lado se unen por ese lado. El modelo trae las piezas que cambian
## con nombres fijos (`join_side_*`, `join_open_*`, `join_fill_*`, `join_corner_*`; ver `BuildingView.show_joins`).
## Vacío = no se une. De momento, solo construcciones de 1 × 1.
@export var connect_group: StringName = &""
## Parcelas de cultivo (sesión 32): altura (m) de la tierra donde se apoya lo plantado; en ellas se planta aunque no
## haya césped. 0 = no es una parcela. También es la altura de su choque (son bajas: se pasa por encima).
@export var plant_height: float = 0.0
## Almacenes (arcón y caja logística, D-093): casillas de su inventario. 0 = no es almacén.
@export_range(0, 64) var storage_slots: int = 0

## Caché de `ports_for()`: lista de puertos por giro de la salida (1 = derecha, 2 = izquierda).
var _turned_ports: Dictionary = {}
## Energía en puntos: positivo = genera, negativo = consume, 0 = no eléctrica (D-068).
## Lo que consume cuenta entero mientras esté conectado, trabaje o no.
@export var power: float = 0.0
## Toma de cable: 0 = no se conecta; más de 0 = tiene toma, sin tope de cables desde la sesión 36. El poste
## lleva 4 y las máquinas 1 solo para distinguirlos (`BuildingView.is_pole`).
@export_range(0, 8) var power_connections: int = 0
## Fluidos (sesión 51, `Fluidos.md`). Fluido que da la bomba o que usa la máquina o el depósito (null = no usa fluidos).
@export var fluid: FluidData
## Bombas (el pozo, César: «una veta de agua portátil»): litros por minuto y puntos de energía que da y gasta CADA
## salida de tubería conectada. Sin tuberías conectadas no da ni gasta. 0 = no es bomba. Una bomba lleva además
## `power` negativo (−1) solo para contar como consumidor eléctrico; lo que gasta de verdad sale de `pump_power`.
@export var pump_flow: float = 0.0
@export var pump_power: float = 0.0
## Aspersores (sesión 52, César): cuántas casillas alrededor riega su chorro (1 = las 3 × 3 de alrededor). 0 = no es
## aspersor. Saca el agua del subsuelo: no lleva puertos de fluidos, solo cable (`power` −1).
@export_range(0, 3) var spray_radius: int = 0
## Máquinas con agua por tubería: litros por minuto que piden mientras estén conectadas.
@export var fluid_demand: float = 0.0
## Depósitos: litros que guardan.
@export var tank_liters: float = 0.0
## Tuberías (sesión 51): una construcción de 1 × 1 que une por sus cuatro lados con otras tuberías y con los puertos de
## fluidos de las máquinas que miran hacia ella.
@export var is_pipe: bool = false
## Puertos de fluidos (como `ports`, pero para tuberías): casilla local, lado y giro como los de ítems; `kind` y
## `item_filter` no se usan. El pozo tiene 8 (2 por lado); una máquina con agua, uno o más.
@export var fluid_ports: Array[PortData] = []
## Puertos de entrada y salida (cintas). Se definen sin girar; giran y se reflejan con la construcción.
@export var ports: Array[PortData] = []


## Puertos de la combinación `turn` (C2b): salida `turn % 3` (0 = recta, 1 = derecha, 2 = izquierda) y
## entrada `turn / 3` (0 = detrás, 1 = derecha, 2 = izquierda), en el mismo orden que `ports`. Solo cambia
## algo si `output_turns`; los puertos girados se crean una vez y se guardan.
func ports_for(turn: int) -> Array[PortData]:
	if not extra_ports.is_empty():
		# Variantes de puertos (sesión 50): la 1 tiene además los puertos extra.
		if posmod(turn, 2) == 0:
			return ports
		if not _turned_ports.has(1):
			var all_ports: Array[PortData] = ports.duplicate()
			all_ports.append_array(extra_ports)
			_turned_ports[1] = all_ports
		return _turned_ports[1]
	var key: int = posmod(turn, TURN_COUNT)
	if not output_turns or key == 0:
		return ports
	if not _turned_ports.has(key):
		var out_turn: int = key % 3
		var in_turn: int = floori(key / 3.0)
		var list: Array[PortData] = []
		for port: PortData in ports:
			# Salida (mira al norte): derecha = un cuarto de vuelta horario; izquierda = tres.
			# Entrada (mira al sur): derecha (este) = tres cuartos; izquierda (oeste) = uno.
			var choice: int = out_turn if port.kind == PortData.Kind.OUTPUT else in_turn
			if choice == 0:
				list.append(port)
				continue
			var steps: int
			if port.kind == PortData.Kind.OUTPUT:
				steps = 1 if choice == 1 else 3
			else:
				steps = 3 if choice == 1 else 1
			var turned: PortData = port.duplicate() as PortData
			turned.side = ((port.side + steps) % 4) as PortData.PortSide
			list.append(turned)
		_turned_ports[key] = list
	return _turned_ports[key]


## Número de combinaciones de entrada y salida de una caja logística (C2b).
const TURN_COUNT: int = 9


## Cuántas opciones recorre F en esta construcción (sesión 50): las 9 de la caja logística, las 2 de las variantes de
## puertos (`extra_ports`) o 1 si F no cambia nada de esto.
func turn_count() -> int:
	if output_turns:
		return TURN_COUNT
	if not extra_ports.is_empty():
		return 2
	return 1


## ¿F cambia los puertos (caja logística o variantes de puertos) en lugar de reflejar?
func has_turns() -> bool:
	return turn_count() > 1


## ¿Cambia algo al reflejarla (tecla F)? Solo si algún puerto queda distinto: otra casilla, otro lado
## u otro filtro (p. ej., las dos salidas del horno). Si reflejar no cambia nada, F no hace nada.
func can_flip() -> bool:
	if extract_time > 0.0:
		return false # reflejar cambiaría la cabeza de lado: el giro con R basta
	if has_turns():
		return false # F cambia los puertos (la salida de la caja o la variante), no refleja (lo gestiona BuildController)
	if harvest_area != Vector2i.ZERO:
		return false # el talador trabaja siempre delante y saca por detrás: reflejarlo no tiene sentido
	var normal: Array[String] = []
	var mirrored: Array[String] = []
	for port: PortData in ports:
		normal.append(_port_key(port, false))
		mirrored.append(_port_key(port, true))
	normal.sort()
	mirrored.sort()
	return normal != mirrored


## Descripción de un puerto colocado en el origen sin girar, para comparar.
func _port_key(port: PortData, flipped: bool) -> String:
	var filter_id: String = ""
	if port.item_filter != null:
		filter_id = String(port.item_filter.id)
	return "%s|%d|%d|%s" % [port.get_grid_cell(Vector2i.ZERO, size, 0, flipped), port.get_grid_side(0, flipped), port.kind, filter_id]
