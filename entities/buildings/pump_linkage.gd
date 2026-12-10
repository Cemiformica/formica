class_name PumpLinkage
extends RefCounted
## Cuatro barras de la bomba de balancín del pozo (sesión 52): manivela (botón a `PIN_R` de su eje), biela (largo fijo),
## balancín (perno a `BEAM_ARM` de su eje) y la base. Con estas medidas la manivela da vueltas enteras y el balancín
## oscila unos 24° (de 0° a −23,8°; en reposo está en 0°, el extremo de la carrera). Todo en el plano vertical del modelo
## (x, y de Godot = x, z de Blender). Las medidas son las de `art/tools/well_blockout.py`: si cambian allí, cambian aquí.
## NO subir `PIN_R` sin comprobarlo: pasados ~0,12 m el mecanismo deja de poder girar entero (la prueba lo vigila).
## Lo usa `BuildingView` para mover el modelo; no guarda nada.

## Distancia del botón de la manivela a su eje.
const PIN_R: float = 0.085
## Del eje del balancín a su perno (donde se une la biela).
const BEAM_ARM: float = 0.44
## Donde cuelga el vástago de la cabeza, respecto al eje del balancín.
const HEAD_REL: Vector2 = Vector2(-0.68, -0.14)
## Largo del vástago en reposo (de su base, dentro del cabezal, a la cabeza). Godot lo estira según suba la cabeza.
const ROD_REST_LEN: float = 0.38
## Relación de poleas: la del motor gira tanto más deprisa que la de la manivela como menor es su radio (0,13 / 0,06).
const MOTOR_RATIO: float = 0.13 / 0.06

## Centro de la manivela y eje del balancín, en el modelo.
var crank_center: Vector2
var beam_axis: Vector2
## Largo de la biela: la distancia entre el botón (arriba) y el perno del balancín (a su altura) en reposo.
var pitman_len: float


func _init(p_crank_center: Vector2, p_beam_axis: Vector2) -> void:
	crank_center = p_crank_center
	beam_axis = p_beam_axis
	pitman_len = (crank_center + Vector2(0.0, PIN_R)).distance_to(beam_axis + Vector2(BEAM_ARM, 0.0))


## Posición del botón de la manivela con la manivela girada `crank_angle` (radianes; 0 = botón arriba, positivo = antihorario).
func pin_at(crank_angle: float) -> Vector2:
	return crank_center + Vector2(-sin(crank_angle), cos(crank_angle)) * PIN_R


## Ángulo del balancín (radianes; 0 = reposo, extremo derecho arriba) para esa vuelta de la manivela: el perno queda
## siempre a `pitman_len` del botón (corte de dos círculos, la solución cercana al reposo).
func beam_angle(crank_angle: float) -> float:
	var from_axis: Vector2 = pin_at(crank_angle) - beam_axis
	var dist: float = from_axis.length()
	var cosine: float = (BEAM_ARM * BEAM_ARM + dist * dist - pitman_len * pitman_len) / (2.0 * BEAM_ARM * dist)
	return from_axis.angle() + acos(clampf(cosine, -1.0, 1.0))


## Perno del balancín con el balancín girado `beam_rotation`.
func beam_tip(beam_rotation: float) -> Vector2:
	return beam_axis + Vector2(cos(beam_rotation), sin(beam_rotation)) * BEAM_ARM


## Altura (y del modelo) de donde cuelga el vástago con el balancín girado `beam_rotation`.
func head_height(beam_rotation: float) -> float:
	return beam_axis.y + HEAD_REL.x * sin(beam_rotation) + HEAD_REL.y * cos(beam_rotation)
