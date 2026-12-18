extends Node
## Autoload `Settings` (B5.3, B5.4): opciones gráficas y volúmenes del jugador. Se guardan en `user://settings.cfg`, aparte de la
## partida, y se aplican al arrancar y cada vez que cambian. Valores por defecto: los de D-084.
## Dónde tocar: los valores de cada nivel de sombras en SHADOW_LEVELS y los de la escala en RENDER_SCALES.
## La distancia de las sombras se pone a la luz del sol de cada escena: el `DirectionalLight3D` del grupo «sun».

## Se emite después de aplicar un cambio (p. ej., para que el panel se refresque).
signal changed

const PATH: String = "user://settings.cfg"
## Nombres de las opciones (también son las claves del archivo), por sección del archivo.
const GRAPHICS_OPTIONS: Array[StringName] = [&"fullscreen", &"vsync", &"msaa", &"smaa", &"shadow_quality", &"render_scale", &"veg2_trees"]
const AUDIO_OPTIONS: Array[StringName] = [&"music_volume", &"sfx_volume", &"ambient_volume"]
const CONTROLS_OPTIONS: Array[StringName] = [&"mouse_sensitivity_percent"]
## Sensibilidad del ratón en % (sesión 43, César): la barra va de MOUSE_SENS_MIN a MOUSE_SENS_MAX en pasos de
## MOUSE_SENS_STEP, y el 80 % (MOUSE_SENS_REFERENCE) equivale al valor base de `Player.mouse_sensitivity`, es decir,
## a la sensibilidad que había hasta la sesión 42. Dónde tocar: MOUSE_SENS_REFERENCE si el valor base cambia de sitio.
const MOUSE_SENS_MIN: int = 10
const MOUSE_SENS_MAX: int = 100
const MOUSE_SENS_STEP: int = 5
const MOUSE_SENS_REFERENCE: float = 80.0
## Volumen en pasos de 10 %: 0 = silencio, 10 = 100 %.
const VOLUME_STEPS: int = 10
## Ganancia base de cada bus (mezcla, C1.8): con la barra al máximo el bus suena a esta fracción. César
## tenía que bajar música y efectos al 20–30 %; así el 70 % de música y el 100 % de efectos que vienen por
## defecto suenan como entonces, y la barra conserva todo su recorrido.
const BUS_GAIN: Dictionary[StringName, float] = {&"Music": 0.35, &"SFX": 0.3, &"Ambient": 0.5}
## MSAA por índice: No · 2x · 4x · 8x.
const MSAA_LEVELS: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
## Sombras por índice (Baja · Media · Alta): tamaño del mapa del sol, filtro y distancia máxima en metros.
const SHADOW_LEVELS: Array[Dictionary] = [
	{"size": 2048, "filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "distance": 20.0},
	{"size": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "distance": 30.0},
	{"size": 4096, "filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "distance": 40.0},
]
## Escala de render por índice: 50 % · 75 % · 100 %. Por debajo de 100 % se reescala con FSR.
const RENDER_SCALES: Array[float] = [0.5, 0.75, 1.0]

var fullscreen: bool = true
var vsync: bool = true
var msaa: int = 2 ## índice en MSAA_LEVELS (4x)
var smaa: bool = true
var shadow_quality: int = 2 ## índice en SHADOW_LEVELS (Alta)
var render_scale: int = 2 ## índice en RENDER_SCALES (100 %)
var veg2_trees: bool = false ## roble, pino y palmera de Vegetación 2.0 (sesión 64, de prueba; `Veg2Trees`)
var music_volume: int = 7 ## en décimas: 7 = 70 % (bus «Music»)
var sfx_volume: int = 10 ## en décimas: 10 = 100 % (bus «SFX»)
var ambient_volume: int = 7 ## en décimas: 7 = 70 % (bus «Ambient», sesión 32)
var mouse_sensitivity_percent: int = 80 ## en %: 80 = la sensibilidad base de siempre (sesión 43)


func _ready() -> void:
	_load()
	apply()
	# Las luces del sol que vayan entrando en escena reciben la distancia de sombras elegida.
	get_tree().node_added.connect(_on_node_added)


## Cambia una opción (nombre de OPTIONS), la aplica y la guarda.
func set_option(option: StringName, value: Variant) -> void:
	if not GRAPHICS_OPTIONS.has(option) and not AUDIO_OPTIONS.has(option) and not CONTROLS_OPTIONS.has(option):
		push_warning("Settings: opción desconocida %s" % option)
		return
	set(option, value)
	_clamp_values()
	if CONTROLS_OPTIONS.has(option):
		changed.emit()   # no toca la ventana ni el render: así la barra se arrastra sin tirones
	else:
		apply()
	_save()


## Cuánto se multiplica la sensibilidad base del ratón (1,0 con la barra al 80 %; sesión 43).
func mouse_sensitivity_factor() -> float:
	return float(mouse_sensitivity_percent) / MOUSE_SENS_REFERENCE


## Aplica todas las opciones a la ventana, al render y a las luces del sol.
func apply() -> void:
	var root: Window = get_tree().root
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	root.msaa_3d = MSAA_LEVELS[msaa]
	root.msaa_2d = MSAA_LEVELS[msaa]   # la interfaz también (sesión 32): los hexágonos y el emblema son polígonos 2D
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if smaa else Viewport.SCREEN_SPACE_AA_DISABLED
	root.scaling_3d_scale = RENDER_SCALES[render_scale]
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < RENDER_SCALES.size() - 1 else Viewport.SCALING_3D_MODE_BILINEAR
	var level: Dictionary = SHADOW_LEVELS[shadow_quality]
	RenderingServer.directional_shadow_atlas_set_size(level["size"], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(level["filter"])
	for node: Node in get_tree().get_nodes_in_group(&"sun"):
		_apply_sun(node)
	_apply_volume(&"Music", music_volume)
	_apply_volume(&"SFX", sfx_volume)
	_apply_volume(&"Ambient", ambient_volume)
	changed.emit()


## Volumen de un bus en décimas (0–10). A 0 se silencia del todo.
func _apply_volume(bus_name: StringName, steps: int) -> void:
	var gain: float = BUS_GAIN.get(bus_name, 1.0)
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		push_warning("Settings: no existe el bus de audio %s" % bus_name)
		return
	AudioServer.set_bus_mute(index, steps <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(steps) / VOLUME_STEPS * gain, 0.001)))


## Volumen (dB) del bus «Ambient» según el ajuste: `AmbientPlayer` le suma lo que baja con la música.
func ambient_bus_db() -> float:
	return linear_to_db(maxf(float(ambient_volume) / VOLUME_STEPS * BUS_GAIN[&"Ambient"], 0.001))


func _on_node_added(node: Node) -> void:
	if node is DirectionalLight3D and node.is_in_group(&"sun"):
		_apply_sun(node)


func _apply_sun(node: Node) -> void:
	var sun := node as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = SHADOW_LEVELS[shadow_quality]["distance"]


## Lee el archivo; lo que falte o esté dañado se queda con su valor por defecto.
func _load() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return # primera vez: valores por defecto
	for option: StringName in GRAPHICS_OPTIONS + AUDIO_OPTIONS + CONTROLS_OPTIONS:
		var current: Variant = get(option)
		var stored: Variant = file.get_value(_section(option), String(option), current)
		if typeof(stored) == typeof(current):
			set(option, stored)
	_clamp_values()


func _save() -> void:
	var file := ConfigFile.new()
	for option: StringName in GRAPHICS_OPTIONS + AUDIO_OPTIONS + CONTROLS_OPTIONS:
		file.set_value(_section(option), String(option), get(option))
	var error: Error = file.save(PATH)
	if error != OK:
		push_warning("Settings: no se pudieron guardar las opciones: %s" % error_string(error))


func _section(option: StringName) -> String:
	if CONTROLS_OPTIONS.has(option):
		return "controls"
	return "audio" if AUDIO_OPTIONS.has(option) else "graphics"


func _clamp_values() -> void:
	music_volume = clampi(music_volume, 0, VOLUME_STEPS)
	sfx_volume = clampi(sfx_volume, 0, VOLUME_STEPS)
	ambient_volume = clampi(ambient_volume, 0, VOLUME_STEPS)
	mouse_sensitivity_percent = clampi(mouse_sensitivity_percent, MOUSE_SENS_MIN, MOUSE_SENS_MAX)
	msaa = clampi(msaa, 0, MSAA_LEVELS.size() - 1)
	shadow_quality = clampi(shadow_quality, 0, SHADOW_LEVELS.size() - 1)
	render_scale = clampi(render_scale, 0, RENDER_SCALES.size() - 1)
