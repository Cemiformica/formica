class_name TerrainView
extends Node3D
## Suelo de una isla con su agua (B3.7, D-094). Sustituye al suelo plano del sandbox: genera el terreno
## de `IslandState.bounds` y, donde hay agua, lo hunde con rampas suaves hasta el fondo (César: «una
## transición natural, no muros»), con arena en las rampas y el fondo. Encima, el agua de juguete
## (`water.gdshader`, C5.4d): turquesa en la orilla y azul en lo hondo, espuma, brillos y, en ríos y canales,
## corriente; quieta en lagos (`flow` = (0, 0)) y en el mar. Por el agua se puede andar (César); nadar, más adelante.
##
## Cómo es el terreno: una rejilla de medio metro. Un punto está en el fondo solo si todas las casillas
## que toca son agua; así un canal de 1 casilla tiene rampas de medio metro a cada lado y su centro hundido.
## Dónde tocar: profundidad, alturas y colores en las constantes; la corriente en FLOW_SPEED.
##
## Con plano (C5.3d, D-155) el terreno es otro, provisional hasta C5.4: una altura por casilla (0 abajo, 6 m
## arriba; la ladera sube poco a poco entre las dos), los bordes de las explanadas planos del todo, fondo bajo el
## agua y el mar. Los colores (C5.4a) los pone `terrain.gdshader` según la zona y la pendiente. Alrededor, el mar.

## Profundidad del fondo y altura del agua (el suelo está a 0).
const DEPTH: float = 0.4
const WATER_Y: float = -0.08
## En las islas con plano, el agua del río y del lago va casi a ras de la orilla, como un río lleno (C5.3d).
const LAYOUT_WATER_Y: float = -0.02
## Velocidad de la corriente de los ríos (m/s; el shader la multiplica por `flow_visual`).
const FLOW_SPEED: float = 0.6
## Rapidez de cada tramo de río: RIVER_PACE_WIDTH / su ancho, entre el mínimo y el máximo (C5.4d).
const RIVER_PACE_WIDTH: float = 4.0
const RIVER_PACE_MIN: float = 0.6
const RIVER_PACE_MAX: float = 1.8
## El mar de las islas con plano: a qué altura está y cuántos metros se dibujan alrededor del plano, hasta donde la
## bruma ya lo tapa todo, para que no se vea dónde acaba (César).
const SEA_Y: float = -0.25
const SEA_MARGIN: float = 1500.0
## Olas (C9, sesión 37). La lámina de agua se divide en WATER_SUBDIV × WATER_SUBDIV trozos por casilla para que las
## olas la muevan. Las olas se apagan en las WAVE_SHORE_CELLS casillas junto a la orilla (el borde de la lámina queda
## justo bajo la orilla y no debe asomar). El mar lleva una rejilla de 1 m en los SEA_WAVE_MARGIN m alrededor de la
## isla, con las olas apagándose entre SEA_WAVE_FADE_FROM y SEA_WAVE_FADE_TO m de la costa; más lejos es plano.
const WATER_SUBDIV: int = 2
const WAVE_SHORE_CELLS: int = 3
const SEA_WAVE_MARGIN: int = 32
const SEA_WAVE_FADE_FROM: float = 4.0
const SEA_WAVE_FADE_TO: float = 30.0
## Shader del suelo de las islas con plano (C5.4a): mezcla hierba, arena, arena mojada, tierra del sendero, roca
## y fondo según lo que cada esquina lleva apuntado, con ruido para que no se vea plano. Los colores, en el shader.
const TERRAIN_SHADER: Shader = preload("res://entities/nature/terrain.gdshader")
## Lo que cuenta el sendero en el rellano (también es tierra pisada, pero más clara y gastada).
const LANDING_AS_PATH: float = 0.6
## Casillas desde el borde de una explanada en las que los claros de tierra y las manchas suaves aparecen poco a poco.
const FLAT_FADE_CELLS: float = 4.0
## Puntos del terreno por casilla y lado (2 = cada medio metro, C5.4b).
const GROUND_SUBDIVISIONS: int = 2
## Superficie del agua para las esquinas que no tocan agua: tan abajo que nada queda bajo ella.
const NO_WATER_SURFACE: float = -100.0
## Claros cerca del agua (sesión 28, César: junto al lago salía uno cortado en escalones por la regla de «sin claros
## junto a la orilla» del shader): se apagan poco a poco entre estas distancias (casillas) al lago, el río y el remanso.
const CLEARING_WATER_FROM: float = 4.0
const CLEARING_WATER_TO: float = 10.0
## Lo mismo que `terrain.gdshader` para pintar los claros (para saber en las pisadas si se pisa tierra).
const CLEARING_THRESHOLD: float = 0.53
## Hasta cuántas esquinas tierra adentro llega la marca de «mojado» desde el mar (sesión 23, César: la arena mojada no
## se veía, porque las esquinas que tocan el mar ya están bajo el agua). El shader la limita a `wet_height` sobre el
## agua, así que en la playa sale una franja natural. Solo desde el mar: en el río y el lago sigue pegada al agua.
const SEA_WET_SPREAD: int = 3
## Desembocadura (sesión 23, César: el río acababa cortado sobre el mar, que está 23 cm más abajo): en las últimas
## MOUTH_CELLS casillas antes del mar, la superficie del río baja poco a poco hasta el nivel del mar.
const MOUTH_CELLS: int = 4
const MOUTH_ABOVE_SEA: float = 0.01   # un pelo por encima del mar, para que las dos láminas no parpadeen
## Hasta cuántas esquinas de distancia se lleva la superficie del agua tierra adentro.
const WATER_SURFACE_SPREAD: int = 3

## Césped 3D (C5.6, D-179): en las islas con plano, `GrassField` pregunta aquí la altura del suelo y dónde puede crecer.
## Se guarda la rejilla del suelo (un punto cada medio metro, la misma de la malla) con su altura, cuánta hierba admite
## cada punto (0 a 1) y lo metido que está en su explanada (para los claros, que quita el shader del césped).
const GRASS_MATERIAL: ShaderMaterial = preload("res://assets/materials/grass.tres")
## Flores y tréboles del césped (sesión 31): piezas de `plants.glb` con el shader de las plantas y las máscaras del césped.
const PLANTS_SCENE: PackedScene = preload("res://assets/models/props/plants.glb")
const PLANTS_GROUND_MATERIAL: ShaderMaterial = preload("res://assets/materials/plants_ground.tres")
const CLOVER_MATERIAL: ShaderMaterial = preload("res://assets/materials/plants_ground_clover.tres")
## Más corros de flores alrededor del refugio y del portal (como si la colonia antigua las hubiera cuidado): del todo
## hasta FLOWER_BOOST_NEAR metros de su centro y nada desde FLOWER_BOOST_FAR.
const FLOWER_BOOST_NEAR: float = 7.0
const FLOWER_BOOST_FAR: float = 16.0
## Sin césped por debajo de esta altura sobre el agua cercana (la orilla). Donde el terreno pinta roca, el césped lo quita
## su shader con la misma cuenta y el mismo ruido que `terrain.gdshader` (le llegan la pendiente y la pared de cada mata,
## `get_up_at` y `get_wall_at`). Aquí solo se descarta lo que seguro es roca (pendiente por debajo de *_ROCK_UP, más allá
## del ruido del borde), para no generar matas que no se verían.
## Sesión 28 (César: en la orilla de la explanada baja no crecía): la explanada está a 0 y el río a −0,02; con 0,03 el
## césped la tomaba por sumergida. Con 0,01 llega hasta el borde del agua y sigue sin crecer bajo ella.
const GRASS_ABOVE_WATER: float = 0.01
const GRASS_SLOPE_ROCK_UP: float = 0.58
## Pendientes (componente vertical de la normal) entre las que el terreno deja de pintar tierra pisada: las mismas que
## `rock_to` y `rock_to + 0,1` de `terrain.gdshader`.
## Sesión 61: el shader funde ahora la tierra de la cuesta en un margen más ancho (`rock_to - 0,02` a `rock_to + 0,2`).
const GRASS_PATH_SLOPE_FROM: float = 0.73
const GRASS_PATH_SLOPE_TO: float = 0.95
## Bordes irregulares de la tierra pisada (sesión 61, César: que no sean cortes rectos ni redondos entre el césped y la
## tierra). Donde la tierra pisada va de 0 a 1 (el borde), se le suma un ruido: PATH_EDGE_ROUGH es cuánto (0 = como antes)
## y PATH_EDGE_SCALE el tamaño de los entrantes (más bajo = entrantes más largos; 0,7 son tramos de algo más de 1 m, con
## mordiscos más pequeños encima). Va en el dato de la malla, así el shader y el césped siguen el mismo borde.
const PATH_EDGE_ROUGH: float = 0.4
const PATH_EDGE_SCALE: float = 0.7
const GRASS_WALL_ROCK_UP: float = 0.64
## Sesión 45 (César: matas sueltas sobre la tierra pisada): entre qué valores de «tierra pisada» (COLOR.b del terreno) se
## quita el césped. El shader pinta tierra desde ~0,3 (con el ruido del borde, a ratos desde ~0,15), así que quitarlo solo
## entre 0,38 y 0,62 dejaba una franja de matas sobre tierra ya pintada. Para volver a lo de antes: 0,38 y 0,62.
## Sesión 62: el shader pinta ahora la tierra desde ~0,38 (antes 0,3), así que el césped se quita un poco más tarde (antes 0,18 y 0,42).
const GRASS_PATH_REMOVE_FROM: float = 0.26
const GRASS_PATH_REMOVE_TO: float = 0.48
const GRASS_ROCK_FADE: float = 0.04
const GRASS_WALL_FROM: float = 0.15
## Objetos del plano bajo los que no crece: todos menos las arboledas y los árboles sueltos.
## La veta de piedra («S») estuvo aquí mientras no tenía modelo (sesión 37); desde la sesión 58 (C5.7) tiene modelo
## y su sitio en la explanada alta, así que bajo ella ya no crece.
const GRASS_FREE_FEATURES: String = "Tt"
var _grass: GrassField = null
var _grid_count: Vector2i = Vector2i.ZERO
var _grid_step: float = 0.5
var _grid_heights: PackedFloat32Array = PackedFloat32Array()
var _grid_grass: PackedFloat32Array = PackedFloat32Array()
## Tierra pisada de cada punto de la rejilla (sesión 37): el césped la mira junto con la pendiente, como el terreno.
var _grid_path: PackedFloat32Array = PackedFloat32Array()
var _grid_flat: PackedFloat32Array = PackedFloat32Array()
var _grid_wall: PackedFloat32Array = PackedFloat32Array()
var _grid_up: PackedFloat32Array = PackedFloat32Array()

## Agua de juguete (C5.4d): el mismo shader, con corriente en los ríos y sin ella en lagos, estanques y el mar.
const WATER_SHADER: Shader = preload("res://entities/nature/water.gdshader")
var _water_material: ShaderMaterial
var _ground: MeshInstance3D
var _water: MeshInstance3D
## Altura de la lámina de agua de cada casilla y cuánto se mueven con las olas sus esquinas (los guarda `_build_water`),
## para que el jugador sepa dónde está el agua (`water_level_at`, paso 4 del agua de C9).
var _water_surfaces: Dictionary[Vector2i, float] = {}
var _wave_mask: Dictionary[Vector2i, float] = {}
var _body: StaticBody3D
var _sea: MeshInstance3D
var _collision: CollisionShape3D
## Fondo del mar alrededor del plano (sesión 38, `Fondo-del-mar.md` §3): una franja de IslandLayout.SEA_FLOOR_MARGIN m
## por cada lado, con el mismo shader que el terreno y su propio choque (se bucea encima).
var _seabed: MeshInstance3D
var _seabed_collision: CollisionShape3D
## Vida del fondo del mar (sesión 38): hierba marina, conchas y estrellas (`SeabedView`).
var _seabed_life: SeabedView
## Bandadas de aves lejanas (sesión 38, `BirdFlocks`): solo en las islas con plano.
var _birds: BirdFlocks = null
## Mariposas sobre el césped y las flores (sesión 38, `ButterflyFlocks`): solo en las islas con plano.
var _butterflies: ButterflyFlocks = null
## Plano de la isla (si la isla tiene), para saber dónde hay agua al pisar (`get_footstep_surface`).
var _layout: IslandLayout = null
## Centros del refugio y del portal para `get_flower_boost_at` (se calculan la primera vez).
var _flower_spots: Array[Vector2] = []
## Pisadas: por debajo de esta pendiente (componente vertical de la normal) el suelo es roca, como lo pinta
## `terrain.gdshader` (`slope_rock_up`); en las paredes del plano, desde `FOOTSTEP_WALL_UP` (`wall_rock_up`).
const FOOTSTEP_ROCK_UP: float = 0.74
const FOOTSTEP_WALL_UP: float = 0.8


## El reloj de las olas: el shader del agua y `WaterWaves` leen la misma hora.
func _process(_delta: float) -> void:
	RenderingServer.global_shader_parameter_set(&"water_time", WaterWaves.clock())


func _ready() -> void:
	add_to_group(&"terrain_view")   # el jugador lo busca para saber dónde hay agua


func _init() -> void:
	_water_material = _make_water_material()
	_ground = MeshInstance3D.new()
	add_child(_ground)
	_water = MeshInstance3D.new()
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	_sea = MeshInstance3D.new()
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea)
	_body = StaticBody3D.new()
	add_child(_body)
	_collision = CollisionShape3D.new()
	_body.add_child(_collision)
	_seabed = MeshInstance3D.new()
	_seabed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_seabed)
	_seabed_collision = CollisionShape3D.new()
	_body.add_child(_seabed_collision)
	_seabed_life = SeabedView.new()
	add_child(_seabed_life)


## Rehace el suelo, su colisión y el agua desde los datos de la isla. Sin `bounds`, no hay suelo.
func rebuild(island: IslandState) -> void:
	_layout = island.layout
	_flower_spots.clear()
	var bounds: Rect2i = island.bounds
	if not bounds.has_area():
		_ground.mesh = null
		_water.mesh = null
		_collision.shape = null
		_seabed.mesh = null
		_seabed_collision.shape = null
		_seabed_life.clear()
		return
	_seabed.mesh = null
	_seabed_collision.shape = null
	_seabed_life.clear()
	if island.layout != null:
		_build_layout_ground(island)
		_build_seabed_skirt(island.layout)
		_seabed_life.build(island.layout)
		_start_birds(island.layout)
		var lawn: PackedByteArray = _compute_lawn(island.layout)
		island.set_lawn(lawn)
		_start_butterflies(island.layout, lawn)
		_build_sea(island.layout)
		_build_debris(island.layout)
		_build_rocks(island.layout)
		_build_singular_tree(island.layout)
		_build_plants(island.layout)
		_build_cascade(island)
		_refresh_grass(island.layout)
	else:
		_build_ground(island, bounds)
		_sea.mesh = null
	_build_water(island)


