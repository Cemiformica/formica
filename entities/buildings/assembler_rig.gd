class_name AssemblerRig
extends RefCounted
## Ensambladora (sesión 50): mueve los dos brazos de hormiga y enseña los ítems en las bandejas y en el tornillo.
## Solo dibuja: el estado está en `PlacedBuilding` (receta, entrada, salida, progreso) y aquí se lee cada fotograma.
##
## Cómo se mueven los brazos: cinemática inversa de dos segmentos. Cada brazo tiene base (gira en vertical), hombro y
## codo (giran en el plano del brazo) y muñeca (mantiene la herramienta derecha). Para llegar a un punto se calcula el
## giro de la base que lo pone en el plano del brazo y, en ese plano, los ángulos del hombro y del codo con la ley del
## coseno. Los puntos son los vacíos del modelo (`tray_in_*`, `tray_out`, `vise_origin`): si se mueven en Blender, los
## brazos los siguen.
##
## Dónde tocar: el reparto del ciclo está en `_keys_north()` y `_keys_south()` (momento del ciclo, 0–1, y a qué punto
## va); la altura de la muñeca sobre lo que coge, en `GRIP_HEIGHT`; el tamaño de los ítems, en `TRAY_SCALE` y
## `HELD_SCALE`.

## Altura de la muñeca sobre el punto donde coge o deja (lo que miden la herramienta y las mandíbulas, más un poco).
const GRIP_HEIGHT: float = 0.2
## Cuánto sube por encima de ese punto al ir y venir.
const LIFT_HEIGHT: float = 0.16
## Golpecitos en el tornillo mientras trabaja: altura y ritmo.
const TAP_HEIGHT: float = 0.025
const TAP_RATE: float = 3.0
## Tamaño de los ítems en las bandejas y en las mandíbulas (los modelos son los de las cintas).
const TRAY_SCALE: float = 0.7
const HELD_SCALE: float = 0.55
## Dónde queda lo que lleva, bajo la muñeca.
const HELD_DROP: float = 0.16
## Rapidez con que cada articulación sigue a su objetivo (más alto, más pegado; más bajo, más suave). Evita saltos al
## arrancar, al parar y al empezar un ciclo nuevo.
const ARM_SMOOTH: float = 12.0
## Si el progreso no cambia en este tiempo, la máquina se ha parado: ya no se adelanta el ciclo entre pasos.
const STALL_TIME: float = 0.15

var _model: Node3D = null
## Un diccionario por brazo: nodos, medidas y puntos de su recorrido (ver `_setup_arm`).
var _arms: Array[Dictionary] = []
## Bandejas y tornillo: el vacío del modelo y el ítem que se dibuja encima.
var _trays: Dictionary = {}          # "north" / "mid" / "south" / "out" → Node3D
var _tray_items: Dictionary = {}     # misma clave → MeshInstance3D
var _vise: Node3D = null
var _vise_item: MeshInstance3D = null
## Para saber si el progreso avanza de verdad: el último visto y cuánto hace que cambió.
var _last_progress: float = -1.0
var _since_change: float = 0.0


## Prepara la ensambladora si el modelo lo es (tiene «arm_pivot_north»). Devuelve false si no.
func setup(model: Node3D) -> bool:
	_model = model
	for key: String in ["north", "mid", "south"]:
		var node := model.find_child("tray_in_" + key, true, false) as Node3D
		if node != null:
			_trays[key] = node
	var out := model.find_child("tray_out", true, false) as Node3D
	if out != null:
		_trays["out"] = out
	_vise = model.find_child("vise_origin", true, false) as Node3D
	if _vise == null or not _trays.has("north") or not _trays.has("out"):
		return false
	for side: String in ["north", "south"]:
		var arm: Dictionary = _setup_arm(side)
		if not arm.is_empty():
			_arms.append(arm)
	if _arms.is_empty():
		return false
	for key: String in _trays:
		_tray_items[key] = _make_item_node(_trays[key], Vector3.ZERO)
	_vise_item = _make_item_node(_vise, Vector3.ZERO)
	return true


