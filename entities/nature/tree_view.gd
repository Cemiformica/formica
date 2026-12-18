class_name TreeView
extends Interactable
## Árbol, tocón o roca visible (B2.7b, B2.8). El nombre de la clase es de antes de las rocas. Solo MUESTRA su `NatureState` (D-046): la crea, actualiza y borra
## `IslandView` cuando la isla avisa con `nature_changed`. La forma cambia con la fase:
## tocón bajo, brote pequeño, árbol joven y árbol maduro. Formas provisionales hasta B3.
## Se trabaja con el clic izquierdo (`use`, C1.8; César: la E queda para abrir y accionar). En C3 talar pedirá
## el hacha y picar el pico en la mano; de momento se hace a mano.
## Talar exige la mordedora en la mano y arrancar un tocón, la barrena (C3, César; get_required_tool). Las
## rocas se recogen con la E (C3, César: la E recoge e interactúa; el clic, solo para las herramientas). El avance de los golpes sale en el letrero («2/4», get_progress_text).
## Clic sobre un árbol maduro: un golpe; a los `NatureState.CHOP_HITS` golpes (uno por segundo como mucho;
## manteniendo el clic, va golpeando) se tala (4 de madera + 1 semilla, queda un tocón) (D-090). Cada golpe
## levanta polvo y lo agita. Clic sobre un tocón: arrancarlo (1 de madera, libera la casilla). Brotes y
## jóvenes no se tocan. Clic sobre una roca: recogerla de una vez (1 de piedra, libera la casilla).
## Modelos (B3.7, D-097): `nature.glb` trae cada pieza en una malla con su nombre («tree_a_mature_1»,
## «rock_2»…). Se cargan una vez y todas las vistas comparten esas mallas. La especie (roble o pino) la
## guarda el estado del árbol (C1.9); la variante, el giro y el tamaño los elige la casilla, siempre los
## mismos: al rebrotar sale el mismo árbol. Dónde tocar: SCALE_MIN/MAX, PHASE_SCALE (ancho y alto de cada
## fase), las listas de variantes de MODELS y NatureState.PINE_EVERY (cuántos pinos salvajes).
## Mata de esparto (sesión 32, D-184): se dibuja con las piezas `esparto_*` de `plants.glb` y el shader de las plantas
## (viento y empuje al pasar, como las demás). Madura: solo la E la cosecha (2 fibra + 1 semilla; César: nada de
## mordedora) y queda el rebrote; rebrote: la barrena la arranca (2 golpes, 1 fibra, libera la casilla).

