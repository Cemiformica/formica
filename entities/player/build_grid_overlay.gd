class_name BuildGridOverlay
extends MeshInstance3D
## Rejilla traslúcida de casillas (sesión 44, César: «malla traslúcida de casillas libres», D-355). En el modo construir
## marca con un cuadro ámbar fino las casillas libres donde se puede construir, y en el modo desmontar marca en azul pálido
## las casillas ocupadas, solo en un círculo alrededor de donde se apunta y desvaneciéndose hacia el borde.
## Sesión 46 (César: los fps temblaban de 136 a 144 en el modo construir): la rejilla va en TROZOS de CHUNK × CHUNK
## casillas, cada uno su `ArrayMesh` de cuadritos, que se hacen la primera vez que la cruz se acerca y después solo se
## rehacen cuando en ese trozo se pone o se quita algo, o una casilla pasa de libre a ocupada (señales de `IslandState`).
## Mover la cruz ya no rehace nada: solo enseña los trozos cercanos. El shader dibuja el borde, el relleno, el panal y el
## fundido del círculo alrededor del punto apuntado.
## Lo crean `BuildController` (modo FREE) y `DismantleController` (modo OCCUPIED). Sesión 46 (César: al acercar y alejar
## la cruz del suelo la rejilla se dibujaba y desdibujaba y bajaban los fps): la rejilla se centra en MIRA (la cámara), no en
## la cruz, y se ve siempre mientras dura el modo, fundiéndose con la distancia; la cruz solo marca su casilla (`set_aim`).
## Cuelga del jugador y no del controlador, para que no se apague cuando el controlador esconde el fantasma.
## Sesión 46 (César): dentro de cada casilla, una TRAMA DE PANAL muy tenue (la firma del emblema y la interfaz); la casilla
## bajo la cruz late con el relleno más fuerte; al entrar en el modo, una ONDA sale de la cruz y va encendiendo la rejilla, y
## al poner o quitar algo sale una onda pequeña. Se probaron esquineras en «L» en lugar del cuadro y no convencieron.
## Dónde tocar: las constantes de abajo (alcance, grosor de línea, panal, colores, ondas).

enum Mode { FREE, OCCUPIED }

## false apaga la rejilla del todo (para comparar los fps con y sin ella).
const ENABLED: bool = true

## Casillas alrededor de la apuntada que se miran (un círculo) y metros a los que ya no se ve nada.
const RADIUS_CELLS: int = 9
const FADE_RADIUS: float = 7.5
## Lo que se encoge cada cuadrito para dejar una rendija entre casillas, y lo que se levanta del suelo (m).
const CELL_INSET: float = 0.04
const LIFT: float = 0.05
## Lado de cada trozo de la rejilla (casillas). Como mucho se hace un trozo nuevo por fotograma (sesión 46: hacer los
## cuatro de golpe al entrar en el modo daba un tirón de ~50 ms; la onda de entrada tapa los que llegan un poco después).
const CHUNK: int = 16
## Grosor del borde (fracción del cuadrito) y, en las esquinas, cuánto más gruesa es la línea y en qué largo.
const LINE_WIDTH: float = 0.06
const CORNER_BOOST: float = 2.2
const CORNER_LENGTH: float = 0.16
## Panal: hexágonos por metro (a lo ancho) y cuánto se ve (0 lo apaga).
const HONEY_SCALE: float = 3.0
const HONEY_ALPHA: float = 0.0
## Onda al entrar en el modo: metros por segundo, y cuánto tiempo sin pedir la rejilla cuenta como «volver a entrar».
const WAVE_SPEED: float = 16.0
const WAVE_REENTRY_MS: int = 400