## Cada fotograma. `heat`: 0 parada, 1 a pleno (el «calor» de BuildingView). `big`: variante E3 (entrada central).
func update(placed: PlacedBuilding, heat: float, big: bool, delta: float) -> void:
	if placed == null or placed.recipe == null:
		return
	var recipe: RecipeData = placed.recipe
	var materials: Array[ItemData] = []
	for item: ItemData in recipe.inputs:
		if item != recipe.fuel:
			materials.append(item)
	var product: ItemData = null
	for item: ItemData in recipe.outputs:
		product = item
		break
	var working: bool = heat > 0.5
	# El progreso solo cambia en cada paso de la simulación (cada 0,1 s): mientras avanza, se le suma el tiempo pasado desde
	# el último paso para que los brazos se muevan suaves, como los ítems de las cintas. Si se ha parado (sin material o al
	# acabar el último), no: el tiempo entre pasos va de 0 a 0,1 s y vuelve, y movería los brazos adelante y atrás.
	if placed.progress != _last_progress:
		_last_progress = placed.progress
		_since_change = 0.0
	else:
		_since_change += delta
	var elapsed: float = placed.progress
	if working and _since_change < STALL_TIME:
		elapsed += Simulation.time_since_step()
	var cycle: float = 0.0
	if recipe.duration > 0.0:
		cycle = clampf(elapsed / recipe.duration, 0.0, 0.999)

	# Bandejas de entrada: cada una con su material (la del norte el 1.º, la del sur el 2.º, la central el 3.º; si la
	# receta tiene menos, repiten el 1.º), solo si hay de ese material dentro. La de salida, con el producto.
	var slots: Dictionary = {"north": 0, "south": 1, "mid": 2}
	for key: String in slots:
		if not _tray_items.has(key):
			continue
		var item: ItemData = _pick(materials, slots[key])
		var shown: bool = item != null and placed.input != null and placed.input.get_total(item) > 0
		if key == "mid":
			shown = shown and big
		_show_item(_tray_items[key], item if shown else null, TRAY_SCALE)
	var has_output: bool = product != null and placed.output != null and placed.output.get_total(product) > 0
	_show_item(_tray_items["out"], product if has_output else null, TRAY_SCALE)
	# En el tornillo, la pieza que se está haciendo mientras los brazos trabajan en él.
	_show_item(_vise_item, product if working and cycle > 0.42 and cycle < 0.78 else null, TRAY_SCALE)

	for i: int in _arms.size():
		var arm: Dictionary = _arms[i]
		var keys: Array = _keys_north(big) if arm["side"] == "north" else _keys_south(big)
		var target: Vector3 = _follow(arm, keys, cycle)
		if cycle > 0.42 and cycle < 0.72:
			target.y += TAP_HEIGHT * absf(sin(cycle * TAU * TAP_RATE * 4.0 + i * 1.3))
		_reach(arm, target, heat, delta)
		# Lo que lleva entre las mandíbulas, según el tramo del ciclo.
		var held: ItemData = null
		if working:
			held = _held_item(arm["side"], cycle, big, materials, product)
		_show_item(arm["held"], held, HELD_SCALE)


## Recorrido del brazo norte: coge de su bandeja, trabaja en el tornillo y lleva la pieza a la bandeja de salida.
func _keys_north(_big: bool) -> Array:
	return [[0.0, "vise_high"], [0.1, "north_high"], [0.18, "north"], [0.26, "north_high"], [0.42, "vise"],
			[0.72, "vise"], [0.78, "vise_high"], [0.86, "out"], [0.92, "out_high"], [1.0, "vise_high"]]


## Recorrido del brazo sur: coge de su bandeja (y en E3 también de la central) y sujeta la pieza en el tornillo.
func _keys_south(big: bool) -> Array:
	if big:
		return [[0.0, "vise_high"], [0.07, "south_high"], [0.13, "south"], [0.19, "south_high"], [0.26, "mid_high"],
				[0.31, "mid"], [0.36, "mid_high"], [0.44, "vise"], [0.72, "vise"], [0.8, "vise_high"], [1.0, "vise_high"]]
	return [[0.0, "vise_high"], [0.12, "south_high"], [0.2, "south"], [0.28, "south_high"], [0.44, "vise"],
			[0.72, "vise"], [0.8, "vise_high"], [1.0, "vise_high"]]