const NATURE_SCENE: PackedScene = preload("res://assets/models/props/nature.glb")
## Modelos de cada especie en `nature.glb` (a = frondoso: el roble; b = pino de hexágonos; c = palmera datilera, sesión 43).
## Las cocoteras y las bananeras de la isla tropical usarán las letras siguientes.
const MODEL_PREFIX: Dictionary[StringName, String] = {NatureState.OAK: "a", NatureState.PINE: "b", NatureState.DATE_PALM: "c"}
## Nombre visible por especie y fase.
const NAME_KEYS: Dictionary = {
	NatureState.OAK: {"mature": "PROP_OAK", "young": "PROP_OAK_YOUNG", "sprout": "PROP_OAK_SPROUT", "stump": "PROP_OAK_STUMP"},
	NatureState.PINE: {"mature": "PROP_PINE", "young": "PROP_PINE_YOUNG", "sprout": "PROP_PINE_SPROUT", "stump": "PROP_PINE_STUMP"},
	NatureState.DATE_PALM: {"mature": "PROP_DATE_PALM", "young": "PROP_DATE_PALM_YOUNG", "sprout": "PROP_DATE_PALM_SPROUT", "stump": "PROP_DATE_PALM_STUMP"},
}
## Distancia (m) a partir de la cual los robles se dibujan con su versión lejana, sin las tarjetas de hojas (pieza
## `<modelo>_far` de `nature.glb`, sesión 60). Antes de llegar aquí, las tarjetas ya se han deshecho con un tramado
## (`nature.gdshader`, LEAF_FADE_START y LEAF_FADE_END, que debe valer lo mismo que esto): el cambio no se ve. Una pieza sin
## versión lejana (pinos, palmeras, tocones…) se dibuja siempre igual.
const LEAF_DISTANCE: float = 90.0
## Máscara de los racimos de hojas de las tarjetas (la genera `art/tools/make_leaf_mask.py`).
const LEAF_MASK: Texture2D = preload("res://assets/textures/leaf_clusters.png")
const SCALE_MIN: float = 0.9
const SCALE_MAX: float = 1.1
## Tamaño de cada fase sobre el modelo de `nature.glb`: ancho (x) y alto (y). César: árboles adultos más
## altos, pero sin ensancharlos tanto, para que las copas de casillas vecinas no se solapen. El tocón crece
## con el tronco del árbol talado; el brote y las rocas se quedan como están.
const PHASE_SCALE: Dictionary = {
	"a": {"mature": Vector2(1.25, 1.6), "young": Vector2(1.15, 1.3), "sprout": Vector2.ONE, "stump": Vector2(1.5, 1.5)},
	"b": {"mature": Vector2(1.0, 1.75), "young": Vector2(1.0, 1.4), "sprout": Vector2.ONE, "stump": Vector2(1.5, 1.5)},
	# Palmera (sesión 43, César: algo más alta que el resto y unas más que otras): sus tres modelos maduros miden 3,3, 4 y
	# 4,6 m; con esto, unos 5,3, 6,3 y 7,3 m (robles 3,8–4,7 y pinos 4,9–5,3).
	"c": {"mature": Vector2(1.2, 1.6), "young": Vector2(1.15, 1.4), "sprout": Vector2.ONE, "stump": Vector2(1.4, 1.4)},
}
## Choque de cada fase con su tamaño ya aplicado: alto y radio, en metros.
const COLLISION: Dictionary = {
	"mature": Vector2(4.5, 0.3), "young": Vector2(1.8, 0.27), "sprout": Vector2(0.4, 0.25), "stump": Vector2(0.4, 0.32),
}
## Variantes por especie y fase (sufijo _0, _1…). Las rocas no tienen especie.
const MODELS: Dictionary = {
	"a": {"mature": 3, "young": 2, "sprout": 1, "stump": 1},
	"b": {"mature": 2, "young": 1, "sprout": 1, "stump": 1},
	"c": {"mature": 3, "young": 2, "sprout": 1, "stump": 1},
}
const ROCK_VARIANTS: int = 3
## Esparto (sesión 32): piezas de `plants.glb`, material de las plantas y cómo lo mueve el viento.
const PLANTS_SCENE: PackedScene = preload("res://assets/models/props/plants.glb")
const PLANTS_MATERIAL: ShaderMaterial = preload("res://assets/materials/plants.tres")
const ESPARTO_RIPE_VARIANTS: int = 2         # esparto_0, esparto_1
const ESPARTO_STIFFNESS: float = 0.25        # hojas finas: se doblan bastante (0 = junco, 1 = arbusto)
const ESPARTO_REACH: float = 1.0             # se ve el doble de lejos que el césped: es algo que se recoge
const ESPARTO_SINK: float = 0.03             # algo hundida, para que no flote en las cuestas suaves
const ESPARTO_RIPE_COLLISION_HEIGHT: float = 1.1   # altura del choque de la mata madura (m): llega a las espigas
const FIBER_COLOR: Color = Color(0.72, 0.68, 0.38)   # las briznas que saltan al cortarla
## Mata de juncos (sesión 40): las mismas piezas `reeds_*` que eran decorativas, ahora cosechables. Desde la sesión 43
## (César: que se lea como cosechable, como el esparto) la madura lleva mazorcas pardas y el rebrote tiene su propia pieza,
## `reeds_cut`, sin mazorcas. Sin choque con el jugador: solo los toca el rayo de interactuar (capa propia).
const RUSH_PIECES: Array[String] = ["reeds_0", "reeds_1"]
const RUSH_SPROUT_PIECE: String = "reeds_cut"
## Alto del choque de la mata madura (m): llega a las mazorcas, para recogerla mirándolas (como el esparto, D-367).
const RUSH_RIPE_COLLISION_HEIGHT: float = 1.3
const RUSH_STIFFNESS: float = 0.05
const RUSH_REACH: float = 1.0                # como el esparto: es algo que se recoge, se ve de más lejos
const RUSH_SCALE_MIN: float = 0.8
const RUSH_SCALE_MAX: float = 1.2
const RUSH_COLOR: Color = Color(0.42, 0.62, 0.3)     # las hebras que saltan al cortarlos
## Capa de física (la 5) de los juncos: el jugador no choca con ellos, pero su rayo de interactuar sí (`Player._ready`).
const RUSH_LAYER: int = 1 << 4
const STICKS_VARIANTS: int = 3   # palos caídos (C3)
## Golpes de barrena para arrancar un tocón (C3).
const UPROOT_HITS: int = 2
const TOOL_CHOP: StringName = &"biter"         # mordedora
const TOOL_UPROOT: StringName = &"hand_drill"  # barrena
## Cada cuánto salen virutas mientras una herramienta trabaja (ms).
const TOOL_FX_MS: int = 180
## Madera mordida, en bucle mientras la mordedora trabaja (C3).
const SAW_SOUND: AudioStreamWAV = preload("res://assets/audio/wood_saw_loop.wav")
const SAW_MAX_DB: float = 8.0   # la madera cortada, más alta porque el motor de la mordedora la pisaba (César, sesión 24)

