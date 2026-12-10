class_name SeabedView
extends Node3D
## Vida del fondo del mar (sesión 38, hoja `Fondo-del-mar.md` §4 y §6): hierba marina, conchas, estrellas, algas largas,
## gorgonias y mechones de `seabed.glb`, y piedras sumergidas de `rocks.glb`, repartidas por zonas según la costa más
## cercana y la hondura, en un MultiMesh por pieza. Lo de `seabed.glb` lleva `seabed_plants.gdshader`; las piedras, el
## shader del terreno con el agua encima (`terrain_rock.tres` con `object_water_surface`). Es decorado: solo chocan las
## piedras, nada se recoge, y cada casilla elige siempre lo mismo (sin guardar nada).
## La crea `TerrainView`, que llama a `build()` al rehacer la isla.
##
## Zonas (casillas desde la tierra; «playa» = la costa más cercana es arena, `IslandLayout.sea_beach`):
##   - Playa, 1 a SHELL_ZONE: arena con conchas y estrellas sueltas.
##   - Playa, GRASS_FROM a GRASS_TO: pradera de hierba marina en manchas (ruido), que se aclara hacia el borde; alguna
##     gorgonia suelta.
##   - Roca, hasta ROCK_ZONE: piedras sumergidas con mechones encima, algas largas junto a ellas y sueltas, gorgonias,
##     alguna mata de hierba y alguna concha.
##   - Arena de la playa (fuera del agua): alguna concha o estrella suelta, solo donde NO se puede construir (César: no
##     tapar casillas planas aptas para construir) y fuera de los senderos.
##   - Bancos de peces: unos pocos en la pradera, donde hay agua de sobra; nadan en círculo desde el shader
##     (`seabed_fish.gdshader`) y se apartan de Mira. Los mueve `FishSchools` (vagan y se relevan fuera de la vista).
## Nada a más de MAX_DEPTH de hondura, ni junto a la boca del río ni junto al embarcadero. Las algas largas nunca asoman
## fuera del agua: si no caben, se hacen más bajas o no se ponen.
## Sesión 46: césped marino (`turf_*`) por debajo de las matas altas, en las mismas zonas (pradera de la playa y frente a la roca).
## Dónde tocar: las constantes de abajo (densidades, zonas, tamaños) y `PIECES`.

const SEABED_SCENE: PackedScene = preload("res://assets/models/props/seabed.glb")
const SEABED_SHADER: Shader = preload("res://entities/nature/seabed_plants.gdshader")
const PALETTE_TEXTURE: Texture2D = preload("res://assets/textures/palette.png")
const ROCK_MATERIAL: ShaderMaterial = preload("res://assets/materials/terrain_rock.tres")
const FISH_SHADER: Shader = preload("res://entities/nature/seabed_fish.gdshader")

## Piezas de `seabed.glb` y cómo se comportan: rigidez (0 = se mece, 1 = quieta), escala mínima y máxima, `bias`
## (1 = todos los tamaños igual de probables; más alto = casi todas pequeñas y alguna grande) y, en las altas, `height`
## (m a escala 1), para que no asomen del agua.
const PIECES: Dictionary = {
	"seagrass_0": {"stiffness": 0.0, "scale": Vector2(0.8, 1.2), "bias": 1.0},
	"seagrass_1": {"stiffness": 0.0, "scale": Vector2(0.8, 1.2), "bias": 1.0},
	"seagrass_2": {"stiffness": 0.0, "scale": Vector2(0.8, 1.25), "bias": 1.0},
	"shell_spiral": {"stiffness": 1.0, "scale": Vector2(0.8, 2.2), "bias": 2.2},
	"shell_fan": {"stiffness": 1.0, "scale": Vector2(0.8, 2.2), "bias": 2.2},
	"shell_half": {"stiffness": 1.0, "scale": Vector2(0.8, 2.0), "bias": 2.2},
	"starfish": {"stiffness": 1.0, "scale": Vector2(0.8, 2.4), "bias": 2.2},
	"kelp_0": {"stiffness": 0.0, "scale": Vector2(0.8, 1.2), "bias": 1.0, "height": 1.3},
	"kelp_1": {"stiffness": 0.0, "scale": Vector2(0.8, 1.15), "bias": 1.0, "height": 2.1},
	"gorgonian_0": {"stiffness": 0.75, "scale": Vector2(0.9, 1.6), "bias": 1.5},
	"gorgonian_1": {"stiffness": 0.75, "scale": Vector2(0.9, 1.6), "bias": 1.5},
	"gorgonian_2": {"stiffness": 0.75, "scale": Vector2(0.9, 1.5), "bias": 1.5},
	"rock_tuft": {"stiffness": 0.4, "scale": Vector2(0.9, 1.6), "bias": 1.0},
	"turf_0": {"stiffness": 0.3, "scale": Vector2(0.8, 1.3), "bias": 1.0},
	"turf_1": {"stiffness": 0.3, "scale": Vector2(0.8, 1.3), "bias": 1.0},
}
const GRASS_PIECES: Array[String] = ["seagrass_0", "seagrass_1", "seagrass_2"]
const TURF_PIECES: Array[String] = ["turf_0", "turf_1"]
const SHELL_PIECES: Array[String] = ["shell_spiral", "shell_fan", "shell_half", "starfish"]
const KELP_PIECES: Array[String] = ["kelp_0", "kelp_1"]
const GORGONIAN_PIECES: Array[String] = ["gorgonian_0", "gorgonian_1", "gorgonian_2"]