## Qué lleva cada brazo en cada tramo: el material de su bandeja hasta el tornillo y, el del norte, el producto hasta la
## bandeja de salida.
func _held_item(side: String, cycle: float, big: bool, materials: Array[ItemData], product: ItemData) -> ItemData:
	if side == "north":
		if cycle > 0.18 and cycle < 0.42:
			return _pick(materials, 0)
		if cycle > 0.78 and cycle < 0.86:
			return product
		return null
	if big:
		if cycle > 0.13 and cycle < 0.31:
			return _pick(materials, 1)
		if cycle > 0.31 and cycle < 0.44:
			return _pick(materials, 2)
		return null
	if cycle > 0.2 and cycle < 0.44:
		return _pick(materials, 1)
	return null


## El material `index` de la receta o, si no tiene tantos, el primero.
func _pick(materials: Array[ItemData], index: int) -> ItemData:
	if materials.is_empty():
		return null
	if index < materials.size():
		return materials[index]
	return materials[0]


## Lee del modelo los nodos y las medidas de un brazo, en reposo, y prepara sus puntos de destino. Todo en el espacio
## del modelo (`_model`), sin depender de dónde esté colocada la construcción.
func _setup_arm(side: String) -> Dictionary:
	var yaw := _model.find_child("arm_pivot_" + side, true, false) as Node3D
	var shoulder := _model.find_child("arm_shoulder_" + side, true, false) as Node3D
	var elbow := _model.find_child("arm_elbow_" + side, true, false) as Node3D
	var wrist := _model.find_child("arm_wrist_" + side, true, false) as Node3D
	if yaw == null or shoulder == null or elbow == null or wrist == null:
		return {}
	var s: Vector3 = _position_in_model(shoulder)
	var e: Vector3 = _position_in_model(elbow)
	var w: Vector3 = _position_in_model(wrist)
	var forward := Vector3(w.x - s.x, 0.0, w.z - s.z).normalized()   # hacia dónde mira el brazo en reposo
	var arm: Dictionary = {
		"side": side, "yaw": yaw, "shoulder": shoulder, "elbow": elbow, "wrist": wrist,
		"s": s, "forward": forward,
		# Eje de giro del hombro y del codo: perpendicular al plano del brazo, con el signo que hace subir el brazo.
		"axis": forward.cross(Vector3.UP).normalized(),
		"upper": _planar(e - s, forward).length(),
		"fore": _planar(w - e, forward).length(),
		"upper_rest": _planar_angle(e - s, forward),
		"fore_rest": _planar_angle(w - e, forward),
		"points": {},
	}
	var points: Dictionary = arm["points"]
	var grip := Vector3(0.0, GRIP_HEIGHT, 0.0)
	var lift := Vector3(0.0, GRIP_HEIGHT + LIFT_HEIGHT, 0.0)
	for key: String in _trays:
		var spot: Vector3 = _position_in_model(_trays[key])
		points[key] = spot + grip
		points[key + "_high"] = spot + lift
	var vise_spot: Vector3 = _position_in_model(_vise)
	points["vise"] = vise_spot + grip
	points["vise_high"] = vise_spot + lift
	# Lo que lleva cuelga de la muñeca, a la altura de las mandíbulas.
	arm["held"] = _make_item_node(wrist, Vector3(0.0, -HELD_DROP, 0.0))
	return arm


## Punto del recorrido en el momento `cycle`, con paso suave entre un punto y el siguiente.
func _follow(arm: Dictionary, keys: Array, cycle: float) -> Vector3:
	var points: Dictionary = arm["points"]
	for k: int in keys.size() - 1:
		var t0: float = keys[k][0]
		var t1: float = keys[k + 1][0]
		if cycle >= t0 and cycle <= t1:
			var a: Vector3 = points.get(keys[k][1], points["vise_high"])
			var b: Vector3 = points.get(keys[k + 1][1], points["vise_high"])
			var f: float = 0.0 if t1 <= t0 else smoothstep(0.0, 1.0, (cycle - t0) / (t1 - t0))
			return a.lerp(b, f)
	return points["vise_high"]


