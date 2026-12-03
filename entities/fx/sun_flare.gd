class_name SunFlare
extends CanvasLayer
## Destellos de lente al mirar el sol (sesión 40, César: «que el sol provoque reflejos al verlo directamente»; segunda
## versión, César: los aros y los hexágonos se veían opacos, marcados y geométricos). Encima de la imagen, sumando luz:
## un **resplandor suave** alrededor del sol y unos pocos **reflejos redondos y difusos**, casi transparentes y de tonos
## distintos (manchas y algún aro fino, como los de una lente de verdad), que cruzan la pantalla del sol hacia el centro y
## más allá. Todo con degradados, sin bordes. Se encienden poco a poco al aparecer el sol en pantalla y se apagan si algo
## lo tapa: una construcción, un árbol o el terreno (un rayo hacia el sol) y **las nubes** (la misma cuenta que
## `sky.gdshader`, en el procesador, para la dirección del sol). Bajo el agua y con una ventana abierta, apagados.
## También le dice al cielo hacia dónde mira la cámara (`view_forward` de `sky.gdshader`), para que los rayos del sol
## cambien con la vista.
## Uso: `var flare := SunFlare.new(); flare.player = player; add_child(flare)` (lo hace `GameHud`).
## Dónde tocar: `GHOSTS` (dónde, de qué tamaño, forma y color va cada reflejo), `HALOS`, `STRENGTH` y `FADE_SPEED`. Si se
## tocan las nubes de `sky.gdshader`, copiar aquí los mismos valores (`CLOUD_*`).

## Jugador (cámara, isla y si está bajo el agua). Se pone antes de añadir este nodo.
var player: Player

## Fuerza de todo el efecto (0–1) y lo deprisa que aparece o se apaga (por segundo).
const STRENGTH: float = 0.6
const FADE_SPEED: float = 3.0
## Resplandor alrededor del sol: [radio (px), color con fuerza]. Manchas de degradado, de la grande y tenue a la pequeña.
const HALOS: Array = [
	[300.0, Color(1.0, 0.88, 0.7, 0.1)],
	[110.0, Color(1.0, 0.92, 0.78, 0.18)],
]
## Reflejos: [posición en la línea sol → centro (0 = sol, 1 = centro, 2 = el otro lado), radio (px), color con fuerza,
## aro (true) o mancha (false)]. Muy tenues: se notan sin tapar nada.
const GHOSTS: Array = [
	[0.55, 16.0, Color(1.0, 0.8, 0.5, 0.06), false],
	[0.9, 44.0, Color(0.55, 0.85, 1.0, 0.05), true],
	[1.25, 10.0, Color(1.0, 0.7, 0.45, 0.08), false],
	[1.55, 26.0, Color(0.6, 1.0, 0.75, 0.04), false],
	[1.95, 80.0, Color(0.6, 0.7, 1.0, 0.035), true],
]
## Por debajo de este margen del borde (en fracción de la pantalla) los destellos se van apagando.
const EDGE_FADE: float = 0.12
## Distancia del rayo que mira si algo tapa el sol (m).
const OCCLUSION_REACH: float = 400.0
## Nubes: los mismos valores que `sky.gdshader` (cloud_cover, cloud_scale, horizon_thin, cloud_edge, cloud_speed,
## cloud_morph, cloud_wind). Por encima de `CLOUD_BLOCK` de espesor, la nube tapa el sol del todo.
const CLOUD_COVER: float = 0.45
const CLOUD_SCALE: float = 0.55
const CLOUD_HORIZON_THIN: float = 0.1
const CLOUD_EDGE: float = 0.006
const CLOUD_SPEED: float = 0.008
const CLOUD_MORPH: float = 0.006
const CLOUD_WIND: Vector2 = Vector2(1.0, 0.35)

var _canvas: Control
var _sun: DirectionalLight3D = null
var _sky_material: ShaderMaterial = null
## Lo encendido que está ahora (0–1), la posición del sol en pantalla y la del centro.
var _shown: float = 0.0
var _sun_point: Vector2 = Vector2.ZERO
var _target: float = 0.0
## Degradados redondos (mancha y aro fino), hechos una vez.
var _blob: Texture2D
var _ring: Texture2D


func _ready() -> void:
	layer = 3   # por debajo de la interfaz (mira, barra, ventanas)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_canvas.material = additive
	_canvas.draw.connect(_draw_flare)
	add_child(_canvas)
	# Mancha: blanca en el centro y que se desvanece despacio hasta el borde (sin canto). Aro: transparente por dentro, una
	# franja suave cerca del borde y transparente otra vez.
	_blob = _radial([0.0, 0.2, 0.5, 1.0], [1.0, 0.55, 0.15, 0.0])
	_ring = _radial([0.0, 0.62, 0.82, 0.9, 1.0], [0.08, 0.06, 0.6, 0.35, 0.0])


## Textura redonda de 128 px con la transparencia de `alphas` en las distancias `offsets` (0 centro, 1 borde).
func _radial(offsets: Array[float], alphas: Array[float]) -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	var colors := PackedColorArray()
	for alpha: float in alphas:
		colors.append(Color(1.0, 1.0, 1.0, alpha))
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 128
	return texture


func _process(delta: float) -> void:
	if _sun == null or not is_instance_valid(_sun):
		_sun = get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
	_send_view_to_sky()
	_target = _visibility()
	_shown = move_toward(_shown, _target, FADE_SPEED * delta)
	_canvas.queue_redraw()


## El cielo dibuja los rayos según hacia dónde se mira.
func _send_view_to_sky() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if _sky_material == null:
		var environment: Environment = camera.get_world_3d().environment
		if environment != null and environment.sky != null:
			_sky_material = environment.sky.sky_material as ShaderMaterial
		if _sky_material == null:
			return
	_sky_material.set_shader_parameter(&"view_forward", -camera.global_transform.basis.z)


