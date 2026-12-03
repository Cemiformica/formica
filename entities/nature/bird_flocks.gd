class_name BirdFlocks
extends FaunaGroups
## Bandadas de aves lejanas (sesión 38): la receta de `FaunaGroups` para el cielo. Cada `spawn_interval` segundos, al azar,
## entra una bandada lejos de la isla (a `distance` m de su centro y `altitude` m de alto), cruza en línea recta un trozo
## del horizonte (sin pasar cerca de la isla) y se va. Crece al aparecer y se encoge al irse, así nunca se ve nacer ni
## desaparecer de golpe. Unas veces es una nube de estorninos (`cloud_birds` aves que se estiran, se pliegan y giran) y
## otras una formación en V (`v_birds` aves); la forma la calcula `bird_flock.gdshader`.
## Las aves son una «V» diminuta creada aquí (no hace falta modelo: de lejos solo se ven motas).
## Dónde tocar: los valores de abajo y los del shader (tamaño, color, neblina, aleteo, medidas de la nube y de la V).

const FLOCK_SHADER: Shader = preload("res://entities/nature/bird_flock.gdshader")

## Segundos entre una bandada y la siguiente; la primera, antes.
var spawn_interval: Vector2 = Vector2(45.0, 150.0)
var first_spawn: Vector2 = Vector2(8.0, 25.0)
## Cuántas a la vez como mucho.
var max_flocks: int = 2
var distance: Vector2 = Vector2(180.0, 320.0)
var altitude: Vector2 = Vector2(35.0, 80.0)
## Trozo del horizonte que recorren (grados vistos desde la isla) y cuánto tardan (s).
var sweep_degrees: Vector2 = Vector2(50.0, 110.0)
var duration: Vector2 = Vector2(55.0, 95.0)
## Qué parte del viaje tardan en crecer al llegar y en encogerse al irse.
var grow_part: float = 0.15
var cloud_chance: float = 0.6
var cloud_birds: Vector2i = Vector2i(150, 260)
var v_birds: Vector2i = Vector2i(9, 17)

var _center: Vector2 = Vector2.ZERO
var _timer: float = 0.0
var _material: ShaderMaterial
var _bird_mesh: ArrayMesh


func _init() -> void:
	name = "BirdFlocks"
	group_count = 0   # no hay bandadas al empezar: llegan con el tiempo
	_material = ShaderMaterial.new()
	_material.shader = FLOCK_SHADER
	_bird_mesh = _make_bird_mesh()


## `island_center`: centro de la isla (x y z en las coordenadas de este nodo).
func setup(island_center: Vector2) -> void:
	_center = island_center


func start(seed_value: int) -> void:
	super.start(seed_value)
	_timer = _rng.randf_range(first_spawn.x, first_spawn.y)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = _rng.randf_range(spawn_interval.x, spawn_interval.y)
		if _groups.size() < max_flocks:
			_spawn_flock()
	for k: int in range(_groups.size() - 1, -1, -1):
		var group: Dictionary = _groups[k]
		var node: GeometryInstance3D = group["node"]
		var elapsed: float = float(group["elapsed"]) + delta
		group["elapsed"] = elapsed
		var part: float = elapsed / float(group["duration"])
		if part >= 1.0:
			node.queue_free()
			_groups.remove_at(k)
			continue
		var from: Vector3 = group["from"]
		var to: Vector3 = group["to"]
		node.position = from.lerp(to, part)
		var grow: float = smoothstep(0.0, grow_part, part) * (1.0 - smoothstep(1.0 - grow_part, 1.0, part))
		node.set_instance_shader_parameter("flock_grow", grow)


func _spawn_flock() -> void:
	var start_angle: float = _rng.randf() * TAU
	var sweep: float = deg_to_rad(_rng.randf_range(sweep_degrees.x, sweep_degrees.y)) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var radius: float = _rng.randf_range(distance.x, distance.y)
	var height: float = _rng.randf_range(altitude.x, altitude.y)
	var from2: Vector2 = _center + Vector2.from_angle(start_angle) * radius
	var to2: Vector2 = _center + Vector2.from_angle(start_angle + sweep) * radius * _rng.randf_range(0.9, 1.1)
	var from := Vector3(from2.x, height, from2.y)
	var to := Vector3(to2.x, height + _rng.randf_range(-10.0, 10.0), to2.y)
	var node := _make_group(_rng) as GeometryInstance3D
	add_child(node)
	node.position = from
	node.set_instance_shader_parameter("flock_heading", (to - from).normalized())
	node.set_instance_shader_parameter("flock_grow", 0.0)
	_groups.append({"node": node, "from": from, "to": to, "elapsed": 0.0,
			"duration": _rng.randf_range(duration.x, duration.y)})


func _make_group(random: RandomNumberGenerator) -> Node3D:
	var cloud: bool = random.randf() < cloud_chance
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = _bird_mesh
	var count: int = random.randi_range(cloud_birds.x, cloud_birds.y) if cloud else random.randi_range(v_birds.x, v_birds.y)
	multi.instance_count = count
	for k: int in count:
		multi.set_instance_transform(k, Transform3D.IDENTITY)
		var data: Color
		if cloud:
			# Un sitio al azar dentro de una bola (no en un cubo: la nube sale redondeada).
			var point := Vector3(random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0))
			while point.length() > 1.0:
				point = Vector3(random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0))
			data = Color(point.x * 0.5 + 0.5, point.y * 0.5 + 0.5, point.z * 0.5 + 0.5, random.randf())
		else:
			# La cabeza (k = 0) y, detrás, una a cada lado por turnos.
			var rank: int = floori((k + 1) * 0.5)
			data = Color(float(rank) / 16.0, float(k % 2), 0.0, random.randf())
		multi.set_instance_custom_data(k, data)
	var instance := MultiMeshInstance3D.new()
	instance.name = "Flock"
	instance.multimesh = multi
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 90.0   # la nube se extiende decenas de metros desde su centro
	instance.set_instance_shader_parameter("flock_kind", 0.0 if cloud else 1.0)
	instance.set_instance_shader_parameter("flock_seed", random.randf())
	return instance


## Una «V» diminuta en el plano XY (unos ±0,5): dos alas finas y un cuerpo, de cara a la cámara en el shader.
func _make_bird_mesh() -> ArrayMesh:
	var points := PackedVector3Array([
		Vector3(0.0, -0.05, 0.0), Vector3(-0.5, 0.14, 0.0), Vector3(-0.08, 0.05, 0.0),   # ala izquierda
		Vector3(0.0, -0.05, 0.0), Vector3(0.08, 0.05, 0.0), Vector3(0.5, 0.14, 0.0),     # ala derecha
		Vector3(0.0, -0.05, 0.0), Vector3(-0.08, 0.05, 0.0), Vector3(0.08, 0.05, 0.0),   # cuerpo
	])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
