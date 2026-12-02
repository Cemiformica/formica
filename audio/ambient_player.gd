class_name AmbientPlayer
extends Node3D
## Sonido ambiente de la isla (sesión 32, César: tranquilo, que no se pise con la música y nada repetitivo). Por capas,
## todo por el bus «Ambient» (con su volumen en los ajustes):
##   - Viento: bucle de fondo sin posición que sube y baja muy despacio.
##   - Mar: un emisor 3D que se pone en el punto de playa más cercano a Mira (solo arena junto al mar: los acantilados
##     no suenan; se pierde tierra adentro). Río: igual, en la casilla de agua que corre más cercana (el lago, quieto, no suena). Cascada: fija.
##   - Pájaros: un trino cada BIRD_EVERY segundos, a 8–20 m de Mira y en alto, con el tono algo cambiado y sin
##     repetir el último.
##   - Grillos: de vez en cuando un rato, con fundido, solo si Mira está sobre césped.
## Mientras suena un tema de música, el ambiente baja MUSIC_DUCK_DB poco a poco; en los silencios vuelve.
## Los sonidos: assets/audio/ambient/ (agua: grabaciones CC0, enlaces en los créditos; viento, pájaros y grillos: Audio Studio, D-196).
## Uso: `add_child(AmbientPlayer.new())`, `setup(player, island, music)`.
## Dónde tocar: los volúmenes (*_DB), las distancias (*_RANGE) y los tiempos de arriba.

const BUS: StringName = &"Ambient"
const WIND: AudioStream = preload("res://assets/audio/ambient/wind_grass.ogg")
const SEA: AudioStream = preload("res://assets/audio/ambient/sea_waves.ogg")
const RIVER: AudioStream = preload("res://assets/audio/ambient/river.ogg")
const WATERFALL: AudioStream = preload("res://assets/audio/ambient/waterfall.ogg")
const CRICKETS: AudioStream = preload("res://assets/audio/ambient/crickets.ogg")
const BIRDS: Array[AudioStream] = [
	preload("res://assets/audio/ambient/bird_1.ogg"),
	preload("res://assets/audio/ambient/bird_2.ogg"),
	preload("res://assets/audio/ambient/bird_3.ogg"),
	preload("res://assets/audio/ambient/bird_4.ogg"),
	preload("res://assets/audio/ambient/bird_5.ogg"),
	preload("res://assets/audio/ambient/bird_6.ogg"),   # jilguero
	preload("res://assets/audio/ambient/bird_7.ogg"),   # tórtola
	preload("res://assets/audio/ambient/bird_8.ogg"),   # chochín
]

const WIND_DB: float = -10.0
const WIND_SWELL_DB: float = 3.0           # cuánto sube y baja el viento
const WIND_SWELL_TIME: float = 23.0        # segundos de cada subida y bajada (no casa con el bucle de 37,5 s)
const SEA_DB: float = -5.0
const SEA_RANGE: float = 35.0              # se deja de oír a esta distancia de la playa
const RIVER_DB: float = -4.0
const RIVER_RANGE: float = 18.0
const WATERFALL_DB: float = 2.0
const WATERFALL_RANGE: float = 40.0
const BIRD_DB: Vector2 = Vector2(-9.0, -3.0)
const BIRD_EVERY: Vector2 = Vector2(6.0, 18.0)
const BIRD_DISTANCE: Vector2 = Vector2(8.0, 20.0)
const BIRD_HEIGHT: Vector2 = Vector2(3.0, 7.0)
const BIRD_PITCH: Vector2 = Vector2(0.9, 1.12)
const CRICKETS_DB: float = -14.0
const CRICKETS_EVERY: Vector2 = Vector2(40.0, 90.0)   # silencio entre una tanda y otra
const CRICKETS_LENGTH: Vector2 = Vector2(15.0, 35.0)  # lo que dura una tanda
const FADE_TIME: float = 3.0
const MUSIC_DUCK_DB: float = -4.0
const DUCK_SPEED: float = 1.0              # dB por segundo
## Cada cuánto se busca de nuevo el punto de costa y de río más cercano (s).
const NEAREST_EVERY: float = 0.5