const FREE_LINE: Color = Color(1.0, 0.8, 0.3, 0.9)
const FREE_FILL: Color = Color(1.0, 0.8, 0.3, 0.07)
## Sesión 53 (César: las casillas bajo los objetos en rojo parecían seleccionadas para desmontar): la rejilla de lo ocupado
## es azul pálido; el rojo queda solo para lo marcado y el recuadro de Mayús.
const OCCUPIED_LINE: Color = Color(0.7, 0.88, 1.0, 0.7)
const OCCUPIED_FILL: Color = Color(0.7, 0.88, 1.0, 0.09)
## Casillas de lo marcado para desmontar (sesión 53, César): rojo, encima de la rejilla azul.
const MARKED_LINE: Color = Color(1.0, 0.3, 0.25, 0.95)
const MARKED_FILL: Color = Color(1.0, 0.25, 0.2, 0.3)
## Cuánto se levanta el rojo sobre el azul (m), para que no coincidan en el mismo plano.
const MARKED_LIFT: float = 0.012

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 focus;
uniform vec2 hover_cell = vec2(-99999.0);
uniform float fade_radius = 6.5;
uniform float line_width = 0.06;
uniform float corner_boost = 2.2;
uniform float corner_length = 0.16;
uniform float honey_scale = 3.0;
uniform float honey_alpha = 0.18;
uniform float wave_age = 99.0;
uniform float wave_speed = 16.0;
uniform float place_age = 99.0;
uniform vec4 line_color : source_color = vec4(1.0, 0.8, 0.3, 0.9);
uniform vec4 fill_color : source_color = vec4(1.0, 0.8, 0.3, 0.07);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// UV2 = centro de la casilla: las que quedan fuera del círculo se aplastan en un punto y no se pintan (los trozos
	// cubren más que el círculo y, si no, la tarjeta pintaría casillas invisibles).
	bool is_hover = distance(UV2, hover_cell + vec2(0.5)) < 0.1;
	if (!is_hover && distance(UV2, focus.xz) > fade_radius + 0.8) {
		VERTEX = vec3(0.0);
		world_pos = vec3(0.0);
	}
}

// Distancia al borde del hexágono más cercano de una trama de panal de lado ~0,58 (centros a 1 de distancia).
float honey_edge(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return 0.5 - max(dot(q, vec2(0.5, 0.8660254)), q.x);
}

