class_name SprinklerSpray
extends Node3D
## Aspersor (sesión 52, `Fluidos.md`; César: la tierra se humedece cuando el agua pasa por su casilla). Hace girar el
## cabezal del modelo y le da un chorro de tres capas:
##   - una cinta con el shader `sprinkler_jet` que sigue el arco del agua desde la boquilla (el chorro compacto, que gira
##     con el cabezal y se deshace a mitad de camino);
##   - una nube de gotas y bruma (`sprinkler_spray.gdshader`) que sale de la boquilla y cae en abanico: es un MultiMesh
##     cuyas posiciones calcula el shader con TIME, así no cuesta CPU por gota ni usa partículas de GPU (D-234), y
##     deja una estela curva al girar el cabezal.
## Solo gira y suelta agua con energía; arranca y se para poco a poco.
##
## El chorro cae a `LAND_RADIUS` m del eje (con 1 m por casilla, justo sobre las ocho casillas de alrededor, 3 × 3).
## `jet_landed` avisa del punto donde cae el centro del chorro: ahí se enganchará la tierra regada.

## El centro del chorro cae en esta posición del mundo (varias veces por segundo mientras riega a pleno).
signal jet_landed(world_position: Vector3)

const JET_SHADER_PATH: String = "res://entities/fx/sprinkler_jet.gdshader"
const SPRAY_SHADER_PATH: String = "res://entities/fx/sprinkler_spray.gdshader"
const SPIN: float = 1.6           ## rad/s del cabezal a pleno (una vuelta cada ~4 s)
const START: float = 0.6          ## de parado a pleno en ~1,7 s
const STOP: float = 0.4           ## de pleno a parado en ~2,5 s
const MIN_SPRAY: float = 0.6      ## a partir de esta velocidad avisa de dónde cae el chorro
const LAND_RADIUS: float = 1.1    ## distancia del eje a la que cae el chorro (m)
const LAND_EVERY: float = 0.1     ## cada cuánto avisa `jet_landed`
const GRAVITY: float = 9.8
const CLOUD_COUNT: int = 300      ## gotas y velos de bruma de cada boquilla
const JET_SEGMENTS: int = 16
const JET_WIDTH_START: float = 0.05
const JET_WIDTH_END: float = 0.11
const CLOUD_BOUNDS: float = 3.0   ## medio lado de la caja de recorte de la nube (m)
const ROTOR_RATIO: float = -1.8   ## el molinillo gira 1,8 veces más deprisa que el cabezal, al revés

## La pone `BuildingView` cada fotograma: con energía = true.
var running: bool = false

var _head: Node3D = null
var _rotor: Node3D = null         ## molinillo de pétalos (opcional): gira al revés que el cabezal
## Por boquilla (el aspersor de hormiga tiene dos, una en cada antena), en el mismo orden:
var _nozzles: Array[Node3D] = []
var _jets: Array[MeshInstance3D] = []
var _clouds: Array[MultiMeshInstance3D] = []
var _launch_speed: float = 2.0    ## m/s con los que el chorro cae a LAND_RADIUS
var _speed: float = 0.0           ## 0 = parado, 1 = a pleno
var _land_timer: float = 0.0
var _fall_time: float = 0.65    ## lo que tarda el agua en caer, s


## Velocidad con la que hay que lanzar desde `height` m de altura y `start_radius` m del eje, en la dirección `direction`
## (unitaria, con componente horizontal), para caer a `land_radius` m del eje.
static func launch_speed(height: float, start_radius: float, direction: Vector3, land_radius: float) -> float:
	var horizontal: float = Vector2(direction.x, direction.z).length()
	var reach: float = maxf(land_radius - start_radius, 0.05)
	var fall: float = height + reach * direction.y / horizontal
	var time: float = sqrt(maxf(fall, 0.01) / (0.5 * GRAVITY))
	return reach / (horizontal * time)


## Cabezal giratorio, sus boquillas (el +X de cada una apunta hacia fuera y hacia arriba) y el molinillo (puede ser null).
## Las boquillas deben ser iguales y estar a la misma altura: comparten velocidad y tiempo de caída.
func setup(head: Node3D, nozzles: Array[Node3D], rotor: Node3D) -> void:
	_head = head
	_rotor = rotor
	_nozzles = nozzles
	for index: int in _nozzles.size():
		var local: Transform3D = _relative_to_head(_nozzles[index])
		var direction: Vector3 = local.basis.x.normalized()
		var start: Vector3 = local.origin
		var height: float = _head_height() + start.y
		var start_radius: float = Vector2(start.x, start.z).length()
		_launch_speed = launch_speed(height, start_radius, direction, LAND_RADIUS)
		var velocity: Vector3 = direction * _launch_speed
		_fall_time = (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * GRAVITY * height)) / GRAVITY
		_jets.append(_build_jet(start, velocity, height, _fall_time))
		_clouds.append(_build_cloud(start_radius, height, direction, _fall_time, index))


## Posición y giro de la boquilla respecto al cabezal (sin necesitar que esté en el árbol).
func _relative_to_head(nozzle: Node3D) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var node: Node3D = nozzle
	while node != null and node != _head:
		result = node.transform * result
		node = node.get_parent() as Node3D
	return result


## Altura del eje del cabezal sobre el origen de la construcción (el suelo).
func _head_height() -> float:
	var height: float = 0.0
	var node: Node3D = _head
	while node != null and node != get_parent():
		height += node.position.y
		node = node.get_parent() as Node3D
	return height