## Bancos de peces: piezas, en qué casillas frente a la playa y con cuánta agua como poco; peces por banco, radio del
## círculo (m), tamaño del pez, velocidad (rad/s), lo que se reparten en altura (m) y el margen con el fondo y con la
## superficie (m). Cuántos bancos hay a la vez y lo deprisa que vagan, en `FishSchools._init`.
const FISH_PIECES: Array[String] = ["fish_0", "fish_1"]
const BANK_STEPS: Vector2i = Vector2i(6, 13)
const BANK_MIN_DEPTH: float = 2.4
const BANK_FISH: Vector2i = Vector2i(8, 14)
const BANK_RADIUS: Vector2 = Vector2(1.8, 3.5)
const FISH_SCALE: Vector2 = Vector2(0.9, 1.3)
const BANK_SPEED: Vector2 = Vector2(0.22, 0.38)
const BANK_HEIGHT_SPREAD: float = 0.6
const BANK_CLEARANCE: float = 0.45
## Qué parte del círculo ocupa el banco (los peces van juntos, no repartidos por toda la vuelta).
const BANK_ARC: float = 0.22

## Piedras sumergidas (piezas de `rocks.glb`): medianas casi siempre, alguna grande; escala y lo que se hunden (por su
## tamaño).
const MEDIUM_STONES: Array[String] = ["rock_m_0", "rock_m_1", "rock_m_2", "rock_m_3"]
const BIG_STONES: Array[String] = ["boulder_0"]
const BIG_STONE_CHANCE: float = 0.15
const STONE_SCALE: Vector2 = Vector2(0.7, 1.3)
const STONE_SINK: float = 0.12

