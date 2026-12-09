class_name BirdFlocks
extends FaunaGroups
## Bandadas de aves lejanas (sesión 38): la receta de `FaunaGroups` para el cielo. Cada `spawn_interval` segundos, al azar,
## entra una bandada lejos de la isla (a `distance` m de su centro y `altitude` m de alto), cruza en línea recta un trozo
## del horizonte (sin pasar cerca de la isla) y se va. Crece al aparecer y se encoge al irse, así nunca se ve nacer ni
## desaparecer de golpe. Unas veces es una nube de estorninos (`cloud_birds` aves que se estiran, se pliegan y giran) y
## otras una formación en V (`v_birds` aves); la forma la calcula `bird_flock.gdshader`.
## Las aves son una «V» diminuta creada aquí (no hace falta modelo: de lejos solo se ven motas).
## Desde la sesión 39, dos momentos especiales (César): a veces una nube de estorninos llega, **danza** un rato girando
## cerca de la isla y se va (`dance_chance`), y a veces una V **pasa por encima** de Mira, baja y más deprisa
## (`flyover_chance`), con las aves a su tamaño real.
## Dónde tocar: los valores de abajo y los del shader (tamaño, color, neblina, aleteo, medidas de la nube y de la V).

const FLOCK_SHADER: Shader = preload("res://entities/nature/bird_flock.gdshader")

## Segundos entre una bandada y la siguiente; la primera, antes.
## Sesión 39 (César: con el cielo nuevo costaba verlas): más a menudo, más cerca y más grandes.
var spawn_interval: Vector2 = Vector2(30.0, 90.0)
var first_spawn: Vector2 = Vector2(6.0, 15.0)
## Cuántas a la vez como mucho.
var max_flocks: int = 2
## Sesión 40 (César: la nube de estorninos se veía demasiado cerca y oscura): más lejos y más alto (antes 130–240 m y
## 30–70 m); el color, más claro y con más neblina en el shader.
var distance: Vector2 = Vector2(210.0, 340.0)
var altitude: Vector2 = Vector2(45.0, 90.0)
## Trozo del horizonte que recorren (grados vistos desde la isla) y cuánto tardan (s).
var sweep_degrees: Vector2 = Vector2(50.0, 110.0)
var duration: Vector2 = Vector2(55.0, 95.0)
## Qué parte del viaje tardan en crecer al llegar y en encogerse al irse.
var grow_part: float = 0.15
var cloud_chance: float = 0.6
var cloud_birds: Vector2i = Vector2i(160, 260)
var v_birds: Vector2i = Vector2i(9, 17)
## Danza sobre la isla: probabilidad, a qué distancia del centro de la isla y a qué altura gira, radio de sus vueltas (m),
## lo deprisa que da la vuelta (rad/s) y cuánto dura (s; llegar e irse incluidos, que son `dance_travel` de la duración).
## Sesión 39: a 0 (César: se acercaba demasiado y se notaba que no eran aves). El código sigue por si se retoma con otro modelo.
var dance_chance: float = 0.0
var dance_distance: Vector2 = Vector2(60.0, 100.0)
var dance_altitude: Vector2 = Vector2(28.0, 45.0)
var dance_orbit: float = 30.0
var dance_turn_speed: float = 0.12
var dance_duration: Vector2 = Vector2(70.0, 110.0)
var dance_travel: float = 0.2
## Paso por encima: probabilidad, altura sobre la cámara (m), distancia desde la que llega y a la que se va (m), cuánto
## tarda (s) y tamaño de las aves respecto a las lejanas (de cerca, a su tamaño real).
var flyover_chance: float = 0.0   # descartado (César, sesión 39: de cerca se notaba que no eran aves); se deja el código
var flyover_height: Vector2 = Vector2(22.0, 32.0)
var flyover_reach: float = 260.0
var flyover_duration: Vector2 = Vector2(30.0, 40.0)
var flyover_bird_scale: float = 0.45
## Sesión 42 (César: las aves no deben acercarse tanto como para verles la silueta; y luego habrá barcos): el centro de
## cada bandada se mantiene a `keep_distance` m o más de la cámara. Si su camino pasa más cerca, se desvía despacio
## (`keep_smoothing`, por segundo: más bajo = curva más suave) en vez de cruzar. Es margen: la nube y la V se extienden
## unas decenas de metros, y como seguro el shader encoge hasta hacer desaparecer a cada ave que aun así esté cerca
## (`near_fade_start` / `near_fade_end`). No afecta a la danza ni al paso por encima (descartados, dejan el código).
var keep_distance: float = 200.0
var keep_smoothing: float = 0.6

var _center: Vector2 = Vector2.ZERO
var _timer: float = 0.0
var _material: ShaderMaterial
var _bird_mesh: ArrayMesh
## Forma de la próxima bandada que se cree: -1 al azar, 0 nube de estorninos, 1 V.
var _next_kind: int = -1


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
		var grow_edge: float = grow_part
		if group.has("center"):
			# Danza: llega desde `from`, da vueltas alrededor de `center` y se va hacia `to`.
			var center: Vector3 = group["center"]
			var angle: float = float(group["phase"]) + elapsed * dance_turn_speed * float(group["turn"])
			var orbit: Vector3 = center + Vector3(cos(angle), 0.25 * sin(angle * 2.0), sin(angle)) * dance_orbit
			var arrived: float = smoothstep(0.0, dance_travel, part)
			var leaving: float = smoothstep(1.0 - dance_travel, 1.0, part)
			node.position = from.lerp(orbit, arrived).lerp(to, leaving)
			grow_edge = 0.06
		else:
			node.position = from.lerp(to, part)
		if bool(group["keep"]):
			node.position += _keep_away_offset(group, node.position, delta)
		var grow: float = smoothstep(0.0, grow_edge, part) * (1.0 - smoothstep(1.0 - grow_edge, 1.0, part))
		node.set_instance_shader_parameter("flock_grow", grow)


