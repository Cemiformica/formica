class_name FishSchools
extends FaunaGroups
## Bancos de peces (sesión 38): la receta de `FaunaGroups` para los peces del fondo del mar. Vagan por la pradera frente a
## las playas, solo donde hay agua de sobra (`spots`: casillas válidas y la altura a la que va el centro del banco en
## cada una, que calcula `SeabedView`), y se relevan fuera de la vista (bajo el agua, la niebla tapa a unos 20 m).
## Cada pez nada en círculo alrededor del centro de su banco desde `seabed_fish.gdshader`.
## Dónde tocar: los valores de `_init` (cuántos, lo deprisa que vagan, cuánto duran) y los de `setup`.

## Casillas donde puede estar el centro de un banco y su altura (m).
var spots: Dictionary[Vector2i, float] = {}
var _spot_list: Array[Vector2i] = []
var _meshes: Array[Mesh] = []
var _material: ShaderMaterial
var _fish_count: Vector2i = Vector2i(8, 14)
var _radius: Vector2 = Vector2(1.8, 3.5)
var _fish_scale: Vector2 = Vector2(0.9, 1.3)
var _swim_speed: Vector2 = Vector2(0.22, 0.38)
var _height_spread: float = 0.6
var _arc: float = 0.22


func _init() -> void:
	name = "FishSchools"
	group_count = 4
	speed = 0.45
	wander_reach = 20.0
	wait_time = Vector2(5.0, 15.0)
	life_time = Vector2(70.0, 160.0)
	hide_distance = 22.0


## `fish_meshes`: las piezas de los peces; `fish_material`: el de `seabed_fish.gdshader`. El resto, como en `SeabedView`.
func setup(valid_spots: Dictionary[Vector2i, float], fish_meshes: Array[Mesh], fish_material: ShaderMaterial,
		fish_count: Vector2i, radius: Vector2, fish_scale: Vector2, swim_speed: Vector2, height_spread: float,
		arc: float) -> void:
	spots = valid_spots
	_spot_list.assign(spots.keys())
	_meshes = fish_meshes
	_material = fish_material
	_fish_count = fish_count
	_radius = radius
	_fish_scale = fish_scale
	_swim_speed = swim_speed
	_height_spread = height_spread
	_arc = arc


func _random_spot(random: RandomNumberGenerator) -> Vector2:
	if _spot_list.is_empty():
		return Vector2(INF, INF)
	var cell: Vector2i = _spot_list[random.randi() % _spot_list.size()]
	return Vector2(cell.x + random.randf(), cell.y + random.randf())


## Todo el camino por casillas con agua de sobra (si no, el banco cruzaría lo poco hondo o una roca).
func _can_travel(from: Vector2, to: Vector2) -> bool:
	var count: int = ceili(from.distance_to(to))
	for k: int in count + 1:
		var point: Vector2 = from.lerp(to, float(k) / maxf(float(count), 1.0))
		if not spots.has(Vector2i(floori(point.x), floori(point.y))):
			return false
	return true


func _height_at(spot: Vector2, current: float) -> float:
	return spots.get(Vector2i(floori(spot.x), floori(spot.y)), current)


func _make_group(random: RandomNumberGenerator) -> Node3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _meshes[random.randi() % _meshes.size()]
	var count: int = random.randi_range(_fish_count.x, _fish_count.y)
	multi.instance_count = count
	var radius: float = random.randf_range(_radius.x, _radius.y)
	var swim: float = random.randf_range(_swim_speed.x, _swim_speed.y) * (1.0 if random.randf() < 0.5 else -1.0)
	var phase_start: float = random.randf()
	for k: int in count:
		multi.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * random.randf_range(_fish_scale.x,
				_fish_scale.y)), Vector3.ZERO))
		# r = fase, g = radio, b = altura sobre el centro, a = velocidad (lo que espera `seabed_fish.gdshader`).
		multi.set_instance_custom_data(k, Color(fposmod(phase_start + random.randf() * _arc, 1.0),
				radius + random.randf_range(-0.5, 0.5), random.randf_range(-0.5, 0.5) * _height_spread, swim))
	var instance := MultiMeshInstance3D.new()
	instance.name = "School"
	instance.multimesh = multi
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# El shader los aleja del centro (el círculo y la huida): que Godot no los deje de dibujar antes de tiempo.
	instance.extra_cull_margin = _radius.y + 4.0
	return instance
