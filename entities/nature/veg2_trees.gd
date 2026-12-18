class_name Veg2Trees
extends RefCounted
## Vegetación 2.0 (sesión 64): roble, pino y palmera hechos por código (mallas generadas una vez y compartidas por todos los
## árboles). Salió del laboratorio `dev/vegetacion_lab.gd` (sesión 63). Las hojas del roble y del pino son racimos que miran a
## la cámara sobre un núcleo sólido; la palmera lleva frondas de geometría real. El relieve de las hojas se hace en la malla
## (`geo_bulge` de `veg2_leaf.gdshader`) y no escribiendo la profundidad por píxel: así cuesta unos 4 ms menos con 1.000 árboles.
## Uso: `Veg2Trees.add_to(visual, letra_de_especie, variante, semilla_de_casilla, con_dátiles)`. Solo árboles maduros; los
## tocones, brotes y jóvenes siguen saliendo de `nature.glb`. Se activa con la opción «Vegetación 2.0» (`Settings.veg2_trees`).
## Dónde tocar: las constantes de abajo y las de cada especie (PINE_*, PALM_*); el aspecto de las hojas, en `veg2_leaf.gdshader`.

const LEAF_SHADER: Shader = preload("res://entities/nature/veg2_leaf.gdshader")
const CORE_SHADER: Shader = preload("res://entities/nature/veg2_core.gdshader")
const TRUNK_SHADER: Shader = preload("res://entities/nature/veg2_trunk.gdshader")
const FROND_SHADER: Shader = preload("res://entities/nature/veg2_frond.gdshader")

const CLUMPS_PER_TREE: int = 44
const LOBES_PER_TREE: int = 5
## Racimos de hojas en la superficie de cada lóbulo del roble (el volumen lo da el núcleo sólido).
const HYBRID_CLUMPS_PER_LOBE: int = 20
const CANOPY_CENTER: Vector3 = Vector3(0.0, 3.1, 0.0)
const CANOPY_RADII: Vector3 = Vector3(1.9, 1.35, 1.9)
const MAX_CLUMP_SIZE: float = 2.0
const LEAF_TEX_SIZE: int = 512
const LEAF_STAMPS: int = 450
const NEEDLE_STAMPS: int = 170
const OAK_SEEDS: Array[int] = [11, 23, 37]
const PINE_SEEDS: Array[int] = [5, 17]
const PALM_SEED_BASE: int = 40
const PALM_SEED_STEP: int = 7
## Versión lejana de las hojas (roble y pino): a partir de LOD_DISTANCE m se dibuja con menos racimos y algo más grandes
## (se conservan FAR_KEEP_TENTHS de cada 10). El tronco y el núcleo no cambian. La palmera no tiene versión lejana.
## Es un cambio seco, sin fundido, con la misma caja para que una empiece justo donde acaba la otra (como en `TreeView`).
const LOD_DISTANCE: float = 40.0
const FAR_KEEP_TENTHS: int = 5
const FAR_GROW: float = 1.25

static var _materials_ready: bool = false
static var _oak_leaf: ShaderMaterial
static var _oak_core: ShaderMaterial
static var _oak_trunk: StandardMaterial3D
static var _pine_leaf: ShaderMaterial
static var _pine_core: ShaderMaterial
static var _pine_trunk: StandardMaterial3D
static var _palm_trunk: ShaderMaterial
static var _palm_frond: ShaderMaterial
static var _dates: StandardMaterial3D
## Árboles ya generados, por «letra_variante» (p. ej., «a_0»): {trunk, canopy, core o extra, materiales…}.
static var _cache: Dictionary = {}


## Variantes que tiene cada especie (letra de `TreeView.MODEL_PREFIX`).
static func variant_count(letter: String) -> int:
	match letter:
		"a":
			return OAK_SEEDS.size()
		"b":
			return PINE_SEEDS.size()
		"c":
			return PALM_SHAPES.size()
	return 0