func _build_ground(island: IslandState, bounds: Rect2i) -> void:
	# Rejilla de medio metro: índice par = borde de casilla, impar = centro de casilla.
	var count_x: int = bounds.size.x * 2 + 1
	var count_z: int = bounds.size.y * 2 + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in count_z:
		for i: int in count_x:
			var depth: float = 0.0
			var shore: bool = false
			var cells: Array[Vector2i] = _touching_cells(bounds, i, j)
			var all_water: bool = true
			for cell: Vector2i in cells:
				if island.water.has(cell):
					shore = true
				else:
					all_water = false
			if all_water and shore:
				depth = DEPTH
			# Mismos datos que `_build_layout_ground()` para usar `terrain.gdshader` (C5.6, César: el sandbox con el
			# suelo de Isla Alba, para juzgar el césped): arena y mojado en la orilla, todo explanada y, junto al agua,
			# su superficie, para que el fondo se oscurezca con la hondura.
			var near: float = 1.0 if shore else 0.0
			tool.set_color(Color(near, near, 0.0, 0.0))
			tool.set_uv2(Vector2(WATER_Y if shore else NO_WATER_SURFACE, 1.0))
			tool.add_vertex(Vector3(bounds.position.x + i * 0.5, -depth, bounds.position.y + j * 0.5))
	for j: int in count_z - 1:
		for i: int in count_x - 1:
			var a: int = j * count_x + i
			var b: int = a + 1
			var c: int = a + count_x
			var d: int = c + 1
			for index: int in [a, b, d, a, d, c]:
				tool.add_index(index)
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	mesh.surface_set_material(0, material)
	_ground.mesh = mesh
	_collision.shape = mesh.create_trimesh_shape()


## Casillas que toca un punto de la rejilla (1, 2 o 4), solo las que están dentro de la isla.
func _touching_cells(bounds: Rect2i, i: int, j: int) -> Array[Vector2i]:
	var xs: Array[int] = _touching_columns(bounds.position.x, i)
	var zs: Array[int] = _touching_columns(bounds.position.y, j)
	var cells: Array[Vector2i] = []
	for x: int in xs:
		for z: int in zs:
			var cell := Vector2i(x, z)
			if bounds.has_point(cell):
				cells.append(cell)
	return cells


## Columnas (o filas) de casillas que toca el índice `index` de la rejilla de medio metro: una si es el
## centro de una casilla (impar), dos si es el borde entre dos (par).
func _touching_columns(start: int, index: int) -> Array[int]:
	var result: Array[int] = []
	var half: int = floori(index * 0.5)
	if index % 2 == 1:
		result.append(start + half)
	else:
		result.append(start + half - 1)
		result.append(start + half)
	return result


## El agua de los ríos, lagos y canales: una lámina por casilla de agua. Cada esquina lleva la corriente en sus UV.
func _build_water(island: IslandState) -> void:
	_water_surfaces.clear()
	_wave_mask.clear()
	if island.water.is_empty():
		_water.mesh = null
		return
	var offset: float = LAYOUT_WATER_Y if island.layout != null else WATER_Y
	# Superficie de cada casilla de agua. El borde de la lámina queda tapado por la orilla, que está justo por encima
	# (`IslandLayout.SHORE_ABOVE_WATER`); la forma de la orilla la da el fondo, que se deforma (C5.4d).
	var surfaces: Dictionary[Vector2i, float] = {}
	for cell: Vector2i in island.water:
		surfaces[cell] = island.ground_height(cell) + offset
	# El cauce de la cascada (sesión 40): el agua del lago sigue por encima hasta el filo, con corriente hacia la caída.
	var fall_flow: Dictionary[Vector2i, Vector2] = _fall_channel(island)
	for cell: Vector2i in fall_flow:
		surfaces[cell] = island.layout.fall_water_height() + offset
	var rapids: Dictionary[Vector2i, float] = _fall_rapids(fall_flow)
	var fall_edge: Vector3 = _fall_edge(fall_flow)
	var mouth: Dictionary[Vector2i, int] = _mouth_distances(island)
	for cell: Vector2i in mouth:
		var sea_level: float = SEA_Y + MOUTH_ABOVE_SEA
		surfaces[cell] = lerpf(sea_level, surfaces[cell], float(mouth[cell]) / float(MOUTH_CELLS))
	# Las de la desembocadura y sus vecinas se dibujan con la altura por esquinas (sin escalón donde empieza la bajada).
	var smooth: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in mouth:
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				if surfaces.has(cell + Vector2i(dx, dz)):
					smooth[cell + Vector2i(dx, dz)] = true
	# Agua que se alarga sobre la tierra de la orilla (sesión 41): una casilla alrededor del río y del lago, a la altura de
	# su agua. Donde la tierra queda por encima no se ve (la tapa); donde la orilla serpenteante
	# (`IslandLayout._shore_wiggle`) la baja por debajo del agua, se ve agua y no un hoyo seco. El shader la borra si debajo
	# hay un salto (COLOR.g = 1). Ni sobre las explanadas, el mar, el cauce ni en la desembocadura.
	var shore: Dictionary[Vector2i, float] = {}
	if island.layout != null:
		for cell: Vector2i in island.water:
			if mouth.has(cell):
				continue
			for dz: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					var other: Vector2i = cell + Vector2i(dx, dz)
					if surfaces.has(other) or island.water.has(other) or not island.layout.has_cell(other):
						continue
					var g: IslandLayout.Ground = island.layout.ground(other)
					if g == IslandLayout.Ground.SEA or g == IslandLayout.Ground.FALL or island.layout.is_buildable(other):
						continue
					shore[other] = maxf(shore.get(other, -INF), surfaces[cell])
	# Corriente en cada esquina: la media de las casillas de agua que la tocan (velocidad en m/s, con su rapidez),
	# para que pase suave de una casilla a otra.
	var corner_flow: Dictionary[Vector2i, Vector2] = {}
	var corner_count: Dictionary[Vector2i, int] = {}
	# El lago quieto empieza a correr hacia el cauce unas casillas antes (sesión 41, ver `FALL_APPROACH_CELLS`).
	var approach: Dictionary[Vector2i, Vector2] = _fall_approach(island, fall_flow)
	for cell: Vector2i in island.water:
		var flow: Vector2i = island.water[cell]
		var velocity: Vector2 = approach.get(cell, Vector2.ZERO)
		if flow != Vector2i.ZERO:
			var pace: float = clampf(RIVER_PACE_WIDTH / float(_river_width(island, cell, flow)), RIVER_PACE_MIN, RIVER_PACE_MAX)
			velocity = Vector2(flow).normalized() * FLOW_SPEED * pace
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			corner_flow[corner] = corner_flow.get(corner, Vector2.ZERO) + velocity
			corner_count[corner] = corner_count.get(corner, 0) + 1
	for cell: Vector2i in fall_flow:
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			corner_flow[corner] = corner_flow.get(corner, Vector2.ZERO) + fall_flow[cell]
			corner_count[corner] = corner_count.get(corner, 0) + 1
	var wave_mask: Dictionary[Vector2i, float] = _water_wave_mask(island)
	_water_surfaces = surfaces
	_wave_mask = wave_mask
	var mouth_fade: Dictionary[Vector2i, float] = _water_mouth_fade(island, mouth)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cells: Dictionary[Vector2i, float] in [surfaces, shore]:
		var on_shore: float = 1.0 if cells == shore else 0.0   # el shader borra la orilla sobre un salto
		for cell: Vector2i in cells:
			var y: float = cells[cell]
			var corners: Array[Vector2i] = [cell, cell + Vector2i(1, 0), cell + Vector2i(1, 1), cell + Vector2i(0, 1)]
			var heights: Array[float] = []
			var velocities: Array[Vector2] = []
			var amounts: Array[float] = []
			var fades: Array[float] = []
			var corner_rapids: Array[float] = []
			for corner: Vector2i in corners:
				corner_rapids.append(rapids.get(corner, 0.0))
				# En la desembocadura, cada esquina a la altura media de lo que toca (así la bajada al mar es continua).
				if smooth.has(cell):
					heights.append(_mouth_corner_height(island, surfaces, mouth, cell, corner))
				else:
					heights.append(y)
				var velocity: Vector2 = corner_flow.get(corner, Vector2.ZERO) / float(maxi(corner_count.get(corner, 1), 1))
				velocities.append(velocity)
				var amount: float = wave_mask.get(corner, 0.0)
				amounts.append(amount)
				fades.append(mouth_fade.get(corner, 1.0))
			# La casilla se divide en WATER_SUBDIV × WATER_SUBDIV trozos, con los datos de las esquinas repartidos entre ellos.
			for j: int in WATER_SUBDIV:
				for i: int in WATER_SUBDIV:
					for index: int in [0, 1, 2, 0, 2, 3]:
						var u: float = float(i + (1 if index == 1 or index == 2 else 0)) / float(WATER_SUBDIV)
						var v: float = float(j + (1 if index == 2 or index == 3 else 0)) / float(WATER_SUBDIV)
						tool.set_normal(Vector3.UP)
						# b: cuánto se mueve con las olas; a: cuánto se ve (el río se funde con el mar en la desembocadura)
						# Pasado el filo de la cascada, el agua del cauce no se ve: por debajo de la cortina se veía su corriente
						# como si fuera el fondo (sesión 40, César).
						var shown: float = _blend_float(fades, u, v)
						if fall_flow.has(cell) and _fall_droop(fall_edge, cell.x + u, cell.y + v) > 0.0:
							shown = 0.0
						tool.set_color(Color(1.0, on_shore, _blend_float(amounts, u, v), shown))
						tool.set_uv(_blend_vec2(velocities, u, v))
						tool.set_uv2(Vector2(_blend_float(corner_rapids, u, v), 0.0))   # rápidos de la cascada (sesión 40)
						var vy: float = _blend_float(heights, u, v)
						if on_shore > 0.0:
							vy -= _shore_sheet_drop(island, cell.x + u, cell.y + v)
						if fall_flow.has(cell):
							vy -= _fall_droop(fall_edge, cell.x + u, cell.y + v)
						tool.add_vertex(Vector3(cell.x + u, vy, cell.y + v))
	if FALL_SHEET_ENABLED:
		_add_fall_sheet(island, tool, fall_flow, offset)
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, _water_material)
	_water.mesh = mesh


## Lo que baja el agua alargada sobre la orilla (sesión 41): a ras del agua hasta `SHORE_SHEET_FLAT` m del agua de
## verdad y, de ahí, `SHORE_SHEET_DROP` m por metro. Así su borde queda enterrado y no asoma donde la tierra de al lado
## está algo más baja (César: una franja blanca de espuma de pie junto a la orilla).
func _shore_sheet_drop(island: IslandState, px: float, pz: float) -> float:
	var nearest: float = INF
	for cz: int in range(floori(pz) - 1, floori(pz) + 2):
		for cx: int in range(floori(px) - 1, floori(px) + 2):
			if island.water.has(Vector2i(cx, cz)):
				nearest = minf(nearest, Vector2(clampf(px, cx, cx + 1.0), clampf(pz, cz, cz + 1.0)).distance_to(Vector2(px, pz)))
	if nearest == INF:
		return SHORE_SHEET_DROP
	return maxf(nearest - SHORE_SHEET_FLAT, 0.0) * SHORE_SHEET_DROP


## La caída de la cascada como parte del agua (sesión 40, César: entre el lago y la cortina dibujada siempre se veía un
## corte). La lámina del cauce sigue desde el filo, con los mismos puntos del borde, y cae en arco (sale a
## `CASCADE_LAUNCH` m/s y la gravedad la curva) hasta un poco por debajo del agua del río. Misma malla y mismo shader
## que el lago: no hay costura. El shader la reconoce por UV2.y (m recorridos desde el filo, > 0) y la dibuja cayendo.
func _add_fall_sheet(island: IslandState, tool: SurfaceTool, fall_flow: Dictionary[Vector2i, Vector2], offset: float) -> void:
	if fall_flow.is_empty():
		return
	var flow: Vector2 = fall_flow.values()[0]
	if flow == Vector2.ZERO:
		return
	var along_z: bool = absf(flow.y) > absf(flow.x)
	var forward: float = signf(flow.y if along_z else flow.x)
	# Borde de abajo del cauce (el filo), su anchura y el agua de abajo.
	var edge: float = -INF if forward > 0.0 else INF
	var across0: float = INF
	var across1: float = -INF
	var low_level: float = INF
	for cell: Vector2i in fall_flow:
		var a: float = float(cell.x if along_z else cell.y)
		var b: float = float(cell.y if along_z else cell.x)
		across0 = minf(across0, a)
		across1 = maxf(across1, a + 1.0)
		edge = maxf(edge, b + 1.0) if forward > 0.0 else minf(edge, b)
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if island.water.has(cell + step):
				low_level = minf(low_level, island.ground_height(cell + step))
	var top_y: float = island.layout.fall_water_height() + offset
	var pool_y: float = low_level + offset
	if top_y <= pool_y + 0.1:
		return
	var fall_time: float = sqrt(2.0 * (top_y - pool_y + FALL_SHEET_BELOW) / CASCADE_GRAVITY)
	var forward3 := Vector3(0.0, 0.0, forward) if along_z else Vector3(forward, 0.0, 0.0)
	var columns: int = int(roundf(across1 - across0)) * WATER_SUBDIV
	var rows: int = CASCADE_ARC_ROWS
	# Puntos, normales y recorrido de cada fila (la primera, el borde del agua del cauce).
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var sides: Array[float] = []   # distancia al lado más cercano (m), para que el shader los deshilache
	var travel: Array[float] = []
	var middle: float = (across0 + across1) * 0.5
	var travelled: float = 0.0
	for r: int in rows + 1:
		var t: float = fall_time * float(r) / float(rows)
		var d: float = CASCADE_LAUNCH * t
		var y: float = top_y - 0.5 * CASCADE_GRAVITY * t * t
		# Normal: perpendicular a la curva, hacia arriba en el filo y hacia delante al caer.
		var normal: Vector3 = (forward3 * CASCADE_GRAVITY * t + Vector3.UP * CASCADE_LAUNCH).normalized()
		var narrow: float = 1.0 - FALL_SHEET_TAPER * float(r) / float(rows)
		for c: int in columns + 1:
			var across: float = middle + (across0 + float(c) / float(WATER_SUBDIV) - middle) * narrow
			sides.append(minf(across - (middle - (middle - across0) * narrow), (middle + (across1 - middle) * narrow) - across))
			var e: float = edge + forward * d
			points.append(Vector3(across, y, e) if along_z else Vector3(e, y, across))
			normals.append(normal)
		if r > 0:
			travelled += points[r * (columns + 1)].distance_to(points[(r - 1) * (columns + 1)])
		travel.append(travelled)
	var velocity: Vector2 = flow
	for r: int in rows:
		for c: int in columns:
			var i0: int = r * (columns + 1) + c
			var quad: Array[int] = [i0, i0 + 1, i0 + columns + 2, i0 + columns + 1]
			# Mismo sentido que la lámina del lago (su cara de delante, arriba): si sale al revés, se da la vuelta.
			var order: Array[int] = [0, 1, 2, 0, 2, 3]
			var face: Vector3 = (points[quad[1]] - points[quad[0]]).cross(points[quad[2]] - points[quad[0]])
			if face.dot(normals[quad[0]] + normals[quad[2]]) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for k: int in order:
				var index: int = quad[k]
				@warning_ignore("integer_division")
				var row: int = index / (columns + 1)
				tool.set_normal(normals[index])
				# r: lo cerca que está del lado (0 en el borde, 1 a 2 m o más); sin olas ni orilla.
				tool.set_color(Color(clampf(sides[index] / 2.0, 0.0, 1.0), 0.0, 0.0, 1.0))
				tool.set_uv(velocity)
				tool.set_uv2(Vector2(1.0, maxf(travel[row], 0.001)))   # rápidos del todo y lo que lleva cayendo
				tool.add_vertex(points[index])


## Borde del cauce de la cascada: (1 si va a lo largo de z, 0 si de x; sentido de la caída, ±1; coordenada del borde).
## Todo 0 si no hay cascada.
func _fall_edge(fall_flow: Dictionary[Vector2i, Vector2]) -> Vector3:
	if fall_flow.is_empty():
		return Vector3.ZERO
	var flow: Vector2 = fall_flow.values()[0]
	if flow == Vector2.ZERO:
		return Vector3.ZERO
	var along_z: bool = absf(flow.y) > absf(flow.x)
	var forward: float = signf(flow.y if along_z else flow.x)
	var edge: float = -INF if forward > 0.0 else INF
	for cell: Vector2i in fall_flow:
		var b: float = float(cell.y if along_z else cell.x)
		edge = maxf(edge, b + 1.0) if forward > 0.0 else minf(edge, b)
	return Vector3(1.0 if along_z else 0.0, forward, edge)