## Cinta del chorro: dos cintas cruzadas (para que se vea desde cualquier lado) que siguen el arco de la boquilla, en el
## sistema del cabezal. UV.x cruza la cinta y UV.y va de 0 (boquilla) a 1 (suelo).
func _build_jet(start: Vector3, velocity: Vector3, height: float, fall_time: float) -> MeshInstance3D:
	var shader: Shader = load(JET_SHADER_PATH) as Shader
	if shader == null:
		return null
	var points: Array[Vector3] = []
	var normals: Array[Vector3] = []
	for i: int in JET_SEGMENTS + 1:
		var t: float = fall_time * float(i) / float(JET_SEGMENTS)
		var point: Vector3 = start + velocity * t + Vector3(0.0, -0.5 * GRAVITY * t * t, 0.0)
		var tangent: Vector3 = (velocity + Vector3(0.0, -GRAVITY * t, 0.0)).normalized()
		points.append(point)
		normals.append(tangent.cross(Vector3.BACK).normalized())   # perpendicular al arco, dentro de su plano
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for ribbon: int in 2:
		for i: int in JET_SEGMENTS:
			var corners: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for k: int in 2:
				var index: int = i + k
				var along: float = float(index) / float(JET_SEGMENTS)
				var half: float = lerpf(JET_WIDTH_START, JET_WIDTH_END, along) * 0.5
				var side: Vector3 = Vector3.BACK if ribbon == 0 else normals[index]
				corners.append(points[index] - side * half)
				corners.append(points[index] + side * half)
				uvs.append(Vector2(0.0, along))
				uvs.append(Vector2(1.0, along))
			for order: int in [0, 1, 3, 0, 3, 2]:
				surface.set_uv(uvs[order])
				surface.add_vertex(corners[order])
	var material := ShaderMaterial.new()
	material.shader = shader
	var jet := MeshInstance3D.new()
	jet.mesh = surface.commit()
	jet.material_override = material
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.visible = false
	_head.add_child(jet)
	return jet


## Nube de gotas y bruma: un MultiMesh de cuadrados cuyo shader calcula la posición de cada uno (ver el .gdshader).
## `index` cambia la semilla, para que dos boquillas no echen la misma nube.
func _build_cloud(start_radius: float, height: float, direction: Vector3, fall_time: float, index: int) -> MultiMeshInstance3D:
	var shader: Shader = load(SPRAY_SHADER_PATH) as Shader
	if shader == null:
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = CLOUD_COUNT
	var material := ShaderMaterial.new()
	material.shader = shader
	var horizontal: float = Vector2(direction.x, direction.z).length()
	material.set_shader_parameter("start", Vector2(start_radius, height))
	material.set_shader_parameter("launch", Vector2(horizontal, direction.y) * _launch_speed)
	material.set_shader_parameter("lifetime", fall_time)
	material.set_shader_parameter("gravity", GRAVITY)
	material.set_shader_parameter("strength", 0.0)
	material.set_shader_parameter("seed", float(index) * 977.0)
	var cloud := MultiMeshInstance3D.new()
	cloud.multimesh = multimesh
	cloud.material_override = material
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.top_level = true   # el shader trabaja en coordenadas del mundo
	cloud.visible = false
	add_child(cloud)
	return cloud


func _process(delta: float) -> void:
	if _head == null:
		return
	var target: float = 1.0 if running else 0.0
	if _speed == target and target == 0.0:
		return
	_speed = move_toward(_speed, target, (START if target > _speed else STOP) * delta)
	if _speed > 0.0:
		_head.rotation.y = fmod(_head.rotation.y + SPIN * _speed * delta, TAU)
		if _rotor != null:
			_rotor.rotation.y = fmod(_rotor.rotation.y + SPIN * ROTOR_RATIO * _speed * delta, TAU)
	var landing: bool = false
	if _speed >= MIN_SPRAY:
		_land_timer += delta
		if _land_timer >= LAND_EVERY:
			_land_timer = 0.0
			landing = true
	for index: int in _nozzles.size():
		var outward: Vector3 = _flat(_nozzles[index].global_transform.basis.x)
		var jet: MeshInstance3D = _jets[index]
		if jet != null:
			var jet_material := jet.material_override as ShaderMaterial
			jet.visible = _speed > 0.02
			jet_material.set_shader_parameter("strength", _speed)
			jet_material.set_shader_parameter("omega", SPIN * _speed)
			jet_material.set_shader_parameter("lifetime", _fall_time)
		var cloud: MultiMeshInstance3D = _clouds[index]
		if cloud != null:
			var cloud_material := cloud.material_override as ShaderMaterial
			cloud.visible = _speed > 0.02
			cloud.global_transform = Transform3D.IDENTITY
			cloud.custom_aabb = AABB(global_position - Vector3(CLOUD_BOUNDS, 0.5, CLOUD_BOUNDS),
					Vector3(CLOUD_BOUNDS * 2.0, 3.0, CLOUD_BOUNDS * 2.0))
			cloud_material.set_shader_parameter("origin", global_position)
			cloud_material.set_shader_parameter("head_x", outward)
			cloud_material.set_shader_parameter("head_z", Vector3.UP.cross(outward))
			cloud_material.set_shader_parameter("omega", SPIN * _speed)
			cloud_material.set_shader_parameter("strength", _speed)
		if landing:
			jet_landed.emit(global_position + outward * LAND_RADIUS)


## Un vector sin su componente vertical y unitario (el «hacia fuera» de una boquilla sobre el suelo).
static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z).normalized()