## Pone el árbol maduro nuevo en `visual`: tronco, hojas o frondas, núcleo y, si `with_dates`, los dátiles de la palmera.
## Cada pieza va en un MultiMesh de una sola copia porque los shaders leen de la instancia el tono (`INSTANCE_CUSTOM`),
## como las matas de esparto. Devuelve false si la especie o la variante no existen.
static func add_to(visual: Node3D, letter: String, variant: int, seed_value: int, with_dates: bool) -> bool:
	var tree: Dictionary = _tree(letter, variant)
	if tree.is_empty():
		return false
	# Tono de este árbol (calidez y brillo, de 0 a 1): sale de la casilla, con bits que no usan ni la variante ni el giro.
	var tone := Color(float((seed_value >> 13) % 31) / 30.0, float((seed_value >> 25) % 31) / 30.0, 0.0, 0.0)
	_add_part(visual, tree["trunk"], tree["trunk_mat"], tone, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	# Las hojas del roble y del pino no dan sombra (la dan el núcleo y el tronco); las frondas de la palmera, sí.
	var fringe_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tree.get("fringe_cast", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var near_canopy: MultiMeshInstance3D = _add_part(visual, tree["canopy"], tree["fringe_mat"], tone, fringe_shadow)
	if tree.has("canopy_far"):
		near_canopy.visibility_range_end = LOD_DISTANCE
		var far_canopy: MultiMeshInstance3D = _add_part(visual, tree["canopy_far"], tree["fringe_mat"], tone, fringe_shadow)
		far_canopy.visibility_range_begin = LOD_DISTANCE
	if tree.has("core"):
		_add_part(visual, tree["core"], tree["core_mat"], tone, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if with_dates and tree.has("extra"):
		_add_part(visual, tree["extra"], tree["extra_mat"], tone, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	return true


static func _add_part(parent: Node3D, mesh: Mesh, material: Material, tone: Color, shadow: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = 1
	multi.set_instance_transform(0, Transform3D.IDENTITY)
	multi.set_instance_custom_data(0, tone)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = shadow
	parent.add_child(instance)
	return instance


## El árbol de esa especie y variante, generado la primera vez que se pide.
static func _tree(letter: String, variant: int) -> Dictionary:
	var key: String = "%s_%d" % [letter, variant]
	if _cache.has(key):
		return _cache[key]
	if variant_count(letter) <= 0:
		return {}
	_ensure_materials()
	var tree: Dictionary = {}
	match letter:
		"a":
			tree = _make_oak(OAK_SEEDS[variant % OAK_SEEDS.size()], true)
			tree["trunk_mat"] = _oak_trunk
			tree["fringe_mat"] = _oak_leaf
			tree["core_mat"] = _oak_core
		"b":
			tree = _make_pine(PINE_SEEDS[variant % PINE_SEEDS.size()])
		"c":
			tree = _make_palm(PALM_SEED_BASE + variant * PALM_SEED_STEP, variant)
	if tree.has("canopy") and (letter == "a" or letter == "b"):
		tree["canopy_far"] = _thin_canopy(tree["canopy"])
	_cache[key] = tree
	return tree


## Copia de la copa con menos racimos y más grandes, para verla de lejos. Cada racimo son 5 vértices y 12 índices
## (4 esquinas y el centro); el tamaño va en el rojo del color de vértice.
static func _thin_canopy(source: ArrayMesh) -> ArrayMesh:
	var arrays: Array = source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uvs2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var new_verts := PackedVector3Array()
	var new_normals := PackedVector3Array()
	var new_colors := PackedColorArray()
	var new_uvs := PackedVector2Array()
	var new_uvs2 := PackedVector2Array()
	var new_indices := PackedInt32Array()
	var clump_count: int = int(verts.size() / 5.0)
	for i in clump_count:
		# Reparto parejo y sin patrón: de cada 10 racimos seguidos se quedan FAR_KEEP_TENTHS.
		if (i * 7 + 3) % 10 >= FAR_KEEP_TENTHS:
			continue
		var first: int = new_verts.size()
		for c in 5:
			var source_index: int = i * 5 + c
			var color: Color = colors[source_index]
			color.r = minf(color.r * FAR_GROW, 1.0)
			new_verts.append(verts[source_index])
			new_normals.append(normals[source_index])
			new_colors.append(color)
			new_uvs.append(uvs[source_index])
			new_uvs2.append(uvs2[source_index])
		new_indices.append_array(PackedInt32Array([first, first + 1, first + 4, first + 1, first + 2, first + 4, first + 2, first + 3, first + 4, first + 3, first, first + 4]))
	var far_arrays: Array = []
	far_arrays.resize(Mesh.ARRAY_MAX)
	far_arrays[Mesh.ARRAY_VERTEX] = new_verts
	far_arrays[Mesh.ARRAY_NORMAL] = new_normals
	far_arrays[Mesh.ARRAY_COLOR] = new_colors
	far_arrays[Mesh.ARRAY_TEX_UV] = new_uvs
	far_arrays[Mesh.ARRAY_TEX_UV2] = new_uvs2
	far_arrays[Mesh.ARRAY_INDEX] = new_indices
	var far_mesh := ArrayMesh.new()
	far_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, far_arrays)
	far_mesh.custom_aabb = source.custom_aabb
	return far_mesh


## Materiales compartidos, creados una vez. Las texturas se pintan a mano al empezar (unos instantes la primera vez).
static func _ensure_materials() -> void:
	if _materials_ready:
		return
	_materials_ready = true
	# Hojas sin escribir la profundidad por píxel (es lo caro): el relieve lo pone la malla (`geo_bulge`).
	var flat_code: String = LEAF_SHADER.code
	if not flat_code.contains("DEPTH = clip.z / clip.w;"):
		push_warning("Veg2Trees: veg2_leaf.gdshader ya no tiene la línea de profundidad; las hojas saldrán con el relieve por píxel (más caro).")
	var leaf_shader := Shader.new()
	leaf_shader.code = flat_code.replace("DEPTH = clip.z / clip.w;", "")
	_oak_leaf = ShaderMaterial.new()
	_oak_leaf.shader = leaf_shader
	_oak_leaf.set_shader_parameter(&"leaf_tex", _make_leaf_texture(7))
	_oak_leaf.set_shader_parameter(&"max_clump_size", MAX_CLUMP_SIZE)
	_oak_leaf.set_shader_parameter(&"canopy_center", CANOPY_CENTER)
	_oak_leaf.set_shader_parameter(&"canopy_radii", CANOPY_RADII)
	_oak_leaf.set_shader_parameter(&"geo_bulge", 1.0)
	_oak_core = ShaderMaterial.new()
	_oak_core.shader = CORE_SHADER
	# Pino: mismo shader, otras agujas y un verde más oscuro y azulado.
	var pine_colors: Dictionary = {
		&"leaf_deep": Color(0.04, 0.17, 0.17), &"leaf_mid": Color(0.11, 0.38, 0.22), &"leaf_light": Color(0.34, 0.60, 0.30),
	}
	_pine_leaf = ShaderMaterial.new()
	_pine_leaf.shader = leaf_shader
	_pine_leaf.set_shader_parameter(&"leaf_tex", _make_leaf_texture(21, true))
	_pine_leaf.set_shader_parameter(&"max_clump_size", MAX_CLUMP_SIZE)
	_pine_leaf.set_shader_parameter(&"canopy_center", PINE_CENTER)
	_pine_leaf.set_shader_parameter(&"canopy_radii", PINE_RADII)
	_pine_leaf.set_shader_parameter(&"bulge_amount", 0.2)
	_pine_leaf.set_shader_parameter(&"geo_bulge", 1.0)
	_pine_core = ShaderMaterial.new()
	_pine_core.shader = CORE_SHADER
	for color_key: StringName in pine_colors:
		_pine_leaf.set_shader_parameter(color_key, pine_colors[color_key])
		_pine_core.set_shader_parameter(color_key, pine_colors[color_key])
	# El núcleo del pino se asoma entre las agujas: más oscuro que el del roble para que no destaque.
	_pine_core.set_shader_parameter(&"core_dark", 0.55)
	_pine_trunk = StandardMaterial3D.new()
	_pine_trunk.albedo_color = Color(0.33, 0.22, 0.15)
	_pine_trunk.roughness = 1.0
	_pine_trunk.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Palmera: corteza procedural, fronda de geometría real y dátiles con color por vértice.
	_palm_trunk = ShaderMaterial.new()
	_palm_trunk.shader = TRUNK_SHADER
	_palm_frond = ShaderMaterial.new()
	_palm_frond.shader = FROND_SHADER
	_palm_frond.set_shader_parameter(&"frond_tex", _make_frond_texture())
	_dates = StandardMaterial3D.new()
	_dates.vertex_color_use_as_albedo = true
	_dates.roughness = 0.5
	_oak_trunk = StandardMaterial3D.new()
	_oak_trunk.albedo_color = Color(0.42, 0.29, 0.19)
	_oak_trunk.roughness = 1.0
	_oak_trunk.cull_mode = BaseMaterial3D.CULL_DISABLED


# ---------- Textura de racimo, generada a mano ----------

## Atlas 2x2 con cuatro formas de racimo distintas. Cada una: muchas hojas pequeñas con forma de elipse,
## con el borde irregular y huecos. R = tono de la hoja, G = brillo (arriba más claro), A = silueta.
static func _make_leaf_texture(seed_value: int, needles: bool = false) -> ImageTexture:
	var full: int = LEAF_TEX_SIZE * 2
	var img := Image.create_empty(full, full, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for cell in 4:
		var origin := Vector2i((cell % 2) * LEAF_TEX_SIZE, (cell >> 1) * LEAF_TEX_SIZE)
		if needles:
			_stamp_needles(img, origin, seed_value + cell * 101)
		else:
			_stamp_clump(img, origin, seed_value + cell * 101)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _stamp_clump(img: Image, origin: Vector2i, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var centre := Vector2(LEAF_TEX_SIZE, LEAF_TEX_SIZE) * 0.5
	var radius: float = LEAF_TEX_SIZE * 0.42
	# Lóbulos suaves: el contorno del racimo se ondula en vez de ser un círculo.
	var lobe_phase: float = rng.randf() * TAU
	var lobe_phase_b: float = rng.randf() * TAU
	for i in LEAF_STAMPS:
		var ang: float = rng.randf() * TAU
		var edge: float = 0.78 + 0.14 * sin(ang * 3.0 + lobe_phase) + 0.08 * sin(ang * 5.0 + lobe_phase_b)
		var dist: float = radius * edge * pow(rng.randf(), 0.6)
		# En la franja exterior se pierden hojas: huecos y bordes sueltos, no un disco macizo.
		if dist > radius * edge * 0.7 and rng.randf() < 0.35:
			continue
		var pos: Vector2 = centre + Vector2(cos(ang), sin(ang)) * dist
		var leaf_ang: float = ang + rng.randf_range(-0.9, 0.9)
		var semi_a: float = rng.randf_range(7.0, 15.0) * float(LEAF_TEX_SIZE) / 256.0
		var semi_b: float = semi_a * rng.randf_range(0.36, 0.55)
		var hue: float = rng.randf()
		var shade: float = clampf(0.5 + (centre.y - pos.y) / radius * 0.35 + rng.randf_range(-0.25, 0.25), 0.0, 1.0)
		_stamp_ellipse(img, origin, pos, semi_a, semi_b, leaf_ang, Color(hue, shade, 0.0, 1.0))


## Pega una elipse de borde suave en el atlas. El alfa baja poco a poco hacia el borde: con el filtro bilineal y el
## umbral del shader da un contorno liso. Donde se solapa con otra, mezcla los colores.
static func _stamp_ellipse(img: Image, origin: Vector2i, pos: Vector2, semi_a: float, semi_b: float, angle: float, leaf_rgb: Color) -> void:
	var leaf_cos: float = cos(angle)
	var leaf_sin: float = sin(angle)
	var x0: int = maxi(0, int(pos.x - semi_a * 1.1))
	var x1: int = mini(LEAF_TEX_SIZE - 1, int(pos.x + semi_a * 1.1))
	var y0: int = maxi(0, int(pos.y - semi_a * 1.1))
	var y1: int = mini(LEAF_TEX_SIZE - 1, int(pos.y + semi_a * 1.1))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var dx: float = px - pos.x
			var dy: float = py - pos.y
			var u: float = dx * leaf_cos + dy * leaf_sin
			var v: float = -dx * leaf_sin + dy * leaf_cos
			var d2: float = (u / semi_a) * (u / semi_a) + (v / semi_b) * (v / semi_b)
			if d2 > 1.21:
				continue
			var leaf_alpha: float = clampf((1.1 - sqrt(d2)) / 0.2, 0.0, 1.0)
			var old: Color = img.get_pixel(origin.x + px, origin.y + py)
			var rgb: Color = leaf_rgb if old.a <= 0.0 else old.lerp(leaf_rgb, leaf_alpha)
			img.set_pixel(origin.x + px, origin.y + py, Color(rgb.r, rgb.g, 0.0, maxf(old.a, leaf_alpha)))


## Racimo de agujas de pino: un abanico de agujas finas que salen del centro hacia fuera.
static func _stamp_needles(img: Image, origin: Vector2i, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var centre := Vector2(LEAF_TEX_SIZE, LEAF_TEX_SIZE) * 0.5
	var radius: float = LEAF_TEX_SIZE * 0.42
	var scale: float = float(LEAF_TEX_SIZE) / 256.0
	for i in NEEDLE_STAMPS:
		var ang: float = rng.randf() * TAU
		var start: float = radius * rng.randf_range(0.0, 0.3)
		var end_d: float = radius * rng.randf_range(0.55, 1.0)
		var length: float = maxf(end_d - start, 20.0 * scale)
		var pos: Vector2 = centre + Vector2(cos(ang), sin(ang)) * (start + length * 0.5)
		var semi_b: float = rng.randf_range(2.0, 3.2) * scale
		var shade: float = clampf(0.35 + end_d / radius * 0.5 + rng.randf_range(-0.2, 0.2), 0.0, 1.0)
		_stamp_ellipse(img, origin, pos, length * 0.5, semi_b, ang + rng.randf_range(-0.12, 0.12), Color(rng.randf(), shade, 0.0, 1.0))


# ---------- Roble nuevo generado por script ----------

## Devuelve {trunk, canopy, proxy}: tronco con ramas, copa de racimos y bolas de sombra (solo para las sombras).
## La copa no es una bola: son varios lóbulos redondeados, y cada racimo se sombrea según su lóbulo y la copa entera.
static func _make_oak(seed_value: int, hybrid: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk_tool := SurfaceTool.new()
	trunk_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_index: int = 0
	var bend := Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
	var p0 := Vector3.ZERO
	var p1 := Vector3(0.0, 0.7, 0.0) + bend * 0.4
	var p2 := Vector3(0.0, 1.4, 0.0) + bend * 0.8
	var p3 := Vector3(0.0, 2.1, 0.0) + bend
	base_index = _add_tube(trunk_tool, base_index, p0, p1, 0.30, 0.2, 8)
	base_index = _add_tube(trunk_tool, base_index, p1, p2, 0.2, 0.16, 8)
	base_index = _add_tube(trunk_tool, base_index, p2, p3, 0.16, 0.12, 8)

	# Lóbulos: masas redondeadas de la copa (cada una con su radio).
	var lobe_centres: Array[Vector3] = []
	var lobe_radii: Array[float] = []
	var branch_tips: Array[Vector3] = []
	for l in LOBES_PER_TREE:
		var lobe_dir := Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 0.7), rng.randfn(0.0, 1.0)).normalized()
		var lobe_rel: Vector3 = lobe_dir * CANOPY_RADII * rng.randf_range(0.35, 0.6)
		lobe_centres.append(CANOPY_CENTER + lobe_rel)
		lobe_radii.append(rng.randf_range(0.85, 1.15))
		var tip: Vector3 = CANOPY_CENTER + lobe_rel * 0.6
		branch_tips.append(tip)
		base_index = _add_tube(trunk_tool, base_index, p3, tip, 0.08, 0.03, 6)

	# Descriptores de los racimos: primero los que tapan el extremo de cada rama, luego el resto de la copa.
	var clumps: Array[Dictionary] = []
	var placed: Array[Vector3] = []
	for l in LOBES_PER_TREE:
		var tip: Vector3 = branch_tips[l]
		var tip_dir: Vector3 = (tip - CANOPY_CENTER).normalized()
		var cover: Vector3 = tip + tip_dir * 0.3
		clumps.append(_clump_data(cover, 0.85, tip_dir, 0.35, rng))
		placed.append(cover)
	# Variante C: puntos repartidos por igual sobre la superficie de cada lóbulo (espiral de Fibonacci con giro al azar),
	# para que el núcleo quede cubierto por todos lados y no solo por donde cayó el azar.
	var hybrid_lobes: Array[int] = []
	var hybrid_dirs: Array[Vector3] = []
	if hybrid:
		for l in LOBES_PER_TREE:
			var spin := Basis(Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)).normalized(), rng.randf() * TAU)
			for k in HYBRID_CLUMPS_PER_LOBE:
				var yy: float = 1.0 - 2.0 * (float(k) + 0.5) / float(HYBRID_CLUMPS_PER_LOBE)
				var rr: float = sqrt(maxf(1.0 - yy * yy, 0.0))
				var az: float = float(k) * 2.399963
				hybrid_lobes.append(l)
				hybrid_dirs.append(spin * Vector3(cos(az) * rr, yy, sin(az) * rr))
	var clump_total: int = hybrid_lobes.size() if hybrid else CLUMPS_PER_TREE
	for i in clump_total:
		var lobe: int = hybrid_lobes[i] if hybrid else rng.randi() % LOBES_PER_TREE
		var lobe_centre: Vector3 = lobe_centres[lobe]
		var lobe_radius: float = lobe_radii[lobe]
		var dir: Vector3 = hybrid_dirs[i] if hybrid else Vector3(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)).normalized()
		var shell: float = rng.randf_range(0.92, 1.05) if hybrid else pow(rng.randf(), 0.4)
		var centre: Vector3 = lobe_centre + dir * lobe_radius * shell
		if centre.y < 1.9 and not hybrid:
			centre.y = 1.9 + (1.9 - centre.y) * 0.3
		if hybrid:
			var buried: bool = false
			for other in LOBES_PER_TREE:
				if other != lobe and centre.distance_to(lobe_centres[other]) < lobe_radii[other] * 0.8:
					buried = true
			if buried:
				continue
		var unit: Vector3 = (centre - CANOPY_CENTER) / CANOPY_RADII
		var outer: float = clampf(unit.length(), 0.0, 1.0)
		# Racimos pequeños fuera (silueta rica) y grandes dentro (relleno).
		var size: float = rng.randf_range(0.7, 1.1) if hybrid else lerpf(rng.randf_range(0.8, 1.3), rng.randf_range(0.5, 0.85), outer)
		# Ningún racimo flota suelto: si queda lejos de todos los demás, se acerca al más cercano hasta rozarlo.
		var nearest: Vector3 = placed[0]
		for other in placed:
			if other.distance_to(centre) < nearest.distance_to(centre):
				nearest = other
		var reach: float = size * 1.1
		if nearest.distance_to(centre) > reach:
			centre = nearest + (centre - nearest).normalized() * reach
		placed.append(centre)
		clumps.append(_clump_data(centre, size, dir, shell, rng))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uvs2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var corner_uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0.5, 0.5)]
	for clump in clumps:
		var first: int = verts.size()
		for c in 5:
			verts.append(clump["centre"])
			normals.append(clump["normal"])
			colors.append(clump["color"])
			uvs.append(corner_uvs[c])
			uvs2.append(clump["cell"])
		# 5 vértices (4 esquinas y el centro) y 4 triángulos: el centro puede adelantarse sin escribir profundidad (modo «en la malla»).
		indices.append_array(PackedInt32Array([first, first + 1, first + 4, first + 1, first + 2, first + 4, first + 2, first + 3, first + 4, first + 3, first, first + 4]))

	var canopy := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_INDEX] = indices
	canopy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var margin: float = MAX_CLUMP_SIZE
	canopy.custom_aabb = AABB(CANOPY_CENTER - CANOPY_RADII - Vector3.ONE * margin, (CANOPY_RADII + Vector3.ONE * margin) * 2.0)

	var trunk: ArrayMesh = trunk_tool.commit()

	# Sombra: una bola por lóbulo, algo más pequeña que él, para que la sombra en el suelo tampoco sea un óvalo perfecto.
	var proxy := ArrayMesh.new()
	for l in LOBES_PER_TREE:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 10
		sphere.rings = 5
		var sphere_arrays: Array = sphere.get_mesh_arrays()
		var sphere_verts: PackedVector3Array = sphere_arrays[Mesh.ARRAY_VERTEX]
		for i in sphere_verts.size():
			sphere_verts[i] = lobe_centres[l] + sphere_verts[i] * lobe_radii[l] * 1.1
		sphere_arrays[Mesh.ARRAY_VERTEX] = sphere_verts
		proxy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere_arrays)
	var result: Dictionary = {"trunk": trunk, "canopy": canopy, "proxy": proxy}
	if hybrid:
		result["core"] = _make_core(lobe_centres, lobe_radii, rng)
	return result