## Cuánto baja el agua del cauce en (x, z): nada hasta el filo y, de ahí al borde, hasta `FALL_EDGE_DROOP`.
func _fall_droop(fall_edge: Vector3, x: float, z: float) -> float:
	if fall_edge.y == 0.0 or CASCADE_BRINK <= 0.0:
		return 0.0
	var along: float = z if fall_edge.x > 0.5 else x
	var past: float = (along - fall_edge.z) * fall_edge.y + CASCADE_BRINK   # m pasado el filo
	return FALL_EDGE_DROOP * clampf(past / CASCADE_BRINK, 0.0, 1.0)


## ¿Toca la esquina `corner` el agua de abajo de la cascada? (el filo, donde el agua del cauce empieza a caer)
func _corner_over_drop(island: IslandState, corner: Vector2i) -> bool:
	var top: float = island.layout.fall_water_height()
	for cell: Vector2i in [corner + Vector2i(-1, -1), corner + Vector2i(0, -1), corner + Vector2i(-1, 0), corner]:
		if island.water.has(cell) and island.ground_height(cell) < top - 0.01:
			return true
	return false


## Corriente del lago quieto que se acerca al cauce de la cascada (sesión 41): las casillas a `FALL_APPROACH_CELLS` o
## menos del cauce (contando por el agua del lago) corren en su misma dirección, más deprisa cuanto más cerca (hacia
## su centro, cada casilla con su dirección, salían líneas en zigzag: César). Así el agua no
## pasa de quieta a rápida en una sola casilla y no queda un corte recto donde empieza la corriente (César).
## Solo el agua a la altura del lago: el río de abajo tiene su propia corriente.
func _fall_approach(island: IslandState, fall_flow: Dictionary[Vector2i, Vector2]) -> Dictionary[Vector2i, Vector2]:
	var result: Dictionary[Vector2i, Vector2] = {}
	if fall_flow.is_empty() or FALL_APPROACH_CELLS <= 0:
		return result
	var fall_speed: float = fall_flow.values()[0].length()
	if fall_speed <= 0.0:
		return result
	var lake_level: float = island.layout.fall_water_height()
	var fall_dir: Vector2 = fall_flow.values()[0].normalized()
	# Distancia en casillas desde el cauce, por el agua quieta del lago.
	var reached: Dictionary[Vector2i, int] = {}
	var frontier: Array[Vector2i] = []
	for cell: Vector2i in fall_flow:
		reached[cell] = 0
		frontier.append(cell)
	while not frontier.is_empty():
		var next_ring: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other: Vector2i = cell + step
				if reached.has(other) or not island.water.has(other) or island.water[other] != Vector2i.ZERO:
					continue
				if island.ground_height(other) < lake_level - 0.5:
					continue
				var rings: int = reached[cell] + 1
				if rings > FALL_APPROACH_CELLS:
					continue
				reached[other] = rings
				next_ring.append(other)
				var pull: float = 1.0 - float(rings) / float(FALL_APPROACH_CELLS + 1)
				result[other] = fall_dir * fall_speed * pull * pull
		frontier = next_ring
	return result


## Rápidos del cauce de la cascada en cada esquina (sesión 40): 0 donde el cauce sale del lago y 1 en el filo, con una
## curva que deja tranquilo el primer tramo y se revuelve al final. El shader del agua lo lee en UV2.x.
func _fall_rapids(fall_flow: Dictionary[Vector2i, Vector2]) -> Dictionary[Vector2i, float]:
	var result: Dictionary[Vector2i, float] = {}
	if fall_flow.is_empty():
		return result
	var direction: Vector2 = fall_flow.values()[0].normalized()
	if direction == Vector2.ZERO:
		return result
	var start: float = INF
	var end: float = -INF
	for cell: Vector2i in fall_flow:
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			var along: float = Vector2(corner).dot(direction)
			start = minf(start, along)
			end = maxf(end, along)
	for cell: Vector2i in fall_flow:
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			var t: float = clampf((Vector2(corner).dot(direction) - start) / maxf(end - start, 0.01), 0.0, 1.0)
			result[corner] = t   # el shader ya lo suaviza; con t², el cauce se veía claro casi hasta el filo
	return result


## Casillas del cauce de la cascada (`C`) con la corriente de su agua (m/s, hacia la caída: del agua más alta que tocan
## a la más baja, y deprisa, como el río más estrecho). Vacío si no hay cascada.
func _fall_channel(island: IslandState) -> Dictionary[Vector2i, Vector2]:
	var result: Dictionary[Vector2i, Vector2] = {}
	var layout: IslandLayout = island.layout
	if layout == null or layout.fall_water_height() == -INF:
		return result
	var cells: Array[Vector2i] = []
	var high := Vector2.ZERO
	var low := Vector2.ZERO
	var high_level: float = -INF
	var low_level: float = INF
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			if layout.ground(Vector2i(x, y)) != IslandLayout.Ground.FALL:
				continue
			cells.append(Vector2i(x, y))
			for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other: Vector2i = Vector2i(x, y) + offset
				if not island.water.has(other):
					continue
				var level: float = island.ground_height(other)
				if level > high_level:
					high_level = level
					high = Vector2(other)
				if level < low_level:
					low_level = level
					low = Vector2(other)
	var direction := Vector2.ZERO
	if high_level > low_level:
		var d: Vector2 = low - high
		direction = Vector2(signf(d.x), 0.0) if absf(d.x) > absf(d.y) else Vector2(0.0, signf(d.y))
	for cell: Vector2i in cells:
		result[cell] = direction * FLOW_SPEED * RIVER_PACE_MAX
	return result


## Altura del agua (con sus olas) en el punto (x, z) del mundo, o NO_WATER_SURFACE si ahí no hay agua: casillas de río,
## lago o canal y el mar (dentro del plano o fuera de él). Una casilla de tierra, aunque tenga mar debajo, no cuenta.
## El jugador la usa para vadear y nadar (paso 4 del agua, C9). `waves` (0 a 1): cuánto de la ola se suma (con menos,
## el que nada no sube y baja como una boya).
func water_level_at(x: float, z: float, waves: float = 1.0) -> float:
	var local: Vector3 = to_local(Vector3(x, 0.0, z))
	var cell := Vector2i(floori(local.x), floori(local.z))
	var level: float = NO_WATER_SURFACE
	var amount: float = 1.0
	if _water_surfaces.has(cell):
		level = _water_surfaces[cell]
		amount = _wave_amount_at(local.x, local.z)
	elif _layout != null and (not _layout.has_cell(cell) or _layout.ground(cell) == IslandLayout.Ground.SEA):
		level = SEA_Y
		amount = _sea_wave_amount(local.x, local.z, Vector2(_layout.size))
	if level <= NO_WATER_SURFACE:
		return NO_WATER_SURFACE
	return level + WaterWaves.height_at(Vector2(x, z), WaterWaves.clock(), amount) * waves


## Cuánto se aleja (x, z) del rectángulo de la isla, en el plano (0 dentro). Sin plano, siempre 0. Sirve para limitar
## hasta dónde se puede nadar (de momento, mientras no haya estamina).
func outside_island_at(x: float, z: float) -> Vector2:
	if _layout == null:
		return Vector2.ZERO
	var local: Vector3 = to_local(Vector3(x, 0.0, z))
	var size := Vector2(_layout.size)
	return Vector2(minf(local.x, 0.0) + maxf(local.x - size.x, 0.0), minf(local.z, 0.0) + maxf(local.z - size.y, 0.0))


## Cuánto se mueve con las olas el punto (x, z) de la lámina de agua (de 0 a 1): la mezcla de sus cuatro esquinas.
func _wave_amount_at(x: float, z: float) -> float:
	var cx: int = floori(x)
	var cz: int = floori(z)
	var u: float = x - float(cx)
	var v: float = z - float(cz)
	var m00: float = _wave_mask.get(Vector2i(cx, cz), 0.0)
	var m10: float = _wave_mask.get(Vector2i(cx + 1, cz), 0.0)
	var m01: float = _wave_mask.get(Vector2i(cx, cz + 1), 0.0)
	var m11: float = _wave_mask.get(Vector2i(cx + 1, cz + 1), 0.0)
	return lerpf(lerpf(m00, m10, u), lerpf(m01, m11, u), v)


## Mezcla los valores de las cuatro esquinas de una casilla (en el orden [x, z], [x+1, z], [x+1, z+1], [x, z+1]) en el
## punto (u, v) de la casilla, de 0 a 1.
func _blend_float(values: Array[float], u: float, v: float) -> float:
	return lerpf(lerpf(values[0], values[1], u), lerpf(values[3], values[2], u), v)


func _blend_vec2(values: Array[Vector2], u: float, v: float) -> Vector2:
	return values[0].lerp(values[1], u).lerp(values[3].lerp(values[2], u), v)


## Cuánto se mueve con las olas cada esquina de la lámina de agua, de 0 (junto a la orilla) a 1 (a WAVE_SHORE_CELLS
## casillas de ella o más). Así el borde de la lámina, que queda justo bajo la orilla, no asoma ni se hunde.
func _water_wave_mask(island: IslandState) -> Dictionary[Vector2i, float]:
	var corners: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in island.water:
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			corners[corner] = true
	var steps: Dictionary[Vector2i, int] = {}
	var frontier: Array[Vector2i] = []
	for corner: Vector2i in corners:
		if _corner_touches_land(island, corner):
			steps[corner] = 0
			frontier.append(corner)
	var distance: int = 0
	while not frontier.is_empty() and distance < WAVE_SHORE_CELLS:
		distance += 1
		var next: Array[Vector2i] = []
		for corner: Vector2i in frontier:
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other: Vector2i = corner + offset
				if corners.has(other) and not steps.has(other):
					steps[other] = distance
					next.append(other)
		frontier = next
	var mask: Dictionary[Vector2i, float] = {}
	for corner: Vector2i in corners:
		mask[corner] = smoothstep(0.0, float(WAVE_SHORE_CELLS), float(steps.get(corner, WAVE_SHORE_CELLS)))
	return mask


## Cuánto se ve la lámina de agua en cada esquina (de 0 a 1): 1 en el río y el lago, y en la desembocadura baja hasta 0
## en la casilla que toca el mar, para que el río se funda con el mar en lugar de acabar en un borde. Lo que hay debajo
## es el propio mar, con el mismo shader.
func _water_mouth_fade(island: IslandState, mouth: Dictionary[Vector2i, int]) -> Dictionary[Vector2i, float]:
	var sums: Dictionary[Vector2i, float] = {}
	var counts: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in island.water:
		var fade: float = float(mouth.get(cell, MOUTH_CELLS)) / float(MOUTH_CELLS)
		for corner: Vector2i in [cell, cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(1, 1)]:
			sums[corner] = sums.get(corner, 0.0) + fade
			counts[corner] = counts.get(corner, 0) + 1
	var result: Dictionary[Vector2i, float] = {}
	for corner: Vector2i in sums:
		result[corner] = sums[corner] / float(counts[corner])
	return result