var _player: Node3D = null
var _island: IslandState = null
var _music: MusicPlayer = null
var _rng := RandomNumberGenerator.new()
var _wind: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _sea: AudioStreamPlayer3D
var _river: AudioStreamPlayer3D
var _waterfall: AudioStreamPlayer3D
var _birds: Array[AudioStreamPlayer3D] = []
## Casillas que suenan (en el mundo, a la altura del agua): borde de la costa y agua que corre.
var _shore_points: PackedVector3Array = PackedVector3Array()
var _river_points: PackedVector3Array = PackedVector3Array()
var _time: float = 0.0
var _nearest_timer: float = 0.0
var _bird_timer: float = 0.0
var _last_bird: int = -1
var _crickets_timer: float = 0.0
var _crickets_on: bool = false
var _crickets_level: float = 0.0
var _duck: float = 0.0


func setup(player: Node3D, island: IslandState, music: MusicPlayer) -> void:
	_player = player
	_island = island
	_music = music
	_find_water()


func _ready() -> void:
	_rng.randomize()
	for stream: AudioStream in [WIND, SEA, RIVER, WATERFALL, CRICKETS]:
		_set_loop(stream)
	_wind = _flat(WIND, WIND_DB)
	_crickets = _flat(CRICKETS, -80.0)
	_sea = _spatial(SEA, SEA_DB, SEA_RANGE)
	_river = _spatial(RIVER, RIVER_DB, RIVER_RANGE)
	_waterfall = _spatial(WATERFALL, WATERFALL_DB, WATERFALL_RANGE)
	for i: int in 2:   # dos, por si un trino empieza antes de que acabe el anterior
		var bird := _spatial(null, 0.0, 45.0)
		bird.autoplay = false
		_birds.append(bird)
	_wind.play(_rng.randf_range(0.0, 30.0))
	_bird_timer = _rng.randf_range(2.0, BIRD_EVERY.x)
	_crickets_timer = _rng.randf_range(10.0, CRICKETS_EVERY.x)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_time += delta
	var at: Vector3 = _player.global_position
	# Viento que sube y baja muy despacio.
	_wind.volume_db = WIND_DB + WIND_SWELL_DB * sin(_time * TAU / WIND_SWELL_TIME)
	# Mar y río: el emisor, en el punto más cercano a Mira.
	_nearest_timer -= delta
	if _nearest_timer <= 0.0:
		_nearest_timer = NEAREST_EVERY
		_place_at_nearest(_sea, _shore_points, at)
		_place_at_nearest(_river, _river_points, at)
	_update_birds(delta, at)
	_update_crickets(delta, at)
	# Con la música sonando, el ambiente baja un poco (poco a poco).
	var target: float = MUSIC_DUCK_DB if _music != null and _music.is_playing() else 0.0
	_duck = move_toward(_duck, target, DUCK_SPEED * delta)
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, Settings.ambient_bus_db() + _duck)


## Playa junto al mar (arena que toca el agua; los acantilados no), agua que corre y la cascada, del plano de la isla.
func _find_water() -> void:
	_shore_points.clear()
	_river_points.clear()
	var layout: IslandLayout = _island.layout if _island != null else null
	if layout == null:
		_sea.stop()
		_river.stop()
		_waterfall.stop()
		return
	var fall_sum := Vector3.ZERO
	var fall_count: int = 0
	for y: int in layout.size.y:
		for x: int in layout.size.x:
			var cell := Vector2i(x, y)
			var ground: IslandLayout.Ground = layout.ground(cell)
			if ground == IslandLayout.Ground.FALL:
				fall_sum += GridMath.cell_center(cell, _island.ground_height(cell))
				fall_count += 1
			elif ground == IslandLayout.Ground.WATER:
				var flow: Variant = layout.water_flow(cell)
				if flow is Vector2i and flow != Vector2i.ZERO and (x + y) % 2 == 0:   # la mitad basta
					_river_points.append(GridMath.cell_center(cell, _island.ground_height(cell)))
			elif ground == IslandLayout.Ground.BEACH:
				for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if layout.ground(cell + side) == IslandLayout.Ground.SEA:
						_shore_points.append(GridMath.cell_center(cell, 0.0))
						break
	if fall_count > 0:
		_waterfall.position = fall_sum / fall_count
	else:
		_waterfall.stop()
	if _river_points.is_empty():
		_river.stop()
	if _shore_points.is_empty():
		_sea.stop()