## Núcleo sólido: una masa redondeada por lóbulo, con la superficie algo irregular y más plana por debajo.
## Las normales son «de bola» (lóbulo y copa mezclados), así que el sombreado sale suave y sin facetas.
static func _make_core(lobe_centres: Array[Vector3], lobe_radii: Array[float], rng: RandomNumberGenerator) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for l in lobe_centres.size():
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 16
		sphere.rings = 8
		var sphere_arrays: Array = sphere.get_mesh_arrays()
		var sphere_verts: PackedVector3Array = sphere_arrays[Mesh.ARRAY_VERTEX]
		var sphere_indices: PackedInt32Array = sphere_arrays[Mesh.ARRAY_INDEX]
		var phase_a: float = rng.randf() * TAU
		var phase_b: float = rng.randf() * TAU
		var phase_c: float = rng.randf() * TAU
		var offset: int = verts.size()
		for v in sphere_verts:
			var dir: Vector3 = v.normalized()
			var bump: float = 1.0 + 0.12 * sin(dir.x * 3.1 + phase_a) * sin(dir.y * 3.7 + phase_b) + 0.08 * sin(dir.z * 5.3 + phase_c)
			var local: Vector3 = dir * bump * lobe_radii[l] * 0.7
			if local.y < 0.0:
				local.y *= 0.6
			var pos: Vector3 = lobe_centres[l] + local
			var canopy_dir: Vector3 = ((pos - CANOPY_CENTER) / CANOPY_RADII).normalized()
			verts.append(pos)
			normals.append((dir * 0.55 + canopy_dir * 0.45 + Vector3.UP * 0.1).normalized())
			colors.append(Color(0.0, 0.0, 0.0, clampf(((pos.y - CANOPY_CENTER.y) / CANOPY_RADII.y) * 0.5 + 0.5, 0.0, 1.0)))
		for idx in sphere_indices:
			indices.append(idx + offset)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var core := ArrayMesh.new()
	core.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return core


