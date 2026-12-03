class_name SkyClouds
extends Node3D
## Nubes de juguete del cielo de Isla Alba (sesión 39, parte 2 de `Cielo.md`). Decorado: no chocan ni se recogen.
## Siete siluetas de `clouds.glb` (`cloud_a` a `cloud_g`, hechas con `art/tools/clouds_blockout.py`; la `f` y la `g`
## son las grandes) repartidas por un cielo circular de `reach` m de radio alrededor de la isla, a 170–240 m de altura.
## Van en **bancos** (César: «que se agrupen»): cada banco tiene de 2 a 5 nubes, más o menos alineadas, que derivan
## juntas con el viento, y hay unas pocas nubes sueltas. Cuando un banco sale por sotavento vuelve a entrar por
## barlovento con otra disposición; sus nubes entran y salen creciendo y encogiéndose en la franja del borde, así que nunca
## «saltan» a la vista. Cada silueta es un `MultiMesh` (una llamada de dibujo por silueta). Se pintan con
## `sky_cloud.gdshader` (sin luz ni niebla). Detrás hay una capa de nubes planas en el propio cielo (`sky.gdshader`).
## Sin sombra todavía: la de las nubes sobre la isla será el paso siguiente.
## Dónde tocar: `group_count`, `group_size` y `single_count` (cuántas), `spread` (lo juntas que van en un banco), `height`
## y `cloud_scale` (altura y tamaño), `wind_direction` y `wind_speed` (hacia dónde y a cuánta velocidad, m/s) y `reach`.

const CLOUD_SCENE: PackedScene = preload("res://assets/models/props/clouds.glb")
const CLOUD_SHADER: Shader = preload("res://entities/nature/sky_cloud.gdshader")
const PIECES: Array[String] = ["cloud_a", "cloud_b", "cloud_c", "cloud_d", "cloud_e", "cloud_f", "cloud_g"]

## Centro del cielo con nubes (x y z del mundo): el centro de la isla. Se pone antes de añadir el nodo.
var center: Vector2 = Vector2.ZERO
## Bancos de nubes, cuántas nubes tiene cada uno (de a a b) y cuántas nubes sueltas hay además.
var group_count: int = 7
var group_size: Vector2i = Vector2i(2, 5)
var single_count: int = 3
## Radio (m) en el que se reparten las nubes de un banco alrededor de su centro.
var spread: float = 150.0
## Radio (m) del cielo con nubes y ancho (m) de la franja del borde donde entran y salen creciendo.
var reach: float = 650.0
var fade_band: float = 120.0
## Altura de las nubes (m) y su tamaño respecto al modelo (los modelos miden de 22 a 120 m de largo).
var height: Vector2 = Vector2(170.0, 240.0)
var cloud_scale: Vector2 = Vector2(0.9, 1.4)
## Hacia dónde sopla el viento (x y z del mundo, se normaliza) y a cuánta velocidad (m/s).
var wind_direction: Vector2 = Vector2(1.0, 0.35)
var wind_speed: float = 1.5

var _groups: Array[Group] = []
var _random := RandomNumberGenerator.new()


## Una nube: de qué `MultiMesh` es, qué hueco ocupa en él y dónde está respecto al centro de su banco.
class Cloud extends RefCounted:
	var multi: MultiMesh
	var slot: int = 0
	var offset: Vector2 = Vector2.ZERO
	var altitude: float = 200.0
	var yaw: float = 0.0
	var size: float = 1.0


## Un banco: su centro (que deriva con el viento), su rapidez respecto al viento y sus nubes.
class Group extends RefCounted:
	var position: Vector2 = Vector2.ZERO
	var speed_scale: float = 1.0
	var members: Array[Cloud] = []


func _init() -> void:
	name = "SkyClouds"


