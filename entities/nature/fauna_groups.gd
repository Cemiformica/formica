class_name FaunaGroups
extends Node3D
## Gestor común de grupos de fauna (sesión 38): bancos de peces y, después, bandadas de aves y mariposas. El procesador
## solo decide dónde está cada grupo (la posición de su nodo) y cuándo se releva; la tarjeta gráfica anima a cada
## individuo dentro del grupo (un MultiMesh con su shader, que lee el centro del grupo de MODEL_MATRIX), así cuesta casi
## nada.
## Cada grupo va hacia un sitio al azar a `speed` m/s, se entretiene `wait_time` segundos y elige otro (a menos de
## `wander_reach` m y solo si `_can_travel` lo permite). Al acabar su vida (`life_time`), si la cámara está lejos
## (`hide_distance`, no lo ve), desaparece y aparece otro en otro sitio también lejos de ella.
## Las recetas (`FishSchools`…) heredan de aquí y dicen dónde se puede estar (`_random_spot`, `_can_travel`,
## `_height_at`) y cómo es cada grupo (`_make_group`).
## Dónde tocar: los valores de abajo, que cada receta cambia en su `_init`.

var group_count: int = 4
var speed: float = 0.4
var wander_reach: float = 18.0
var wait_time: Vector2 = Vector2(4.0, 12.0)
var life_time: Vector2 = Vector2(60.0, 150.0)
var hide_distance: float = 24.0
## Lo deprisa que el grupo se pone a la altura que le toca (1/s).
var height_smoothing: float = 1.0

var _rng := RandomNumberGenerator.new()
## Cada grupo: {"node": Node3D, "target": Vector2, "wait": float, "life": float}.
var _groups: Array[Dictionary] = []


## Pone los primeros grupos (en cualquier sitio: aún no hay cámara que los vea aparecer).
func start(seed_value: int) -> void:
	_rng.seed = seed_value
	for _i: int in group_count:
		_spawn(false)


func _process(delta: float) -> void:
	var viewer: Vector2 = _viewer()
	for k: int in range(_groups.size() - 1, -1, -1):
		var group: Dictionary = _groups[k]
		var node: Node3D = group["node"]
		var here := Vector2(node.position.x, node.position.z)
		group["life"] = float(group["life"]) - delta
		if float(group["life"]) <= 0.0 and here.distance_to(viewer) > hide_distance:
			# Relevo: este se va y otro aparece en otro sitio, los dos fuera de la vista.
			node.queue_free()
			_groups.remove_at(k)
			_spawn(true)
			continue
		var target: Vector2 = group["target"]
		var to_target: Vector2 = target - here
		if to_target.length() < 0.3:
			group["wait"] = float(group["wait"]) - delta
			if float(group["wait"]) <= 0.0:
				group["target"] = _next_target(here)
				group["wait"] = _rng.randf_range(wait_time.x, wait_time.y)
		else:
			here += to_target.limit_length(speed * delta)
		node.position.x = here.x
		node.position.z = here.y
		node.position.y = lerpf(node.position.y, _height_at(here, node.position.y), 1.0 - exp(-height_smoothing * delta))


## Crea un grupo en un sitio al azar; con `hidden`, solo lejos de la cámara.
func _spawn(hidden: bool) -> void:
	var viewer: Vector2 = _viewer()
	for _attempt: int in 24:
		var spot: Vector2 = _random_spot(_rng)
		if spot.x == INF:
			return
		if hidden and spot.distance_to(viewer) <= hide_distance:
			continue
		var node: Node3D = _make_group(_rng)
		add_child(node)
		node.position = Vector3(spot.x, _height_at(spot, 0.0), spot.y)
		_groups.append({"node": node, "target": spot, "wait": _rng.randf_range(wait_time.x, wait_time.y),
				"life": _rng.randf_range(life_time.x, life_time.y)})
		return


func _next_target(here: Vector2) -> Vector2:
	for _attempt: int in 16:
		var spot: Vector2 = _random_spot(_rng)
		if spot.x == INF:
			break
		if spot.distance_to(here) <= wander_reach and _can_travel(here, spot):
			return spot
	return here


## Dónde está la cámara (x y z en las coordenadas de este nodo). Sin cámara, muy lejos.
func _viewer() -> Vector2:
	if not is_inside_tree():
		return Vector2(INF, INF)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Vector2(INF, INF)
	var local: Vector3 = to_local(camera.global_position)
	return Vector2(local.x, local.z)


# --- Lo que dice cada receta ---

## Un sitio válido al azar (x y z), o Vector2(INF, INF) si no hay ninguno.
func _random_spot(_random: RandomNumberGenerator) -> Vector2:
	return Vector2(INF, INF)


## ¿Se puede ir en línea recta de `from` a `to`?
func _can_travel(_from: Vector2, _to: Vector2) -> bool:
	return true


## Altura del centro del grupo en `spot`; `current` es la que tiene ahora (para cuando no se sabe).
func _height_at(_spot: Vector2, current: float) -> float:
	return current


## El nodo del grupo con sus individuos (centrado en su origen).
func _make_group(_random: RandomNumberGenerator) -> Node3D:
	return Node3D.new()