## Cuánto hay que apartar el centro de la bandada (en `at`) para que quede a `keep_distance` de la cámara. La separación
## se suaviza con el tiempo, así la bandada curva en vez de dar un salto. Sin cámara, no aparta.
func _keep_away_offset(group: Dictionary, at: Vector3, delta: float) -> Vector3:
	var wanted: Vector3 = Vector3.ZERO
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var away: Vector3 = at - to_local(camera.global_position)
		var gap: float = away.length()
		if gap < keep_distance:
			var direction: Vector3 = away / gap if gap > 0.001 else Vector3.RIGHT
			wanted = direction * (keep_distance - gap)
	var push: Vector3 = group.get("push", Vector3.ZERO)
	push = push.lerp(wanted, 1.0 - exp(-keep_smoothing * delta))
	group["push"] = push
	return push


func _spawn_flock() -> void:
	var roll: float = _rng.randf()
	if roll < dance_chance:
		_spawn_dance()
	elif roll < dance_chance + flyover_chance and _spawn_flyover():
		pass
	else:
		_spawn_crossing()


## La de siempre: cruza un trozo del horizonte, lejos.
func _spawn_crossing() -> void:
	var start_angle: float = _rng.randf() * TAU
	var sweep: float = deg_to_rad(_rng.randf_range(sweep_degrees.x, sweep_degrees.y)) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var radius: float = _rng.randf_range(distance.x, distance.y)
	var height: float = _rng.randf_range(altitude.x, altitude.y)
	var from2: Vector2 = _center + Vector2.from_angle(start_angle) * radius
	var to2: Vector2 = _center + Vector2.from_angle(start_angle + sweep) * radius * _rng.randf_range(0.9, 1.1)
	var from := Vector3(from2.x, height, from2.y)
	var to := Vector3(to2.x, height + _rng.randf_range(-10.0, 10.0), to2.y)
	_next_kind = -1
	_add_flock(from, to, _rng.randf_range(duration.x, duration.y), {})


## Danza: una nube de estorninos llega de lejos, gira un rato cerca de la isla y se va por otro lado.
func _spawn_dance() -> void:
	var angle: float = _rng.randf() * TAU
	var near: Vector2 = _center + Vector2.from_angle(angle) * _rng.randf_range(dance_distance.x, dance_distance.y)
	var height: float = _rng.randf_range(dance_altitude.x, dance_altitude.y)
	var come: Vector2 = _center + Vector2.from_angle(angle + _rng.randf_range(-0.6, 0.6)) * distance.y
	var go: Vector2 = _center + Vector2.from_angle(angle + _rng.randf_range(1.2, 2.4) * (1.0 if _rng.randf() < 0.5 else -1.0)) * distance.y
	var extra := {"center": Vector3(near.x, height, near.y), "phase": _rng.randf() * TAU,
			"turn": 1.0 if _rng.randf() < 0.5 else -1.0}
	_next_kind = 0
	_add_flock(Vector3(come.x, height + 15.0, come.y), Vector3(go.x, height + 15.0, go.y),
			_rng.randf_range(dance_duration.x, dance_duration.y), extra)


## Paso por encima: una V cruza en línea recta sobre la cámara, baja y a su tamaño real. Sin cámara, no sale (false).
func _spawn_flyover() -> bool:
	if not is_inside_tree() or get_viewport().get_camera_3d() == null:
		return false
	var eye: Vector3 = to_local(get_viewport().get_camera_3d().global_position)
	var heading: Vector2 = Vector2.from_angle(_rng.randf() * TAU)
	var aside: Vector2 = Vector2(-heading.y, heading.x) * _rng.randf_range(-15.0, 15.0)
	var height: float = eye.y + _rng.randf_range(flyover_height.x, flyover_height.y)
	var from2: Vector2 = Vector2(eye.x, eye.z) + aside - heading * flyover_reach
	var to2: Vector2 = Vector2(eye.x, eye.z) + aside + heading * flyover_reach
	_next_kind = 1
	_add_flock(Vector3(from2.x, height, from2.y), Vector3(to2.x, height, to2.y),
			_rng.randf_range(flyover_duration.x, flyover_duration.y), {"scale": flyover_bird_scale})
	return true


func _add_flock(from: Vector3, to: Vector3, flock_duration: float, extra: Dictionary) -> void:
	var node := _make_group(_rng) as GeometryInstance3D
	_next_kind = -1
	add_child(node)
	node.position = from
	node.set_instance_shader_parameter("flock_heading", (to - from).normalized())
	node.set_instance_shader_parameter("flock_grow", 0.0)
	node.set_instance_shader_parameter("flock_scale", float(extra.get("scale", 1.0)))
	# La danza y el paso por encima son a propósito cercanos: no se apartan ni se encogen.
	var keep: bool = not extra.has("center") and not extra.has("scale")
	node.set_instance_shader_parameter("flock_keep", 1.0 if keep else 0.0)
	var group := {"node": node, "from": from, "to": to, "elapsed": 0.0, "duration": flock_duration, "keep": keep}
	group.merge(extra)
	_groups.append(group)


func _make_group(random: RandomNumberGenerator) -> Node3D:
	var cloud: bool = random.randf() < cloud_chance
	if _next_kind >= 0:
		cloud = _next_kind == 0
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