## Tono de cada árbol (César, sesión 23): la madera y las hojas varían un poco por casilla (como la variante, el giro
## y el tamaño: al rebrotar sale el mismo tono). Los árboles jóvenes, más claros y verdosos; oscurecen al madurar.
## Los palos caídos llevan la misma variación de madera. Dónde tocar: estos valores y `nature.gdshader`.
const NATURE_SHADER: Shader = preload("res://entities/nature/nature.gdshader")
const PALETTE_TEXTURE: Texture2D = preload("res://assets/textures/palette.png")
const SURFACE_TEXTURE: Texture2D = preload("res://assets/textures/palette_surface.png")
## Ojo: el color se multiplica en espacio lineal, así que en pantalla se ve más o menos la mitad (0,55 se ve como
## un 25 % más oscuro). Primera versión 0,82–1,12: apenas se notaba (César).
const WOOD_BRIGHTNESS_MIN: float = 0.55   # madera más oscura
const WOOD_BRIGHTNESS_MAX: float = 1.45   # madera más clara
const WOOD_WARMTH: Vector3 = Vector3(0.2, 0.02, -0.28)   # de más fría y grisácea (−) a más rojiza (+)
const LEAF_BRIGHTNESS_MIN: float = 0.75
const LEAF_BRIGHTNESS_MAX: float = 1.25
const LEAF_WARMTH: Vector3 = Vector3(0.18, 0.03, -0.22)   # de verde azulado (−) a verde amarillento (+)
## Tronco del árbol joven sobre el del maduro: más claro y verdoso.
const YOUNG_WOOD: Vector3 = Vector3(1.25, 1.45, 0.9)

## Mallas de `nature.glb` por nombre, compartidas por todas las vistas.
static var _meshes: Dictionary[String, Mesh] = {}
## Mallas de `plants.glb` por nombre (sin «_mesh»), para el esparto.
static var _plant_meshes: Dictionary[String, Mesh] = {}
## Material de naturaleza, compartido por todas las vistas.
static var _material: ShaderMaterial = null

## Casilla que ocupa.
var cell: Vector2i
## Isla a la que pertenece.
var island: IslandState

var _shape: CylinderShape3D
var _visual: Node3D = null
## Golpes dados al árbol y momento del último (no se guardan: si te vas, se pierden).
var _hits: int = 0
var _last_hit_ms: int = -100000
var _shake: float = 0.0
## Temblor fino mientras una herramienta trabaja el árbol (C3), en lugar de la sacudida del golpe a mano.
var _tremble: float = 0.0
var _fx_ms: int = -100000
var _saw_sound: LoopSound = null
## Opción «Vegetación 2.0» con la que se dibujó este árbol (sesión 64). `_veg2_checked` es false si no es un árbol (roca, mata…).
var _veg2_checked: bool = false
var _veg2_setting: bool = false


## Radio (m) de la base que tiene que quedar dentro del suelo en una cuesta (tronco y raíces de los árboles).
const BASE_RADIUS: float = 0.45


## Prepara la vista. Se llama ANTES de añadirla al árbol.
func setup(p_cell: Vector2i, p_island: IslandState) -> void:
	cell = p_cell
	island = p_island
	name = "tree_%d_%d" % [cell.x, cell.y]
	position = GridMath.cell_center(cell, island.plant_ground(cell))   # a la altura de su suelo (C5.3b) o de su parcela
	if island.layout != null and not island.layout.is_buildable(cell) and island.plot_at(cell) == null:
		# En cuesta, apoyado en lo más bajo bajo su base: si no, el pie y las raíces asomaban por el lado de abajo.
		position.y = island.layout.lowest_around(position.x, position.z, BASE_RADIUS)
	_shape = CylinderShape3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = _shape
	add_child(collision)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)