## Altura del mar (la de `TerrainView.SEA_Y`) y hondura máxima con vida (m): más abajo ya no se ve.
const SEA_Y: float = -0.25
const MIN_DEPTH: float = 0.35
const MAX_DEPTH: float = 5.2
## Lo que las algas largas quedan, como poco, por debajo de la superficie (m).
const KELP_HEADROOM: float = 0.35
## Zonas frente a la playa (casillas desde la tierra).
const SHELL_ZONE: int = 4
const GRASS_FROM: int = 2
const GRASS_FULL_FROM: int = 4
const GRASS_FULL_TO: int = 10
const GRASS_TO: int = 15
## Matas por casilla dentro de una mancha de pradera, y qué parte del fondo cubren las manchas (más alto = menos).
const GRASS_PER_CELL: int = 3
const GRASS_PATCH_THRESHOLD: float = 0.48
const GRASS_PATCH_FREQUENCY: float = 0.11
## Probabilidad de concha o estrella por casilla frente a la playa y frente a la roca.
const SHELL_CHANCE_BEACH: float = 0.3
const SHELL_CHANCE_ROCK: float = 0.08
## Gorgonia suelta frente a la playa (desde GRASS_FULL_FROM).
const GORGONIAN_CHANCE_BEACH: float = 0.03
## Frente a la roca: hasta qué casilla hay vida, y la probabilidad por casilla de cada cosa. Junto a cada piedra, alguna
## alga larga (STONE_KELP_CHANCE) y un mechón encima (STONE_TUFT_CHANCE).
const ROCK_ZONE: int = 6
## Sesión 44 (César: el mar a los pies de los acantilados se veía vacío): la vegetación (no las piedras ni las conchas)
## llega hasta ROCK_PLANT_ZONE casillas, aclarándose desde ROCK_ZONE; la hierba marina sale en manchas (el mismo ruido que
## la pradera de la playa, a partir de ROCK_GRASS_PATCH) con ROCK_GRASS_PER_CELL matas por casilla, y algas y gorgonias
## suben. Más abajo, ROCK_GRASS_CHANCE es la hierba suelta que ya había fuera de las manchas.
const ROCK_PLANT_ZONE: int = 10
const ROCK_GRASS_PATCH: float = 0.42
const ROCK_GRASS_PER_CELL: int = 3
const ROCK_GRASS_PATCH_CHANCE: float = 0.55
const ROCK_GRASS_CHANCE: float = 0.12
## Sesión 45 (César: la hierba marina quedaba muy separada y con muchos claros): además de las manchas, grupos sueltos de
## GRASS_CLUMP_SIZE matas juntas (a menos de GRASS_CLUMP_RADIUS m de su centro) con GRASS_CLUMP_CHANCE de probabilidad por
## casilla fuera de las manchas (en la playa, según lo llena que esté la franja; frente a la roca, según `fade`).
const GRASS_CLUMP_CHANCE: float = 0.07
const GRASS_CLUMP_SIZE: Vector2i = Vector2i(3, 6)
const GRASS_CLUMP_RADIUS: float = 0.55
## Sesión 46 (César: «otra textura parecida al césped, más pequeña pero que cubra más espacio bajo el agua»): césped marino,
## mechones muy bajos (`turf_0` y `turf_1`) que tapizan los claros. Entran con el mismo ruido de las manchas pero desde
## un umbral más bajo (TURF_PATCH), así rodean las matas altas y llegan más lejos; TURF_PER_CELL mechones por casilla como
## mucho, con la probabilidad de la pradera (`amount`, o `fade` frente a la roca) y el borde de la mancha más ralo.
const TURF_PATCH: float = 0.28
const TURF_PER_CELL: int = 5
const STONE_CHANCE: float = 0.14
const STONE_KELP_CHANCE: float = 0.6
const STONE_TUFT_CHANCE: float = 0.7
const ROCK_KELP_CHANCE: float = 0.28
const ROCK_GORGONIAN_CHANCE: float = 0.16
## Probabilidad de concha o estrella por casilla de arena de playa fuera del agua (pocas, César).
const SAND_SHELL_CHANCE: float = 0.05
## Lo que se hunde cada pieza en la arena (m, por su escala), para que no flote en las pendientes. Las conchas y estrellas
## se inclinan con la arena y se hunden solo SHELL_SINK; una de cada SHELL_BURIED_CHANCE algo más, entre SHELL_BURIED_MIN
## y SHELL_BURIED_MAX (como medio enterrada; César: muchas quedaban atravesadas).
const SINK: float = 0.02
const SHELL_SINK: float = 0.005
const SHELL_BURIED_CHANCE: float = 0.2
const SHELL_BURIED_MIN: float = 0.02
const SHELL_BURIED_MAX: float = 0.04
## Radio (m, por su escala) en el que se mide la pendiente bajo una concha.
const SHELL_FOOT: float = 0.07
## Casillas libres alrededor de la boca del río y del embarcadero (el muelle entra 5 m en el agua).
const MOUTH_CLEAR: int = 3
const DOCK_CLEAR: int = 6

var _material: ShaderMaterial
var _rock_material: ShaderMaterial
var _fish_material: ShaderMaterial
## Puntos de choque de cada piedra (casco convexo a escala 1), para no recalcularlos.
var _stone_hulls: Dictionary[String, PackedVector3Array] = {}