## ¿Alguna de las cuatro casillas que rodean a la esquina es tierra? El mar y lo que cae fuera del plano cuentan como agua.
func _corner_touches_land(island: IslandState, corner: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var cell: Vector2i = corner + offset
		if island.water.has(cell):
			continue
		if island.layout != null and (not island.layout.has_cell(cell) or island.layout.ground(cell) == IslandLayout.Ground.SEA):
			continue
		return true
	return false


## Casillas de agua a menos de MOUTH_CELLS pasos de una casilla de mar (0 = la que lo toca), por el agua.
func _mouth_distances(island: IslandState) -> Dictionary[Vector2i, int]:
	var result: Dictionary[Vector2i, int] = {}
	if island.layout == null:
		return result
	var queue: Array[Vector2i] = []
	for cell: Vector2i in island.water:
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if island.layout.ground(cell + side) == IslandLayout.Ground.SEA:
				result[cell] = 0
				queue.append(cell)
				break
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if result[cell] + 1 >= MOUTH_CELLS:
			continue
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = cell + side
			if island.water.has(other) and not result.has(other) \
					and is_equal_approx(island.ground_height(other), island.ground_height(cell)):
				result[other] = result[cell] + 1
				queue.append(other)
	return result


## Altura de una esquina de la lámina en la desembocadura: la media de las casillas de agua de la misma altura que la
## tocan y, si toca el mar, también la del mar.
func _mouth_corner_height(island: IslandState, surfaces: Dictionary[Vector2i, float], mouth: Dictionary[Vector2i, int],
		cell: Vector2i, corner: Vector2i) -> float:
	var sum: float = 0.0
	var count: int = 0
	for other: Vector2i in [corner + Vector2i(-1, -1), corner + Vector2i(0, -1), corner + Vector2i(-1, 0), corner]:
		if surfaces.has(other) and (mouth.has(other) or is_equal_approx(island.ground_height(other), island.ground_height(cell))):
			sum += surfaces[other]
			count += 1
		elif island.layout.ground(other) == IslandLayout.Ground.SEA:
			sum += SEA_Y + MOUTH_ABOVE_SEA
			count += 1
	return sum / float(count) if count > 0 else surfaces[cell]


## Ancho del río en esta casilla: casillas de agua seguidas de lado a lado de la corriente (hasta unas pocas).
func _river_width(island: IslandState, cell: Vector2i, flow: Vector2i) -> int:
	var side := Vector2i(-flow.y, flow.x)
	var width: int = 1
	for direction: int in [1, -1]:
		var other: Vector2i = cell + side * direction
		while island.water.has(other) and width < 12:
			width += 1
			other += side * direction
	return width


## Las esquinas que no tocan agua toman la superficie del agua más cercana (hasta unas casillas): así, entre una esquina
## de la orilla y la siguiente, la superficie no se hunde y el shader sabe dónde está el agua.
func _spread_water_surface(surface: PackedFloat32Array, row: int, rows: int) -> void:
	var queue: Array[Vector2i] = []
	var steps := PackedInt32Array()
	steps.resize(surface.size())
	steps.fill(-1)
	for j: int in rows:
		for i: int in row:
			if surface[j * row + i] > NO_WATER_SURFACE:
				steps[j * row + i] = 0
				queue.append(Vector2i(i, j))
	var head: int = 0
	while head < queue.size():
		var corner: Vector2i = queue[head]
		head += 1
		var index: int = corner.y * row + corner.x
		if steps[index] >= WATER_SURFACE_SPREAD:
			continue
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = corner + offset
			if other.x < 0 or other.y < 0 or other.x >= row or other.y >= rows:
				continue
			var other_index: int = other.y * row + other.x
			if steps[other_index] == -1:
				steps[other_index] = steps[index] + 1
				surface[other_index] = surface[index]
				queue.append(other)


## Marca como mojadas las esquinas a menos de SEA_WET_SPREAD pasos de una esquina que toca el mar.
func _spread_sea_wet(layout: IslandLayout, wet: PackedFloat32Array, row: int, rows: int) -> void:
	var queue: Array[Vector2i] = []
	var steps := PackedInt32Array()
	steps.resize(wet.size())
	steps.fill(-1)
	for j: int in rows:
		for i: int in row:
			for cell: Vector2i in [Vector2i(i - 1, j - 1), Vector2i(i, j - 1), Vector2i(i - 1, j), Vector2i(i, j)]:
				if layout.ground(cell) == IslandLayout.Ground.SEA:
					steps[j * row + i] = 0
					queue.append(Vector2i(i, j))
					break
	var head: int = 0
	while head < queue.size():
		var corner: Vector2i = queue[head]
		head += 1
		var index: int = corner.y * row + corner.x
		if steps[index] >= SEA_WET_SPREAD:
			continue
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = corner + offset
			if other.x < 0 or other.y < 0 or other.x >= row or other.y >= rows:
				continue
			var other_index: int = other.y * row + other.x
			if steps[other_index] == -1:
				steps[other_index] = steps[index] + 1
				wet[other_index] = 1.0
				queue.append(other)


## Valor de una rejilla de esquinas en un punto (interpolado entre las cuatro esquinas de su casilla).
func _lerp_corners(values: PackedFloat32Array, row: int, x: float, z: float) -> float:
	@warning_ignore("integer_division")
	var height_count: int = values.size() / row
	var i: int = clampi(floori(x), 0, row - 2)
	var j: int = clampi(floori(z), 0, height_count - 2)
	var fx: float = clampf(x - i, 0.0, 1.0)
	var fz: float = clampf(z - j, 0.0, 1.0)
	return lerpf(lerpf(values[j * row + i], values[j * row + i + 1], fx),
			lerpf(values[(j + 1) * row + i], values[(j + 1) * row + i + 1], fx), fz)


## Suelo de una isla con plano. Cada esquina lleva lo que la rodea, para el shader:
## color (r) arena: playa y mar; (g) mojado: toca agua o mar; (b) tierra pisada (sendero y sus extremos);
## (a) altura de 0 (abajo) a 1 (arriba);
## uv2 (x) superficie del agua que toca (m, muy abajo si no toca ninguna); (y) explanada (donde se construye, con menos manchas para que se lea).
## La roca la decide el shader por la pendiente.
func _build_layout_ground(island: IslandState) -> void:
	var layout: IslandLayout = island.layout
	var w: int = layout.size.x
	var h: int = layout.size.y
	var row: int = w + 1
	# Primero, lo de cada esquina de casilla: (w + 1) × (h + 1).
	var sand_at := PackedFloat32Array()
	var wet_at := PackedFloat32Array()
	var path_at := PackedFloat32Array()
	var flat_at := PackedFloat32Array()
	var depth_at := PackedFloat32Array()
	for values: PackedFloat32Array in [sand_at, wet_at, path_at, flat_at, depth_at]:
		values.resize(row * (h + 1))
	var water_distance: PackedFloat32Array = _water_distances(layout)
	for j: int in h + 1:
		for i: int in w + 1:
			var sand: float = 0.0
			var path: float = 0.0
			var flat: float = 0.0
			var wet: float = 0.0
			var water_surface: float = -INF
			# Junto al césped pintado (sesión 26), sin arena ni tierra: la hierba llega hasta el filo del acantilado del
			# mirador (el mar de al lado ponía una franja de arena en lo alto, César).
			var lawn: bool = false
			for cell: Vector2i in [Vector2i(i - 1, j - 1), Vector2i(i, j - 1), Vector2i(i - 1, j), Vector2i(i, j)]:
				lawn = lawn or layout.is_forced_grass(cell)
			for cell: Vector2i in [Vector2i(i - 1, j - 1), Vector2i(i, j - 1), Vector2i(i - 1, j), Vector2i(i, j)]:
				match layout.ground(cell):
					IslandLayout.Ground.BEACH:
						sand += 0.25
					IslandLayout.Ground.SEA:
						sand += 0.25
						wet = 1.0
						water_surface = maxf(water_surface, SEA_Y)
					IslandLayout.Ground.WATER:
						wet = 1.0
						water_surface = maxf(water_surface, island.ground_height(cell) + LAYOUT_WATER_Y)
					IslandLayout.Ground.FALL:   # el cauce de la cascada, bajo el agua del lago (sesión 40)
						wet = 1.0
						water_surface = maxf(water_surface, layout.fall_water_height() + LAYOUT_WATER_Y)
					IslandLayout.Ground.LANDING:
						if not layout.is_forced_grass(cell):   # el césped pintado (sesión 26) quita la tierra del rellano
							path += 0.25 * LANDING_AS_PATH
				path += 0.25 * layout.wear(cell)
				# Lo metida que está en su explanada, suave: los claros se apagan antes del borde (César: junto al lago
				# salía uno cortado en seco por las casillas).
				var near_water: float = water_distance[cell.y * w + cell.x] if layout.has_cell(cell) else CLEARING_WATER_TO
				flat += 0.25 * smoothstep(0.5, FLAT_FADE_CELLS, layout.flat_depth(cell)) \
						* smoothstep(CLEARING_WATER_FROM, CLEARING_WATER_TO, near_water)
			if lawn:
				sand = 0.0
				path = 0.0
				flat = 0.0   # sesión 61: sin claros sueltos del shader sobre el césped pintado (cortaban junto a una loma)
			var index: int = j * row + i
			sand_at[index] = sand
			wet_at[index] = wet
			path_at[index] = path
			flat_at[index] = flat
			# La superficie del agua que toca: el shader calcula la hondura en cada punto. Interpolar la hondura de las
			# esquinas pintaba de fondo medio acantilado (captura de César).
			depth_at[index] = water_surface if water_surface > -INF else NO_WATER_SURFACE
	_spread_water_surface(depth_at, row, h + 1)
	_spread_sea_wet(layout, wet_at, row, h + 1)
	# Después, un punto cada medio metro (C5.4b: para que las lomas se vean redondas), con la altura del terreno
	# (`IslandLayout.terrain_height()`, la misma que usan los árboles y las rocas) y lo de las esquinas interpolado.
	var step: float = 1.0 / GROUND_SUBDIVISIONS
	var count_x: int = w * GROUND_SUBDIVISIONS + 1
	var count_z: int = h * GROUND_SUBDIVISIONS + 1
	_grid_count = Vector2i(count_x, count_z)
	_grid_step = step
	for values: PackedFloat32Array in [_grid_heights, _grid_grass, _grid_flat, _grid_wall, _grid_up, _grid_path]:
		values.resize(count_x * count_z)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: int in count_z:
		for a: int in count_x:
			var x: float = a * step
			var z: float = b * step
			var y: float = layout.terrain_height(x, z)
			var sand: float = _lerp_corners(sand_at, row, x, z)
			var path: float = _rough_path_edge(_lerp_corners(path_at, row, x, z), x, z)
			var water_surface: float = _lerp_corners(depth_at, row, x, z)
			var flat: float = _lerp_corners(flat_at, row, x, z)
			var wall: float = layout.wall_amount(x, z)
			var grid_index: int = b * count_x + a
			_grid_heights[grid_index] = y
			_grid_flat[grid_index] = flat
			_grid_wall[grid_index] = wall
			# La tierra pisada se quita después, con la pendiente (`_remove_steep_grass`).
			_grid_grass[grid_index] = _grass_amount(layout, x, z, y, sand, 0.0, water_surface)
			_grid_path[grid_index] = path
			tool.set_color(Color(sand, _lerp_corners(wet_at, row, x, z), path, clampf(y / IslandLayout.LEVEL_HEIGHT, 0.0, 1.0)))
			tool.set_uv2(Vector2(water_surface, flat))
			# UV.x: el borde de hierba que asoma por lo alto de una pared; UV.y: lo que es pared (solo ahí hay roca, C5.6).
			tool.set_uv(Vector2(layout.wall_lip(x, z), wall))
			tool.add_vertex(Vector3(x, y, z))
	for b: int in count_z - 1:
		for a: int in count_x - 1:
			var p0: int = b * count_x + a
			var p1: int = p0 + 1
			var p2: int = p0 + count_x
			var p3: int = p2 + 1
			for index: int in [p0, p1, p3, p0, p3, p2]:
				tool.add_index(index)
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	mesh.surface_set_material(0, material)
	_ground.mesh = mesh
	_collision.shape = mesh.create_trimesh_shape()
	_remove_steep_grass()


## Bandadas de aves: una receta nueva cada vez que se rehace la isla, alrededor de su centro. La semilla cambia en cada
## partida, así que no llegan siempre a la misma hora.
func _start_birds(layout: IslandLayout) -> void:
	if _birds != null:
		_birds.queue_free()
	_birds = BirdFlocks.new()
	add_child(_birds)
	_birds.setup(Vector2(layout.size) * 0.5)
	_birds.start(randi())


## Mariposas: una receta nueva cada vez que se rehace la isla, sobre su césped y con más cerca de las flores (el refugio y
## el portal, los mismos sitios que `get_flower_boost_at`).
func _start_butterflies(layout: IslandLayout, lawn: PackedByteArray) -> void:
	if _butterflies != null:
		_butterflies.queue_free()
	var flowers: Array[Vector2] = []
	for ch: String in ["R", "P"]:
		var cells: Array[Vector2i] = layout.cells_of(ch)
		if cells.is_empty():
			continue
		var sum := Vector2.ZERO
		for cell: Vector2i in cells:
			sum += Vector2(cell) + Vector2(0.5, 0.5)
		flowers.append(sum / cells.size())
	_butterflies = ButterflyFlocks.new()
	_butterflies.setup(layout, lawn, flowers)
	add_child(_butterflies)
	_butterflies.start(randi())


## Franja de fondo del mar alrededor del plano (sesión 38): la misma rejilla de medio metro que el terreno, de
## -SEA_FLOOR_MARGIN a size + SEA_FLOOR_MARGIN, sin los trozos que ya dibuja `_build_layout_ground()`. En el borde del
## plano usa la altura del terreno (para que no quede rendija) y fuera, `IslandLayout.sea_floor_height()`. Todo es
## arena bajo el mar: el shader lo oscurece con la hondura, como el fondo de dentro.
func _build_seabed_skirt(layout: IslandLayout) -> void:
	var margin: int = IslandLayout.SEA_FLOOR_MARGIN
	if margin <= 0 or _ground.mesh == null:
		return
	var step: float = 1.0 / GROUND_SUBDIVISIONS
	var count_x: int = (layout.size.x + 2 * margin) * GROUND_SUBDIVISIONS + 1
	var count_z: int = (layout.size.y + 2 * margin) * GROUND_SUBDIVISIONS + 1
	# Trozos (por su esquina de arriba a la izquierda) que ya son del terreno del plano.
	var inner_from: int = margin * GROUND_SUBDIVISIONS
	var inner_to_x: int = inner_from + layout.size.x * GROUND_SUBDIVISIONS
	var inner_to_z: int = inner_from + layout.size.y * GROUND_SUBDIVISIONS
	# Número de vértice de cada punto de la rejilla, o -1 si aún no se ha puesto (solo se ponen los que se usan).
	var vertex_of := PackedInt32Array()
	vertex_of.resize(count_x * count_z)
	vertex_of.fill(-1)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed: int = 0
	for b: int in count_z - 1:
		for a: int in count_x - 1:
			if a >= inner_from and a < inner_to_x and b >= inner_from and b < inner_to_z:
				continue
			var quad: PackedInt32Array = PackedInt32Array()
			for point: Vector2i in [Vector2i(a, b), Vector2i(a + 1, b), Vector2i(a, b + 1), Vector2i(a + 1, b + 1)]:
				var point_index: int = point.y * count_x + point.x
				if vertex_of[point_index] == -1:
					var x: float = point.x * step - margin
					var z: float = point.y * step - margin
					var on_plan: bool = x >= 0.0 and z >= 0.0 and x <= layout.size.x and z <= layout.size.y
					var y: float = layout.terrain_height(x, z) if on_plan else layout.sea_floor_height(x, z)
					# Como el mar del borde del terreno: arena, mojada, sin tierra pisada y con el agua del mar encima.
					tool.set_color(Color(1.0, 1.0, 0.0, 0.0))
					tool.set_uv2(Vector2(SEA_Y, 0.0))
					tool.set_uv(Vector2.ZERO)
					tool.add_vertex(Vector3(x, y, z))
					vertex_of[point_index] = placed
					placed += 1
				quad.append(vertex_of[point_index])
			# El mismo orden que el terreno: p0, p1, p3 y p0, p3, p2.
			for corner: int in [0, 1, 3, 0, 3, 2]:
				tool.add_index(quad[corner])
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, _ground.mesh.surface_get_material(0))
	_seabed.mesh = mesh
	_seabed_collision.shape = mesh.create_trimesh_shape()


## Distancia (casillas, en diagonal también cuenta 1) de cada casilla al agua de la isla (lago, río, remanso), hasta
## CLEARING_WATER_TO. Para apagar los claros cerca de la orilla.
func _water_distances(layout: IslandLayout) -> PackedFloat32Array:
	var w: int = layout.size.x
	var h: int = layout.size.y
	var distances := PackedFloat32Array()
	distances.resize(w * h)
	distances.fill(CLEARING_WATER_TO)
	var frontier: Array[Vector2i] = []
	for y: int in h:
		for x: int in w:
			if layout.ground(Vector2i(x, y)) == IslandLayout.Ground.WATER:
				distances[y * w + x] = 0.0
				frontier.append(Vector2i(x, y))
	var steps: float = 0.0
	while not frontier.is_empty() and steps < CLEARING_WATER_TO:
		steps += 1.0
		var next: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var other := Vector2i(cell.x + dx, cell.y + dy)
					if other.x < 0 or other.y < 0 or other.x >= w or other.y >= h:
						continue
					if distances[other.y * w + other.x] > steps:
						distances[other.y * w + other.x] = steps
						next.append(other)
		frontier = next
	return distances


## Cuánta hierba admite un punto del suelo (0 a 1): nada bajo el agua ni en la orilla, en la arena, en el sendero y la
## tierra pisada, ni en las casillas de agua, de los objetos del plano (refugio, portal, vetas…) o de las rocas caídas.
## En el borde entre dos casillas manda la peor, así el césped no asoma medio metro dentro del refugio.
func _grass_amount(layout: IslandLayout, x: float, z: float, y: float, sand: float, path: float,
		water_surface: float) -> float:
	if water_surface > NO_WATER_SURFACE + 1.0 and y < water_surface + GRASS_ABOVE_WATER:
		return 0.0
	var offsets: Array[Vector2] = [Vector2(-0.01, -0.01), Vector2(0.01, -0.01), Vector2(-0.01, 0.01), Vector2(0.01, 0.01)]
	# Junto al césped pintado, el mar de al lado no lo quita: llega hasta el filo (lo de bajo el agua sigue fuera).
	var lawn: bool = false
	for offset: Vector2 in offsets:
		lawn = lawn or layout.is_forced_grass(Vector2i(floori(x + offset.x), floori(z + offset.y)))
	for offset: Vector2 in offsets:
		var cell := Vector2i(floori(x + offset.x), floori(z + offset.y))
		if not layout.has_cell(cell) or (not layout.is_land(cell) and not lawn) or layout.has_debris(cell):
			return 0.0
		var ch: String = layout.char_at(cell)
		if IslandLayout.FEATURE_CHARS.contains(ch) and not GRASS_FREE_FEATURES.contains(ch):
			return 0.0
	# Hasta donde el terreno empieza a pintar arena o tierra (hacia 0,45 en `terrain.gdshader`), algo más allá en
	# degradado: `is_grass_at` lo usa como probabilidad y alguna mata se mete en el borde (César).
	return (1.0 - smoothstep(0.35, 0.6, sand)) * (1.0 - smoothstep(0.38, 0.62, path))