// Anillo de ancho `width` a la distancia `radius`.
float ring(float dist, float radius, float width) {
	return 1.0 - smoothstep(0.0, width, abs(dist - radius));
}

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	// Cuadro entero con las esquinas más gruesas: cada lado engorda cerca de sus dos puntas.
	float wide_x = line_width * mix(1.0, corner_boost, 1.0 - smoothstep(corner_length, corner_length + 0.03, e.y));
	float wide_y = line_width * mix(1.0, corner_boost, 1.0 - smoothstep(corner_length, corner_length + 0.03, e.x));
	float near_x = 1.0 - smoothstep(wide_x, wide_x + 0.03, e.x);
	float near_y = 1.0 - smoothstep(wide_y, wide_y + 0.03, e.y);
	float full = max(near_x, near_y);
	// Casilla bajo la cruz: relleno más fuerte y borde que late.
	float hover = all(equal(floor(world_pos.xz), hover_cell)) ? 1.0 : 0.0;
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	float line = full * mix(1.0, 0.7 + 0.3 * pulse, hover);
	// Panal tenue dentro de la casilla, en coordenadas del mundo (sigue de una casilla a la vecina). Línea con fwidth para
	// que de lejos no tiemble.
	float honey = 0.0;
	if (honey_alpha > 0.0) {
		vec2 hp = world_pos.xz * honey_scale;
		float hw = max(0.05, fwidth(hp.x) * 1.5);
		honey = (1.0 - smoothstep(0.0, hw, honey_edge(hp))) * (1.0 - full);
	}
	vec4 fill = fill_color;
	fill.a *= 1.0 + hover * (1.5 + 2.0 * pulse);
	fill.a += honey * honey_alpha * (1.0 + hover);
	vec4 c = mix(fill, line_color, line);

	float dist = distance(world_pos.xz, focus.xz);
	float fade = max(1.0 - smoothstep(fade_radius * 0.45, fade_radius, dist), hover * 0.85);
	// Onda de entrada: enciende lo que ya ha pasado y deja un anillo brillante que se apaga al llegar al borde.
	float radius = wave_age * wave_speed;
	float reveal = 1.0 - smoothstep(radius - 0.6, radius, dist);
	float glow = ring(dist, radius, 0.9) * (1.0 - smoothstep(fade_radius * 0.6, fade_radius, radius));
	// Onda pequeña al poner o quitar algo, desde la casilla apuntada.
	float place_radius = place_age * 6.0;
	float aim_dist = distance(world_pos.xz, hover_cell + vec2(0.5));
	glow += ring(aim_dist, place_radius, 0.6) * (1.0 - smoothstep(1.0, 3.0, place_radius));
	glow = clamp(glow, 0.0, 1.0);

	float alpha = clamp(c.a + line_color.a * 0.7 * glow, 0.0, 1.0) * fade * reveal;
	// Lo casi transparente no se pinta: la rejilla cubre mucha pantalla y mezclarlo cuesta (sesión 46: con ella los fps
	// bajaban de 144 a 136 y sin ella no).
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = mix(c.rgb, vec3(1.0, 0.95, 0.8), glow * 0.6);
	ALPHA = alpha;
}
"""

var _material: ShaderMaterial
## Casillas marcadas para desmontar: una malla pequeña aparte con el mismo shader en rojo (no obliga a rehacer los trozos).
var _marked_material: ShaderMaterial
var _marked_piece: MeshInstance3D
var _mode: Mode = Mode.FREE
var _wave_age: float = 99.0
var _place_age: float = 99.0
var _last_update_ms: int = -100000
var _island: IslandState = null
## Trozos hechos (índice del trozo → su malla) y los que hay que rehacer la próxima vez que se vean.
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _dirty_chunks: Dictionary[Vector2i, bool] = {}
## Si cada casilla de los trozos hechos se marca o no (para saber si un cambio de la naturaleza la cambia).
var _marked: Dictionary[Vector2i, bool] = {}
## Trozos que se ven ahora (solo se cambia la visibilidad de los que entran o salen: tocarla en cada fotograma cuesta).
var _shown: Dictionary[Vector2i, bool] = {}
## Altura de cada casilla, calculada una vez (el terreno no cambia mientras se juega).
var _height_cache: Dictionary[Vector2i, float] = {}


func _init(mode: Mode = Mode.FREE) -> void:
	_mode = mode
	name = "BuildGridOverlay"
	top_level = true   # se coloca en coordenadas del mundo
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("fade_radius", FADE_RADIUS)
	_material.set_shader_parameter("line_width", LINE_WIDTH)
	_material.set_shader_parameter("corner_boost", CORNER_BOOST)
	_material.set_shader_parameter("corner_length", CORNER_LENGTH)
	_material.set_shader_parameter("honey_scale", HONEY_SCALE)
	_material.set_shader_parameter("honey_alpha", HONEY_ALPHA)
	_material.set_shader_parameter("wave_speed", WAVE_SPEED)
	_material.set_shader_parameter("line_color", FREE_LINE if mode == Mode.FREE else OCCUPIED_LINE)
	_material.set_shader_parameter("fill_color", FREE_FILL if mode == Mode.FREE else OCCUPIED_FILL)
	_marked_material = ShaderMaterial.new()
	_marked_material.shader = shader
	_marked_material.render_priority = 1
	for param: StringName in [&"fade_radius", &"line_width", &"corner_boost", &"corner_length", &"honey_scale", &"honey_alpha", &"wave_speed"]:
		_marked_material.set_shader_parameter(param, _material.get_shader_parameter(param))
	_marked_material.set_shader_parameter("line_color", MARKED_LINE)
	_marked_material.set_shader_parameter("fill_color", MARKED_FILL)
	_marked_piece = MeshInstance3D.new()
	_marked_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marked_piece.material_override = _marked_material
	_marked_piece.visible = false
	add_child.call_deferred(_marked_piece)


## Muestra la rejilla alrededor del punto `point` (mundo; la cámara de Mira) de la isla `island`. Quita la casilla
## apuntada: si en este fotograma se apunta al suelo, llamar después a `set_aim`.
func update_around(island: IslandState, point: Vector3) -> void:
	var started: int = Time.get_ticks_usec()
	_update_around(island, point)
	PerfProbe.add(&"rejilla", Time.get_ticks_usec() - started)   # medidor temporal (sesión 46)


func _update_around(island: IslandState, point: Vector3) -> void:
	if not ENABLED:
		visible = false
		return
	var cell: Vector2i = GridMath.world_to_cell(point)
	# Si hacía un rato que nadie pedía la rejilla (se acaba de entrar en el modo), la onda sale de nuevo desde la cruz.
	var now: int = Time.get_ticks_msec()
	var delta: float = get_process_delta_time()
	if now - _last_update_ms > WAVE_REENTRY_MS:
		_wave_age = 0.0
	else:
		_wave_age += delta
	_place_age += delta
	_last_update_ms = now
	if island != _island:
		_watch(island)
	# Trozos que toca el círculo: se hacen o rehacen si hace falta, y solo esos se ven.
	var low: Vector2i = _chunk_of(cell - Vector2i(RADIUS_CELLS, RADIUS_CELLS))
	var high: Vector2i = _chunk_of(cell + Vector2i(RADIUS_CELLS, RADIUS_CELLS))
	var wanted: Dictionary[Vector2i, bool] = {}
	var built: bool = false
	for cy: int in range(low.y, high.y + 1):
		for cx: int in range(low.x, high.x + 1):
			var key := Vector2i(cx, cy)
			if (not _chunks.has(key) or _dirty_chunks.has(key)) and not built:
				_build_chunk(key)
				built = true
			if not _chunks.has(key):
				continue   # se hace en otro fotograma
			wanted[key] = true
			if not _shown.has(key):
				_chunks[key].visible = true
	for key: Vector2i in _shown:
		if not wanted.has(key) and _chunks.has(key):
			_chunks[key].visible = false
	_shown = wanted
	_set_both("focus", point)
	_set_both("hover_cell", Vector2(-99999.0, -99999.0))
	_set_both("wave_age", _wave_age)
	_set_both("place_age", _place_age)
	visible = true


## La casilla que se apunta (late y de ahí salen las ondas pequeñas). Llamar después de `update_around`.
func set_aim(point: Vector3) -> void:
	_set_both("hover_cell", Vector2(GridMath.world_to_cell(point)))


## Pone un parámetro del shader en la rejilla normal y en la de lo marcado.
func _set_both(param: StringName, value: Variant) -> void:
	_material.set_shader_parameter(param, value)
	_marked_material.set_shader_parameter(param, value)


## Casillas que se pintan en rojo (lo marcado para desmontar); lista vacía las quita. Es una malla pequeña, se rehace entera.
func set_marked_cells(island: IslandState, cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		_marked_piece.mesh = null
		_marked_piece.visible = false
		return
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var centers := PackedVector2Array()
	for cell: Vector2i in cells:
		_add_quad(vertices, uvs, cell, _cell_height(island, cell) + MARKED_LIFT)
		var center := Vector2(cell.x + 0.5, cell.y + 0.5)
		for _i: int in 6:
			centers.append(center)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = centers
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_marked_piece.mesh = array_mesh
	_marked_piece.visible = true


func _chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK))


## Empieza con otra isla: borra los trozos y escucha sus avisos.
func _watch(island: IslandState) -> void:
	if _island != null and is_instance_valid(_island):
		if _island.building_placed.is_connected(_on_building_changed):
			_island.building_placed.disconnect(_on_building_changed)
		if _island.building_removed.is_connected(_on_building_changed):
			_island.building_removed.disconnect(_on_building_changed)
		if _island.nature_changed.is_connected(_on_nature_changed):
			_island.nature_changed.disconnect(_on_nature_changed)
	for key: Vector2i in _chunks:
		_chunks[key].queue_free()
	_chunks.clear()
	_shown.clear()
	_dirty_chunks.clear()
	_marked.clear()
	_height_cache.clear()
	_island = island
	island.building_placed.connect(_on_building_changed)
	island.building_removed.connect(_on_building_changed)
	island.nature_changed.connect(_on_nature_changed)


## Se puso o se quitó una construcción: se rehacen los trozos que puede tocar (su caja, con una casilla de margen).
func _on_building_changed(building: PlacedBuilding) -> void:
	_place_age = 0.0   # onda pequeña desde la cruz
	var reach: int = maxi(building.data.size.x, building.data.size.y) + 1
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		_dirty_chunks[_chunk_of(building.origin + corner * reach)] = true


## Cambió la naturaleza de una casilla: solo importa si pasa de marcada a no marcada o al revés (crecer no cambia nada).
func _on_nature_changed(cell: Vector2i) -> void:
	if not _marked.has(cell):
		return
	if _wants(_island, cell) != _marked[cell]:
		_dirty_chunks[_chunk_of(cell)] = true


func _wants(island: IslandState, cell: Vector2i) -> bool:
	if _mode == Mode.FREE:
		return island.is_cell_free_to_build(cell)
	return island.get_at(cell) != null


func _build_chunk(key: Vector2i) -> void:
	_dirty_chunks.erase(key)
	var piece: MeshInstance3D = _chunks.get(key, null)
	if piece == null:
		piece = MeshInstance3D.new()
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.material_override = _material
		piece.visible = false
		add_child(piece)
		_chunks[key] = piece
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var centers := PackedVector2Array()
	for y: int in range(key.y * CHUNK, (key.y + 1) * CHUNK):
		for x: int in range(key.x * CHUNK, (key.x + 1) * CHUNK):
			var cell := Vector2i(x, y)
			var wanted: bool = _wants(_island, cell)
			_marked[cell] = wanted
			if wanted:
				_add_quad(vertices, uvs, cell, _cell_height(_island, cell))
				var center := Vector2(cell.x + 0.5, cell.y + 0.5)
				for _i: int in 6:
					centers.append(center)
	if vertices.is_empty():
		piece.mesh = null
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = centers
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	piece.mesh = array_mesh


## Altura del cuadrito: la de lo que se construiría ahí, pero nunca por debajo del suelo de verdad (en el suelo natural
## casi plano puede estar hasta ~12 cm por encima).
func _cell_height(island: IslandState, cell: Vector2i) -> float:
	if _height_cache.has(cell):
		return _height_cache[cell]
	var y: float = island.build_height(cell)
	if island.layout != null:
		# Centro y dos esquinas opuestas (sesión 46: con cinco puntos, hacer un trozo costaba el doble).
		for spot: Vector2 in [Vector2(0.15, 0.15), Vector2(0.85, 0.85), Vector2(0.5, 0.5)]:
			y = maxf(y, island.layout.terrain_height(cell.x + spot.x, cell.y + spot.y))
	_height_cache[cell] = y + LIFT
	return y + LIFT


func _add_quad(vertices: PackedVector3Array, uvs: PackedVector2Array, cell: Vector2i, y: float) -> void:
	var x0: float = cell.x + CELL_INSET
	var x1: float = cell.x + 1.0 - CELL_INSET
	var z0: float = cell.y + CELL_INSET
	var z1: float = cell.y + 1.0 - CELL_INSET
	vertices.append_array(PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1),
			Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]))
	uvs.append_array(PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
			Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]))