## Vuelve a dibujar según la fase actual (la llama `IslandView` cuando cambia).
func refresh() -> void:
	var state: NatureState = island.nature.get(cell, null)
	if state == null:
		return
	_veg2_checked = false
	if _visual != null:
		_visual.queue_free()
	_visual = Node3D.new()
	add_child(_visual)
	# Giro y tamaño fijos de esta casilla: el mismo árbol (o roca) cada vez que se dibuja.
	var seed_value: int = NatureState.cell_hash(cell)
	_visual.rotation.y = deg_to_rad(float(seed_value % 360))
	var size: float = lerpf(SCALE_MIN, SCALE_MAX, float((seed_value >> 9) % 101) / 100.0)
	_visual.scale = Vector3.ONE * size
	if state.is_rock():
		display_name_key = "PROP_ROCK"
		_add_model("rock_%d" % ((seed_value >> 4) % ROCK_VARIANTS))
		_shape.radius = 0.3
		_shape.height = 0.4
		(get_child(0) as CollisionShape3D).position.y = 0.2
		return
	if state.is_sticks():
		display_name_key = "PROP_STICKS"
		_add_model("sticks_%d" % ((seed_value >> 4) % STICKS_VARIANTS), wood_tint_for(seed_value, false))
		_shape.radius = 0.35
		_shape.height = 0.15
		(get_child(0) as CollisionShape3D).position.y = 0.075
		return
	# Juncos y esparto (sesión 45, César): sin choque con el jugador, solo los toca el rayo de interactuar; así se apartan
	# al pasar (shader de las plantas) en lugar de bloquear.
	collision_layer = RUSH_LAYER if (state.is_rush() or state.is_esparto()) else 1
	if state.is_rush():
		var rush_ripe: bool = state.is_ripe_rush()
		display_name_key = "PROP_RUSH" if rush_ripe else "PROP_RUSH_SPROUT"
		_add_rush(RUSH_PIECES[(seed_value >> 5) % RUSH_PIECES.size()] if rush_ripe else RUSH_SPROUT_PIECE, seed_value)
		var rush_scale: float = lerpf(RUSH_SCALE_MIN, RUSH_SCALE_MAX, float((seed_value >> 7) % 101) / 100.0)
		_visual.scale = Vector3.ONE * rush_scale
		_visual.position.y = -ESPARTO_SINK
		_shape.radius = 0.28
		_shape.height = RUSH_RIPE_COLLISION_HEIGHT if rush_ripe else 0.3
		(get_child(0) as CollisionShape3D).position.y = _shape.height * 0.5
		return
	if state.is_esparto():
		var ripe: bool = state.is_ripe_esparto()
		display_name_key = "PROP_ESPARTO" if ripe else "PROP_ESPARTO_SPROUT"
		var piece: String = "esparto_%d" % ((seed_value >> 5) % ESPARTO_RIPE_VARIANTS) if ripe else "esparto_cut"
		_add_esparto(piece, seed_value)
		_visual.position.y = -ESPARTO_SINK
		_shape.radius = 0.3
		# Sesión 42: la madura se ve sobre todo por las espigas (hasta ~1,1 m); el choque llega a ellas para poder recoger mirándolas.
		_shape.height = ESPARTO_RIPE_COLLISION_HEIGHT if ripe else 0.2
		(get_child(0) as CollisionShape3D).position.y = _shape.height * 0.5
		return
	var species: String = MODEL_PREFIX.get(state.species, "a")
	var phase: String = "mature"
	match state.stage:
		NatureState.Stage.STUMP:
			phase = "stump"
		NatureState.Stage.SPROUT:
			phase = "sprout"
		NatureState.Stage.YOUNG:
			phase = "young"
	display_name_key = NAME_KEYS.get(state.species, NAME_KEYS[NatureState.OAK])[phase]
	var variant: int = (seed_value >> 5) % int(MODELS[species][phase])
	_veg2_checked = true
	_veg2_setting = Settings.veg2_trees
	var veg2_variants: int = Veg2Trees.variant_count(species)
	if _veg2_setting and phase == "mature" and veg2_variants > 0:
		# Vegetación 2.0 (sesión 64): el árbol maduro nuevo, hecho por código; ya viene a su tamaño (sin PHASE_SCALE) y con su tono.
		_visual.scale = Vector3.ONE * size
		Veg2Trees.add_to(_visual, species, variant % veg2_variants, seed_value, state.has_ripe_fruit())
	else:
		var phase_scale: Vector2 = PHASE_SCALE[species][phase]
		_visual.scale = Vector3(phase_scale.x, phase_scale.y, phase_scale.x) * size
		var wood_tint: Vector3 = wood_tint_for(seed_value, phase == "young")
		_add_model("tree_%s_%s_%d" % [species, phase, variant], wood_tint, leaf_tint_for(seed_value))
		if state.has_ripe_fruit():
			# Dátiles (sesión 43): pieza aparte hecha para la copa de esa variante; se redibuja al madurar y al cosecharlos.
			_add_model("tree_%s_dates_%d" % [species, variant], wood_tint)
	var collision: Vector2 = COLLISION[phase]
	_shape.radius = collision.y
	_shape.height = collision.x
	(get_child(0) as CollisionShape3D).position.y = collision.x * 0.5


## Si cambia la opción «Vegetación 2.0», los árboles ya dibujados se vuelven a dibujar (sesión 64).
func _on_settings_changed() -> void:
	if _veg2_checked and _veg2_setting != Settings.veg2_trees and island != null:
		refresh()