# ---------- Pino nuevo generado por script ----------

const PINE_HEIGHT: float = 5.1
const PINE_TIERS: int = 7
const PINE_CENTER: Vector3 = Vector3(0.0, 3.0, 0.0)
const PINE_RADII: Vector3 = Vector3(1.4, 2.1, 1.4)

## Pino: tronco recto y varios pisos de copa, cada piso con su núcleo sólido (cúpula achatada) y una corona de
## racimos de agujas por fuera. Devuelve {trunk, canopy, core}.
static func _make_pine(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk_tool := SurfaceTool.new()
	trunk_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_index: int = 0
	var lean := Vector3(rng.randf_range(-0.1, 0.1), 0.0, rng.randf_range(-0.1, 0.1))
	var rings: Array[Vector3] = []
	for k in 5:
		rings.append(Vector3(0.0, PINE_HEIGHT * float(k) / 4.0, 0.0) + lean * float(k) / 4.0)
	var trunk_radii: Array[float] = [0.26, 0.19, 0.14, 0.09, 0.04]
	for k in 4:
		base_index = _add_tube(trunk_tool, base_index, rings[k], rings[k + 1], trunk_radii[k], trunk_radii[k + 1], 8)

	var clumps: Array[Dictionary] = []
	var core_verts := PackedVector3Array()
	var core_normals := PackedVector3Array()
	var core_colors := PackedColorArray()
	var core_indices := PackedInt32Array()
	for tier in PINE_TIERS:
		var t: float = float(tier) / float(PINE_TIERS - 1)
		var radius: float = lerpf(1.35, 0.4, pow(t, 0.9)) * rng.randf_range(0.92, 1.08)
		var y: float = lerpf(1.5, 4.5, t)
		var half_height: float = lerpf(0.55, 0.38, t)
		var turn: float = rng.randf() * TAU
		# Núcleo del piso: cúpula achatada, más plana por debajo y con la superficie algo irregular.
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 14
		sphere.rings = 7
		var sphere_arrays: Array = sphere.get_mesh_arrays()
		var sphere_verts: PackedVector3Array = sphere_arrays[Mesh.ARRAY_VERTEX]
		var sphere_indices: PackedInt32Array = sphere_arrays[Mesh.ARRAY_INDEX]
		var offset: int = core_verts.size()
		var phase: float = rng.randf() * TAU
		for v in sphere_verts:
			var dir: Vector3 = v.normalized()
			var bump: float = 1.0 + 0.1 * sin(dir.x * 4.0 + phase) * sin(dir.z * 4.0 + phase * 1.7)
			var core_scale: float = lerpf(0.7, 0.5, t)
			var local := Vector3(dir.x * radius * core_scale, dir.y * half_height * core_scale / 0.8, dir.z * radius * core_scale) * bump
			if local.y < 0.0:
				local.y *= 0.5
			var pos := Vector3(0.0, y, 0.0) + local
			var outward := Vector3(dir.x, 0.0, dir.z).normalized() if absf(dir.y) < 0.99 else Vector3.UP
			core_verts.append(pos)
			core_normals.append((dir * 0.5 + outward * 0.4 + Vector3.UP * 0.1).normalized())
			core_colors.append(Color(0.0, 0.0, 0.0, clampf(pos.y / PINE_HEIGHT, 0.0, 1.0)))
		for idx in sphere_indices:
			core_indices.append(idx + offset)
		# Corona exterior de racimos de agujas, más una interior sobre la ladera y otra por debajo.
		var ring_count: int = maxi(7, int(round(radius * 11.0)))
		var clump_size: float = maxf(0.55, radius * 0.5)
		for k in ring_count:
			var phi: float = turn + TAU * (float(k) + rng.randf_range(-0.15, 0.15)) / float(ring_count)
			var out := Vector3(cos(phi), 0.0, sin(phi))
			var rim: Vector3 = out * radius * 0.92 + Vector3(0.0, y - 0.1 - half_height * 0.2, 0.0)
			clumps.append(_clump_data(rim, clump_size * rng.randf_range(0.9, 1.15), (out * 0.8 + Vector3.DOWN * 0.1).normalized(), 0.9, rng, PINE_CENTER, PINE_RADII))
			if k % 2 == 0 or t > 0.4:
				var top: Vector3 = out * radius * 0.5 + Vector3(0.0, y + half_height * 0.55, 0.0)
				clumps.append(_clump_data(top, clump_size * 0.9, (out * 0.4 + Vector3.UP * 0.8).normalized(), 0.9, rng, PINE_CENTER, PINE_RADII))
			if k % 2 == 1:
				# Racimo a media ladera por el lado de abajo: tapa el hueco entre un piso y el siguiente.
				var mid: Vector3 = out * radius * 0.78 + Vector3(0.0, y - half_height * 0.45, 0.0)
				clumps.append(_clump_data(mid, clump_size * 0.95, out, 0.85, rng, PINE_CENTER, PINE_RADII))
			if k % 2 == 1 and t <= 0.4:
				var under: Vector3 = out * radius * 0.55 + Vector3(0.0, y - half_height * 0.8, 0.0)
				clumps.append(_clump_data(under, clump_size * 0.85, (out * 0.5 + Vector3.DOWN * 0.6).normalized(), 0.8, rng, PINE_CENTER, PINE_RADII))
		# Un racimo sobre el centro de cada piso: tapa la parte alta del núcleo, que se veía pelada.
		clumps.append(_clump_data(Vector3(0.0, y + half_height * 0.75, 0.0), maxf(0.55, radius * 0.6), Vector3.UP, 0.9, rng, PINE_CENTER, PINE_RADII))
	# Penacho de la punta.
	for k in 5:
		var phi: float = TAU * float(k) / 5.0
		var tuft: Vector3 = Vector3(cos(phi) * 0.15, PINE_HEIGHT - 0.4, sin(phi) * 0.15)
		clumps.append(_clump_data(tuft, 0.55, Vector3.UP, 0.9, rng, PINE_CENTER, PINE_RADII))
	clumps.append(_clump_data(Vector3(0.0, PINE_HEIGHT - 0.1, 0.0), 0.55, Vector3.UP, 0.9, rng, PINE_CENTER, PINE_RADII))

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uvs2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var corner_uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0.5, 0.5)]
	for clump in clumps:
		var first: int = verts.size()
		for c in 5:
			verts.append(clump["centre"])
			normals.append(clump["normal"])
			colors.append(clump["color"])
			uvs.append(corner_uvs[c])
			uvs2.append(clump["cell"])
		# 5 vértices (4 esquinas y el centro) y 4 triángulos: el centro puede adelantarse sin escribir profundidad (modo «en la malla»).
		indices.append_array(PackedInt32Array([first, first + 1, first + 4, first + 1, first + 2, first + 4, first + 2, first + 3, first + 4, first + 3, first, first + 4]))
	var canopy := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_INDEX] = indices
	canopy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	canopy.custom_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, PINE_HEIGHT + 1.5, 5.0))

	var core_arrays: Array = []
	core_arrays.resize(Mesh.ARRAY_MAX)
	core_arrays[Mesh.ARRAY_VERTEX] = core_verts
	core_arrays[Mesh.ARRAY_NORMAL] = core_normals
	core_arrays[Mesh.ARRAY_COLOR] = core_colors
	core_arrays[Mesh.ARRAY_INDEX] = core_indices
	var core := ArrayMesh.new()
	core.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, core_arrays)
	return {
		"trunk": trunk_tool.commit(), "canopy": canopy, "core": core,
		"fringe_mat": _pine_leaf, "core_mat": _pine_core, "trunk_mat": _pine_trunk,
	}