## Sin césped donde el terreno pinta roca (acantilados y cuestas fuertes): se mira la pendiente en cada punto.
func _remove_steep_grass() -> void:
	for b: int in _grid_count.y:
		for a: int in _grid_count.x:
			var slope_x: float = (_grid_height(a + 1, b) - _grid_height(a - 1, b)) / (2.0 * _grid_step)
			var slope_z: float = (_grid_height(a, b + 1) - _grid_height(a, b - 1)) / (2.0 * _grid_step)
			var up: float = 1.0 / sqrt(1.0 + slope_x * slope_x + slope_z * slope_z)
			var index: int = b * _grid_count.x + a
			_grid_up[index] = up
			var rock_up: float = GRASS_WALL_ROCK_UP if _grid_wall[index] > GRASS_WALL_FROM else GRASS_SLOPE_ROCK_UP
			_grid_grass[index] *= smoothstep(rock_up, rock_up + GRASS_ROCK_FADE, up)
			# Tierra pisada, solo donde el terreno la pinta: en las cuestas (`rock_to` 0,75 a 0,85 en `terrain.gdshader`)
			# se ve hierba, así que también va césped (sesión 37, César: cuestas junto al sendero planas, sin matas).
			var path: float = _grid_path[index] * smoothstep(GRASS_PATH_SLOPE_FROM, GRASS_PATH_SLOPE_TO, up)
			_grid_grass[index] *= 1.0 - smoothstep(GRASS_PATH_REMOVE_FROM, GRASS_PATH_REMOVE_TO, path)


func _grid_height(a: int, b: int) -> float:
	return _grid_heights[clampi(b, 0, _grid_count.y - 1) * _grid_count.x + clampi(a, 0, _grid_count.x - 1)]


## Crea el césped la primera vez y lo rehace después (se genera al siguiente fotograma, con la rejilla ya lista).
func _refresh_grass(layout: IslandLayout) -> void:
	if _grass == null:
		_grass = GrassField.new()
		_grass.name = "Grass"
		_grass.height_source = GrassField.HeightSource.PROVIDER
		_grass.height_provider = self
		_grass.material = GRASS_MATERIAL
		_grass.decor_scene = PLANTS_SCENE
		_grass.decor_material = PLANTS_GROUND_MATERIAL
		_grass.clover_material = CLOVER_MATERIAL
		_grass.area_size = Vector2(layout.size)
		_grass.position = Vector3(layout.size.x * 0.5, 0.0, layout.size.y * 0.5)
		add_child(_grass)
	else:
		_grass.regenerate()


## Pisadas (sesión 28, `Footsteps`): de qué es el suelo en un punto del mundo, con las mismas reglas que lo pintan.
## Agua (río, lago, vado, orilla del mar) → chapoteo; cuesta empinada o pared → roca; donde crece el césped → hierba;
## lo demás (arena, sendero, tierra pisada, claros) → tierra. Las rocas caídas al pie de las paredes, piedra.
func get_footstep_surface(at: Vector3, collider: Object) -> StringName:
	if collider != _body:
		return &"stone"
	if _layout != null:
		var cell_ground: IslandLayout.Ground = _layout.ground(GridMath.world_to_cell(to_local(at)))
		if cell_ground == IslandLayout.Ground.WATER or cell_ground == IslandLayout.Ground.SEA:
			return &"water"
	if _grid_count == Vector2i.ZERO:
		return &"grass"
	var up: float = get_up_at(at.x, at.z)
	if up < FOOTSTEP_ROCK_UP or (get_wall_at(at.x, at.z) > 0.5 and up < FOOTSTEP_WALL_UP):
		return &"stone"
	if _grid_sample(_grid_grass, at.x, at.z) > 0.5 and not _is_clearing(at.x, at.z):
		return &"grass"
	return &"dirt"


## Casillas con césped (sesión 32, César: solo se planta en el césped): 1 si el centro y cuatro puntos hacia las
## esquinas son césped con la misma regla que las pisadas (`_is_lawn_at`), así se planta justo donde se ve hierba. Sin
## tierra pisada, sendero, claros, arena, roca ni agua. Lo guarda `IslandState.set_lawn`.
const LAWN_SAMPLE: float = 0.3


func _compute_lawn(layout: IslandLayout) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(layout.size.x * layout.size.y)
	var started: int = Time.get_ticks_msec()
	var count: int = 0
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			if not layout.is_land(Vector2i(x, y)):
				continue
			var lawn: bool = true
			for offset: Vector2 in [Vector2(0.5, 0.5), Vector2(0.5 - LAWN_SAMPLE, 0.5 - LAWN_SAMPLE),
					Vector2(0.5 + LAWN_SAMPLE, 0.5 - LAWN_SAMPLE), Vector2(0.5 - LAWN_SAMPLE, 0.5 + LAWN_SAMPLE),
					Vector2(0.5 + LAWN_SAMPLE, 0.5 + LAWN_SAMPLE)]:
				if not _is_lawn_at(to_global(Vector3(x + offset.x, 0.0, y + offset.y))):
					lawn = false
					break
			if lawn:
				mask[y * layout.size.x + x] = 1
				count += 1
	print("TerrainView: %d casillas de césped para plantar (%d ms)" % [count, Time.get_ticks_msec() - started])
	return mask


## ¿Hay césped en este punto del mundo? La misma regla que `get_footstep_surface` para «grass».
func _is_lawn_at(at: Vector3) -> bool:
	var up: float = get_up_at(at.x, at.z)
	if up < FOOTSTEP_ROCK_UP or (get_wall_at(at.x, at.z) > 0.5 and up < FOOTSTEP_WALL_UP):
		return false
	return _grid_sample(_grid_grass, at.x, at.z) > 0.5 and not _is_clearing(at.x, at.z)


## Pisadas: ¿hay un claro de tierra en este punto? Las mismas cuentas que `terrain.gdshader` (con el ruido de
## `toy_noise.gdshaderinc`), así suena a tierra justo donde se ve tierra.
func _is_clearing(x: float, z: float) -> bool:
	var flat: float = get_flat_at(x, z)
	if flat < 0.01:
		return false
	var p := Vector2(0.866 * x - 0.5 * z, 0.5 * x + 0.866 * z)
	var mid: float = _fbm(p * 0.35 + Vector2(17.0, 17.0))
	var fine: float = _value_noise(p * 2.3 + Vector2(41.0, 41.0))
	var warp := Vector2(_fbm(p * 0.05 + Vector2(3.1, 3.1)), _fbm(p * 0.05 + Vector2(9.7, 9.7))) - Vector2(0.5, 0.5)
	var noise: float = _fbm(p * 0.06 + warp * 0.8 + Vector2(73.0, 73.0)) + (mid - 0.5) * 0.12
	var clearing: float = smoothstep(CLEARING_THRESHOLD, CLEARING_THRESHOLD + 0.1, noise) * flat
	return clearing + (fine - 0.5) * 0.15 > 0.45


## Borde de la tierra pisada con entrantes y salientes (sesión 61): solo cambia donde la tierra no es ni 0 ni 1.
static func _rough_path_edge(path: float, x: float, z: float) -> float:
	if path <= 0.0 or path >= 1.0 or PATH_EDGE_ROUGH <= 0.0:
		return path
	var p := Vector2(0.866 * x - 0.5 * z, 0.5 * x + 0.866 * z) * PATH_EDGE_SCALE
	var noise: float = (_value_noise(p + Vector2(57.0, 13.0)) - 0.5) * 1.3 \
			+ (_value_noise(p * 2.7 + Vector2(5.0, 91.0)) - 0.5) * 0.7
	var edge: float = 4.0 * path * (1.0 - path)   # 1 en mitad del borde, 0 dentro y fuera
	return clampf(path + noise * PATH_EDGE_ROUGH * edge, 0.0, 1.0)


## Copias de `toy_noise.gdshaderinc` para las pisadas.
static func _hash(p: Vector2) -> float:
	var p3 := Vector3(p.x, p.y, p.x) * 0.1031
	p3 = Vector3(p3.x - floorf(p3.x), p3.y - floorf(p3.y), p3.z - floorf(p3.z))
	p3 += Vector3.ONE * p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3.ONE * 33.33)
	var value: float = (p3.x + p3.y) * p3.z
	return value - floorf(value)


static func _value_noise(p: Vector2) -> float:
	var i := Vector2(floorf(p.x), floorf(p.y))
	var f: Vector2 = p - i
	var u: Vector2 = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a: float = _hash(i)
	var b: float = _hash(i + Vector2(1.0, 0.0))
	var c: float = _hash(i + Vector2(0.0, 1.0))
	var d: float = _hash(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func _fbm(p: Vector2) -> float:
	var value: float = 0.0
	var weight: float = 0.5
	var q: Vector2 = p
	for _i: int in 4:
		value += weight * _value_noise(q)
		q = Vector2(0.8 * q.x - 0.6 * q.y, 0.6 * q.x + 0.8 * q.y) * 2.03 + Vector2(11.0, 5.0)
		weight *= 0.5
	return value / 0.9375


## Para `GrassField` (coordenadas del mundo): altura del suelo, la misma que dibuja la malla (sus triángulos tienen la
## diagonal de la esquina p0 a la p3, ver `_build_layout_ground()`).
func get_height_at(x: float, z: float) -> float:
	var local: Vector3 = to_local(Vector3(x, 0.0, z))
	var gx: float = clampf(local.x / _grid_step, 0.0, _grid_count.x - 1.001)
	var gz: float = clampf(local.z / _grid_step, 0.0, _grid_count.y - 1.001)
	var a: int = floori(gx)
	var b: int = floori(gz)
	var fx: float = gx - a
	var fz: float = gz - b
	var h0: float = _grid_height(a, b)
	var h1: float = _grid_height(a + 1, b)
	var h2: float = _grid_height(a, b + 1)
	var h3: float = _grid_height(a + 1, b + 1)
	var y: float = h0 + fx * (h1 - h0) + fz * (h3 - h1) if fx >= fz else h0 + fz * (h2 - h0) + fx * (h3 - h2)
	return to_global(Vector3(local.x, y, local.z)).y


## Para `GrassField`: ¿puede crecer césped aquí? En los bordes, la cantidad de hierba es una probabilidad (con un
## número fijo por punto), así el borde no es una línea y alguna mata se adelanta (César).
func is_grass_at(x: float, z: float) -> bool:
	var amount: float = _grid_sample(_grid_grass, x, z)
	if amount >= 0.999:
		return true
	var roll: float = float(hash(Vector2i(roundi(x * 100.0), roundi(z * 100.0))) & 0xFFFF) / 65535.0
	return amount > lerpf(0.1, 0.9, roll)


## Para `GrassField`: cuántos más corros de flores hay en el punto (0 a 1): cerca del refugio y del portal (sesión 31).
func get_flower_boost_at(x: float, z: float) -> float:
	if _layout == null:
		return 0.0
	if _flower_spots.is_empty():
		for ch: String in ["R", "P"]:
			var cells: Array[Vector2i] = _layout.cells_of(ch)
			if cells.is_empty():
				continue
			var sum := Vector2.ZERO
			for cell: Vector2i in cells:
				sum += Vector2(cell) + Vector2(0.5, 0.5)
			_flower_spots.append(sum / cells.size())
	var local: Vector3 = to_local(Vector3(x, 0.0, z))
	var best: float = 0.0
	for spot: Vector2 in _flower_spots:
		var d: float = spot.distance_to(Vector2(local.x, local.z))
		best = maxf(best, 1.0 - smoothstep(FLOWER_BOOST_NEAR, FLOWER_BOOST_FAR, d))
	return best


## Para `GrassField`: lo metido que está el punto en su explanada (0 a 1), para los claros de tierra.
func get_flat_at(x: float, z: float) -> float:
	return _grid_sample(_grid_flat, x, z)


## Para `GrassField`: lo que es pared en el punto (`IslandLayout.wall_amount`, lo mismo que lleva el terreno en UV.y).
func get_wall_at(x: float, z: float) -> float:
	return _grid_sample(_grid_wall, x, z)


## Para `GrassField`: lo llano que es el suelo (componente vertical de la normal, 1 = llano), para poner más matas en
## las cuestas.
func get_up_at(x: float, z: float) -> float:
	return _grid_sample(_grid_up, x, z) if _grid_count != Vector2i.ZERO else 1.0


func _grid_sample(values: PackedFloat32Array, x: float, z: float) -> float:
	if _grid_count == Vector2i.ZERO:
		return 0.0
	var local: Vector3 = to_local(Vector3(x, 0.0, z))
	var gx: float = clampf(local.x / _grid_step, 0.0, _grid_count.x - 1.001)
	var gz: float = clampf(local.z / _grid_step, 0.0, _grid_count.y - 1.001)
	var a: int = floori(gx)
	var b: int = floori(gz)
	var fx: float = gx - a
	var fz: float = gz - b
	var row: int = _grid_count.x
	var top: float = lerpf(values[b * row + a], values[b * row + a + 1], fx)
	var bottom: float = lerpf(values[(b + 1) * row + a], values[(b + 1) * row + a + 1], fx)
	return lerpf(top, bottom, fz)


## Rocas caídas al pie de las paredes (C5.4c): decorado con las rocas de `nature.glb`, del color de los estratos, en
## tres MultiMesh (una por variante) y con un choque de esfera cada una para no atravesarlas.
const DEBRIS_COLOR: Color = Color(0.6, 0.4, 0.3)
const DEBRIS_RADIUS: float = 0.18   # radio del choque por unidad de tamaño

func _build_debris(layout: IslandLayout) -> void:
	for child: Node in get_children():
		if child.name.begins_with("Debris"):
			child.queue_free()
	if layout.debris.is_empty():
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = DEBRIS_COLOR
	material.roughness = 1.0
	var body := StaticBody3D.new()
	body.name = "DebrisBody"
	add_child(body)
	for variant: int in 3:
		var mesh: Mesh = TreeView.named_mesh("rock_%d" % variant)
		if mesh == null:
			continue
		var items: Array[Dictionary] = []
		for item: Dictionary in layout.debris:
			if item["variant"] == variant:
				items.append(item)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = items.size()
		for k: int in items.size():
			var item: Dictionary = items[k]
			var turn := Basis(Vector3.UP, item["yaw"]) * Basis(Vector3.RIGHT, item["tilt"])
			multi.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * float(item["scale"])), item["position"]))
			var shape := CollisionShape3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = DEBRIS_RADIUS * float(item["scale"])
			shape.shape = sphere
			shape.position = item["position"] + Vector3.UP * sphere.radius * 0.6
			body.add_child(shape)
		var instance := MultiMeshInstance3D.new()
		instance.name = "Debris%d" % variant
		instance.multimesh = multi
		instance.material_override = material
		add_child(instance)


## Cascada (C5.4e): una cortina de agua pegada a la caída de las casillas `C` (sigue sus repisas), una franja de
## espuma sobre el río al pie y salpicaduras con algo de bruma. Va del agua más alta que toca a la más baja.
## Helechos, arbustos y juncos (C5.6, sesión 31): las piezas de `plants.glb` que dice `IslandLayout.plants`, en un
## MultiMesh por pieza, con el shader de las plantas (`plants.tres`: viento, empuje al pasar, distancia). Apoyados en la
## malla dibujada y algo hundidos. Decorativos: sin choque.
const PLANTS_MATERIAL: ShaderMaterial = preload("res://assets/materials/plants.tres")
## Lo que se hunde cada planta en el suelo (m, a tamaño 1).
const PLANT_SINK: float = 0.03
## Sesión 37 (César: un helecho flotaba en el hueco entre la aguja y el acantilado): el suelo se mira también alrededor
## de la planta, a PLANT_FOOT_RADIUS (× su escala). Si ahí cambia más de PLANT_MAX_STEP m (está en un borde), no se pone;
## si no, se apoya en lo más bajo.
const PLANT_FOOT_RADIUS: float = 0.3
const PLANT_MAX_STEP: float = 0.25


