class_name UnderwaterView
extends Node3D
## Vista bajo el agua (C9, sesión 37). Va pegada a la cámara del jugador (`Player` la crea en `_ready` y la pone al día
## en `_process`). Con la cámara sumergida enseña dos cuadrados de pantalla completa (las cáusticas y la niebla azul) y
## amortigua el sonido con un filtro de graves en el bus Master. Fuera del agua no hace nada.
## Desde la sesión 38, al salir del agua todo se apaga con un fundido de FADE_TIME segundos; al entrar se enciende de
## golpe, en cuanto la cámara cruza la superficie.
## Dónde tocar: los colores y valores de `underwater.gdshader` y `underwater_caustics.gdshader`, MUFFLE_CUTOFF y FADE_TIME.

const FOG_SHADER: Shader = preload("res://entities/fx/underwater.gdshader")
const CAUSTIC_SHADER: Shader = preload("res://entities/fx/underwater_caustics.gdshader")
const SPLASH_SHADER: Shader = preload("res://entities/fx/underwater_splash.gdshader")
## Frecuencia (Hz) por encima de la que se apaga el sonido bajo el agua.
const MUFFLE_CUTOFF: float = 800.0
## Frecuencia del filtro con el fundido a cero (no se nota: deja pasar todo lo que se oye).
const MUFFLE_OPEN: float = 20000.0
## La cámara cuenta como sumergida ENTER_MARGIN m antes de llegar a la superficie: lo que mide su plano de recorte cercano
## (sesión 38, César: al hundirse muy despacio, una franja de la imagen veía la cara de abajo del agua sin niebla). Deja
## de estarlo cuando sube EXIT_MARGIN m más: así las olas no la hacen parpadear.
const ENTER_MARGIN: float = 0.05
const EXIT_MARGIN: float = 0.02
## Segundos que tarda la vista en volver a la de fuera al salir del agua.
const FADE_TIME: float = 0.35
## Chapuzón al cruzar la superficie (sesión 38): cuánto dura (s) y su fuerza al entrar y al salir (0 a 1).
const SPLASH_TIME: float = 0.45
const SPLASH_ON_ENTER: float = 1.0
const SPLASH_ON_EXIT: float = 0.0   # al salir no queda tan bien (César): solo el fundido
## Capa del chapuzón: por encima de la imagen 3D y por debajo de la interfaz (que va en la capa normal, la 0).
const SPLASH_LAYER: int = -1

## Si la cámara está bajo el agua ahora (sin esperar al fundido).
var is_underwater: bool = false
## Cuánto se ve el efecto (0 fuera, 1 dentro), con el fundido.
var _blend: float = 0.0
var _fog_material: ShaderMaterial
var _caustic_material: ShaderMaterial
var _muffle: AudioEffectLowPassFilter
## Fuerza del chapuzón que queda (1 justo al cruzar, 0 cuando acaba).
var _splash: float = 0.0
var _splash_material: ShaderMaterial
var _splash_rect: ColorRect


func _ready() -> void:
	_caustic_material = _add_quad("UnderwaterCaustics", CAUSTIC_SHADER, 10)
	_fog_material = _add_quad("UnderwaterFog", FOG_SHADER, 11)
	visible = false
	_add_splash()
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = MUFFLE_CUTOFF
	AudioServer.add_bus_effect(0, _muffle)
	AudioServer.set_bus_effect_enabled(0, AudioServer.get_bus_effect_count(0) - 1, false)


func _exit_tree() -> void:
	var index: int = _muffle_index()
	if index >= 0:
		AudioServer.remove_bus_effect(0, index)


## `level`: altura del agua sobre la cámara (`TerrainView.water_level_at`), o NO_WATER_SURFACE si no hay agua.
func update(camera_position: Vector3, level: float) -> void:
	var has_water: bool = level > TerrainView.NO_WATER_SURFACE + 1.0
	var limit: float = level + ENTER_MARGIN + EXIT_MARGIN if is_underwater else level + ENTER_MARGIN
	is_underwater = has_water and camera_position.y < limit
	var target: float = 1.0 if is_underwater else 0.0
	_update_splash(_blend > 0.0, is_underwater)
	var before: float = _blend
	# Al entrar, de golpe (con el fundido se veía la cara de abajo del agua sin niebla); al salir, con el fundido.
	if is_underwater:
		_blend = 1.0
	else:
		_blend = move_toward(_blend, target, get_process_delta_time() / FADE_TIME)
	var shown: bool = _blend > 0.0
	if shown and has_water:
		_fog_material.set_shader_parameter("water_level", level)
		_caustic_material.set_shader_parameter("water_level", level)
	if _blend == before and visible == shown:
		return
	# Curva suave: empieza y acaba despacio.
	var eased: float = smoothstep(0.0, 1.0, _blend)
	_fog_material.set_shader_parameter("strength", eased)
	_caustic_material.set_shader_parameter("strength", eased)
	visible = shown
	var index: int = _muffle_index()
	if index >= 0:
		AudioServer.set_bus_effect_enabled(0, index, shown)
		# El oído va en escala logarítmica: así el sonido se apaga a un ritmo parejo.
		_muffle.cutoff_hz = MUFFLE_CUTOFF * pow(MUFFLE_OPEN / MUFFLE_CUTOFF, 1.0 - eased)


## El chapuzón: un rectángulo de pantalla completa en su propia capa, oculto mientras no se cruza la superficie.
func _add_splash() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UnderwaterSplash"
	layer.layer = SPLASH_LAYER
	add_child(layer)
	_splash_material = ShaderMaterial.new()
	_splash_material.shader = SPLASH_SHADER
	_splash_rect = ColorRect.new()
	_splash_rect.material = _splash_material
	_splash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash_rect.visible = false
	layer.add_child(_splash_rect)


## Empieza un chapuzón si la cámara acaba de cruzar la superficie y va gastando el que haya.
## `was_shown`: si antes de este fotograma se veía la vista de dentro; `now_under`: si ahora está bajo el agua.
func _update_splash(was_shown: bool, now_under: bool) -> void:
	if now_under and not was_shown:
		_start_splash(SPLASH_ON_ENTER, 1.0)   # burbujas que suben
	elif not now_under and is_equal_approx(_blend, 1.0) and SPLASH_ON_EXIT > 0.0:
		_start_splash(SPLASH_ON_EXIT, -1.0)   # justo al salir, gotas que bajan
	if _splash <= 0.0:
		return
	_splash = maxf(_splash - get_process_delta_time() / SPLASH_TIME, 0.0)
	_splash_material.set_shader_parameter("splash", _splash)
	_splash_rect.visible = _splash > 0.0


## `direction`: 1 para que las burbujas suban, -1 para que bajen.
func _start_splash(strength: float, direction: float) -> void:
	_splash = maxf(_splash, strength)
	_splash_material.set_shader_parameter("direction", direction)
	_splash_material.set_shader_parameter("seed", randf() * 100.0)


## Un cuadrado que el shader estira a toda la pantalla (no se recorta nunca: margen de recorte enorme).
func _add_quad(quad_name: String, shader: Shader, priority: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority   # después del agua (0), la cascada (1) y las salpicaduras (2)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.material = material
	var instance := MeshInstance3D.new()
	instance.name = quad_name
	instance.mesh = quad
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 16384.0
	instance.position = Vector3(0.0, 0.0, -0.5)
	add_child(instance)
	return material


func _muffle_index() -> int:
	if _muffle == null:
		return -1
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			return i
	return -1