## Clic: talar si está maduro, arrancar si es un tocón, recoger si es una roca. Lo obtenido va al
## inventario del jugador; si no cabe entero, no se hace nada (para no perder materiales).
func use(_by: Node) -> void:
	var state: NatureState = island.nature.get(cell, null)
	if state == null:
		return
	if state.is_rock() or state.is_sticks():
		return # las rocas y los palos se recogen con la E (interact)
	if state.is_esparto():
		_use_esparto(state, _by)
		return
	if state.is_rush():
		_use_rush(state, _by)
		return
	var inventory: Inventory = WorldState.player_inventory
	var preview: Dictionary[ItemData, int] = {}
	if state.is_mature_tree():
		preview = {Content.find_item(&"wood"): IslandState.TREE_WOOD,
				Content.find_item(NatureState.SEED_ITEMS[state.species]): 1}
		# Para no perder nada con la mochila justa, se cuenta lo máximo que puede dar (resina y dátiles, sesión 43).
		if state.species == NatureState.PINE:
			preview[Content.find_item(&"resin")] = 1
		if state.has_ripe_fruit():
			preview[Content.find_item(&"date")] = NatureState.DATES_PER_HARVEST
	elif state.is_stump():
		preview = {Content.find_item(&"wood"): IslandState.STUMP_WOOD}
	if preview.is_empty():
		return
	if not inventory.can_add_all(preview):
		InteractPrompt.warn_full()   # sin el aviso parecía que la herramienta no funcionaba (sesión 40)
		return
	if state.is_stump():
		# Con la barrena, unos golpes para soltar las raíces (C3, César).
		var now: int = Time.get_ticks_msec()
		var at: Vector3 = _by.work_point() if _by.has_method("work_point") else global_position + Vector3(0.0, 0.2, 0.0)
		_tremble = 1.0
		if now - _fx_ms >= TOOL_FX_MS:
			_fx_ms = now
			DustPuff.spawn(self, at, BuildingView.CHIPS_COLOR, true)
		if now - _last_hit_ms < int(NatureState.HIT_COOLDOWN * 1000.0):
			return
		_last_hit_ms = now
		_hits += 1
		_shake = 0.5
		if _hits < UPROOT_HITS:
			return
		_hits = 0
	if state.is_mature_tree():
		var now: int = Time.get_ticks_msec()
		var with_tool: bool = _by.has_method("holding_tool") and _by.holding_tool()
		var at: Vector3 = _by.work_point() if _by.has_method("work_point") else global_position + Vector3(0.0, 0.6, 0.0)
		if with_tool:
			# La mordedora va mordiendo: virutas seguidas donde muerde, el árbol tiembla y cruje (C3).
			_tremble = 1.0
			if _saw_sound == null:
				_saw_sound = LoopSound.create(self, SAW_SOUND, SAW_MAX_DB)
			_saw_sound.global_position = at
			_saw_sound.keep()
			if now - _fx_ms >= TOOL_FX_MS:
				_fx_ms = now
				DustPuff.spawn(self, at, BuildingView.CHIPS_COLOR, true)
		if now - _last_hit_ms < int(NatureState.HIT_COOLDOWN * 1000.0):
			return
		_last_hit_ms = now
		_hits += 1
		if with_tool:
			_shake = 0.5
		else:
			_shake = 1.0
			DustPuff.spawn(self, at)
		if _hits < NatureState.CHOP_HITS:
			return
		_hits = 0
	var gained: Dictionary[ItemData, int] = {}
	if state.is_mature_tree():
		# Antes de que la casilla pase a tocón, una copia del árbol cae hacia el otro lado (C3, César).
		if _visual != null and get_parent() != null:
			FallingTree.spawn(get_parent(), _visual, (_by as Node3D).global_position if _by is Node3D else global_position)
		gained = island.chop_tree(cell, true)
	else:
		gained = island.uproot_stump(cell)
	_give(gained, _by)


## Clic sobre una mata de esparto (sesión 32): solo el rebrote, con la barrena, que lo arranca en `UPROOT_HITS` golpes.
## La madura se cosecha con la E (`interact`). Si lo que da no cabe en el inventario, no se hace nada.
func _use_esparto(state: NatureState, by: Node) -> void:
	var ripe: bool = state.is_ripe_esparto()
	if ripe:
		return
	var preview: Dictionary[ItemData, int] = {Content.find_item(&"fiber"): IslandState.ESPARTO_UPROOT_FIBER}
	if not _fits(preview):
		return
	var now: int = Time.get_ticks_msec()
	var at: Vector3 = by.work_point() if by.has_method("work_point") else global_position + Vector3(0.0, 0.3, 0.0)
	_tremble = 1.0
	if now - _fx_ms >= TOOL_FX_MS:
		_fx_ms = now
		DustPuff.spawn(self, at, BuildingView.CHIPS_COLOR, true)
	if now - _last_hit_ms < int(NatureState.HIT_COOLDOWN * 1000.0):
		return
	_last_hit_ms = now
	_hits += 1
	_shake = 0.5
	if _hits < UPROOT_HITS:
		return
	_hits = 0
	_give(island.uproot_esparto(cell), by)


