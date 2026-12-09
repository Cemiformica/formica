class_name PerfProbe
extends RefCounted
## Medidor temporal (sesión 46, para buscar por qué bajan los fps en el modo construir). Cada parte llama a
## `PerfProbe.add(&"nombre", microsegundos)` y cada REPORT_MS se imprime en Salida la media y el máximo de cada una.
## Para quitarlo: ENABLED = false (o borrar las llamadas cuando sepamos la causa).

const ENABLED: bool = false
const REPORT_MS: int = 2000

static var _sum: Dictionary[StringName, int] = {}
static var _max: Dictionary[StringName, int] = {}
static var _count: Dictionary[StringName, int] = {}
static var _last_report: int = 0


static func add(part: StringName, usec: int) -> void:
	if not ENABLED:
		return
	_sum[part] = _sum.get(part, 0) + usec
	_count[part] = _count.get(part, 0) + 1
	_max[part] = maxi(_max.get(part, 0), usec)
	var now: int = Time.get_ticks_msec()
	if now - _last_report < REPORT_MS:
		return
	_last_report = now
	var parts: PackedStringArray = []
	for key: StringName in _sum:
		parts.append("%s: media %d µs, máx %d µs (×%d)" % [key, roundi(float(_sum[key]) / maxi(_count[key], 1)), _max[key], _count[key]])
	print("PERF  ", "  |  ".join(parts))
	_sum.clear()
	_max.clear()
	_count.clear()