# ---------- Textura de fronda ----------

## Fronda de palmera: nervio central y foliolos finos que salen a los dos lados, inclinados hacia la punta y más
## cortos cerca de la base y de la punta. 256 x 512: V va de la base (arriba de la imagen) a la punta.
static func _make_frond_texture() -> ImageTexture:
	var width: int = 256
	var height: int = 512
	var img := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var cx: float = float(width) * 0.5
	_stamp_ellipse_rect(img, Vector2(cx, float(height) * 0.5), float(height) * 0.49, 6.0, PI * 0.5, Color(0.5, 0.9, 0.0, 1.0))
	# Base de la fronda: un peciolo grueso sin foliolos, que nace del bulbo del tronco.
	_stamp_ellipse_rect(img, Vector2(cx, 62.0), 66.0, 20.0, PI * 0.5, Color(0.5, 0.6, 0.0, 1.0))
	var y: float = 100.0
	while y < float(height) - 24.0:
		var t: float = y / float(height)
		var envelope: float = clampf(sin(t * PI) * 1.4, 0.2, 1.0) * (1.0 - 0.3 * t)
		for side in [-1.0, 1.0]:
			var leaflet: float = 118.0 * envelope * rng.randf_range(0.85, 1.0)
			var slant: float = rng.randf_range(0.65, 0.85)
			var dir := Vector2(side * cos(slant), sin(slant))
			var pos: Vector2 = Vector2(cx, y) + dir * leaflet * 0.5
			var angle: float = slant if side > 0.0 else PI - slant
			var shade: float = clampf(0.25 + t * 0.5 + rng.randf_range(-0.15, 0.15), 0.0, 1.0)
			_stamp_ellipse_rect(img, pos, leaflet * 0.5, rng.randf_range(4.0, 5.0), angle, Color(rng.randf(), shade, 0.0, 1.0))
		y += 12.0
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Igual que `_stamp_ellipse`, pero para una imagen cualquiera y sin casilla de atlas.
static func _stamp_ellipse_rect(img: Image, pos: Vector2, semi_a: float, semi_b: float, angle: float, color: Color) -> void:
	var size: Vector2i = img.get_size()
	var ang_cos: float = cos(angle)
	var ang_sin: float = sin(angle)
	var x0: int = maxi(0, int(pos.x - semi_a * 1.1))
	var x1: int = mini(size.x - 1, int(pos.x + semi_a * 1.1))
	var y0: int = maxi(0, int(pos.y - semi_a * 1.1))
	var y1: int = mini(size.y - 1, int(pos.y + semi_a * 1.1))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var dx: float = px - pos.x
			var dy: float = py - pos.y
			var u: float = dx * ang_cos + dy * ang_sin
			var v: float = -dx * ang_sin + dy * ang_cos
			var d2: float = (u / semi_a) * (u / semi_a) + (v / semi_b) * (v / semi_b)
			if d2 > 1.21:
				continue
			var coverage: float = clampf((1.1 - sqrt(d2)) / 0.2, 0.0, 1.0)
			var old: Color = img.get_pixel(px, py)
			var rgb: Color = color if old.a <= 0.0 else old.lerp(color, coverage)
			img.set_pixel(px, py, Color(rgb.r, rgb.g, 0.0, maxf(old.a, coverage)))