## Clic sobre una mata de juncos (sesión 40): como el esparto, solo el rebrote, con la barrena. La madura, con la E.
func _use_rush(state: NatureState, by: Node) -> void:
	if state.is_ripe_rush():
		return
	var preview: Dictionary[ItemData, int] = {Content.find_item(&"rush"): IslandState.RUSH_UPROOT_BUNDLES}
	if not _fits(preview):
		return
	var now: int = Time.get_ticks_msec()
	var at: Vector3 = by.work_point() if by.has_method("work_point") else global_position + Vector3(0.0, 0.3, 0.0)
	_tremble = 1.0
	if now - _fx_ms >= TOOL_FX_MS:
		_fx_ms = now
		DustPuff.spawn(self, at, BuildingView.CHIPS_COLOR, true)
	if now - _last_hit_ms < int(NatureState.HIT_COOLDOWN * 1000.0):
		return
	_last_hit_ms = now
	_hits += 1
	_shake = 0.5
	if _hits < UPROOT_HITS:
		return
	_hits = 0
	_give(island.uproot_rush(cell), by)


## E sobre una roca o unos palos: recogerlos de una vez (si cabe en el inventario). Sobre una mata de esparto madura,
## cosecharla a mano (sesión 32).
func interact(by: Node) -> void:
	var state: NatureState = island.nature.get(cell, null)
	if state == null:
		return
	if state.is_rock():
		var stone: Dictionary[ItemData, int] = {Content.find_item(&"stone"): IslandState.ROCK_STONE}
		if _fits(stone):
			_give(island.mine_rock(cell), by)
	elif state.is_sticks():
		var wood: Dictionary[ItemData, int] = {Content.find_item(&"wood"): IslandState.STICKS_WOOD}
		if _fits(wood):
			_give(island.pick_sticks(cell), by)
	elif state.is_ripe_rush():
		var rush_crop: Dictionary[ItemData, int] = {Content.find_item(&"rush"): IslandState.RUSH_BUNDLES,
				Content.find_item(&"rush_cutting"): 1}
		if _fits(rush_crop):
			_shake = 0.6
			DustPuff.spawn(self, global_position + Vector3(0.0, 0.35, 0.0), RUSH_COLOR, true)
			_give(island.harvest_rush(cell, true), by)
	elif state.is_ripe_esparto():
		var crop: Dictionary[ItemData, int] = {Content.find_item(&"fiber"): IslandState.ESPARTO_FIBER,
				Content.find_item(&"esparto_seed"): 1}
		if _fits(crop):
			_shake = 0.6
			DustPuff.spawn(self, global_position + Vector3(0.0, 0.35, 0.0), FIBER_COLOR, true)
			_give(island.harvest_esparto(cell, true), by)
	elif state.has_ripe_fruit():
		# Sacudir una palmera con dátiles (sesión 43, César): da los dátiles y no se tala.
		var dates: Dictionary[ItemData, int] = {Content.find_item(&"date"): NatureState.DATES_PER_HARVEST}
		if _fits(dates):
			_shake = 1.0
			_give(island.shake_palm(cell), by)


## ¿Cabe `items` en la mochila? Si no, avisa de que está llena.
func _fits(items: Dictionary[ItemData, int]) -> bool:
	if WorldState.player_inventory.can_add_all(items):
		return true
	InteractPrompt.warn_full()
	return false


## Mete lo obtenido en el inventario, con el icono que vuela a la barra y el aviso de arriba.
func _give(gained: Dictionary[ItemData, int], by: Node) -> void:
	var inventory: Inventory = WorldState.player_inventory
	var pop_at: Vector3 = global_position + Vector3(0.0, 0.8, 0.0)
	if by.has_method("work_point"):
		pop_at = by.work_point()
	for item: ItemData in gained:
		inventory.add_item(item, gained[item])
		ItemPop.spawn(get_parent(), item, pop_at)   # lo recogido salta hacia la barra (C3); el aviso lo pone PickupFeed


## Talar pide la mordedora y arrancar un tocón, la barrena (C3, César). Las rocas, con la E.
func get_required_tool() -> StringName:
	var state: NatureState = island.nature.get(cell, null) if island != null else null
	if state == null:
		return &""
	if state.is_mature_tree():
		return TOOL_CHOP
	if state.is_stump():
		return TOOL_UPROOT
	if (state.is_esparto() and not state.is_ripe_esparto()) or (state.is_rush() and not state.is_ripe_rush()):
		return TOOL_UPROOT   # la madura no pide herramienta: se cosecha con la E
	return &""


