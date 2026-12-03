extends Node
## Prueba de las olas del agua (C9, sesión 37), solo en datos (solo desarrollo).
## Ejecuta con F6 y mira la pestaña Salida: cada comprobación imprime OK o FALLO.

var _failures: int = 0


func _ready() -> void:
	var total_amplitude: float = 0.0
	for wave: Vector4 in WaterWaves.WAVES:
		total_amplitude += wave.w * WaterWaves.WAVE_SCALE
	_check("cuatro olas (en total, como mucho 16 cm: la orilla está 6 cm sobre el agua y ahí se apagan)",
			WaterWaves.WAVES.size() == 4 and total_amplitude <= 0.16)

	# 1) Sin movimiento (orilla), el agua queda en calma.
	_check("amount 0 = en calma", is_zero_approx(WaterWaves.height_at(Vector2(12.3, 45.6), 7.0, 0.0)))

	# 2) La altura nunca pasa de la suma de las amplitudes, y las olas sí se mueven.
	var highest: float = -INF
	var lowest: float = INF
	for i: int in 40:
		for j: int in 40:
			for t: int in 8:
				var h: float = WaterWaves.height_at(Vector2(i * 1.7, j * 1.3), t * 1.9)
				highest = maxf(highest, h)
				lowest = minf(lowest, h)
	_check("no pasa de las amplitudes", highest <= total_amplitude + 0.0005 and lowest >= -total_amplitude - 0.0005)
	_check("se mueve (más de 3 cm entre cresta y valle)", highest - lowest > 0.03)

	# 3) height_at es coherente con displacement: el punto que se desplaza hasta `target` tiene esa altura.
	var worst: float = 0.0
	for i: int in 200:
		var rest := Vector2(randf_range(0.0, 120.0), randf_range(0.0, 120.0))
		var time: float = randf_range(0.0, 600.0)
		var amount: float = randf()
		var shift: Vector3 = WaterWaves.displacement(rest, time)
		var target: Vector2 = rest + Vector2(shift.x, shift.z) * amount
		worst = maxf(worst, absf(WaterWaves.height_at(target, time, amount) - shift.y * amount))
	_check("height_at coincide con displacement (error < 0,2 mm)", worst < 0.0002)

	# 4) El reloj avanza.
	var before: float = WaterWaves.clock()
	await get_tree().create_timer(0.05).timeout
	_check("el reloj avanza", WaterWaves.clock() > before)

	if _failures == 0:
		print("--- Olas: TODO OK ---")
	else:
		print("--- Olas: %d FALLOS ---" % _failures)


func _check(label: String, ok: bool) -> void:
	if ok:
		print("OK    ", label)
	else:
		_failures += 1
		push_error("FALLO " + label)
