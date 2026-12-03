class_name WaterWaves
extends RefCounted
## Olas de Gerstner del agua (C9, D-208, D-246, sesión 37). **Esta es la única fuente de los números**: `TerrainView`
## se los pasa al shader (`water.gdshader`, uniformes `wave_0` a `wave_3`), que repite aquí la misma fórmula en
## `add_wave()`. Si cambias la fórmula en uno, cámbiala en el otro. El código del juego (nadar, la flotabilidad de
## la barca) usa `height_at()` para saber a qué altura está el agua en un punto.
## Dónde tocar: `WAVES` (olas más grandes o más marcadas) y `STEEPNESS` / `SPEED`.

## Cada ola: x y z de la dirección, longitud de onda (m) y amplitud (m) de la versión suave: en total, ±5 cm.
## Con la rejilla de 0,5 a 1 m de la malla, no bajar de 3,4 m de longitud de onda.
const WAVES: Array[Vector4] = [
	Vector4(1.0, 0.35, 9.0, 0.020),
	Vector4(-0.45, 1.0, 6.0, 0.015),
	Vector4(0.75, -0.65, 4.6, 0.010),
	Vector4(-1.0, -0.3, 3.4, 0.005),
]
## Cuánto se multiplican las amplitudes de `WAVES`: 1 = olas suaves (±5 cm); 2,5 = ±12 cm, más marcadas. Es el número
## que hay que tocar para subir o bajar el oleaje.
const WAVE_SCALE: float = 2.5
## Cuánto se desplazan los puntos en horizontal hacia la cresta (0 = olas de seno; 1 = a punto de formar rizo).
const STEEPNESS: float = 0.5
## Velocidad de las olas respecto al agua profunda real (1 = real; 0,5 = más lenta, de juguete).
const SPEED: float = 0.5
const GRAVITY: float = 9.8


## La hora de las olas, en segundos. La escribe `TerrainView` cada fotograma en el parámetro global `water_time`.
static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0


## Cuánto se mueve el punto del agua que está en reposo en `rest` (x y z del mundo) a la hora `time`:
## x y z son el desplazamiento horizontal y y la altura sobre la superficie en calma.
static func displacement(rest: Vector2, time: float) -> Vector3:
	var result := Vector3.ZERO
	for wave: Vector4 in WAVES:
		var direction: Vector2 = Vector2(wave.x, wave.y).normalized()
		var k: float = TAU / wave.z
		var phase: float = k * direction.dot(rest) - sqrt(GRAVITY * k) * SPEED * time
		var amplitude: float = wave.w * WAVE_SCALE
		result.x += direction.x * STEEPNESS * amplitude * cos(phase)
		result.z += direction.y * STEEPNESS * amplitude * cos(phase)
		result.y += amplitude * sin(phase)
	return result


## Altura del agua sobre la superficie en calma en el punto `point` (x y z del mundo) a la hora `time`.
## `amount` (0 a 1) es cuánto se mueve esa zona: 0 junto a la orilla y 1 en mar abierto (en el shader, COLOR.b).
## Como los puntos también se desplazan en horizontal, se busca qué punto en reposo termina en `point`.
static func height_at(point: Vector2, time: float, amount: float = 1.0) -> float:
	var rest: Vector2 = point
	for _step: int in 2:
		var shift: Vector3 = displacement(rest, time)
		rest = point - Vector2(shift.x, shift.z) * amount
	return displacement(rest, time).y * amount


## Pasa las olas al material del agua.
static func apply(material: ShaderMaterial) -> void:
	for index: int in WAVES.size():
		var wave: Vector4 = WAVES[index]
		material.set_shader_parameter("wave_%d" % index, Vector4(wave.x, wave.y, wave.z, wave.w * WAVE_SCALE))
	material.set_shader_parameter("wave_steepness", STEEPNESS)
	material.set_shader_parameter("wave_speed", SPEED)