## «2/4» mientras se tala o se arranca.
func get_progress_text() -> String:
	var state: NatureState = island.nature.get(cell, null) if island != null else null
	if state == null or _hits <= 0:
		return ""
	if state.is_mature_tree():
		return "%d/%d" % [_hits, NatureState.CHOP_HITS]
	if state.is_stump() or ((state.is_esparto() or state.is_rush()) and not state.is_ripe_mat()):
		return "%d/%d" % [_hits, UPROOT_HITS]
	return ""


## Qué hace el clic aquí, para el letrero de arriba. Brotes y jóvenes no se tocan.
func get_use_hint_key() -> String:
	var state: NatureState = island.nature.get(cell, null) if island != null else null
	if state == null:
		return ""
	if state.is_mature_tree():
		return "HINT_CHOP"
	if state.is_stump():
		return "HINT_UPROOT"
	if state.is_mat():
		return "" if state.is_ripe_mat() else "HINT_UPROOT"   # la madura, solo con la E
	return ""


## Qué hace la E aquí: recoger las rocas (C3) y sacudir las palmeras con dátiles (sesión 43).
func get_interact_hint_key() -> String:
	var state: NatureState = island.nature.get(cell, null) if island != null else null
	if state != null and state.is_ripe_mat():
		return "HINT_HARVEST"
	if state != null and state.has_ripe_fruit():
		return "HINT_SHAKE"   # palmera con dátiles (sesión 43)
	return "HINT_PICK_UP" if state != null and (state.is_rock() or state.is_sticks()) else ""


## Sacudida corta del árbol tras un golpe.
func _process(delta: float) -> void:
	if (_shake <= 0.0 and _tremble <= 0.0) or _visual == null:
		return
	_shake = maxf(_shake - delta * 5.0, 0.0)
	_tremble = maxf(_tremble - delta * 4.0, 0.0)
	var jitter: float = 0.008 * sin(Time.get_ticks_msec() * 0.09) * _tremble
	_visual.rotation.z = 0.06 * sin(_shake * PI * 3.0) * _shake + jitter


## Pone la malla `model_name` de `nature.glb` (si no existe, avisa y no dibuja nada), con el tono de madera y de
## hojas dado (las rocas, sin teñir).
func _add_model(model_name: String, wood_tint: Vector3 = Vector3.ONE, leaf_tint: Vector3 = Vector3.ONE) -> void:
	if _meshes.is_empty():
		_load_meshes()
	var mesh: Mesh = _meshes.get(model_name, null)
	if mesh == null:
		push_warning("TreeView: no hay modelo «%s» en nature.glb" % model_name)
		return
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _nature_material()
	_visual.add_child(instance)
	instance.set_instance_shader_parameter(&"wood_tint", wood_tint)
	instance.set_instance_shader_parameter(&"leaf_tint", leaf_tint)
	# Versión lejana (sin tarjetas de hojas): se ve desde LEAF_DISTANCE y la completa deja de verse ahí. Va después de la
	# normal porque `FallingTree` copia el tono instancia a instancia, en este orden.
	var far_mesh: Mesh = _meshes.get(model_name + "_far", null)
	if far_mesh != null:
		instance.visibility_range_end = LEAF_DISTANCE
		var far_instance := MeshInstance3D.new()
		far_instance.mesh = far_mesh
		far_instance.material_override = _nature_material()
		far_instance.visibility_range_begin = LEAF_DISTANCE
		# Las dos versiones miden la distancia desde el centro de su caja; con cajas distintas quedaba un anillo en el que no se
		# veía ninguna (César: el árbol parpadeaba al cambiar). Con la misma caja, una empieza justo donde acaba la otra.
		far_instance.custom_aabb = mesh.get_aabb()
		_visual.add_child(far_instance)
		far_instance.set_instance_shader_parameter(&"wood_tint", wood_tint)
		far_instance.set_instance_shader_parameter(&"leaf_tint", leaf_tint)
		# La sombra sale SIEMPRE de la versión lejana (bolas y tronco), a cualquier distancia (César: la sombra cambiaba de
		# golpe al acercarse). Las tarjetas no dan sombra: así no cuestan en las sombras y la del suelo no cambia nunca.
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shadow_instance := MeshInstance3D.new()
		shadow_instance.mesh = far_mesh
		shadow_instance.material_override = _nature_material()
		shadow_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_visual.add_child(shadow_instance)
		shadow_instance.set_instance_shader_parameter(&"wood_tint", wood_tint)
		shadow_instance.set_instance_shader_parameter(&"leaf_tint", leaf_tint)