func _init() -> void:
	name = "Seabed"
	_material = ShaderMaterial.new()
	_material.shader = SEABED_SHADER
	_material.set_shader_parameter("palette_texture", PALETTE_TEXTURE)
	_rock_material = ROCK_MATERIAL.duplicate() as ShaderMaterial
	_rock_material.set_shader_parameter("object_water_surface", SEA_Y)
	_fish_material = ShaderMaterial.new()
	_fish_material.shader = FISH_SHADER
	_fish_material.set_shader_parameter("palette_texture", PALETTE_TEXTURE)
	_fish_material.set_shader_parameter("sea_y", SEA_Y)


## Borra lo que haya.
func clear() -> void:
	for child: Node in get_children():
		child.queue_free()


## Reparte la vida del fondo de la isla. `layout` da el suelo, las zonas y las alturas del fondo.
func build(layout: IslandLayout) -> void:
	clear()
	var meshes: Dictionary[String, Mesh] = {}
	var scene: Node = SEABED_SCENE.instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name).trim_suffix("_mesh")] = (node as MeshInstance3D).mesh
	scene.free()
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 38
	noise.frequency = GRASS_PATCH_FREQUENCY
	noise.fractal_octaves = 2
	var blocked: Dictionary[Vector2i, bool] = _blocked_cells(layout)
	# Lo que va en cada pieza: [posición, giro, escala, hondura, arriba]; las piedras, [posición, giro, escala].
	var placed: Dictionary[String, Array] = {}
	for piece: String in PIECES:
		placed[piece] = []
	var stones: Dictionary[String, Array] = {}
	var bank_spots: Array[Vector2i] = []
	var margin: int = IslandLayout.SEA_FLOOR_MARGIN
	for y: int in range(-margin, layout.size.y + margin):
		for x: int in range(-margin, layout.size.x + margin):
			var cell := Vector2i(x, y)
			var steps: int = layout.sea_steps(x, y)
			if steps <= 0 or blocked.has(cell):
				continue
			if layout.has_cell(cell) and layout.ground(cell) != IslandLayout.Ground.SEA:
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(cell * 7919 + Vector2i(38, 3))
			var beach: float = layout.sea_beach(x, y)
			var on_beach: bool = rng.randf() < beach   # en el paso entre playa y roca, a ratos una y a ratos otra
			if on_beach:
				_fill_beach_cell(layout, cell, steps, rng, noise, placed)
				if steps >= BANK_STEPS.x and steps <= BANK_STEPS.y:
					bank_spots.append(cell)
			else:
				_fill_rock_cell(layout, cell, steps, rng, noise, placed, stones)
	# Arena de la playa, fuera del agua.
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell := Vector2i(x, y)
			if layout.ground(cell) != IslandLayout.Ground.BEACH or layout.can_build(cell) or layout.is_path(cell) \
					or blocked.has(cell):
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(cell * 6151 + Vector2i(38, 11))
			if rng.randf() < SAND_SHELL_CHANCE:
				_place_on_sand(layout, cell, SHELL_PIECES[rng.randi() % SHELL_PIECES.size()], rng, placed)
	for piece: String in placed:
		var list: Array = placed[piece]
		if list.is_empty():
			continue
		if not meshes.has(piece):
			push_warning("SeabedView: falta la pieza %s en seabed.glb" % piece)
			continue
		_add_multimesh(piece, meshes[piece], list)
	_add_stones(stones)
	_add_fish_banks(layout, bank_spots, meshes)