## Cuánto se debería ver (0–1): sol delante y en pantalla, sin nada ni ninguna nube delante.
func _visibility() -> float:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _sun == null or camera == null or player == null:
		return 0.0
	if WindowManager.is_open() or (player.underwater != null and player.underwater.is_underwater):
		return 0.0
	var to_sun: Vector3 = _sun.global_transform.basis.z.normalized()   # hacia el sol (la luz viaja por −Z)
	if to_sun.y <= 0.0:
		return 0.0
	var far_point: Vector3 = camera.global_position + to_sun * 1000.0
	if camera.is_position_behind(far_point):
		return 0.0
	var screen: Vector2 = _canvas.size
	_sun_point = camera.unproject_position(far_point)
	var uv: Vector2 = _sun_point / screen
	var edge: float = minf(minf(uv.x, 1.0 - uv.x), minf(uv.y, 1.0 - uv.y))
	if edge <= 0.0:
		return 0.0
	var on_screen: float = clampf(edge / EDGE_FADE, 0.0, 1.0)
	# ¿Algo delante? (construcciones, árboles, terreno; los juncos están en otra capa)
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + to_sun * OCCLUSION_REACH)
	query.exclude = [player.get_rid()]
	if not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return 0.0
	return on_screen * (1.0 - _cloud_cover_at(to_sun))


func _draw_flare() -> void:
	if _shown <= 0.001:
		return
	var strength: float = _shown * STRENGTH
	for halo: Array in HALOS:
		_soft(_blob, _sun_point, halo[0], halo[1], strength)
	var center: Vector2 = _canvas.size * 0.5
	for ghost: Array in GHOSTS:
		_soft(_ring if ghost[3] else _blob, _sun_point.lerp(center, ghost[0]), ghost[1], ghost[2], strength)


## Dibuja la textura redonda `texture` de radio `radius` en `at`, teñida de `color` y con su fuerza por `strength`.
func _soft(texture: Texture2D, at: Vector2, radius: float, color: Color, strength: float) -> void:
	var tint: Color = color
	tint.a *= strength
	_canvas.draw_texture_rect(texture, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, tint)


# --- Nubes: copia de `cloud_density` de sky.gdshader, para la dirección del sol ---

## Cuánto tapa la nube el sol (0 = cielo limpio, 1 = nube espesa), como `cloud_mask` en `sky.gdshader`.
func _cloud_cover_at(dir: Vector3) -> float:
	var plane: Vector2 = Vector2(dir.x, dir.z) / maxf(dir.y, 0.02)
	var far: float = plane.length()
	var detail: float = 1.0 - smoothstep(2.0, 7.0, far)
	var time: float = fmod(Time.get_ticks_msec() / 1000.0, 3600.0)   # el TIME de los shaders (vuelve a 0 cada hora)
	var n: float = _cloud_density(plane * CLOUD_SCALE, detail, time)
	var threshold: float = lerpf(0.72, 0.32, CLOUD_COVER) + CLOUD_HORIZON_THIN * smoothstep(1.2, 6.0, far)
	var edge: float = CLOUD_EDGE * (1.0 + far * far * 0.5) + 0.02   # algo más suave: el sol no se apaga de golpe
	return smoothstep(threshold - edge, threshold + edge, n) * smoothstep(0.02, 0.12, dir.y)


func _cloud_density(p: Vector2, detail: float, time: float) -> float:
	var wind: Vector2 = CLOUD_WIND.normalized()
	var side := Vector2(-wind.y, wind.x)
	var warp := Vector2(_perlin(p * 0.7 + wind * time * CLOUD_MORPH),
			_perlin(p * 0.7 + Vector2(5.2, 1.3) - side * time * CLOUD_MORPH))
	p += warp * 0.3
	var value: float = 0.0
	var amplitude: float = 0.5
	for i: int in 5:
		var drift: Vector2 = wind * time * CLOUD_SPEED * (1.0 + 0.35 * i) + side * time * CLOUD_MORPH * (i - 1.5)
		var weight: float = detail if i >= 3 else 1.0
		value += amplitude * weight * _perlin(p + drift)
		# mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p, en GLSL por columnas
		p = Vector2(0.8 * p.x - 0.6 * p.y, 0.6 * p.x + 0.8 * p.y) * 2.03 + Vector2(11.7, 5.3)
		amplitude *= 0.5
	return value + 0.5


func _perlin(p: Vector2) -> float:
	var cell := Vector2(floorf(p.x), floorf(p.y))
	var f: Vector2 = p - cell
	var u := Vector2(f.x * f.x * f.x * (f.x * (f.x * 6.0 - 15.0) + 10.0), f.y * f.y * f.y * (f.y * (f.y * 6.0 - 15.0) + 10.0))
	var a: float = _gradient(cell).dot(f)
	var b: float = _gradient(cell + Vector2(1.0, 0.0)).dot(f - Vector2(1.0, 0.0))
	var c: float = _gradient(cell + Vector2(0.0, 1.0)).dot(f - Vector2(0.0, 1.0))
	var d: float = _gradient(cell + Vector2(1.0, 1.0)).dot(f - Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


func _gradient(cell: Vector2) -> Vector2:
	var angle: float = _hash(cell) * TAU
	return Vector2(cos(angle), sin(angle))


func _hash(p: Vector2) -> float:
	var p3 := Vector3(_fract(p.x * 0.1031), _fract(p.y * 0.1031), _fract(p.x * 0.1031))
	var k: float = p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3(33.33, 33.33, 33.33))
	p3 += Vector3(k, k, k)
	return _fract((p3.x + p3.y) * p3.z)


func _fract(x: float) -> float:
	return x - floorf(x)