func _build_plants(layout: IslandLayout) -> void:
	for child: Node in get_children():
		if child.name.begins_with("Plants"):
			child.queue_free()
	if layout.plants.is_empty():
		return
	var meshes: Dictionary[String, Mesh] = {}
	var scene: Node = PLANTS_SCENE.instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name).trim_suffix("_mesh")] = (node as MeshInstance3D).mesh
	scene.free()
	var by_piece: Dictionary[String, Array] = {}
	for plant: Dictionary in layout.plants:
		if not by_piece.has(plant["mesh"]):
			by_piece[plant["mesh"]] = []
		by_piece[plant["mesh"]].append(plant)
	for piece: String in by_piece:
		if not meshes.has(piece):
			push_warning("TerrainView: falta la planta %s en plants.glb" % piece)
			continue
		var list: Array = by_piece[piece]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = meshes[piece]
		var placed: Array[Dictionary] = []
		var heights: Array[float] = []
		for plant: Dictionary in list:
			var foot: Vector2 = _plant_foot(plant["position"], float(plant["scale"]))
			if foot.y - foot.x <= PLANT_MAX_STEP:
				placed.append(plant)
				heights.append(foot.x)
		multi.instance_count = placed.size()
		for k: int in placed.size():
			var plant: Dictionary = placed[k]
			var spot: Vector2 = plant["position"]
			var factor: float = float(plant["scale"])
			var at := Vector3(spot.x, heights[k] - PLANT_SINK * factor, spot.y)
			var turn := Basis(Vector3.UP, float(plant["yaw"])).scaled(Vector3.ONE * factor)
			multi.set_instance_transform(k, Transform3D(turn, at))
			# r = tono y fase, g = rigidez, b = alcance (lo que espera `plants.gdshader` sin máscaras del suelo).
			multi.set_instance_custom_data(k, Color(fposmod(spot.x * 0.37 + spot.y * 0.61, 1.0),
					float(plant["stiffness"]), float(plant["reach"]), 0.0))
		var instance := MultiMeshInstance3D.new()
		instance.name = "Plants_" + piece
		instance.multimesh = multi
		instance.material_override = PLANTS_MATERIAL
		# Solo los arbustos dan sombra: los helechos y juncos son finos y muchos.
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if piece.begins_with("bush") \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.extra_cull_margin = 1.0
		add_child(instance)


## Suelo bajo una planta en `spot` con escala `factor`: (lo más bajo, lo más alto) entre el centro y cinco puntos
## alrededor.
func _plant_foot(spot: Vector2, factor: float) -> Vector2:
	var radius: float = PLANT_FOOT_RADIUS * factor
	var lowest: float = _drawn_height_local(spot.x, spot.y)
	var highest: float = lowest
	for k: int in 5:
		var angle: float = TAU * float(k) / 5.0
		var y: float = _drawn_height_local(spot.x + cos(angle) * radius, spot.y + sin(angle) * radius)
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
	return Vector2(lowest, highest)


## Rocas modeladas (C5.6, sesión 30): las piezas de `rocks.glb` que dice `IslandLayout.rocks`, en un MultiMesh por pieza.
## La roca lleva el shader del terreno (`terrain_rock.tres`, desde el `.import`): mismos estratos y hierba arriba que los
## acantilados. Las sólidas chocan con su forma (casco convexo de la pieza, a su tamaño); los guijarros, no.
const ROCKS_SCENE: String = "res://assets/models/props/rocks.glb"
static var _rock_meshes: Dictionary[String, Mesh] = {}
static var _rock_hulls: Dictionary[String, PackedVector3Array] = {}


static func rock_mesh(piece: String) -> Mesh:
	if _rock_meshes.is_empty():
		var scene: Node = (load(ROCKS_SCENE) as PackedScene).instantiate()
		for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
			_rock_meshes[String(node.name).trim_suffix("_mesh")] = (node as MeshInstance3D).mesh
		scene.free()
	return _rock_meshes.get(piece, null)


func _build_rocks(layout: IslandLayout) -> void:
	for child: Node in get_children():
		if child.name.begins_with("Rocks"):
			child.queue_free()
	if layout.rocks.is_empty():
		return
	# Por pieza y, aparte, las que van sin el reborde de guijarros del pie (clave «pieza|bare», sesión 45).
	var by_piece: Dictionary[String, Array] = {}
	for rock: Dictionary in layout.rocks:
		var key: String = rock["mesh"] if rock.get("skirt", true) else String(rock["mesh"]) + BARE_SUFFIX
		if not by_piece.has(key):
			by_piece[key] = []
		by_piece[key].append(rock)
	var body := StaticBody3D.new()
	body.name = "RocksBody"
	add_child(body)
	for piece: String in by_piece:
		var mesh: Mesh = _bare_rock_mesh(piece.trim_suffix(BARE_SUFFIX)) if piece.ends_with(BARE_SUFFIX) else rock_mesh(piece)
		if mesh == null:
			push_warning("TerrainView: falta la pieza %s en rocks.glb" % piece)
			continue
		var list: Array = by_piece[piece]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = list.size()
		for k: int in list.size():
			var rock: Dictionary = list[k]
			var factor: float = float(rock["scale"])
			var turn := Basis(Vector3.UP, float(rock["yaw"]))
			if not rock["solid"]:
				# Guijarros (sesión 31, César: en las cuestas flotaban): apoyados en la malla dibujada (un punto cada
				# medio metro, no el relieve exacto) e inclinados con la cuesta.
				var at: Vector3 = rock["position"]
				# Lo más bajo de la malla bajo el grupo de piedras: en una cuesta ninguna queda en el aire (las de
				# arriba se hunden un poco).
				var low: float = _drawn_height_local(at.x, at.z)
				for angle: float in [0.0, TAU * 0.25, TAU * 0.5, TAU * 0.75]:
					low = minf(low, _drawn_height_local(at.x + cos(angle) * PEBBLE_REACH * factor,
							at.z + sin(angle) * PEBBLE_REACH * factor))
				at.y = lerpf(_drawn_height_local(at.x, at.z), low, 0.6) - PEBBLE_SINK * factor
				multi.set_instance_transform(k, Transform3D((_slope_basis(at.x, at.z) * turn).scaled(Vector3.ONE * factor), at))
				continue
			multi.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * factor), rock["position"]))
			if rock["solid"]:
				body.add_child(_rock_collision(piece, mesh, turn, factor, rock["position"]))
		var instance := MultiMeshInstance3D.new()
		instance.name = "Rocks_" + piece.replace("|", "_")
		instance.multimesh = multi
		add_child(instance)


## Rocas sin reborde (sesión 45, César: en las hileras de las rampas, la roca crece hasta ×1,7 y se asienta en lo más bajo
## del talud, y los guijarros que el modelo lleva al pie, `add_skirt()` de `rocks_blockout.py`, quedaban flotando junto a
## la rampa). La copia sin reborde se queda solo con la superficie del material de la roca (`terrain_rock`).
const BARE_SUFFIX: String = "|bare"
static var _bare_rock_meshes: Dictionary[String, Mesh] = {}


static func _bare_rock_mesh(piece: String) -> Mesh:
	if _bare_rock_meshes.has(piece):
		return _bare_rock_meshes[piece]
	var source := rock_mesh(piece) as ArrayMesh
	if source == null:
		return rock_mesh(piece)
	var bare := ArrayMesh.new()
	for i: int in source.get_surface_count():
		var material: Material = source.surface_get_material(i)
		if material == null or not (material.resource_path.contains("terrain_rock") or material.resource_name == "terrain_rock"):
			continue   # el reborde de guijarros (material de la paleta)
		bare.add_surface_from_arrays(source.surface_get_primitive_type(i), source.surface_get_arrays(i))
		bare.surface_set_material(bare.get_surface_count() - 1, material)
	if bare.get_surface_count() == 0:
		push_warning("TerrainView: %s no tiene superficie terrain_rock; se usa entera" % piece)
		_bare_rock_meshes[piece] = source
		return source
	_bare_rock_meshes[piece] = bare
	return bare


## Árbol singular (sesión 35, `Arbol-singular.md`): en el centro de las casillas `G` del plano. El montículo de
## `IslandLayout` baja hacia los lados: el árbol se hunde lo justo para que las puntas de todas las raíces se claven.
const SINGULAR_TREE_CHAR: String = "G"
## Giro del árbol (César): en Blender la boca mira al oeste y la inclinación va al sur; girado 70° la boca mira al
## sur-suroeste, a la explanada de la cumbre, y la inclinación y la rama larga quedan al este-sureste (de perfil para quien
## llega por la explanada). 90° = boca al sur; 45° = al suroeste.
const SINGULAR_TREE_YAW_DEGREES: float = 70.0
const SINGULAR_ROOT_REACH: float = 3.6    # distancia de las puntas de las raíces al centro (m)
const SINGULAR_ROOT_TIP: float = -0.4     # altura de esas puntas bajo el origen del modelo (m)
const SINGULAR_ROOT_SINK: float = 0.05    # cuánto se clavan, como poco (m)


func _build_singular_tree(layout: IslandLayout) -> void:
	for child: Node in get_children():
		if child is SingularTreeView:
			child.queue_free()
	var cells: Array[Vector2i] = layout.cells_of(SINGULAR_TREE_CHAR)
	if cells.is_empty():
		return
	var center := Vector2.ZERO
	for cell: Vector2i in cells:
		center += Vector2(cell.x + 0.5, cell.y + 0.5)
	center /= cells.size()
	var y: float = _drawn_height_local(center.x, center.y)
	for k: int in 12:
		var angle: float = TAU * k / 12.0
		var ground: float = _drawn_height_local(center.x + cos(angle) * SINGULAR_ROOT_REACH,
				center.y + sin(angle) * SINGULAR_ROOT_REACH)
		y = minf(y, ground - SINGULAR_ROOT_TIP - SINGULAR_ROOT_SINK)
	var tree := SingularTreeView.new()
	tree.name = "SingularTree"
	tree.position = Vector3(center.x, y, center.y)
	tree.rotation.y = deg_to_rad(SINGULAR_TREE_YAW_DEGREES)
	add_child(tree)


## Lo que se hunden los guijarros en el suelo (m, a tamaño 1), para que no se vea luz por debajo.
const PEBBLE_SINK: float = 0.02
## Distancia (m) a la que se mide la cuesta bajo un guijarro.
const PEBBLE_SLOPE_PROBE: float = 0.25
## Hasta dónde (m, a tamaño 1) se mira lo más bajo bajo un grupo de guijarros.
const PEBBLE_REACH: float = 0.25


## Altura de la malla del suelo en un punto (coordenadas de este nodo): la misma cuenta que `get_height_at()`.
func _drawn_height_local(x: float, z: float) -> float:
	var gx: float = clampf(x / _grid_step, 0.0, _grid_count.x - 1.001)
	var gz: float = clampf(z / _grid_step, 0.0, _grid_count.y - 1.001)
	var a: int = floori(gx)
	var b: int = floori(gz)
	var fx: float = gx - a
	var fz: float = gz - b
	var h0: float = _grid_height(a, b)
	var h1: float = _grid_height(a + 1, b)
	var h2: float = _grid_height(a, b + 1)
	var h3: float = _grid_height(a + 1, b + 1)
	return h0 + fx * (h1 - h0) + fz * (h3 - h1) if fx >= fz else h0 + fz * (h2 - h0) + fx * (h3 - h2)


## Giro que pone el «arriba» de una pieza perpendicular a la malla del suelo en ese punto.
func _slope_basis(x: float, z: float) -> Basis:
	var d: float = PEBBLE_SLOPE_PROBE
	var dx: float = _drawn_height_local(x + d, z) - _drawn_height_local(x - d, z)
	var dz: float = _drawn_height_local(x, z + d) - _drawn_height_local(x, z - d)
	var normal := Vector3(-dx, 2.0 * d, -dz).normalized()
	var axis: Vector3 = Vector3.UP.cross(normal)
	if axis.length() < 0.0001:
		return Basis.IDENTITY
	return Basis(axis.normalized(), Vector3.UP.angle_to(normal))


## Choque de una roca: el casco convexo de su pieza (calculado una vez), a su tamaño, girado y en su sitio.
func _rock_collision(piece: String, mesh: Mesh, turn: Basis, factor: float, at: Vector3) -> CollisionShape3D:
	if not _rock_hulls.has(piece):
		var hull: ConvexPolygonShape3D = mesh.create_convex_shape(true, true)
		_rock_hulls[piece] = hull.points
	var points := PackedVector3Array()
	for point: Vector3 in _rock_hulls[piece]:
		points.append(point * factor)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(turn, at)
	return collision