## Pone el brazo para que la muñeca llegue a `target` (espacio del modelo). Con `heat` < 1, los giros se quedan a medio
## camino del reposo, para que al parar o arrancar vuelva o salga suave.
func _reach(arm: Dictionary, target: Vector3, heat: float, delta: float) -> void:
	var s: Vector3 = arm["s"]
	var forward: Vector3 = arm["forward"]
	var to_target := Vector3(target.x - s.x, 0.0, target.z - s.z)
	# 1) Base: el giro que pone el punto en el plano del brazo.
	var turn: float = atan2(forward.cross(to_target).dot(Vector3.UP), forward.dot(to_target))
	# 2) Hombro y codo, en ese plano: distancia en horizontal y altura desde el hombro (codo hacia arriba).
	var reach: float = to_target.length()
	var rise: float = target.y - s.y
	var upper: float = arm["upper"]
	var fore: float = arm["fore"]
	var span: float = clampf(sqrt(reach * reach + rise * rise), 0.05, upper + fore - 0.001)
	var aim: float = atan2(rise, reach)
	var spread: float = acos(clampf((upper * upper + span * span - fore * fore) / (2.0 * upper * span), -1.0, 1.0))
	var upper_angle: float = aim + spread
	var fore_angle: float = atan2(rise - upper * sin(upper_angle), reach - upper * cos(upper_angle))
	var shoulder_turn: float = upper_angle - float(arm["upper_rest"])
	var elbow_turn: float = fore_angle - float(arm["fore_rest"]) - shoulder_turn
	# 3) Cada articulación sigue a su objetivo con suavidad (`ARM_SMOOTH`); la muñeca deshace los giros del hombro y del
	#    codo para que la herramienta siga derecha.
	var goal := Vector3(turn, shoulder_turn, elbow_turn) * heat
	var follow: float = 1.0 - exp(-ARM_SMOOTH * delta)
	var now: Vector3 = arm.get("angles", Vector3.ZERO)
	now = now.lerp(goal, follow)
	arm["angles"] = now
	var axis: Vector3 = arm["axis"]
	(arm["yaw"] as Node3D).basis = Basis(Vector3.UP, now.x)
	(arm["shoulder"] as Node3D).basis = Basis(axis, now.y)
	(arm["elbow"] as Node3D).basis = Basis(axis, now.z)
	(arm["wrist"] as Node3D).basis = Basis(axis, -(now.y + now.z))


## Un nodo para dibujar un ítem, colgado de `parent` en `offset`; vacío hasta que `_show_item` le da uno.
func _make_item_node(parent: Node3D, offset: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.position = offset
	node.set_meta(&"base", offset)
	node.visible = false
	parent.add_child(node)
	return node


## Enseña `item` (su modelo de las cintas, a `size`, posado como en las cintas) o lo oculta si es null.
func _show_item(node: MeshInstance3D, item: ItemData, size: float) -> void:
	if item == null:
		node.visible = false
		return
	var mesh: Mesh = ItemModels.mesh_for(item)
	if mesh == null:
		node.visible = false
		return
	if node.mesh != mesh:
		node.mesh = mesh
	node.scale = Vector3.ONE * size
	node.position = (node.get_meta(&"base", Vector3.ZERO) as Vector3) + Vector3(0.0, ItemModels.lift_for(item) * size, 0.0)
	node.visible = true


## Posición de `node` en el espacio del modelo (sumando las transformaciones hasta él, sin usar las globales).
func _position_in_model(node: Node3D) -> Vector3:
	var xform: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != null and parent != _model:
		if parent is Node3D:
			xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform.origin


## Vector en el plano del brazo: (lo que avanza hacia `forward`, lo que sube).
static func _planar(v: Vector3, forward: Vector3) -> Vector2:
	return Vector2(Vector3(v.x, 0.0, v.z).dot(forward), v.y)


## Ángulo del vector sobre la horizontal, en el plano del brazo.
static func _planar_angle(v: Vector3, forward: Vector3) -> float:
	var p: Vector2 = _planar(v, forward)
	return atan2(p.y, p.x)