func _fill_beach_cell(layout: IslandLayout, cell: Vector2i, steps: int, rng: RandomNumberGenerator,
		noise: FastNoiseLite, placed: Dictionary[String, Array]) -> void:
	if steps <= SHELL_ZONE and rng.randf() < SHELL_CHANCE_BEACH:
		_try_place(layout, cell, _pick(SHELL_PIECES, rng), rng, placed)
	if steps >= GRASS_FULL_FROM and steps <= GRASS_TO and rng.randf() < GORGONIAN_CHANCE_BEACH:
		_try_place(layout, cell, _pick(GORGONIAN_PIECES, rng), rng, placed)
	if steps < GRASS_FROM or steps > GRASS_TO:
		return
	# Cuánta pradera hay en esta casilla: entra después de las conchas y se aclara hacia el borde.
	var amount: float = smoothstep(float(GRASS_FROM), float(GRASS_FULL_FROM), float(steps)) \
			* (1.0 - smoothstep(float(GRASS_FULL_TO), float(GRASS_TO), float(steps)))
	var patch: float = noise.get_noise_2d(float(cell.x), float(cell.y)) * 0.5 + 0.5
	if patch < GRASS_PATCH_THRESHOLD:
		if rng.randf() < GRASS_CLUMP_CHANCE * amount:
			_place_grass_clump(layout, cell, rng, placed)
	else:
		var inside: float = smoothstep(GRASS_PATCH_THRESHOLD, GRASS_PATCH_THRESHOLD + 0.12, patch)   # borde de la mancha, más ralo
		for k: int in GRASS_PER_CELL:
			if rng.randf() < amount * inside:
				_try_place(layout, cell, _pick(GRASS_PIECES, rng), rng, placed)
	_place_turf(layout, cell, patch, amount, rng, placed)   # al final: lo de antes no cambia de sitio


func _fill_rock_cell(layout: IslandLayout, cell: Vector2i, steps: int, rng: RandomNumberGenerator,
		noise: FastNoiseLite, placed: Dictionary[String, Array], stones: Dictionary[String, Array]) -> void:
	if steps > ROCK_PLANT_ZONE:
		return
	# Hasta ROCK_ZONE, todo como antes; de ahí a ROCK_PLANT_ZONE solo vegetación, cada vez más rala.
	var fade: float = 1.0 - smoothstep(float(ROCK_ZONE), float(ROCK_PLANT_ZONE), float(steps))
	if steps <= ROCK_ZONE and rng.randf() < STONE_CHANCE:
		_place_stone(layout, cell, rng, placed, stones)
	if rng.randf() < ROCK_KELP_CHANCE * fade:
		_try_place(layout, cell, _pick(KELP_PIECES, rng), rng, placed)
	if rng.randf() < ROCK_GORGONIAN_CHANCE * fade:
		_try_place(layout, cell, _pick(GORGONIAN_PIECES, rng), rng, placed)
	if rng.randf() < ROCK_GRASS_CHANCE * fade:
		_try_place(layout, cell, _pick(GRASS_PIECES, rng), rng, placed)
	# Manchas de hierba marina (borde más ralo), como la pradera de la playa.
	var patch: float = noise.get_noise_2d(float(cell.x), float(cell.y)) * 0.5 + 0.5
	if patch < ROCK_GRASS_PATCH and rng.randf() < GRASS_CLUMP_CHANCE * fade:
		_place_grass_clump(layout, cell, rng, placed)
	if patch >= ROCK_GRASS_PATCH:
		var inside: float = smoothstep(ROCK_GRASS_PATCH, ROCK_GRASS_PATCH + 0.12, patch)
		for k: int in ROCK_GRASS_PER_CELL:
			if rng.randf() < ROCK_GRASS_PATCH_CHANCE * inside * fade:
				_try_place(layout, cell, _pick(GRASS_PIECES, rng), rng, placed)
	if steps <= 3 and rng.randf() < SHELL_CHANCE_ROCK:
		_try_place(layout, cell, _pick(SHELL_PIECES, rng), rng, placed)
	_place_turf(layout, cell, patch, fade, rng, placed)


## Césped marino de la casilla (sesión 46): hasta TURF_PER_CELL mechones bajos donde el ruido de las manchas pasa de
## TURF_PATCH, más ralos en el borde, y según `amount` (lo llena que está la franja de pradera o lo que se aclara frente a
## la roca).
func _place_turf(layout: IslandLayout, cell: Vector2i, patch: float, amount: float, rng: RandomNumberGenerator,
		placed: Dictionary[String, Array]) -> void:
	var cover: float = smoothstep(TURF_PATCH, TURF_PATCH + 0.12, patch) * amount
	if cover <= 0.0:
		return
	for k: int in TURF_PER_CELL:
		if rng.randf() < cover:
			_try_place(layout, cell, _pick(TURF_PIECES, rng), rng, placed)