func _ready() -> void:
	_random.randomize()
	var meshes: Array[Mesh] = []
	var scene: Node = CLOUD_SCENE.instantiate()
	for piece: String in PIECES:
		var found: Array[Node] = scene.find_children(piece + "_mesh", "MeshInstance3D", true, false)
		if not found.is_empty():
			meshes.append((found[0] as MeshInstance3D).mesh)
	scene.free()
	if meshes.is_empty():
		return
	# Material sin luz y sin niebla; el lado «hacia el sol» se orienta con la luz de la isla (grupo «sun»).
	var material := ShaderMaterial.new()
	material.shader = CLOUD_SHADER
	var sun: DirectionalLight3D = get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	if sun != null:
		material.set_shader_parameter("to_sun", sun.global_transform.basis.z)
	# Primero se decide cuántas nubes tiene cada banco y de qué silueta es cada una (así se sabe cuántas lleva cada
	# MultiMesh), y luego se crean los MultiMesh.
	var sizes: Array[int] = []
	for _g: int in group_count:
		sizes.append(_random.randi_range(group_size.x, group_size.y))
	for _s: int in single_count:
		sizes.append(1)
	var shapes: Array[Array] = []
	var per_mesh: Array[int] = []
	per_mesh.resize(meshes.size())
	per_mesh.fill(0)
	for members: int in sizes:
		var picks: Array[int] = []
		for _m: int in members:
			var pick: int = _random.randi() % meshes.size()
			picks.append(pick)
			per_mesh[pick] += 1
		shapes.append(picks)
	var multis: Array[MultiMesh] = []
	for mesh_index: int in meshes.size():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = meshes[mesh_index]
		multi.instance_count = per_mesh[mesh_index]
		multis.append(multi)
		if per_mesh[mesh_index] == 0:
			continue
		var instance := MultiMeshInstance3D.new()
		instance.name = PIECES[mesh_index]
		instance.multimesh = multi
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Las mueve `_process`, no la física: sin interpolación (si no, Godot avisa).
		instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		# El cielo entero, para que no se recalcule la caja de dibujo cada fotograma.
		var half: float = reach + spread + 150.0
		instance.custom_aabb = AABB(Vector3(center.x - half, 0.0, center.y - half),
				Vector3(2.0 * half, height.y + 100.0, 2.0 * half))
		add_child(instance)
	var next_slot: Array[int] = []
	next_slot.resize(meshes.size())
	next_slot.fill(0)
	for group_index: int in sizes.size():
		var group := Group.new()
		for pick: int in shapes[group_index]:
			var cloud := Cloud.new()
			cloud.multi = multis[pick]
			cloud.slot = next_slot[pick]
			next_slot[pick] += 1
			group.members.append(cloud)
		# Al empezar, repartidos por todo el cielo (más hacia fuera: el área crece con el radio).
		var angle: float = _random.randf() * TAU
		var radius: float = reach * 0.95 * sqrt(_random.randf())
		group.position = center + Vector2(cos(angle), sin(angle)) * radius
		_randomize_group(group)
		_groups.append(group)
	_update_transforms(0.0)


func _process(delta: float) -> void:
	_update_transforms(delta)


## Mueve cada banco con el viento, lo recicla si sale del cielo y escribe la posición, el giro y el tamaño de cada nube.
func _update_transforms(delta: float) -> void:
	var wind: Vector2 = wind_direction.normalized()
	for group: Group in _groups:
		group.position += wind * wind_speed * group.speed_scale * delta
		var group_offset: Vector2 = group.position - center
		if group_offset.length() > reach + spread + 40.0 and group_offset.dot(wind) > 0.0:
			_respawn(group, wind)
		for cloud: Cloud in group.members:
			var world: Vector2 = group.position + cloud.offset
			# Crece al entrar y se encoge al salir, en la franja del borde.
			var fade: float = 1.0 - smoothstep(reach - fade_band, reach, (world - center).length())
			var scale_now: float = cloud.size * maxf(fade, 0.001)
			var turned := Basis(Vector3.UP, cloud.yaw).scaled(Vector3.ONE * scale_now)
			cloud.multi.set_instance_transform(cloud.slot,
					Transform3D(turned, Vector3(world.x, cloud.altitude, world.y)))


## El banco vuelve a entrar por el lado de barlovento del cielo, con otra disposición. Entra a `reach + spread` del
## centro: así todas sus nubes empiezan fuera del cielo (invisibles) y van creciendo al entrar.
func _respawn(group: Group, wind: Vector2) -> void:
	var side := Vector2(-wind.y, wind.x)
	var limit: float = reach + spread
	var across: float = _random.randf_range(-0.9, 0.9) * limit
	var back: float = -sqrt(maxf(limit * limit - across * across, 0.0))
	group.position = center + wind * back + side * across
	_randomize_group(group)


## Reparte las nubes de un banco: alrededor de su centro, a una altura parecida y más o menos giradas igual.
func _randomize_group(group: Group) -> void:
	group.speed_scale = _random.randf_range(0.85, 1.15)
	var base_altitude: float = _random.randf_range(height.x, height.y)
	var base_yaw: float = _random.randf() * TAU
	var alone: bool = group.members.size() == 1
	for cloud: Cloud in group.members:
		var angle: float = _random.randf() * TAU
		var radius: float = 0.0 if alone else spread * sqrt(_random.randf())
		cloud.offset = Vector2(cos(angle), sin(angle)) * radius
		cloud.altitude = base_altitude + (0.0 if alone else _random.randf_range(-12.0, 12.0))
		cloud.yaw = base_yaw + _random.randf_range(-0.5, 0.5)
		cloud.size = _random.randf_range(cloud_scale.x, cloud_scale.y)