const WATERFALL_SHADER: Shader = preload("res://entities/nature/waterfall.gdshader")
## Cascada de una sola malla (sesión 40, rehecha con César según cómo se hacen las cascadas estilizadas): labio sobre los
## rápidos del cauce, cresta y caída en arco, con `cascade.gdshader`; la espuma del pie la dibuja el agua del río
## (`impact_zone` de `water.gdshader`). Con false, vuelven las cortinas dibujadas de antes (`waterfall.gdshader`).
const CASCADE_SHEET: bool = true
const CASCADE_SHADER: Shader = preload("res://entities/nature/cascade.gdshader")
## Labio: lo que se monta sobre el agua del cauce antes del filo (m) y sus filas.
const CASCADE_SHEET_LIP: float = 1.2
const CASCADE_SHEET_LIP_ROWS: int = 4
## Filas de la caída, lo que la lámina se mete en la roca de cada lado (m) y anchura de la columna (m).
const CASCADE_SHEET_ARC_ROWS: int = 22
const CASCADE_SHEET_SIDE_OVERLAP: float = 0.6   # hasta la roca de los lados, que en lo alto queda más afuera (César)
const CASCADE_SHEET_COLUMN: float = 0.25
## Lo que se funden el comienzo del labio y los lados (m) y la anchura de la cresta abombada (m a cada lado del filo).
const CASCADE_SHEET_FADE: float = 0.6
const CASCADE_SHEET_CREST: float = 0.35
## Jambas de roca a cada lado de la caída (sesión 41, César: las paredes de la garganta salían lisas y rectas porque el
## terreno no deforma lo que toca el cauce y el agua, y las rocas de arriba no encajaban). Modelo de
## `art/tools/cascade_rocks_blockout.py`. Con false, no se ponen (y conviene volver a encender las rocas de
## `IslandLayout.CASCADE_SIDE_ROCKS`).
const CASCADE_JAMBS: bool = true
const CASCADE_JAMBS_SCENE: String = "res://assets/models/props/cascade_rocks.glb"
const CASCADE_JAMBS_MATERIAL: ShaderMaterial = preload("res://assets/materials/terrain_rock.tres")
## Fondo de la cortina (sesión 41): una lámina opaca de agua revuelta por debajo de la cortina, que solo se ve desde el
## lago (su cara mira hacia atrás). Desde que la cortina dibuja solo su cara de delante, por el agua transparente del
## cauce se veía el hueco de la caída (César). Al ser opaca, el agua del lago la «ve» en su refracción, cosa que la
## bruma (partículas transparentes) no hace. Con false, se quita.
const CASCADE_BACK: bool = true
const CASCADE_BACK_SHADER: Shader = preload("res://entities/nature/cascade_back.gdshader")
## Lo que empieza antes del filo (m), lo que va por debajo del agua del cauce (m), su velocidad de salida (m/s, menos
## que la cortina para quedar detrás de ella) y sus filas.
const CASCADE_BACK_LEAD: float = 0.5
const CASCADE_BACK_DEPTH: float = 0.1
const CASCADE_BACK_LAUNCH: float = 0.5
const CASCADE_BACK_ROWS: int = 16
## Espuma del pie en el agua del río: hasta dónde llega desde la línea de caída (m).
const CASCADE_IMPACT_REACH: float = 3.2
## Cada cuánto lleva un punto la cortina (m) y largo de la espuma del pie (m).
## Cada medio metro, como el terreno: así la cortina va a la misma distancia de la roca en todo y no la atraviesa.
const CASCADE_STEP: float = 0.5
## Lo que la cortina entra en el agua de arriba (m), a ras de ella: sin escalón donde empieza a caer.
const CASCADE_INTAKE: float = 1.0
## Desde la sesión 40 (César: la «lengua» de la cortina tumbada sobre el agua tenía otro color y dejaba ver la orilla y la
## cortina por debajo), la cortina ya no se tumba sobre el cauce, que es agua del lago con rápidos: empieza solo este
## trecho antes del filo (m), para fundirse con los rápidos, y cae.
const CASCADE_LIP_LEAD: float = 0.3
## Lo que baja el agua del cauce en el borde del cauce (m): plana hasta el filo y, de ahí al borde, se dobla hacia abajo
## por debajo de la cortina (que cae 1,2 m en ese medio metro), para que no asome ni deje escalón (sesión 40, César: se
## veía una franja azul cortada y, después, un escalón entre el agua y el principio de la cortina).
const FALL_EDGE_DROOP: float = 1.5
## Casillas del lago que ya corren hacia el cauce antes de entrar en él (sesión 41, César: quedaba un corte recto donde
## empezaba la corriente). Con 0, el lago queda quieto hasta el cauce, como antes.
const FALL_APPROACH_CELLS: int = 3
## Agua alargada sobre la orilla (sesión 41, ver `_shore_sheet_drop`): hasta dónde va a ras del agua (m) y cuánto baja
## después (m por m).
const SHORE_SHEET_FLAT: float = 0.5
const SHORE_SHEET_DROP: float = 0.8
## El salto: velocidad con la que el agua sale del borde (m/s), gravedad y filas del arco.
const CASCADE_LAUNCH: float = 1.0
## La de dentro, algo menos, pero sin meterse en la roca del filo.
const CASCADE_LAUNCH_INNER: float = 0.5
## Dónde empieza el salto, antes del final del cauce (m): ahí la roca ya baja.
const CASCADE_BRINK: float = 0.5
## Cortinas dibujadas del salto: la de fuera y la de dentro (más pegada a la roca). Con 1, solo la de fuera; con 0, ninguna.
const CASCADE_LAYERS: int = 2
## La caída como lámina del agua (`_add_fall_sheet`, sesión 40): probada y apagada (César: el corte con el lago seguía;
## se volvió a las cortinas dibujadas con las orillas nuevas). Se deja el código por si se retoma.
const FALL_SHEET_ENABLED: bool = false
## Lo que la lámina de `_add_fall_sheet` sigue por debajo del agua del río (m), para que no se vea su borde.
const FALL_SHEET_BELOW: float = 0.3
## Lo que se estrecha la lámina al caer (fracción de su anchura al llegar abajo): el agua se recoge y no queda un
## rectángulo de lados rectos (César: «cortada y recta en lugar de adaptarse a la esquina»).
const FALL_SHEET_TAPER: float = 0.18
const CASCADE_GRAVITY: float = 9.8
const CASCADE_ARC_ROWS: int = 16
## Lo que la cortina se separa de cada lado del cauce (m), para no meterse en la roca de al lado. Cada lado tiene el
## suyo: «MIN» es el lado de menor coordenada (en Isla Alba, el oeste) y «MAX» el de mayor (el este, donde la esquina
## de la roca aún rozaba con 0,25 y con 0,4: César).
const CASCADE_SIDE_INSET_MIN: float = 0.25
const CASCADE_SIDE_INSET_MAX: float = 0.55
## Filas del salto en las que los lados pasan de deshilachados (cauce) a cerrados por las paredes: así no hay corte
## en la esquina del filo (César).
const CASCADE_SIDE_BLEND_ROWS: int = 4
const CASCADE_POOL: float = 3.5

func _build_cascade(island: IslandState) -> void:
	for child: Node in get_children():
		if child.name.begins_with("Cascade"):
			child.queue_free()
	var layout: IslandLayout = island.layout
	var cells: Array[Vector2i] = []
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			if layout.char_at(Vector2i(x, y)) == "C":
				cells.append(Vector2i(x, y))
	if cells.is_empty():
		return
	# Hacia dónde cae: del agua más alta que toca a la más baja.
	var high := Vector2.ZERO
	var low := Vector2.ZERO
	var high_level: float = -INF
	var low_level: float = INF
	for cell: Vector2i in cells:
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Vector2i = cell + offset
			if not island.water.has(other):
				continue
			var level: float = island.ground_height(other)
			if level > high_level:
				high_level = level
				high = Vector2(other)
			if level < low_level:
				low_level = level
				low = Vector2(other)
	if high_level <= low_level:
		return
	var along_z: bool = absf(low.y - high.y) >= absf(low.x - high.x)
	var forward: float = signf(low.y - high.y) if along_z else signf(low.x - high.x)
	var min_cell := cells[0]
	var max_cell := cells[0]
	for cell: Vector2i in cells:
		min_cell = Vector2i(mini(min_cell.x, cell.x), mini(min_cell.y, cell.y))
		max_cell = Vector2i(maxi(max_cell.x, cell.x), maxi(max_cell.y, cell.y))
	# Ancho (de lado a lado) y largo (de arriba abajo) en metros del mundo.
	var across0: float = float(min_cell.x if along_z else min_cell.y)
	var across1: float = float((max_cell.x if along_z else max_cell.y) + 1)
	var top: float = float(min_cell.y if along_z else min_cell.x) if forward > 0.0 else float((max_cell.y if along_z else max_cell.x) + 1)
	var length: float = float((max_cell.y - min_cell.y if along_z else max_cell.x - min_cell.x) + 1)
	var pool_y: float = low_level + LAYOUT_WATER_Y + 0.02
	var top_y: float = high_level + LAYOUT_WATER_Y + 0.01
	var to_world := func(across: float, along: float) -> Vector2:
		var a: float = top + along * forward
		return Vector2(across, a) if along_z else Vector2(a, across)
	# Perfil de la cortina (a lo largo): el cauce pegado al terreno hasta el borde y, desde ahí, el salto en arco hasta
	# el río (el agua sale despedida: César, caía en tierra y se metía en la roca). Después, la espuma del pie.
	# El cauce va recto, a ras del lago, hasta el filo (César: bajaba una casilla y volvía a subir).
	var brink: float = length - CASCADE_BRINK
	# La cortina, un poco más estrecha que el cauce: si no, su borde rozaba la roca de los lados al caer (César).
	var curtain0: float = across0 + CASCADE_SIDE_INSET_MIN
	var curtain1: float = across1 - CASCADE_SIDE_INSET_MAX
	var lip_y: float = top_y
	var fall_time: float = sqrt(2.0 * maxf(lip_y - pool_y, 0.1) / CASCADE_GRAVITY)
	if CASCADE_SHEET:
		_build_cascade_sheet(to_world, across0, across1, brink, lip_y, pool_y)
		if CASCADE_JAMBS:
			_build_cascade_jambs(to_world, across0, length, low_level, along_z, forward)
		return
	var columns: int = int(roundf((across1 - across0) / CASCADE_STEP)) * 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var uv2s: Array[Vector2] = []
	var colors: Array[Color] = []
	var parts: Array[Vector2i] = []   # (primer punto, filas) de cada trozo
	var arc_first: Array[int] = []    # primer punto del salto de cada cortina
	# Dos cortinas (César: de lado se veía la lámina y el hueco de debajo): la de fuera, con el cauce y el salto más
	# largo, y la de dentro, solo el salto, más pegada a la roca. Las dos caen en el río.
	var landing: float = brink + (CASCADE_LAUNCH_INNER if CASCADE_LAYERS > 1 else CASCADE_LAUNCH) * fall_time
	for layer: int in CASCADE_LAYERS:
		var launch: float = CASCADE_LAUNCH if layer == 0 else CASCADE_LAUNCH_INNER
		var layer_landing: float = brink + launch * fall_time
		var profile: Array[Vector2] = []   # (a lo largo, altura o NAN si sigue al terreno)
		if layer == 0:
			var step_along: float = brink - CASCADE_LIP_LEAD
			while step_along < brink - 0.01:
				profile.append(Vector2(step_along, NAN))
				step_along += CASCADE_STEP
		for k: int in CASCADE_ARC_ROWS + 1:
			var t: float = fall_time * float(k) / float(CASCADE_ARC_ROWS)
			profile.append(Vector2(brink + launch * t, lip_y - 0.5 * CASCADE_GRAVITY * t * t))
		var first: int = points.size()
		var travelled := PackedFloat32Array()   # largo recorrido por la cortina en cada columna (para las franjas)
		travelled.resize(columns + 1)
		# UV.y = lo que se ha recorrido desde la orilla del lago (así `brink_travel` sigue siendo el filo).
		travelled.fill(brink - CASCADE_LIP_LEAD + CASCADE_INTAKE if layer == 0 else CASCADE_INTAKE + length)
		for r: int in profile.size():
			for c: int in columns + 1:
				var across: float = curtain0 + (curtain1 - curtain0) * float(c) / float(columns)
				var w: Vector2 = to_world.call(across, profile[r].x)
				var y: float = profile[r].y
				if is_nan(y):
					y = top_y
				var point := Vector3(w.x, y, w.y)
				if r > 0:
					travelled[c] += point.distance_to(points[first + (r - 1) * (columns + 1) + c])
				points.append(point)
				uvs.append(Vector2(across - across0 + float(layer) * 3.7, travelled[c] - CASCADE_INTAKE))
				uv2s.append(Vector2(0.0, clampf(profile[r].x / layer_landing, 0.0, 1.0)))
				# a: 1 donde los lados se deshilachan (el cauce, sobre la roca); en el salto no, porque ahí los cierran las
				# paredes de los lados y, deshilachados, dejaban una raja entre el frente y el lado (César).
				var arc_row: int = r - (profile.size() - CASCADE_ARC_ROWS - 1)   # negativa en el cauce
				var frays: float = 0.0 if layer == 1 else \
						clampf(1.0 - float(arc_row) / float(CASCADE_SIDE_BLEND_ROWS), 0.0, 1.0)
				# g: la de dentro aparece poco a poco al empezar el salto; si no, se sumaba entera a la de fuera justo en el
				# filo y su borde de arriba se veía como un escalón que sobresalía (César).
				var shows: float = 1.0 if layer == 0 else clampf(float(arc_row) / float(CASCADE_SIDE_BLEND_ROWS), 0.0, 1.0)
				colors.append(Color(float(c) / float(columns), shows, float(layer), frays))
		parts.append(Vector2i(first, profile.size()))
		arc_first.append(first + (profile.size() - CASCADE_ARC_ROWS - 1) * (columns + 1))
	var pool_rows: int = int(roundf(CASCADE_POOL / CASCADE_STEP))
	var pool_first: int = points.size()
	parts.append(Vector2i(pool_first, pool_rows + 1))
	for r: int in pool_rows + 1:
		var along: float = landing + CASCADE_POOL * float(r) / float(pool_rows)
		for c: int in columns + 1:
			var across: float = across0 + (across1 - across0) * float(c) / float(columns)
			var w: Vector2 = to_world.call(across, along)
			var y: float = pool_y if island.water.has(Vector2i(floori(w.x), floori(w.y))) else pool_y - 0.4
			points.append(Vector3(w.x, y, w.y))
			uvs.append(Vector2(across - across0, along))
			uv2s.append(Vector2(1.0, float(r) / float(pool_rows)))
			colors.append(Color(float(c) / float(columns), 0.0, 0.0))
	# Los lados del salto (César: de lado se veían huecos y el pliegue): una pared de agua desde la cortina de fuera hasta
	# dentro de la roca. En el cauce no hace falta: va pegado a la roca y se deshilacha por los lados (con pared, se veía
	# un escalón de cristal, César). Igual de opacas que la de fuera y con sus franjas siguiendo la esquina.
	for c: int in ([0, columns] if not arc_first.is_empty() else []):
		var outward: float = -1.0 if c == 0 else 1.0
		var across: float = curtain0 if c == 0 else curtain1
		# Hasta dentro de la roca, bajo el cauce; pero en lo alto del filo, nada hacia atrás: ahí la pared quedaba por
		# encima del terreno de al lado y se veía como una lámina suelta en la esquina (César).
		var back_at := func(y: float) -> Vector2:
			return to_world.call(across, brink - CASCADE_BRINK * smoothstep(0.0, 0.8, lip_y - y))
		for k: int in CASCADE_ARC_ROWS:
			var o0: int = arc_first[0] + k * (columns + 1) + c
			var o1: int = o0 + columns + 1
			var back0: Vector2 = back_at.call(points[o0].y)
			var back1: Vector2 = back_at.call(points[o1].y)
			var quad: Array[Vector3] = [points[o0], points[o1], Vector3(back1.x, points[o1].y, back1.y),
					Vector3(back0.x, points[o0].y, back0.y)]
			for q: int in [0, 1, 2, 0, 2, 3]:
				var outer: int = o0 if q == 0 or q == 3 else o1
				var gap: float = Vector2(quad[q].x - points[outer].x, quad[q].z - points[outer].z).length()
				# g: la pared aparece poco a poco mientras el lado de la cortina deja de deshilacharse.
				var row_k: int = k if q == 0 or q == 3 else k + 1
				tool.set_color(Color(0.5, clampf(float(row_k) / float(CASCADE_SIDE_BLEND_ROWS), 0.0, 1.0), 0.0, 0.0))
				tool.set_uv(Vector2(uvs[outer].x + outward * gap, uvs[outer].y))
				tool.set_uv2(uv2s[outer])
				tool.add_vertex(quad[q])
	for part: Vector2i in parts:
		for r: int in part.y - 1:
			for c: int in columns:
				var i0: int = part.x + r * (columns + 1) + c
				for index: int in [i0, i0 + 1, i0 + columns + 2, i0, i0 + columns + 2, i0 + columns + 1]:
					tool.set_color(colors[index])
					tool.set_uv(uvs[index])
					tool.set_uv2(uv2s[index])
					tool.add_vertex(points[index])
	tool.generate_normals()
	var mesh: ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = WATERFALL_SHADER
	material.set_shader_parameter(&"brink_travel", brink)   # dónde empieza a caer: hasta ahí, el agua se acelera (sesión 40)
	material.render_priority = 1   # siempre después del agua (si no, parpadeaba al moverse: César)
	mesh.surface_set_material(0, material)
	var curtain := MeshInstance3D.new()
	curtain.name = "CascadeCurtain"
	curtain.mesh = mesh
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curtain)
	# Salpicaduras y bruma al pie.
	var foot: Vector2 = to_world.call((across0 + across1) * 0.5, landing)
	var foot_position := Vector3(foot.x, pool_y, foot.y)
	var width: float = across1 - across0
	# Sesión 37 (César: más densa): más salpicaduras, bruma más espesa y una segunda bruma que sube pegada a la caída.
	add_child(_make_spray("CascadeSpray", foot_position, width, 110, 1.1, Vector2(0.12, 0.32), 0.9, 3.4))
	add_child(_make_spray("CascadeMist", foot_position + Vector3.UP * 0.3, width * 1.4, 40, 3.5, Vector2(1.5, 3.2), 0.32, 0.8))
	add_child(_make_spray("CascadeVeil", foot_position + Vector3.UP * 1.2, width * 1.1, 18, 4.0, Vector2(1.8, 3.0), 0.16, 0.5))
	# Bruma en el filo (sesión 40): suave y baja, difumina la unión del cauce con la cortina.
	var lip: Vector2 = to_world.call((across0 + across1) * 0.5, brink - 0.2)
	add_child(_make_spray("CascadeBrinkMist", Vector3(lip.x, top_y + 0.1, lip.y), width * 0.9, 24, 3.0, Vector2(0.9, 1.6), 0.2, 0.35))