## Un grupo de matas de hierba marina juntas alrededor de un punto de la casilla (sesión 45).
func _place_grass_clump(layout: IslandLayout, cell: Vector2i, rng: RandomNumberGenerator,
		placed: Dictionary[String, Array]) -> void:
	var center := Vector2(cell.x + rng.randf_range(0.2, 0.8), cell.y + rng.randf_range(0.2, 0.8))
	var count: int = rng.randi_range(GRASS_CLUMP_SIZE.x, GRASS_CLUMP_SIZE.y)
	for k: int in count:
		var angle: float = rng.randf() * TAU
		var distance: float = GRASS_CLUMP_RADIUS * sqrt(rng.randf())
		_try_place_at(layout, center + Vector2(cos(angle), sin(angle)) * distance, _pick(GRASS_PIECES, rng), rng, placed)


func _pick(pieces: Array[String], rng: RandomNumberGenerator) -> String:
	return pieces[rng.randi() % pieces.size()]


## Una piedra sumergida en la casilla, hundida en el punto más bajo de su pie, con un mechón encima y algas al lado.
func _place_stone(layout: IslandLayout, cell: Vector2i, rng: RandomNumberGenerator, placed: Dictionary[String, Array],
		stones: Dictionary[String, Array]) -> void:
	var piece: String = _pick(BIG_STONES, rng) if rng.randf() < BIG_STONE_CHANCE else _pick(MEDIUM_STONES, rng)
	var mesh: Mesh = TerrainView.rock_mesh(piece)
	if mesh == null:
		return
	var spot := Vector2(cell.x + rng.randf_range(0.3, 0.7), cell.y + rng.randf_range(0.3, 0.7))
	var factor: float = rng.randf_range(STONE_SCALE.x, STONE_SCALE.y)
	var box: AABB = mesh.get_aabb()
	var reach: float = maxf(box.size.x, box.size.z) * 0.4 * factor
	var low: float = _floor_at(layout, spot)
	for angle: float in [0.0, TAU * 0.25, TAU * 0.5, TAU * 0.75]:
		low = minf(low, _floor_at(layout, spot + Vector2(cos(angle), sin(angle)) * reach))
	var depth: float = SEA_Y - low
	if depth < MIN_DEPTH or depth > MAX_DEPTH:
		return
	var at := Vector3(spot.x, low - box.size.y * STONE_SINK * factor, spot.y)
	if not stones.has(piece):
		stones[piece] = []
	stones[piece].append([at, rng.randf() * TAU, factor])
	# Mechón encima (algo por debajo de lo más alto, para que quede clavado en la roca).
	var top: float = at.y + box.end.y * factor * 0.9
	if top < SEA_Y - 0.15 and rng.randf() < STONE_TUFT_CHANCE:
		var tuft_limits: Vector2 = PIECES["rock_tuft"]["scale"]
		placed["rock_tuft"].append([Vector3(spot.x, top, spot.y), rng.randf() * TAU,
				rng.randf_range(tuft_limits.x, tuft_limits.y), SEA_Y - top, Vector3.UP])
	# Algas largas al pie, por un lado.
	if rng.randf() < STONE_KELP_CHANCE:
		for k: int in rng.randi_range(1, 2):
			var side := Vector2.from_angle(rng.randf() * TAU) * (reach + rng.randf_range(0.1, 0.35))
			_try_place_at(layout, spot + side, _pick(KELP_PIECES, rng), rng, placed)


## Pone la pieza en un punto al azar de la casilla si la hondura vale.
func _try_place(layout: IslandLayout, cell: Vector2i, piece: String, rng: RandomNumberGenerator,
		placed: Dictionary[String, Array]) -> void:
	var spot := Vector2(cell.x + rng.randf_range(0.1, 0.9), cell.y + rng.randf_range(0.1, 0.9))
	_try_place_at(layout, spot, piece, rng, placed)