## Pone la mata de esparto `piece` de `plants.glb` con el shader de las plantas. Va en un MultiMesh de una sola copia
## porque el shader lee de la instancia el tono, la rigidez y el alcance (INSTANCE_CUSTOM), como las plantas del terreno.
func _add_esparto(piece: String, seed_value: int) -> void:
	var mesh: Mesh = esparto_mesh(piece)
	if mesh == null:
		push_warning("TreeView: no hay modelo «%s» en plants.glb" % piece)
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = 1
	multi.set_instance_transform(0, Transform3D.IDENTITY)
	multi.set_instance_custom_data(0, Color(float((seed_value >> 11) % 101) / 100.0, ESPARTO_STIFFNESS, ESPARTO_REACH, 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = PLANTS_MATERIAL
	instance.extra_cull_margin = 1.0
	_visual.add_child(instance)


## Pone la mata de juncos `piece` de `plants.glb` (como `_add_esparto`, con la rigidez y el alcance de los juncos).
func _add_rush(piece: String, seed_value: int) -> void:
	var mesh: Mesh = esparto_mesh(piece)
	if mesh == null:
		push_warning("TreeView: no hay modelo «%s» en plants.glb" % piece)
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = 1
	multi.set_instance_transform(0, Transform3D.IDENTITY)
	multi.set_instance_custom_data(0, Color(float((seed_value >> 11) % 101) / 100.0, RUSH_STIFFNESS, RUSH_REACH, 0.0))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = PLANTS_MATERIAL
	instance.extra_cull_margin = 1.0
	_visual.add_child(instance)


## Malla de esparto de `plants.glb` («esparto_0», «esparto_1», «esparto_cut»); también para el fantasma de plantar.
static func esparto_mesh(piece: String) -> Mesh:
	if _plant_meshes.is_empty():
		var scene: Node = PLANTS_SCENE.instantiate()
		for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
			_plant_meshes[String(node.name).trim_suffix("_mesh")] = (node as MeshInstance3D).mesh
		scene.free()
	return _plant_meshes.get(piece, null)


## Tono de la madera de la casilla (`seed_value` = `NatureState.cell_hash`): más clara u oscura y más fría o
## cálida. Usa bits del número que no usan la variante, el giro ni el tamaño.
static func wood_tint_for(seed_value: int, young: bool) -> Vector3:
	var brightness: float = lerpf(WOOD_BRIGHTNESS_MIN, WOOD_BRIGHTNESS_MAX, float((seed_value >> 17) % 101) / 100.0)
	var warmth: float = lerpf(-1.0, 1.0, float((seed_value >> 21) % 101) / 100.0)
	var tint: Vector3 = (Vector3.ONE + WOOD_WARMTH * warmth) * brightness
	return tint * YOUNG_WOOD if young else tint


## Tono de las hojas de la casilla: varía menos que la madera.
static func leaf_tint_for(seed_value: int) -> Vector3:
	var brightness: float = lerpf(LEAF_BRIGHTNESS_MIN, LEAF_BRIGHTNESS_MAX, float((seed_value >> 25) % 31) / 30.0)
	var warmth: float = lerpf(-1.0, 1.0, float((seed_value >> 13) % 31) / 30.0)
	return (Vector3.ONE + LEAF_WARMTH * warmth) * brightness


## Material de naturaleza (`nature.gdshader` con la paleta y su mapa de superficie), creado una vez.
static func _nature_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = NATURE_SHADER
		_material.set_shader_parameter(&"palette_texture", PALETTE_TEXTURE)
		_material.set_shader_parameter(&"surface_texture", SURFACE_TEXTURE)
		# Viento de los árboles (sesión 59): la misma textura de ráfagas que el césped y las plantas.
		_material.set_shader_parameter(&"wind_noise", PLANTS_MATERIAL.get_shader_parameter(&"wind_noise"))
		# Silueta de los racimos de las tarjetas de hojas (sesión 60).
		_material.set_shader_parameter(&"leaf_clusters", LEAF_MASK)
	return _material


## Malla de `nature.glb` por su nombre (p. ej., «rock_1»), para quien la use fuera de los árboles (las rocas caídas del
## terreno, C5.4c). Null si no existe.
static func named_mesh(model_name: String) -> Mesh:
	if _meshes.is_empty():
		_load_meshes()
	return _meshes.get(model_name, null)


## Malla del modelo de una especie y fase (p. ej., el brote de roble), para el fantasma de plantar (C1.9).
static func get_model_mesh(species: StringName, phase: String, variant: int = 0) -> Mesh:
	if _meshes.is_empty():
		_load_meshes()
	return _meshes.get("tree_%s_%s_%d" % [MODEL_PREFIX.get(species, "a"), phase, variant], null)


## Saca una vez las mallas de `nature.glb` y las guarda por nombre.
static func _load_meshes() -> void:
	var scene := NATURE_SCENE.instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(node.name)] = (node as MeshInstance3D).mesh
	scene.free()