## Jambas de roca a los lados de la caída (sesión 41, ver `CASCADE_JAMBS`). El modelo tiene su origen en el lado de
## menor coordenada de la garganta, en la línea del filo y a la altura del río; en Blender, -Y es río abajo. Se coloca tal
## cual si la cascada cae hacia +Z (Isla Alba); en otro sentido habría que girarlo y reflejarlo, y por ahora solo avisa.
## Lleva el material de los acantilados (`terrain_rock.tres`, el shader del terreno en `object_mode`) y choca con su malla.
func _build_cascade_jambs(to_world: Callable, across0: float, length: float, river_level: float, along_z: bool,
		forward: float) -> void:
	if not along_z or forward < 0.0:
		push_warning("Jambas de la cascada: solo están hechas para una cascada que cae hacia +Z")
		return
	var scene: PackedScene = load(CASCADE_JAMBS_SCENE) as PackedScene
	if scene == null:
		return
	var jambs: Node3D = scene.instantiate() as Node3D
	jambs.name = "CascadeJambs"
	var corner: Vector2 = to_world.call(across0, length)
	jambs.position = Vector3(corner.x, river_level, corner.y)
	add_child(jambs)
	for node: Node in jambs.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = node as MeshInstance3D
		piece.material_override = CASCADE_JAMBS_MATERIAL
		piece.create_trimesh_collision()


## La cascada de una sola malla (ver `CASCADE_SHEET`). `to_world(across, along)` da (x, z) de la isla; `brink`, el filo
## (a lo largo); `lip_y`, el agua del cauce; `pool_y`, el agua del río.
func _build_cascade_sheet(to_world: Callable, across0: float, across1: float, brink: float, lip_y: float, pool_y: float) -> void:
	var a0: float = across0 - CASCADE_SHEET_SIDE_OVERLAP
	var a1: float = across1 + CASCADE_SHEET_SIDE_OVERLAP
	var columns: int = maxi(int(roundf((a1 - a0) / CASCADE_SHEET_COLUMN)), 1)
	var start: float = brink - CASCADE_SHEET_LIP
	var fwd2: Vector2 = to_world.call(a0, 1.0) - to_world.call(a0, 0.0)
	var forward3 := Vector3(fwd2.x, 0.0, fwd2.y).normalized()
	# Hasta un poco por debajo del agua del río: ahí el shader la hunde en la espuma.
	var end_y: float = pool_y - 0.5
	var fall_time: float = sqrt(2.0 * maxf(lip_y - end_y, 0.1) / CASCADE_GRAVITY)
	# Perfil: (a lo largo, altura, normal).
	var along_list: Array[float] = []
	var height_list: Array[float] = []
	var normal_list: Array[Vector3] = []
	for k: int in CASCADE_SHEET_LIP_ROWS:
		along_list.append(start + CASCADE_SHEET_LIP * float(k) / float(CASCADE_SHEET_LIP_ROWS))
		height_list.append(lip_y)
		normal_list.append(Vector3.UP)
	for k: int in CASCADE_SHEET_ARC_ROWS + 1:
		# Más filas al principio del arco, donde se curva más.
		var f: float = float(k) / float(CASCADE_SHEET_ARC_ROWS)
		var t: float = fall_time * f * f * 0.5 + fall_time * f * 0.5
		along_list.append(brink + CASCADE_LAUNCH * t)
		height_list.append(lip_y - 0.5 * CASCADE_GRAVITY * t * t)
		normal_list.append((forward3 * CASCADE_GRAVITY * t + Vector3.UP * CASCADE_LAUNCH).normalized())
	var rows: int = along_list.size()
	var points: Array[Vector3] = []
	var colors: Array[Color] = []
	var uvs: Array[Vector2] = []
	var travelled: float = 0.0
	for r: int in rows:
		var along: float = along_list[r]
		if r > 0:
			travelled += Vector2(along - along_list[r - 1], height_list[r] - height_list[r - 1]).length()
		var progress: float = clampf((along - start) / CASCADE_SHEET_LIP, 0.0, 1.0)
		var crest: float = exp(-pow((along - brink) / CASCADE_SHEET_CREST, 2.0))
		var head: float = smoothstep(0.0, CASCADE_SHEET_FADE, along - start)
		for c: int in columns + 1:
			var across: float = a0 + (a1 - a0) * float(c) / float(columns)
			var w: Vector2 = to_world.call(across, along)
			points.append(Vector3(w.x, height_list[r], w.y))
			var side: float = smoothstep(0.0, CASCADE_SHEET_FADE, minf(across - a0, a1 - across))
			colors.append(Color(progress, crest, head * side, 1.0))
			uvs.append(Vector2(across - a0, travelled))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rows - 1:
		for c: int in columns:
			var i0: int = r * (columns + 1) + c
			var quad: Array[int] = [i0, i0 + 1, i0 + columns + 2, i0 + columns + 1]
			var order: Array[int] = [0, 1, 2, 0, 2, 3]
			var face: Vector3 = (points[quad[1]] - points[quad[0]]).cross(points[quad[2]] - points[quad[0]])
			if face.dot(normal_list[r] + normal_list[r + 1]) > 0.0:
				order = [0, 2, 1, 0, 3, 2]   # la cara de delante, hacia arriba y hacia fuera (como el agua)
			for k: int in order:
				var index: int = quad[k]
				@warning_ignore("integer_division")
				tool.set_normal(normal_list[index / (columns + 1)])
				tool.set_color(colors[index])
				tool.set_uv(uvs[index])
				tool.add_vertex(points[index])
	var mesh: ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = CASCADE_SHADER
	material.render_priority = 1   # después del agua
	material.set_shader_parameter(&"brink_uv", CASCADE_SHEET_LIP)
	material.set_shader_parameter(&"pool_y", to_global(Vector3(0.0, pool_y, 0.0)).y)
	mesh.surface_set_material(0, material)
	var sheet := MeshInstance3D.new()
	sheet.name = "CascadeSheet"
	sheet.mesh = mesh
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	if CASCADE_BACK:
		_build_cascade_back(to_world, a0, a1, brink, lip_y, end_y, forward3)
	# Espuma del pie en el agua del río: dónde cae (centro de la línea de caída), su media anchura y su alcance.
	var landing: float = brink + CASCADE_LAUNCH * sqrt(2.0 * maxf(lip_y - pool_y, 0.1) / CASCADE_GRAVITY)
	var foot: Vector2 = to_world.call((across0 + across1) * 0.5, landing)
	var foot_world: Vector3 = to_global(Vector3(foot.x, pool_y, foot.y))
	var ahead: Vector3 = to_global(Vector3(foot.x, pool_y, foot.y) + forward3) - foot_world
	if _water_material != null:
		_water_material.set_shader_parameter(&"impact_zone", Vector4(foot_world.x, foot_world.z, (across1 - across0) * 0.5,
				CASCADE_IMPACT_REACH))
		_water_material.set_shader_parameter(&"impact_dir", Vector2(ahead.x, ahead.z).normalized())
	# Salpicaduras y bruma al pie, y espuma que rompe en la cresta.
	var width: float = across1 - across0
	var foot_position := Vector3(foot.x, pool_y, foot.y)
	add_child(_make_spray("CascadeSpray", foot_position, width, 110, 1.1, Vector2(0.12, 0.32), 0.9, 3.4))
	add_child(_make_spray("CascadeMist", foot_position + Vector3.UP * 0.3, width * 1.4, 40, 3.5, Vector2(1.5, 3.2), 0.32, 0.8))
	add_child(_make_spray("CascadeVeil", foot_position + Vector3.UP * 1.2, width * 1.1, 18, 4.0, Vector2(1.8, 3.0), 0.16, 0.5))
	var lip: Vector2 = to_world.call((across0 + across1) * 0.5, brink + 0.1)
	add_child(_make_spray("CascadeCrestFoam", Vector3(lip.x, lip_y + 0.02, lip.y), width * 0.95, 50, 0.9, Vector2(0.18, 0.4),
			0.75, 0.5))
	add_child(_make_spray("CascadeBrinkMist", Vector3(lip.x, lip_y + 0.1, lip.y), width * 0.9, 24, 3.0, Vector2(0.9, 1.6), 0.2, 0.35))


## Fondo de la cortina (ver `CASCADE_BACK`): mismo ancho que la cortina, empieza `CASCADE_BACK_LEAD` antes del filo
## por debajo del agua y cae en un arco más cerrado que ella hasta `end_y`. Su cara visible mira al lago (contra la
## normal), así que desde el río no se ve y la cortina queda igual.
func _build_cascade_back(to_world: Callable, a0: float, a1: float, brink: float, lip_y: float, end_y: float,
		forward3: Vector3) -> void:
	var top_y: float = lip_y - CASCADE_BACK_DEPTH
	var columns: int = maxi(int(roundf((a1 - a0) / CASCADE_SHEET_COLUMN)), 1)
	var fall_time: float = sqrt(2.0 * maxf(top_y - end_y, 0.1) / CASCADE_GRAVITY)
	# Perfil: un tramo bajo el agua del cauce y, desde el filo, la caída.
	var along_list: Array[float] = [brink - CASCADE_BACK_LEAD]
	var height_list: Array[float] = [top_y]
	var normal_list: Array[Vector3] = [Vector3.UP]
	for k: int in CASCADE_BACK_ROWS + 1:
		var f: float = float(k) / float(CASCADE_BACK_ROWS)
		var t: float = fall_time * f * f * 0.5 + fall_time * f * 0.5
		along_list.append(brink + CASCADE_BACK_LAUNCH * t)
		height_list.append(top_y - 0.5 * CASCADE_GRAVITY * t * t)
		normal_list.append((forward3 * CASCADE_GRAVITY * t + Vector3.UP * CASCADE_BACK_LAUNCH).normalized())
	var rows: int = along_list.size()
	var points: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var travelled: float = 0.0
	for r: int in rows:
		if r > 0:
			travelled += Vector2(along_list[r] - along_list[r - 1], height_list[r] - height_list[r - 1]).length()
		for c: int in columns + 1:
			var across: float = a0 + (a1 - a0) * float(c) / float(columns)
			var w: Vector2 = to_world.call(across, along_list[r])
			points.append(Vector3(w.x, height_list[r], w.y))
			uvs.append(Vector2(across - a0, travelled))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rows - 1:
		for c: int in columns:
			var i0: int = r * (columns + 1) + c
			var quad: Array[int] = [i0, i0 + 1, i0 + columns + 2, i0 + columns + 1]
			var order: Array[int] = [0, 1, 2, 0, 2, 3]
			var face: Vector3 = (points[quad[1]] - points[quad[0]]).cross(points[quad[2]] - points[quad[0]])
			if face.dot(normal_list[r] + normal_list[r + 1]) < 0.0:
				order = [0, 2, 1, 0, 3, 2]   # al revés que la cortina: la cara visible mira al lago
			for k: int in order:
				var index: int = quad[k]
				@warning_ignore("integer_division")
				tool.set_normal(-normal_list[index / (columns + 1)])
				tool.set_uv(uvs[index])
				tool.add_vertex(points[index])
	var mesh: ArrayMesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = CASCADE_BACK_SHADER
	mesh.surface_set_material(0, material)
	var back := MeshInstance3D.new()
	back.name = "CascadeBack"
	back.mesh = mesh
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)


## Partículas blancas de la cascada: salpicaduras (pequeñas, rápidas) o bruma (grandes, lentas y muy suaves).
func _make_spray(spray_name: String, at: Vector3, width: float, amount: int, lifetime: float, size_range: Vector2,
		opacity: float, speed: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = spray_name
	particles.position = at
	particles.amount = amount
	particles.lifetime = lifetime
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(width * 0.5, 0.1, 0.6)
	particles.direction = Vector3.UP
	particles.spread = 35.0
	particles.initial_velocity_min = speed * 0.6
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0.0, -6.0 if speed > 2.0 else -0.2, 0.0)
	particles.scale_amount_min = size_range.x
	particles.scale_amount_max = size_range.y
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, opacity))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	particles.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := StandardMaterial3D.new()
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _soft_dot()
	material.render_priority = 2   # la espuma y la bruma, lo último
	quad.material = material
	particles.mesh = quad
	return particles


## Mancha blanca redonda y suave para las partículas (se crea una vez).
static var _dot: Texture2D = null

static func _soft_dot() -> Texture2D:
	if _dot == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 1))
		ramp.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = ramp
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 32
		texture.height = 32
		_dot = texture
	return _dot


## El mar alrededor de la isla: agua quieta. Cerca de la costa lleva una rejilla de 1 m para que las olas la muevan
## (se apagan al alejarse); más lejos, un marco plano llega hasta SEA_MARGIN.
func _build_sea(layout: IslandLayout) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := Vector2(layout.size)
	var x0: int = -SEA_WAVE_MARGIN
	var z0: int = -SEA_WAVE_MARGIN
	var x1: int = layout.size.x + SEA_WAVE_MARGIN
	var z1: int = layout.size.y + SEA_WAVE_MARGIN
	for z: int in range(z0, z1):
		for x: int in range(x0, x1):
			for index: int in [0, 1, 2, 0, 2, 3]:
				var px: float = float(x + (1 if index == 1 or index == 2 else 0))
				var pz: float = float(z + (1 if index == 2 or index == 3 else 0))
				_add_sea_vertex(tool, px, pz, size)
	# Marco plano de fuera: cuatro rectángulos hasta SEA_MARGIN, sin olas (ahí la malla ya es plana).
	var far_x0: float = -SEA_MARGIN
	var far_z0: float = -SEA_MARGIN
	var far_x1: float = size.x + SEA_MARGIN
	var far_z1: float = size.y + SEA_MARGIN
	_add_sea_rect(tool, far_x0, far_z0, far_x1, float(z0), size)
	_add_sea_rect(tool, far_x0, float(z1), far_x1, far_z1, size)
	_add_sea_rect(tool, far_x0, float(z0), float(x0), float(z1), size)
	_add_sea_rect(tool, float(x1), float(z0), far_x1, float(z1), size)
	var mesh: ArrayMesh = tool.commit()
	mesh.surface_set_material(0, _water_material)
	_sea.mesh = mesh


func _add_sea_rect(tool: SurfaceTool, x0: float, z0: float, x1: float, z1: float, size: Vector2) -> void:
	var corners: Array[Vector2] = [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		_add_sea_vertex(tool, corners[index].x, corners[index].y, size)


## Cuánto mueven las olas el mar en (x, z): 1 sobre la isla y hasta SEA_WAVE_FADE_FROM m de su borde, 0 desde
## SEA_WAVE_FADE_TO m (la misma cuenta para la malla del mar y para el jugador).
func _sea_wave_amount(x: float, z: float, size: Vector2) -> float:
	var outside := Vector2(maxf(maxf(-x, x - size.x), 0.0), maxf(maxf(-z, z - size.y), 0.0))
	return 1.0 - smoothstep(SEA_WAVE_FADE_FROM, SEA_WAVE_FADE_TO, outside.length())


## Un vértice del mar. COLOR.b = cuánto lo mueven las olas: 1 sobre la isla y hasta SEA_WAVE_FADE_FROM m de su borde,
## 0 desde SEA_WAVE_FADE_TO m.
func _add_sea_vertex(tool: SurfaceTool, x: float, z: float, size: Vector2) -> void:
	var amount: float = _sea_wave_amount(x, z, size)
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2.ZERO)   # el mar no corre
	tool.set_color(Color(1.0, 0.0, amount))   # g = 0: sin él, el shader lo tomaría por orilla y lo borraría en lo hondo
	tool.add_vertex(Vector3(x, SEA_Y, z))


func _make_water_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	WaterWaves.apply(material)
	return material