func _try_place_at(layout: IslandLayout, spot: Vector2, piece: String, rng: RandomNumberGenerator,
		placed: Dictionary[String, Array]) -> void:
	var floor_y: float = _floor_at(layout, spot)
	var depth: float = SEA_Y - floor_y
	if depth < MIN_DEPTH or depth > MAX_DEPTH:
		return
	var limits: Vector2 = PIECES[piece]["scale"]
	var bias: float = PIECES[piece]["bias"]
	var factor: float = lerpf(limits.x, limits.y, pow(rng.randf(), bias))
	# Las algas largas, nunca fuera del agua: si no caben, más bajas (y si ni así, no se ponen).
	if PIECES[piece].has("height"):
		var room: float = (depth - KELP_HEADROOM) / float(PIECES[piece]["height"])
		if room < limits.x * 0.75:
			return
		factor = minf(factor, room)
	placed[piece].append(_item(layout, piece, spot, floor_y, factor, depth, rng))


## Pone una concha o estrella sobre la arena de la playa, si el punto queda por encima del mar (sin tinte de hondura).
func _place_on_sand(layout: IslandLayout, cell: Vector2i, piece: String, rng: RandomNumberGenerator,
		placed: Dictionary[String, Array]) -> void:
	var spot := Vector2(cell.x + rng.randf_range(0.15, 0.85), cell.y + rng.randf_range(0.15, 0.85))
	var ground_y: float = layout.terrain_height(spot.x, spot.y)
	if ground_y < SEA_Y + 0.05:
		return   # eso ya es agua: lo pone el reparto del fondo
	var limits: Vector2 = PIECES[piece]["scale"]
	var bias: float = PIECES[piece]["bias"]
	var factor: float = lerpf(limits.x, limits.y, pow(rng.randf(), bias))
	placed[piece].append(_item(layout, piece, spot, ground_y, factor, 0.0, rng))


## Lo que se guarda de cada pieza: [posición, giro, escala, hondura, arriba]. Lo que se mece crece vertical y algo
## hundido; las conchas y estrellas se tumban con la pendiente de la arena y se hunden poco (alguna, más).
func _item(layout: IslandLayout, piece: String, spot: Vector2, ground_y: float, factor: float, depth: float,
		rng: RandomNumberGenerator) -> Array:
	var yaw: float = rng.randf() * TAU
	if not SHELL_PIECES.has(piece):
		return [Vector3(spot.x, ground_y - SINK * factor, spot.y), yaw, factor, depth, Vector3.UP]
	var reach: float = SHELL_FOOT * factor
	var slope_x: float = (_floor_at(layout, spot + Vector2(reach, 0.0)) - _floor_at(layout, spot - Vector2(reach, 0.0))) \
			/ (2.0 * reach)
	var slope_z: float = (_floor_at(layout, spot + Vector2(0.0, reach)) - _floor_at(layout, spot - Vector2(0.0, reach))) \
			/ (2.0 * reach)
	var up := Vector3(-slope_x, 1.0, -slope_z).normalized()
	var sink: float = SHELL_SINK
	if rng.randf() < SHELL_BURIED_CHANCE:
		sink = rng.randf_range(SHELL_BURIED_MIN, SHELL_BURIED_MAX)
	return [Vector3(spot.x, ground_y - sink * factor, spot.y), yaw, factor, depth, up]


## Altura del fondo dibujado en un punto: el terreno dentro del plano y la franja de fondo fuera (como `TerrainView`).
func _floor_at(layout: IslandLayout, spot: Vector2) -> float:
	if spot.x >= 0.0 and spot.y >= 0.0 and spot.x <= layout.size.x and spot.y <= layout.size.y:
		return layout.terrain_height(spot.x, spot.y)
	return layout.sea_floor_height(spot.x, spot.y)


## Casillas donde no se pone nada: alrededor de la boca del río (agua de la isla que toca el mar) y del embarcadero.
func _blocked_cells(layout: IslandLayout) -> Dictionary[Vector2i, bool]:
	var blocked: Dictionary[Vector2i, bool] = {}
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell := Vector2i(x, y)
			var radius: int = 0
			if layout.char_at(cell) == DockBuilder.DOCK_CHAR:
				radius = DOCK_CLEAR
			elif layout.ground(cell) == IslandLayout.Ground.WATER:
				for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if layout.ground(cell + offset) == IslandLayout.Ground.SEA:
						radius = MOUTH_CLEAR
			if radius == 0:
				continue
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					blocked[cell + Vector2i(dx, dy)] = true
	return blocked