func _place_at_nearest(emitter: AudioStreamPlayer3D, points: PackedVector3Array, at: Vector3) -> void:
	if points.is_empty():
		return
	var best: Vector3 = points[0]
	var best_distance: float = INF
	for point: Vector3 in points:
		var d: float = point.distance_squared_to(at)
		if d < best_distance:
			best_distance = d
			best = point
	emitter.global_position = best


func _update_birds(delta: float, at: Vector3) -> void:
	_bird_timer -= delta
	if _bird_timer > 0.0:
		return
	_bird_timer = _rng.randf_range(BIRD_EVERY.x, BIRD_EVERY.y)
	var index: int = _rng.randi() % BIRDS.size()
	if BIRDS.size() > 1 and index == _last_bird:
		index = (index + 1 + _rng.randi() % (BIRDS.size() - 1)) % BIRDS.size()
	_last_bird = index
	var bird: AudioStreamPlayer3D = _birds[0] if not _birds[0].playing else _birds[1]
	var angle: float = _rng.randf() * TAU
	var distance: float = _rng.randf_range(BIRD_DISTANCE.x, BIRD_DISTANCE.y)
	bird.global_position = at + Vector3(cos(angle) * distance, _rng.randf_range(BIRD_HEIGHT.x, BIRD_HEIGHT.y),
			sin(angle) * distance)
	bird.stream = BIRDS[index]
	bird.pitch_scale = _rng.randf_range(BIRD_PITCH.x, BIRD_PITCH.y)
	bird.volume_db = _rng.randf_range(BIRD_DB.x, BIRD_DB.y)
	bird.play()


## Grillos: tandas de CRICKETS_LENGTH con silencios de CRICKETS_EVERY; solo suenan sobre el césped.
func _update_crickets(delta: float, at: Vector3) -> void:
	_crickets_timer -= delta
	if _crickets_timer <= 0.0:
		_crickets_on = not _crickets_on
		if _crickets_on:
			_crickets_timer = _rng.randf_range(CRICKETS_LENGTH.x, CRICKETS_LENGTH.y)
			if not _crickets.playing:
				_crickets.play(_rng.randf_range(0.0, 15.0))
		else:
			_crickets_timer = _rng.randf_range(CRICKETS_EVERY.x, CRICKETS_EVERY.y)
	var on_grass: bool = _island == null or _island.is_lawn(Vector2i(floori(at.x), floori(at.z)))
	var wanted: float = 1.0 if _crickets_on and on_grass else 0.0
	_crickets_level = move_toward(_crickets_level, wanted, delta / FADE_TIME)
	_crickets.volume_db = lerpf(-60.0, CRICKETS_DB, sqrt(_crickets_level))
	if _crickets_level <= 0.0 and _crickets.playing and not _crickets_on:
		_crickets.stop()


func _flat(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = stream
	sound.bus = BUS
	sound.volume_db = volume
	add_child(sound)
	return sound


func _spatial(stream: AudioStream, volume: float, reach: float) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.bus = BUS
	sound.volume_db = volume
	sound.max_distance = reach
	sound.unit_size = reach * 0.25
	sound.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(sound)
	if stream != null:
		sound.play(_rng.randf_range(0.0, 20.0))
	return sound


## Los bucles se marcan aquí y no en su importación, para no depender de cómo se importaron.
static func _set_loop(stream: AudioStream) -> void:
	var ogg := stream as AudioStreamOggVorbis
	if ogg != null:
		ogg.loop = true
