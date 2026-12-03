class_name UnderwaterView
extends Node3D
## Vista bajo el agua (C9, sesión 37). Va pegada a la cámara del jugador (`Player` la crea en `_ready` y la pone al día
## en `_process`). Con la cámara sumergida enseña dos cuadrados de pantalla completa (las cáusticas y la niebla azul) y
## amortigua el sonido con un filtro de graves en el bus Master. Fuera del agua no hace nada.
## Dónde tocar: los colores y valores de `underwater.gdshader` y `underwater_caustics.gdshader`, y MUFFLE_CUTOFF.

const FOG_SHADER: Shader = preload("res://entities/fx/underwater.gdshader")
const CAUSTIC_SHADER: Shader = preload("res://entities/fx/underwater_caustics.gdshader")
## Frecuencia (Hz) por encima de la que se apaga el sonido bajo el agua.
const MUFFLE_CUTOFF: float = 800.0
## La cámara cuenta como sumergida a partir de este margen bajo la superficie (m): sin parpadeo justo en el borde.
const UNDER_MARGIN: float = 0.03

var is_underwater: bool = false
var _fog_material: ShaderMaterial
var _caustic_material: ShaderMaterial
var _muffle: AudioEffectLowPassFilter


func _ready() -> void:
	_caustic_material = _add_quad("UnderwaterCaustics", CAUSTIC_SHADER, 10)
	_fog_material = _add_quad("UnderwaterFog", FOG_SHADER, 11)
	visible = false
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
	var under: bool = level > TerrainView.NO_WATER_SURFACE + 1.0 and camera_position.y < level - UNDER_MARGIN
	if under:
		_fog_material.set_shader_parameter("water_level", level)
		_caustic_material.set_shader_parameter("water_level", level)
	if under == is_underwater:
		return
	is_underwater = under
	visible = under
	var index: int = _muffle_index()
	if index >= 0:
		AudioServer.set_bus_effect_enabled(0, index, under)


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