func _add_multimesh(piece: String, mesh: Mesh, list: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = list.size()
	var stiffness: float = PIECES[piece]["stiffness"]
	for k: int in list.size():
		var item: Array = list[k]
		var at: Vector3 = item[0]
		var up: Vector3 = item[4]
		var lean := Basis(Quaternion(Vector3.UP, up)) if not up.is_equal_approx(Vector3.UP) else Basis.IDENTITY
		var turn := (lean * Basis(Vector3.UP, float(item[1]))).scaled(Vector3.ONE * float(item[2]))
		multi.set_instance_transform(k, Transform3D(turn, at))
		# r = tono y fase, g = rigidez, b = hondura (lo que espera `seabed_plants.gdshader`).
		multi.set_instance_custom_data(k, Color(fposmod(at.x * 0.37 + at.z * 0.61, 1.0), stiffness, float(item[3]), 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.name = "Seabed_" + piece
	instance.multimesh = multi
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 1.0
	add_child(instance)
	print("SeabedView: %d × %s" % [list.size(), piece])


## Las piedras: un MultiMesh por pieza con el shader del terreno bajo el agua, y su choque (casco convexo) para no
## atravesarlas al nadar.
func _add_stones(stones: Dictionary[String, Array]) -> void:
	if stones.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "SeabedStonesBody"
	add_child(body)
	for piece: String in stones:
		var mesh: Mesh = TerrainView.rock_mesh(piece)
		var list: Array = stones[piece]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = list.size()
		if not _stone_hulls.has(piece):
			_stone_hulls[piece] = (mesh.create_convex_shape(true, true) as ConvexPolygonShape3D).points
		for k: int in list.size():
			var item: Array = list[k]
			var turn := Basis(Vector3.UP, float(item[1]))
			var factor: float = item[2]
			var at: Vector3 = item[0]
			multi.set_instance_transform(k, Transform3D(turn.scaled(Vector3.ONE * factor), at))
			var points := PackedVector3Array()
			for point: Vector3 in _stone_hulls[piece]:
				points.append(point * factor)
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			var collision := CollisionShape3D.new()
			collision.shape = shape
			collision.transform = Transform3D(turn, at)
			body.add_child(collision)
		var instance := MultiMeshInstance3D.new()
		instance.name = "SeabedStones_" + piece
		instance.multimesh = multi
		instance.material_override = _rock_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		print("SeabedView: %d × %s (piedra)" % [list.size(), piece])


## Bancos de peces: las casillas de la pradera donde cabe un banco (con su círculo más grande entre el fondo y la
## superficie, con margen) y a qué altura va su centro en cada una; `FishSchools` los mueve por ellas.
func _add_fish_banks(layout: IslandLayout, cells: Array[Vector2i], meshes: Dictionary[String, Mesh]) -> void:
	var valid: Dictionary[Vector2i, float] = {}
	for cell: Vector2i in cells:
		var spot := Vector2(cell.x + 0.5, cell.y + 0.5)
		if SEA_Y - _floor_at(layout, spot) < BANK_MIN_DEPTH:
			continue
		var highest: float = _floor_at(layout, spot)
		for k: int in 12:
			highest = maxf(highest, _floor_at(layout, spot + Vector2.from_angle(TAU * k / 12.0) * (BANK_RADIUS.y + 0.8)))
		var top: float = SEA_Y - BANK_CLEARANCE - BANK_HEIGHT_SPREAD * 0.5
		var bottom: float = highest + BANK_CLEARANCE + BANK_HEIGHT_SPREAD * 0.5
		if top - bottom >= 0.2:
			valid[cell] = (top + bottom) * 0.5
	var fish_meshes: Array[Mesh] = []
	for piece: String in FISH_PIECES:
		if meshes.has(piece):
			fish_meshes.append(meshes[piece])
	if valid.is_empty() or fish_meshes.is_empty():
		return
	var schools := FishSchools.new()
	schools.setup(valid, fish_meshes, _fish_material, BANK_FISH, BANK_RADIUS, FISH_SCALE, BANK_SPEED, BANK_HEIGHT_SPREAD,
			BANK_ARC)
	add_child(schools)
	schools.start(38)
	print("SeabedView: %d bancos de peces por %d casillas de pradera" % [schools.group_count, valid.size()])