# ---------- Palmera nueva generada por script ----------

## Tres siluetas de palmera: alto del tronco, inclinación de la copa (x, z), número de frondas y largo de fronda.
const PALM_SHAPES: Array[Dictionary] = [
	{"height": 4.4, "lean": Vector2(0.25, 0.1), "fronds": 12, "length": 1.8},
	{"height": 5.2, "lean": Vector2(-0.4, 0.2), "fronds": 13, "length": 2.0},
	{"height": 6.0, "lean": Vector2(0.55, -0.3), "fronds": 11, "length": 1.9},
]
const PALM_SCAR_SPACING: float = 0.28
const PALM_TRUNK_SIDES: int = 10
const PALM_TRUNK_SEGMENTS: int = 28
## Anillos de la tapa redondeada con la que acaba el tronco, bajo las frondas.
const PALM_CAP_RINGS: int = 5
const PALM_FROND_SEGMENTS: int = 12
const PALM_FROND_WIDTH: float = 0.75


static func _palm_trunk_point(height: float, lean: Vector3, t: float) -> Vector3:
	return Vector3(lean.x * t * t, height * t, lean.z * t * t)


## Palmera: tronco redondo y curvo con cicatrices, frondas de geometría real y un racimo de dátiles que cuelga.
static func _make_palm(seed_value: int, shape_index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var shape: Dictionary = PALM_SHAPES[shape_index % PALM_SHAPES.size()]
	var height: float = float(shape["height"]) * rng.randf_range(0.96, 1.04)
	var lean2: Vector2 = shape["lean"]
	var lean := Vector3(lean2.x, 0.0, lean2.y)
	var crown: Vector3 = _palm_trunk_point(height, lean, 1.0) + Vector3(0.0, 0.1, 0.0)
	return {
		"trunk": _make_palm_trunk(height, lean, rng),
		"canopy": _make_fronds(crown, int(shape["fronds"]), float(shape["length"]), rng),
		"extra": _make_dates(crown + Vector3(0.0, -0.12, 0.0), rng),
		"trunk_mat": _palm_trunk, "fringe_mat": _palm_frond, "extra_mat": _dates,
		"fringe_cast": true,
	}


static func _make_palm_trunk(height: float, lean: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var r_base: float = 0.26 * rng.randf_range(0.95, 1.05)
	var r_top: float = 0.17
	var scars: float = height / PALM_SCAR_SPACING
	var wobble: float = rng.randf() * TAU
	for i in PALM_TRUNK_SEGMENTS + PALM_CAP_RINGS + 1:
		var t: float = minf(float(i) / float(PALM_TRUNK_SEGMENTS), 1.0)
		# Pasado el final del tronco, los anillos se cierran en una cúpula: ya no acaba en un corte recto.
		var cap: float = maxf(float(i - PALM_TRUNK_SEGMENTS), 0.0) / float(PALM_CAP_RINGS)
		var tangent := Vector3(2.0 * lean.x * t, height, 2.0 * lean.z * t).normalized()
		var centre: Vector3 = _palm_trunk_point(height, lean, t) + tangent * 0.2 * sin(cap * PI * 0.5)
		var side_a: Vector3 = tangent.cross(Vector3.RIGHT).normalized()
		var side_b: Vector3 = tangent.cross(side_a).normalized()
		var radius: float = lerpf(r_base, r_top, pow(t, 0.6))
		# Cada cicatriz abulta el tronco un poco, y la base se ensancha con raíces suaves.
		radius *= 1.0 + 0.07 * cos(t * scars * TAU) + 0.55 * exp(-t * 14.0)
		# Arriba el tronco se ensancha en un bulbo: son las bases de las frondas, de donde nacen.
		radius *= 1.0 + 0.4 * smoothstep(0.86, 1.0, t)
		radius *= maxf(cos(cap * PI * 0.5), 0.03)
		for k in PALM_TRUNK_SIDES + 1:
			var ang: float = TAU * float(k) / float(PALM_TRUNK_SIDES)
			var out: Vector3 = side_a * cos(ang) + side_b * sin(ang)
			var r_here: float = radius * (1.0 + 0.04 * sin(ang * 3.0 + t * 9.0 + wobble))
			verts.append(centre + out * r_here)
			normals.append(out)
			uvs.append(Vector2(float(k) / float(PALM_TRUNK_SIDES), t * scars + cap * 0.4))
	var stride: int = PALM_TRUNK_SIDES + 1
	for i in PALM_TRUNK_SEGMENTS + PALM_CAP_RINGS:
		for k in PALM_TRUNK_SIDES:
			var a0: int = i * stride + k
			var b0: int = a0 + stride
			indices.append_array(PackedInt32Array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var trunk := ArrayMesh.new()
	trunk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return trunk


## Frondas en tres coronas (arriba erguidas, en medio y abajo caídas). Cada una es una tira arqueada con sección en V.
static func _make_fronds(crown: Vector3, count: int, length: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var pitches: Array[float] = [1.15, 0.6, 0.1]
	var droops: Array[float] = [0.7, 1.2, 1.5]
	var lengths: Array[float] = [0.85, 1.0, 1.1]
	for f in count:
		var tier: int = f % 3
		var pitch0: float = pitches[tier] + rng.randf_range(-0.1, 0.1)
		var droop: float = droops[tier] * rng.randf_range(0.9, 1.1)
		var frond_length: float = length * lengths[tier] * rng.randf_range(0.92, 1.08)
		var yaw: float = float(f) * 2.399963 + rng.randf_range(-0.2, 0.2)
		var horizontal := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-horizontal.z, 0.0, horizontal.x)
		var pos: Vector3 = crown + horizontal * 0.1
		var first: int = verts.size()
		for i in PALM_FROND_SEGMENTS + 1:
			var t: float = float(i) / float(PALM_FROND_SEGMENTS)
			if i > 0:
				var mid: float = (float(i) - 0.5) / float(PALM_FROND_SEGMENTS)
				var step_angle: float = pitch0 - droop * pow(mid, 1.5)
				pos += (horizontal * cos(step_angle) + Vector3.UP * sin(step_angle)) * (frond_length / float(PALM_FROND_SEGMENTS))
			var angle: float = pitch0 - droop * pow(t, 1.5)
			var tangent: Vector3 = horizontal * cos(angle) + Vector3.UP * sin(angle)
			var up_n: Vector3 = side.cross(tangent).normalized()
			var w: float = PALM_FROND_WIDTH * (0.7 + 0.3 * minf(t * 3.0, 1.0))
			var normal: Vector3 = (up_n * 0.6 + Vector3.UP * 0.4).normalized()
			# Sección en V invertida: el centro (nervio) queda más alto que los bordes.
			verts.append(pos - side * w * 0.5 - up_n * 0.12 * w)
			verts.append(pos)
			verts.append(pos + side * w * 0.5 - up_n * 0.12 * w)
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(0.5, t))
			uvs.append(Vector2(1.0, t))
			for c in 3:
				normals.append(normal)
		for i in PALM_FROND_SEGMENTS:
			var a: int = first + i * 3
			var b: int = a + 3
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b, a + 1, a + 2, b + 1, a + 2, b + 2, b + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var fronds := ArrayMesh.new()
	fronds.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	fronds.custom_aabb = AABB(crown - Vector3.ONE * (length + 1.0), Vector3.ONE * (length + 1.0) * 2.0)
	return fronds


## Racimo de dátiles: varios ramales finos que salen de la base de la copa y cuelgan, con dátiles ovalados a lo largo.
static func _make_dates(crown: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_index: int = 0
	var strands: int = 7
	for s in strands:
		var phi: float = TAU * (float(s) + rng.randf() * 0.5) / float(strands)
		var out := Vector3(cos(phi), 0.0, sin(phi))
		var start: Vector3 = crown + out * 0.2
		var points: Array[Vector3] = []
		for i in 7:
			var u: float = float(i) / 6.0
			points.append(start + out * 0.28 * sin(u * PI * 0.5) + Vector3.DOWN * 0.5 * u * u)
		tool.set_color(Color(0.38, 0.3, 0.12))
		for i in 6:
			base_index = _add_tube(tool, base_index, points[i], points[i + 1], 0.012, 0.01, 5)
		for i in range(1, 7):
			for j in 2:
				var p: Vector3 = points[i].lerp(points[i - 1], float(j) * 0.5) + Vector3(rng.randfn(0.0, 0.035), 0.0, rng.randfn(0.0, 0.035))
				var date_color: Color = Color(0.85, 0.45, 0.1).lerp(Color(0.45, 0.2, 0.07), rng.randf())
				tool.set_color(date_color)
				base_index = _add_date(tool, base_index, p, rng.randf_range(0.045, 0.065))
	# Bases de frondas cortadas: muñones gruesos y algo caídos alrededor del bulbo. Rompen la unión «a pelo» entre
	# el tronco y las frondas, que así nacen de algo con cuerpo.
	var stub_color := Color(0.5, 0.36, 0.2)
	tool.set_color(stub_color)
	var stubs: int = 14
	for k in stubs:
		var phi: float = TAU * (float(k) + rng.randf() * 0.4) / float(stubs)
		var out := Vector3(cos(phi), 0.0, sin(phi))
		var ring_low: bool = k % 2 == 0
		var from: Vector3 = crown + out * 0.1 + Vector3(0.0, -0.25 if ring_low else 0.0, 0.0)
		var pitch: float = -0.3 if ring_low else 0.5
		var to: Vector3 = from + (out * cos(pitch) + Vector3.UP * sin(pitch)) * (0.42 if ring_low else 0.34)
		tool.set_color(stub_color.lerp(Color(0.32, 0.22, 0.12), rng.randf() * 0.6))
		base_index = _add_tube(tool, base_index, from, to, 0.06, 0.035, 6)
	return tool.commit()


## Un dátiles: elipsoide redondo y alargado hacia abajo, con normales de bola (sin facetas).
static func _add_date(tool: SurfaceTool, base_index: int, centre: Vector3, size: float) -> int:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 6
	sphere.rings = 4
	var arrays: Array = sphere.get_mesh_arrays()
	var sphere_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sphere_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for v in sphere_verts:
		var d: Vector3 = v.normalized()
		tool.set_normal(d)
		tool.add_vertex(centre + Vector3(d.x * size * 0.75, d.y * size * 1.2, d.z * size * 0.75))
	for idx in sphere_indices:
		tool.add_index(base_index + idx)
	return base_index + sphere_verts.size()


## Datos de un racimo: posición, tamaño, normal (mezcla del lóbulo y de la copa), datos del shader y forma del atlas.
static func _clump_data(centre: Vector3, size: float, lobe_normal: Vector3, shell: float, rng: RandomNumberGenerator, canopy_centre: Vector3 = CANOPY_CENTER, canopy_radii: Vector3 = CANOPY_RADII) -> Dictionary:
	var unit: Vector3 = (centre - canopy_centre) / canopy_radii
	var outer: float = clampf(unit.length(), 0.0, 1.0)
	var normal: Vector3 = (lobe_normal.normalized() * 0.55 + unit.normalized() * 0.45 + Vector3.UP * 0.1).normalized()
	var height01: float = clampf(unit.y * 0.5 + 0.5, 0.0, 1.0)
	var depth: float = clampf(outer * 0.6 + shell * 0.4, 0.0, 1.0)
	return {
		"centre": centre,
		"normal": normal,
		"color": Color(size / MAX_CLUMP_SIZE, depth, rng.randf(), height01),
		"cell": Vector2(float(rng.randi() % 2), float(rng.randi() % 2)) * 0.5,
	}


## Añade un tubo cónico a la malla del tronco. Devuelve el siguiente índice libre.
static func _add_tube(tool: SurfaceTool, base_index: int, from: Vector3, to: Vector3, radius_from: float, radius_to: float, sides: int) -> int:
	var dir: Vector3 = (to - from).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var side_a: Vector3 = dir.cross(ref).normalized()
	var side_b: Vector3 = dir.cross(side_a).normalized()
	for ring in 2:
		var centre: Vector3 = from if ring == 0 else to
		var radius: float = radius_from if ring == 0 else radius_to
		for s in sides:
			var t: float = TAU * float(s) / float(sides)
			var out: Vector3 = side_a * cos(t) + side_b * sin(t)
			tool.set_normal(out)
			tool.add_vertex(centre + out * radius)
	for s in sides:
		var s2: int = (s + 1) % sides
		var b0: int = base_index + s
		var b1: int = base_index + s2
		var t0: int = base_index + sides + s
		var t1: int = base_index + sides + s2
		tool.add_index(b0)
		tool.add_index(b1)
		tool.add_index(t0)
		tool.add_index(b1)
		tool.add_index(t1)
		tool.add_index(t0)
	return base_index + sides * 2
