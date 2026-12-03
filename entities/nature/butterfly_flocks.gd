class_name ButterflyFlocks
extends FaunaGroups
## Mariposas (sesión 38): la receta de `FaunaGroups` para los grupitos de 1 a 3 mariposas que revolotean sobre el verde
## sano: las casillas de césped de la isla, con mucha más probabilidad cerca de los corros de flores (`flower_centers`:
## el refugio y el portal, como `TerrainView.get_flower_boost_at`). Cada grupo va de un sitio a otro por encima de tierra
## (nunca sobre el agua) a `fly_height` m del suelo, y se releva fuera de la vista. Las mueve `butterfly.gdshader`.
## Pensadas para el pilar 6 (D-115): cuando haya zonas replantadas (C5.8), se sumarán a `_spots` con su propio peso.
## Dónde tocar: los valores de `_init` y de abajo.

const BUTTERFLY_SHADER: Shader = preload("res://entities/nature/butterfly.gdshader")
const FAUNA_SCENE: PackedScene = preload("res://assets/models/props/fauna.glb")
const PALETTE_TEXTURE: Texture2D = preload("res://assets/textures/palette.png")
const PIECES: Array[String] = ["butterfly"]
## Especies de color (las del shader): 5 normales (0 a 4) y la especial (5).
const NORMAL_SPECIES: int = 5
const SPECIAL_SPECIES: int = 5

## Altura del centro del grupo sobre el suelo (m), mariposas por grupo, tamaño, radio del revoloteo (m) y rapidez.
var fly_height: float = 0.6
var per_group: Vector2i = Vector2i(1, 3)
var size: Vector2 = Vector2(1.4, 1.9)
var flutter_radius: Vector2 = Vector2(0.6, 1.3)
var flutter_pace: Vector2 = Vector2(0.8, 1.25)
## Cerca de las flores (hasta `flower_reach` m), cuántas veces más probable es que vayan allí.
var flower_reach: float = 16.0
var flower_weight: int = 6
## Colores en cada grupo (sesión 38, César): cada mariposa es del color del grupo con esta probabilidad (si no, de otro al
## azar), y una de cada tantas es la especial.
var group_color_chance: float = 0.5
var special_chance: float = 1.0 / 12.0

var _layout: IslandLayout
## Casillas donde pueden estar, repetidas según su peso (las de cerca de las flores, más veces).
var _spots: Array[Vector2i] = []
var _meshes: Array[Mesh] = []
var _material: ShaderMaterial


func _init() -> void:
	name = "ButterflyFlocks"
	group_count = 8
	speed = 0.7
	wander_reach = 14.0
	wait_time = Vector2(3.0, 9.0)
	life_time = Vector2(40.0, 120.0)
	hide_distance = 30.0
	height_smoothing = 2.0
	_material = ShaderMaterial.new()
	_material.shader = BUTTERFLY_SHADER
	_material.set_shader_parameter("palette_texture", PALETTE_TEXTURE)
	var scene: Node = FAUNA_SCENE.instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		if PIECES.has(String(node.name).trim_suffix("_mesh")):
			_meshes.append((node as MeshInstance3D).mesh)
	scene.free()


## `lawn`: casillas de césped (1 o 0, fila a fila, como `TerrainView._compute_lawn`); `flower_centers`: dónde hay más flores.
func setup(layout: IslandLayout, lawn: PackedByteArray, flower_centers: Array[Vector2]) -> void:
	_layout = layout
	_spots.clear()
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			if lawn.is_empty() or lawn[y * layout.size.x + x] == 0:
				continue
			var cell := Vector2i(x, y)
			var weight: int = 1
			for flower: Vector2 in flower_centers:
				if flower.distance_to(Vector2(cell) + Vector2(0.5, 0.5)) <= flower_reach:
					weight = flower_weight
			for _k: int in weight:
				_spots.append(cell)


func _random_spot(random: RandomNumberGenerator) -> Vector2:
	if _spots.is_empty() or _meshes.is_empty():
		return Vector2(INF, INF)
	var cell: Vector2i = _spots[random.randi() % _spots.size()]
	return Vector2(cell.x + random.randf(), cell.y + random.randf())


## Por encima de tierra todo el camino (nunca sobre el agua ni fuera de la isla).
func _can_travel(from: Vector2, to: Vector2) -> bool:
	var count: int = ceili(from.distance_to(to))
	for k: int in count + 1:
		var point: Vector2 = from.lerp(to, float(k) / maxf(float(count), 1.0))
		if not _layout.is_land(Vector2i(floori(point.x), floori(point.y))):
			return false
	return true


func _height_at(spot: Vector2, _current: float) -> float:
	return _layout.terrain_height(spot.x, spot.y) + fly_height


func _make_group(random: RandomNumberGenerator) -> Node3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _meshes[random.randi() % _meshes.size()]
	var count: int = random.randi_range(per_group.x, per_group.y)
	multi.instance_count = count
	var group_species: int = random.randi() % NORMAL_SPECIES
	for k: int in count:
		var species: int = group_species
		if random.randf() < special_chance:
			species = SPECIAL_SPECIES
		elif random.randf() >= group_color_chance:
			species = random.randi() % NORMAL_SPECIES
		multi.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * random.randf_range(size.x, size.y)),
				Vector3.ZERO))
		# r = especie + fase, g = radio, b = altura sobre el centro, a = rapidez (lo que espera `butterfly.gdshader`).
		multi.set_instance_custom_data(k, Color(float(species) + random.randf() * 0.99,
				random.randf_range(flutter_radius.x, flutter_radius.y),
				random.randf_range(-0.15, 0.25), random.randf_range(flutter_pace.x, flutter_pace.y)))
	var instance := MultiMeshInstance3D.new()
	instance.name = "Butterflies"
	instance.multimesh = multi
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 3.5
	return instance
