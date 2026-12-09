class_name BuildGridOverlay
extends MeshInstance3D
## Rejilla traslúcida de casillas (sesión 44, César: «malla traslúcida de casillas libres», D-355). En el modo construir
## marca con un cuadro ámbar fino las casillas libres donde se puede construir, y en el modo desmontar marca en rojo suave
## las casillas ocupadas, solo en un círculo alrededor de donde se apunta y desvaneciéndose hacia el borde.
## Es un solo `ArrayMesh` de cuadritos (uno por casilla) que se rehace al cambiar la casilla apuntada y cada
## REFRESH_TIME segundos (por si se construye o se quita algo); el shader dibuja el borde y el relleno de cada cuadrito.
## Lo crean `BuildController` (modo FREE) y `DismantleController` (modo OCCUPIED), que le pasan la isla y el punto apuntado.
## Dónde tocar: las constantes de abajo (alcance, grosor de línea, colores).

enum Mode { FREE, OCCUPIED }

## Casillas alrededor de la apuntada que se miran (un círculo) y metros a los que ya no se ve nada.
const RADIUS_CELLS: int = 7
const FADE_RADIUS: float = 6.5
## Lo que se encoge cada cuadrito para dejar una rendija entre casillas, y lo que se levanta del suelo (m).
const CELL_INSET: float = 0.04
const LIFT: float = 0.05
## Cada cuántos segundos se rehace como seguro aunque no cambie nada visible: normalmente solo se rehace al cambiar la
## casilla apuntada o el número de construcciones y de cosas de la naturaleza (sesión 44: rehacerla cada 0,3 s bajaba los
## fps de 144 a ~130).
const REFRESH_TIME: float = 1.5
## Grosor del borde (fracción del cuadrito).
const LINE_WIDTH: float = 0.07

const FREE_LINE: Color = Color(1.0, 0.8, 0.3, 0.9)
const FREE_FILL: Color = Color(1.0, 0.8, 0.3, 0.07)
const OCCUPIED_LINE: Color = Color(1.0, 0.4, 0.3, 0.75)
const OCCUPIED_FILL: Color = Color(1.0, 0.3, 0.25, 0.12)

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 focus;
uniform float fade_radius = 6.5;
uniform float line_width = 0.07;
uniform vec4 line_color : source_color = vec4(1.0, 0.8, 0.3, 0.9);
uniform vec4 fill_color : source_color = vec4(1.0, 0.8, 0.3, 0.07);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 edge_distance = min(UV, 1.0 - UV);
	float edge = min(edge_distance.x, edge_distance.y);
	float line = 1.0 - smoothstep(line_width, line_width + 0.05, edge);
	float fade = 1.0 - smoothstep(fade_radius * 0.5, fade_radius, distance(world_pos.xz, focus.xz));
	vec4 c = mix(fill_color, line_color, line);
	ALBEDO = c.rgb;
	ALPHA = c.a * fade;
}
"""

var _material: ShaderMaterial
var _mode: Mode = Mode.FREE
var _last_cell: Vector2i = Vector2i(2147483647, 2147483647)
var _last_signature: int = -1
var _age: float = 0.0
## Altura de cada casilla, calculada una vez (el terreno no cambia mientras se juega).
var _height_cache: Dictionary[Vector2i, float] = {}
var _cache_layout: IslandLayout = null
var _array_mesh: ArrayMesh = ArrayMesh.new()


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
	_material.set_shader_parameter("line_color", FREE_LINE if mode == Mode.FREE else OCCUPIED_LINE)
	_material.set_shader_parameter("fill_color", FREE_FILL if mode == Mode.FREE else OCCUPIED_FILL)
	material_override = _material


## Muestra la rejilla alrededor del punto `point` (mundo) de la isla `island`.
func update_around(island: IslandState, point: Vector3) -> void:
	var cell: Vector2i = GridMath.world_to_cell(point)
	_age += get_process_delta_time()
	# Algo cambia en la isla si cambia cuánta cosa hay (construcciones y naturaleza): bastan esos dos números.
	var signature: int = island.buildings.size() * 100003 + island.nature.size()
	if cell != _last_cell or signature != _last_signature or _age >= REFRESH_TIME:
		_last_cell = cell
		_last_signature = signature
		_age = 0.0
		_rebuild(island, cell)
	_material.set_shader_parameter("focus", point)
	visible = mesh != null


func _rebuild(island: IslandState, center: Vector2i) -> void:
	if island.layout != _cache_layout:
		_cache_layout = island.layout
		_height_cache.clear()
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for dy: int in range(-RADIUS_CELLS, RADIUS_CELLS + 1):
		for dx: int in range(-RADIUS_CELLS, RADIUS_CELLS + 1):
			if dx * dx + dy * dy > RADIUS_CELLS * RADIUS_CELLS:
				continue
			var cell: Vector2i = center + Vector2i(dx, dy)
			var wanted: bool = false
			if _mode == Mode.FREE:
				wanted = island.is_cell_free_to_build(cell)
			else:
				wanted = island.get_at(cell) != null
			if not wanted:
				continue
			_add_quad(vertices, uvs, cell, _cell_height(island, cell))
	_array_mesh.clear_surfaces()
	if vertices.is_empty():
		mesh = null
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = _array_mesh


## Altura del cuadrito: la de lo que se construiría ahí, pero nunca por debajo del suelo de verdad (en el suelo natural
## casi plano puede estar hasta ~12 cm por encima).
func _cell_height(island: IslandState, cell: Vector2i) -> float:
	if _height_cache.has(cell):
		return _height_cache[cell]
	var y: float = island.build_height(cell)
	if island.layout != null:
		for spot: Vector2 in [Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9), Vector2(0.5, 0.5)]:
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
