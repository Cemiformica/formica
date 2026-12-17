class_name BuildingView
extends Interactable
## Pieza visible de una construcción colocada (B2.4c). Solo MUESTRA los datos de su `PlacedBuilding`
## (D-046): la crea y la borra `IslandView`. Si el `BuildingData` tiene `scene`, la usa girada y
## reflejada; si no, una caja provisional con un cubito por puerto (azul = entrada, naranja = salida).
## Encima, un texto flotante con el contenido y el progreso de la máquina, leído en cada fotograma. Solo se
## ve en la construcción que miras a alcance de E (B5, César); es provisional hasta las ventanas de B6.
## Las cintas son una losa baja con una flecha, y sus ítems se ven como cubitos del color de cada ítem.
## Los postes son un palo alto; los generadores, una losa azulada (B2.6b). E sobre un generador
## rearma el fusible de su red; sobre una máquina, hace el intercambio rápido provisional.
## Con modelo real (B3): pone el puerto estándar en cada `PortData` (D-079), con su lengüeta de cinta
## visible solo si está conectado; ilumina el borne si tiene cable; y el cable se engancha en el nodo
## «cable_anchor» del modelo. Las máquinas con modelo muestran su estado (B3): mientras trabajan, la brasa
## («ember_window…») brilla y parpadea, sale humo de cada «smoke_origin…» (del color `smoke_color` de su
## construcción) y el fuelle («bellows_pivot») bombea;
## al parar, todo se apaga poco a poco. Dónde tocar: colores y ritmos en las constantes EMBER_… y BELLOWS_….

const BODY_HEIGHT: float = 1.0
const BODY_COLOR: Color = Color(0.55, 0.5, 0.45)
const GENERATOR_COLOR: Color = Color(0.15, 0.25, 0.5)
const POLE_COLOR: Color = Color(0.45, 0.32, 0.2)
const POLE_HEIGHT: float = 2.0
const GENERATOR_HEIGHT: float = 0.5
const COLOR_INPUT: Color = Color(0.2, 0.5, 1.0)
const COLOR_OUTPUT: Color = Color(1.0, 0.55, 0.1)
## Altura de la superficie de la cinta (la banda del modelo está a 0,125 m, D-079).
const BELT_HEIGHT: float = 0.125
const BELT_COLOR: Color = Color(0.25, 0.25, 0.27)
const ARROW_COLOR: Color = Color(0.85, 0.85, 0.8)
## Puertos estándar (D-079): se modelan en el lado norte de su casilla, con el origen en su centro.
const PORT_INPUT_SCENE: PackedScene = preload("res://assets/models/buildings/port_input.glb")
const PORT_OUTPUT_SCENE: PackedScene = preload("res://assets/models/buildings/port_output.glb")
## Puerto de fluidos (sesión 51): el de las cintas con el bisel y los tornillos azules (`Fluidos.md` §4).
const PORT_FLUID_SCENE: PackedScene = preload("res://assets/models/buildings/port_fluid.glb")
## Color del borne con un cable conectado (verde brillante, petición de César: se entiende mejor).
const CABLE_LIGHT_COLOR: Color = Color(0.6, 0.95, 0.3)
## Brasa: color encendido, color apagado, brillo máximo y velocidad de encendido y apagado (por segundo).
const EMBER_COLOR: Color = Color(1.0, 0.5, 0.15)
const EMBER_DARK: Color = Color(0.18, 0.08, 0.05)
const EMBER_AMBER: Color = Color(1.0, 0.72, 0.22)
const EMBER_ENERGY: float = 1.2
const EMBER_FADE_IN: float = 1.5
const EMBER_FADE_OUT: float = 0.5
## Segundos que se sigue considerando «trabajando» tras el último avance (Simulation da 10 pasos/s).
const WORKING_HOLD: float = 0.3
## Fuelle: veces por segundo y cuánto se aplasta (0,35 = hasta el 65 % de su altura).
const BELLOWS_RATE: float = 0.9
const BELLOWS_SQUEEZE: float = 0.35
## Luz de estado de los generadores («status_light…», B3.7, colores de César): ámbar sin cable; verde
## con cable y el fusible armado; si salta, parpadea en rojo (STATUS_BLINK_RATE veces por segundo) para
## que se vea dónde rearmarlo.
const STATUS_COLOR: Color = Color(1.0, 0.72, 0.23)
const STATUS_OK_COLOR: Color = CABLE_LIGHT_COLOR
const STATUS_TRIPPED_COLOR: Color = Color(1.0, 0.18, 0.12)
const STATUS_DARK: Color = Color(0.12, 0.1, 0.08)
const STATUS_ENERGY: float = 1.5
const STATUS_BLINK_RATE: float = 1.5
## Taladro del extractor (B3.7): vueltas por segundo en radianes, cuánto baja (m) y cuántas veces por
## segundo; y cada cuánto sale una nubecita de polvo de la broca (César) mientras trabaja.
const DRILL_SPIN: float = 9.0
const DRILL_BOB: float = 0.05
const DRILL_BOB_RATE: float = 1.5
const DUST_INTERVAL: float = 0.6
## Talador (B3.7, D-092): mordiscos por segundo de la mandíbula y cuánto se cierra cada hoja (radianes);
## cuánto tantean las antenas (radianes); madera por tronco de las bandejas (lo que da un árbol) y color
## de las virutas que saltan en cada mordisco.
const JAW_RATE: float = 2.0
const JAW_BITE: float = 0.6
const ANTENNA_SWAY: float = 0.22
const LOG_WOOD: int = 4
const CHIPS_COLOR: Color = Color(0.85, 0.68, 0.45)
## Trituradora (sesión 47, D-404): vueltas de los rodillos y de los engranajes (radianes/s, con el «calor»); color del
## cristal (si un modelo lo trae), del polvo que cae por el peine según lo que sale (gris la grava, negro el carbón, pardo
## rojizo la escoria; lo demás, el polvo de siempre) y de los TROCITOS que saltan donde muerden los rodillos según lo que
## entra (César: «que se vea triturar algo»).
const ROLLER_SPIN: float = 3.5
const GEAR_SPIN: float = 2.5
const CHUNK_COLORS: Dictionary[StringName, Color] = {
	&"stone": Color(0.62, 0.6, 0.56),
	&"slag": Color(0.42, 0.29, 0.21),   # sesión 48: pardo, como la escoria y la escoria triturada
	&"charcoal": Color(0.13, 0.12, 0.11),
}
const CHUNK_DEFAULT_COLOR: Color = Color(0.55, 0.52, 0.48)
const GLASS_COLOR: Color = Color(0.72, 0.88, 1.0, 0.22)
const CRUSH_DUST_COLORS: Dictionary[StringName, Color] = {
	&"gravel": Color(0.72, 0.71, 0.68),
	&"crushed_charcoal": Color(0.1, 0.1, 0.11),
	&"crushed_slag": Color(0.45, 0.33, 0.24),
}
## Rueda hidráulica (D-094): vueltas por segundo de la rueda (radianes/s), cada cuánto salpica y de qué color.
const WHEEL_SPIN: float = 0.8
## La rueda baja un poco para que sus aspas entren en el agua (C5.3d: tocaban la superficie por arriba).
const WHEEL_DIP: float = 0.15
const SPLASH_INTERVAL: float = 0.45
const SPLASH_COLOR: Color = Color(0.78, 0.92, 1.0)
# Banco de trabajo (D-095): la manivela y el carrete giran mientras fabrica, la bobina crece con el
# progreso y el flexo del Nexo se enciende (bombilla y un foco cálido de verdad, sin sombras: es barato).
const CRANK_SPIN: float = 5.0
## Aspas del ventilador de la carbonera eléctrica (sesión 57), en radianes por segundo a pleno.
const FAN_SPIN: float = 14.0
## Bomba de balancín del pozo (sesión 52): radianes/s de la manivela a pleno ritmo (un cabeceo cada ~2,6 s), la velocidad
## mínima con una sola salida (de 0 a 1; con todas conectadas, a pleno) y lo que tarda en arrancar y en pararse (por segundo).
const PUMP_SPIN: float = 2.4
const PUMP_MIN_SPEED: float = 0.55
const PUMP_START: float = 0.8
const PUMP_STOP: float = 0.5
const SPOOL_SPIN: float = 7.0
const COIL_MIN_SCALE: float = 0.47 ## grosor del hilo con el carrete vacío (el núcleo de madera se ve)
const LAMP_COLOR: Color = Color(1.0, 0.8, 0.52)
const LAMP_DARK: Color = Color(0.3, 0.3, 0.28)
const LAMP_BULB_ENERGY: float = 2.5
const LAMP_LIGHT_ENERGY: float = 1.6
## Efecto al colocar (B5.4): color del polvo, tiempo que tarda en crecer (igual que el zumbido del sonido,
## hasta el golpe: art/tools/make_sounds.py, materialize_m1), tamaño inicial, duración del rebote y aplastamiento.
const PLACE_DUST_COLOR: Color = Color(0.56, 0.47, 0.34)
const PLACE_GROW_TIME: float = 0.2
const PLACE_GROW_START: float = 0.15
const PLACE_POP_TIME: float = 0.35
const PLACE_POP_SQUASH: float = 0.2
## Capas de colisión de las cintas: la 1 (sólidas, B3.7, César: el jugador ya no las atraviesa; las
## sube andando gracias al escalón automático de `Player`) y la 2 (la de siempre de las cintas, por si
## algún rayo las busca solo a ellas).
const BELT_COLLISION_LAYER: int = 1 | 2
## Alto del choque de la cinta: el borde de arriba de sus paredes (conveyor_blockout.py, WALL_TOP_Z).
const BELT_COLLISION_HEIGHT: float = 0.23

## Un material por ítem, compartido por todos los cubitos de todas las cintas.
static var _item_materials: Dictionary[ItemData, StandardMaterial3D] = {}
## Punto de enganche del cable de cada modelo, en su espacio local sin girar (null si no tiene).
## Se calcula una vez por tipo de construcción.
static var _anchor_cache: Dictionary = {}
## Tomas de cable de cada modelo (sesión 36): BuildingData → Array[Transform3D] en el marco del modelo, sin girar.
static var _socket_cache: Dictionary = {}
## Chispa de la clavija: proceso y malla compartidos por todas las construcciones.
static var _spark_process: ParticleProcessMaterial = null
static var _spark_mesh: QuadMesh = null
## Clavija de los cables (sesión 36, Puertos-de-cable.md): entra en la toma y de ella salen todos los cables.
const PLUG_SCENE: PackedScene = preload("res://assets/models/props/cable_plug.glb")
## De la boca de la toma a la punta de la clavija, por donde salen los cables (cable_plug_blockout.py).
const PLUG_LENGTH: float = 0.105
## Animación de la clavija al enchufar y desenchufar (sesión 36): de dónde llega (m, hacia fuera de la toma) y
## cuánto tarda.
const PLUG_TRAVEL: float = 0.07
const PLUG_IN_TIME: float = 0.16
const PLUG_OUT_TIME: float = 0.12
## Al encajar la clavija: un «clac» (Audio Studio, sesión 36) y una chispa pequeña en la boca de la toma.
const PLUG_SOUND: AudioStream = preload("res://assets/audio/cable_plug.wav")
## Al quitar un cable: el chispazo al revés y un «clac» más agudo (mezcla de la sesión 36).
const UNPLUG_SOUND: AudioStream = preload("res://assets/audio/cable_unplug.wav")
## Los sonidos de enchufar y desenchufar que llegan en este margen (las dos puntas de un mismo cable) se juntan en uno.
const PLUG_SOUND_MERGE_MSEC: int = 150
## Hora (ms) del último sonido de clavija de cualquier construcción; compartida para poder juntar las dos puntas.
static var _last_plug_sound_msec: int = -1000
const SPARK_COLOR: Color = Color(1.0, 0.82, 0.45)
const SPARK_COUNT: int = 10
const SPARK_LIFETIME: float = 0.3
## Material del borne encendido, compartido por todos.
static var _cable_light: StandardMaterial3D = null
## Humo de juguete: material de partículas y bolita, compartidos por todas las chimeneas.
## Un material de partículas por color de humo, compartido por todas las chimeneas de ese color.
static var _smoke_processes: Dictionary[Color, ParticleProcessMaterial] = {}
static var _smoke_mesh: ArrayMesh = null

## Rojo translúcido encima de lo marcado para desmontar (C2.2), compartido por todas.
static var _marked_material: StandardMaterial3D = null

## Construcción que muestra.
var placed: PlacedBuilding
## Césped (sesión 28, César: alrededor de los postes y de las máquinas que no llenan su casilla quedaba un hueco):
## rectángulo que ocupa el modelo en el suelo (X, Z), en coordenadas de esta vista, medido al colocarla con las piezas en
## reposo (`measure_ground_rect`). Sin área = sin modelo: el césped se quita en la casilla entera.
var ground_rect: Rect2 = Rect2()
## Isla a la que pertenece (para preguntar por su red eléctrica).
var island: IslandState

## Solo cintas: dirección de avance (hacia la salida) y los ítems que lleva (su modelo, o un cubo de su color si
## no tiene; sesión 28).
var _belt_forward: Vector3 = Vector3.ZERO
var _belt_cubes: Array[MeshInstance3D] = []
## Cintas que juntan: un ítem por boca (sesión 33, D-241). Como mucho tres bocas (la cuarta es la salida).
var _mouth_cubes: Array[MeshInstance3D] = []
## Cintas que dividen: los ítems de los brazos de salida (cola por salida, sesión 33). Se crean según hacen falta.
var _exit_cubes: Array[MeshInstance3D] = []
static var _item_box: BoxMesh = null
## Solo cintas con modelo: en cada extremo, la vuelta de banda (si está libre) o el tramo de unión
## (si está conectado). Índices de sus puertos de entrada (atrás) y salida (delante).
var _belt_end_back: Node3D = null
var _belt_end_front: Node3D = null
var _belt_join_back: Node3D = null
var _belt_join_front: Node3D = null
## Acople con el puerto (sesión 51, César): capota en arco en el extremo unido a una máquina, y las puntas de los largueros,
## que se esconden ahí (la franja naranja de la capota sigue el larguero). `_belt_dock_sides`: lados sin girar con máquina.
var _belt_dock_back: Node3D = null
var _belt_dock_front: Node3D = null
var _belt_rail_tip_back: Node3D = null
var _belt_rail_tip_front: Node3D = null
var _belt_dock_sides: Array[int] = []
var _belt_in_port: int = -1
var _belt_out_port: int = -1
## ¿Tiene la cinta alguna salida conectada? (el ítem de delante puede asomar por ella al dibujarlo)
var _belt_out_linked: bool = false
## Solo cintas (C2b, D-118): dirección en el mundo de cada lado SIN girar (índice = `PortData.PortSide`).
var _belt_side_dirs: Array[Vector3] = []
## Solo cintas con modelo. Forma (como en Alchemy Factory): recta, curva en L o cruce (T o X).
## Cuerpo recto; curvas «left» y «right» ({"body", "band", "join", "end"}); cruce: centro, triángulo y,
## por cada lado sin girar, sus piezas ({"open", "in", "out", "closed"}, giradas hacia ese lado).
enum BeltShape { STRAIGHT, CORNER, HUB }
var _belt_shape: BeltShape = BeltShape.STRAIGHT
## Giro de la banda (sesión 49): 1 curva a la izquierda, −1 a la derecha, 0 recta o cruce. Lo leen las cintas vecinas.
var _band_turn: int = 0
## Mallas de banda que reciben la forma de las vecinas (`back_turn`, `front_turn` del shader, sesión 49).
var _band_meshes: Array[MeshInstance3D] = []
var _belt_body: Node3D = null
var _belt_corners: Dictionary[String, Dictionary] = {}
var _belt_hub: Node3D = null
var _belt_hub_arms: Dictionary[int, Dictionary] = {}
## Postes de cada esquina del cruce (0 = noreste, 1 = sureste…): «miter», «a» y «b» (ver conveyor_blockout.py).
var _belt_hub_posts: Dictionary[int, Dictionary] = {}
## Banda del cruce, creada por código según el camino (dibujo de César): una malla por combinación de
## lados, compartida por todos los cruces iguales.
var _belt_hub_band: MeshInstance3D = null
static var _hub_band_meshes: Dictionary[String, ArrayMesh] = {}
static var _hub_seam_material: StandardMaterial3D = null
const BELT_BAND_MATERIAL: ShaderMaterial = preload("res://assets/materials/belt_band.tres")
## Banda de las curvas (sesión 49): el mismo shader, que en ellas mide por el ángulo para no deformar el dibujo.
const BELT_BAND_CURVE_MATERIALS: Dictionary[String, ShaderMaterial] = {
	"left": preload("res://assets/materials/belt_band_curve_left.tres"),
	"right": preload("res://assets/materials/belt_band_curve_right.tres"),
}
## Medidas de la banda (las de conveyor_blockout.py): media anchura, altura y repeticiones por metro.
const HUB_BAND_HALF: float = 0.19
const HUB_BAND_Y: float = 0.125
const HUB_BAND_TEX_PER_M: float = 2.0
## Si es una curva: lados sin girar por los que entra y sale.
var _belt_corner_entry: int = -1
var _belt_corner_exit: int = -1
## Solo con modelo: lengüeta de cada puerto (mismo orden que `placed.get_ports()`; null si no tiene) y aislante del borne.
var _port_tongues: Array[Node3D] = []
var _insulator: MeshInstance3D = null
## Aros de luz de cada toma («cable_insulator», «cable_insulator_b»…), en el orden de `cable_sockets`.
var _insulators: Array[MeshInstance3D] = []
## Clavijas puestas: índice de la toma → nodo.
var _plugs: Dictionary[int, Node3D] = {}
## false hasta la primera llamada a `set_cabled`: las clavijas de una partida cargada aparecen sin animación.
var _plugs_shown: bool = false
## Cables que llegaban a cada toma la última vez (índice → número): si llega uno más a una clavija que ya estaba,
## suena el «clac» sin animarla.
var _socket_cables: Dictionary[int, int] = {}
## Modelo con piezas de unión (sesión 32); null si no se une con nada.
var _join_model: Node3D = null
## Con puertos de fluidos (sesión 51, el pozo): su modelo, para quitar el tapón (`fluid_cap_<n>`) de los puertos conectados.
var _fluid_model: Node3D = null
## Tubería (sesión 53): vecina por donde entra la pieza que se ve (recta o codo; lado de su primera letra), para el caudal
## del letrero; 0 en la caja de unión (el letrero enseña entonces el de la red entera).
var _pipe_from: int = 0
var _pipe_is_hub: bool = false
## Parcela de cultivo (sesión 48, abono): grumos de abono sobre la tierra, tantos como cargas le queden. No se oscurece la
## tierra (César: parecería mojada, y eso queda para el riego): los grumos se ven quietos, como abono echado.
const FERTILIZER_CRUMBS_PER_CHARGE: int = 14
## Pardos cálidos de tierra (César: con grises parecía gravilla) y hebras de esparto, secas y alguna verde.
const FERTILIZER_CRUMB_COLORS: Array[Color] = [Color(0.42, 0.27, 0.15), Color(0.33, 0.2, 0.11), Color(0.52, 0.36, 0.2),
		Color(0.25, 0.15, 0.08)]
const FERTILIZER_STRAW_COLORS: Array[Color] = [Color(0.86, 0.74, 0.44), Color(0.5, 0.58, 0.26)]
## Medio lado de la tierra de la parcela donde caen los grumos (dentro de los troncos del borde).
const FERTILIZER_SPREAD: float = 0.36
var _fertilizer_crumbs: MultiMeshInstance3D = null
## Solo máquinas con modelo: material propio de la brasa, humo, pivote del fuelle y estado del calor.
var _ember_material: StandardMaterial3D = null
## Brasas de juguete (César): un material por grupo («ember_window_…_0…2»), cada uno con su ritmo y su tono,
## para que unas se aviven mientras otras se apagan, como un fuego visto por una mirilla.
var _ember_materials: Array[StandardMaterial3D] = []
var _ember_rates: PackedFloat32Array = []
var _ember_phases: PackedFloat32Array = []
## Humo de cada «smoke_origin…» del modelo (una o varias columnas).
var _smokes: Array[GPUParticles3D] = []
var _bellows: Node3D = null
## Ventilador (sesión 57, carbonera eléctrica): «fan_pivot», gira sobre su Z mientras trabaja.
var _fan: Node3D = null
## Horno de pozo (sesión 57): sus brasas siguen al termómetro (`PlacedBuilding.heat`), con una luz cálida en la boca.
var _pit_material: StandardMaterial3D = null
var _pit_light: OmniLight3D = null
var _pit_sparks: GPUParticles3D = null   # chispas que suben de la boca mientras se sopla (sesión 57)
## Hoguera (sesión 57): fuego abierto (luz, llamas, brasas, chispas y crepitar), troncos de la pila del carbón que se
## oscurecen según avanza la receta y sus brasas.
var _cook_glow: LanternGlow = null
var _cook_recipe: RecipeData = null
var _charcoal_wood: MeshInstance3D = null
var _charcoal_material: StandardMaterial3D = null
var _charcoal_glow_material: StandardMaterial3D = null
var _charcoal_burnt: float = 0.0   # lo quemados que se ven ahora los troncos (0 claros, 1 carbón), con un fundido suave
## Solo extractores con modelo: taladro (gira y sube y baja) y punto de donde sale el polvo.
var _drill: Node3D = null
var _drill_rest: Vector3 = Vector3.ZERO
var _dust_origin: Node3D = null
var _dust_timer: float = 0.0
## Solo extractores con modelo: mineral de las mirillas, que sube según lo lleno que esté el almacén.
var _store_fill: Node3D = null
## Todos los grupos de mirillas («store_fill_pivot…»): la caja logística tiene los de atrás y los de delante
## de cada versión (César); los de las versiones ocultas se escalan igual, pero no se ven.
var _store_fills: Array[Node3D] = []
var _store_fill_painted: bool = false
## Solo almacenes: ítem del que están pintadas las mirillas ahora.
var _store_fill_item: ItemData = null
## Solo taladores con modelo: hojas de la mandíbula (giran en Y; el signo dice hacia dónde cierran),
## antenas que tantean, punto de donde saltan las virutas y troncos de las bandejas, en orden.
var _jaws: Array[Node3D] = []
var _jaw_signs: Array[float] = []
var _antennas: Array[Node3D] = []
var _chips_origin: Node3D = null
var _bite_closed: bool = false
## Solo la trituradora (sesión 47): rodillos (giran en X, cada uno en un sentido), engranajes de los costados (giran en Z)
## y los trocitos que saltan entre los rodillos, con el material de su color.
var _is_crusher: bool = false
## Solo la ensambladora (sesión 50): brazos e ítems de las bandejas (`AssemblerRig`).
var _assembler: AssemblerRig = null
var _rollers: Array[Node3D] = []
var _roller_signs: Array[float] = []
var _gears: Array[Node3D] = []
var _chunks: GPUParticles3D = null
var _chunk_material: StandardMaterial3D = null
var _store_logs: Array[Node3D] = []
## Talador (sesión 32): una madeja de esparto en el sitio de cada tronco, para cuando guarda fibra.
var _store_bundles: Array[Node3D] = []
## Lo mismo con los haces de juncos (sesión 46), tras los de esparto.
var _store_rushes: Array[Node3D] = []
## Solo rueda hidráulica: la rueda que gira, su sentido (las paletas de abajo van con la corriente),
## dónde salpica (local al modelo, ya del lado por el que salen del agua) y el modelo.
var _wheel: Node3D = null
var _wheel_sign: float = 1.0
var _splash_local: Vector3 = Vector3.ZERO
var _splash_timer: float = 0.0
var _crank: Node3D = null
## Solo el pozo (sesión 52): piezas que mueve el mecanismo y sus cuatro barras (`PumpLinkage`).
var _pump_beam: Node3D = null
var _pump_crank: Node3D = null
var _pump_pitman: Node3D = null
var _pump_rod: Node3D = null
var _pump_motor: Node3D = null
var _pump_linkage: PumpLinkage = null
var _pump_pitman_z: float = 0.0
var _pump_rod_base: float = 0.0
var _pump_speed: float = 0.0   ## 0 = parada, 1 = a pleno
var _pump_angle: float = 0.0
var _pump_motor_angle: float = 0.0
## Parcela (sesión 53): capa que oscurece la tierra mojada, compartida; y la humedad que enseña ahora.
static var _wet_material: ShaderMaterial = null
var _wet_shown: float = 0.0
var _wet_applied: float = -1.0
var _spray: SprinklerSpray = null   ## aspersor (sesión 52): cabezal que gira y chorro de gotas
var _spool: Node3D = null
var _coil_fill: Node3D = null
var _lamp_material: StandardMaterial3D = null
var _lamp_light: SpotLight3D = null
var _model_root: Node3D = null
var _heat: float = 0.0 ## 0 = apagado, 1 = a pleno
var _working_hold: float = 0.0
var _last_progress: float = 0.0
var _time: float = 0.0
var _phase: float = 0.0 ## desfase al azar, para que no parpadeen todos los hornos a la vez
## Solo generadores con modelo: material propio de sus luces de estado (null si no tienen) y su reloj.
var _status_material: StandardMaterial3D = null
var _status_time: float = 0.0
## ¿Tiene algún cable? (lo dice `set_cabled`; también decide el color de la luz de estado)
var _cabled: bool = false
## ¿Tiene el jugador abierta la ventana de esta construcción? (C1.5) El banco se anima y el arcón abre la tapa.
var window_open: bool = false
var _lid: Node3D = null
var _lid_tween: Tween = null
## Piezas que rebotan al colocar y su escala original (B5.4).
var _pop_nodes: Array[Node3D] = []
var _pop_scales: Array[Vector3] = []
var _pop_positions: Array[Vector3] = []
## Soltar tras mover (C2b): cae desde la altura a la que se lleva (`BuildController.CARRY_HEIGHT`).
const DROP_HEIGHT: float = 0.2
const DROP_FALL_TIME: float = 0.12


## Altura del choque de una tubería (sesión 51): lo alto del nudo y su mirilla.
const PIPE_HEIGHT: float = 0.56

## Altura de la construcción: la de `BuildingData.height` si la tiene (modelos reales); si no, la de la
## pieza provisional: palo alto para los postes, losa para los generadores, caja para el resto.
static func body_height(data: BuildingData) -> float:
	if data.plant_height > 0.0:
		return data.plant_height   # parcela de cultivo (sesión 32): baja, se pasa por encima
	if data.is_pipe:
		return PIPE_HEIGHT   # tubería (sesión 51): baja, se salta
	if data.height > 0:
		return float(data.height)
	if is_pole(data):
		return POLE_HEIGHT
	if data.power > 0.0:
		return GENERATOR_HEIGHT
	return BODY_HEIGHT


## ¿Es un poste? (admite varios cables y ni genera, ni consume, ni trabaja)
static func is_pole(data: BuildingData) -> bool:
	return data.power_connections > 1 and data.power == 0.0 and data.recipe == null and data.belt_speed <= 0.0


## Unión con las vecinas (sesión 32, `BuildingData.connect_group`). Piezas del modelo, por nombre (el lado o la
## esquina, del modelo sin girar: n = norte, e = este…):
##   join_side_<lado>     se ve si ese lado está cerrado (no hay vecina del grupo): el borde (tronco, pared…);
##   join_open_<lado>     se ve si está abierto: lo que llega hasta el borde de la casilla para seguir en la vecina;
##   join_fill_<esquina>  se ve si sus dos lados están abiertos;
##   join_corner_<esquina> se ve si sus dos lados están abiertos y no hay vecina en la diagonal (esquina de dentro);
##   join_stub_<esquina><lado> (p. ej. join_stub_nee): el trozo del borde de ese lado entre la diagonal de la esquina y
##                        el borde de la casilla. Se ve si el borde sigue hacia la vecina (su lado cerrado y el otro lado
##                        de la esquina abierto) o en una esquina de dentro (los dos abiertos y sin vecina en la
##                        diagonal). Con los extremos de `join_side_*` cortados a inglete, nada se atraviesa (parcela).
## Las letras de cada nombre se pasan a la cuadrícula una a una; en los trozos, las dos primeras son la esquina.
## Los lados se pasan a la cuadrícula con el giro y el reflejo del modelo, así que valen con cualquier giro.
const JOIN_DIRS: Dictionary[String, Vector3] = {"n": Vector3(0, 0, -1), "e": Vector3(1, 0, 0), "s": Vector3(0, 0, 1),
		"w": Vector3(-1, 0, 0)}


## Enseña u oculta las piezas `join_*` de `model` según `is_open`, que dice si hay vecina del grupo en una casilla
## relativa (Vector2i → bool). La usan las construcciones colocadas y el fantasma del modo construcción.
static func show_joins(model: Node3D, is_open: Callable) -> void:
	for node: Node in model.find_children("join_*", "Node3D", true, false):
		var parts: PackedStringArray = String(node.name).split("_")
		if parts.size() != 3:
			continue   # las mallas de dentro («join_side_n_mesh») van con su pivote
		var kind: String = parts[1]
		var where: String = parts[2]
		var offsets: Array[Vector2i] = []
		for letter: String in where:
			if not JOIN_DIRS.has(letter):
				continue
			var world: Vector3 = model.global_basis * JOIN_DIRS[letter] if model.is_inside_tree() \
					else model.transform.basis * JOIN_DIRS[letter]
			offsets.append(Vector2i(roundi(world.x / maxf(absf(world.x) + absf(world.z), 0.001)),
					roundi(world.z / maxf(absf(world.x) + absf(world.z), 0.001))))
		if offsets.is_empty():
			continue
		var all_open: bool = true
		for offset: Vector2i in offsets.slice(0, 2):
			all_open = all_open and is_open.call(offset)
		var shown: bool = true
		match kind:
			"side":
				shown = not is_open.call(offsets[0])
			"open":
				shown = is_open.call(offsets[0])
			"fill":
				shown = all_open
			"corner":
				shown = all_open and offsets.size() == 2 and not is_open.call(offsets[0] + offsets[1])
			"stub":
				if offsets.size() == 3:
					# Esquina (dos primeras letras) y lado de su borde (la tercera, que es una de las dos).
					var side: Vector2i = offsets[2]
					var other: Vector2i = offsets[0] if offsets[1] == side else offsets[1]
					var side_open: bool = is_open.call(side)
					var other_open: bool = is_open.call(other)
					shown = (not side_open and other_open) \
							or (side_open and other_open and not is_open.call(offsets[0] + offsets[1]))
		(node as Node3D).visible = shown


## Casilla vecina (relativa) hacia la que mira el lado `letter` («n», «e», «s», «w») del modelo sin girar, con su giro.
static func _join_offset(model: Node3D, letter: String) -> Vector2i:
	var world: Vector3 = model.global_basis * JOIN_DIRS[letter] if model.is_inside_tree() \
			else model.transform.basis * JOIN_DIRS[letter]
	var length: float = maxf(absf(world.x) + absf(world.z), 0.001)
	return Vector2i(roundi(world.x / length), roundi(world.z / length))


## Tubería (sesión 51, v2): cada cuántas casillas lleva soporte una recta (en las coordenadas de la isla, así no depende
## de dónde empezó el tramo). La caja de unión lleva siempre el suyo; las curvas, ninguno.
const PIPE_SUPPORT_EVERY: int = 4
## Tierra mojada (sesión 53, D-447): segundos que tarda en oscurecerse al tocarla el agua y en aclararse al secarse.
const WET_FADE_IN: float = 0.6
const WET_FADE_OUT: float = 2.0
const WET_SHADER: String = "res://assets/materials/soil_wet.gdshader"
const PIPE_SHAPES: Dictionary[String, String] = {"ns": "pipe_straight_ns", "ew": "pipe_straight_ew", "ne": "pipe_bend_ne",
		"es": "pipe_bend_es", "sw": "pipe_bend_sw", "nw": "pipe_bend_wn"}


## Enseña la forma de una tubería: recta con dos lados opuestos abiertos, curva con dos lados vecinos y, si no, caja de
## unión con un brazo por lado abierto. `side_state` dice qué hay en cada casilla vecina (`IslandState.PIPE_SIDE_*`);
## donde hay un puerto, brida. `cell` es la casilla de la tubería (para los soportes de las rectas).
static func show_pipe_shape(model: Node3D, side_state: Callable, cell: Vector2i) -> void:
	var state: Dictionary[String, int] = {}
	var opened: String = ""
	for letter: String in ["n", "e", "s", "w"]:
		state[letter] = side_state.call(_join_offset(model, letter))
		if state[letter] != IslandState.PIPE_SIDE_CLOSED:
			opened += letter
	var shape: String = PIPE_SHAPES.get(opened, "pipe_hub") if opened.length() == 2 else "pipe_hub"
	var hub: bool = shape == "pipe_hub"
	var support: bool = hub
	if shape.begins_with("pipe_straight"):
		# Rectas: soporte al principio y al final del tramo (extremo libre o junto a una máquina) y cada 4 casillas.
		var axis: Vector2i = _join_offset(model, "e" if shape == "pipe_straight_ew" else "n")
		support = posmod(cell.x if axis.x != 0 else cell.y, PIPE_SUPPORT_EVERY) == 0
		for letter: String in state:
			support = support or state[letter] == IslandState.PIPE_SIDE_FREE or state[letter] == IslandState.PIPE_SIDE_PORT
	for piece: String in PIPE_SHAPES.values():
		_set_piece(model, piece, piece == shape)
	_set_piece(model, "pipe_hub", hub)
	_set_piece(model, "pipe_support", support)
	_set_piece(model, "pipe_clamp_ew", support and shape == "pipe_straight_ew")
	_set_piece(model, "pipe_clamp_ns", support and shape == "pipe_straight_ns")
	for letter: String in state:
		_set_piece(model, "pipe_arm_" + letter, hub and state[letter] != IslandState.PIPE_SIDE_CLOSED)
		_set_piece(model, "pipe_flange_" + letter, state[letter] == IslandState.PIPE_SIDE_FREE)   # tapa en el extremo libre


static func _set_piece(model: Node3D, piece: String, shown: bool) -> void:
	var node := model.find_child(piece, true, false) as Node3D
	if node != null:
		node.visible = shown


## Vuelve a mirar las vecinas y enseña las piezas de unión que tocan (lo llama `IslandView` al poner o quitar algo).
func refresh_joins() -> void:
	_refresh_fluid_caps()
	if _join_model == null or placed == null or island == null:
		return
	var group: StringName = placed.data.connect_group
	var origin: Vector2i = placed.origin
	if placed.data.is_pipe:
		# Tubería (sesión 51): recta, curva o caja de unión según las vecinas y los puertos de fluidos que la miran.
		var ends: int = placed.pipe_ends()
		show_pipe_shape(_join_model, func(offset: Vector2i) -> int: return island.pipe_side_state(origin, offset, ends), origin)
		_pick_pipe_entry()
		return
	show_joins(_join_model, func(offset: Vector2i) -> bool: return island.joins_at(origin + offset, group))


## Tubería (sesión 53): qué pieza se ve y la vecina por donde entra (para el caudal del letrero, `get_note_text`).
func _pick_pipe_entry() -> void:
	_pipe_from = 0
	_pipe_is_hub = true
	for piece: String in PIPE_SHAPES.values():
		if piece == "pipe_hub":
			continue
		var holder := _join_model.find_child(piece, true, false) as Node3D
		if holder == null or not holder.visible:
			continue
		_pipe_is_hub = false
		var straight: bool = piece.begins_with("pipe_straight")
		var letter: String = ("w" if piece.ends_with("ew") else "s") if straight else piece.trim_prefix("pipe_bend_").left(1)
		var behind: PlacedBuilding = island.get_at(placed.origin + _join_offset(_join_model, letter))
		_pipe_from = behind.id if behind != null else 0
		return


## Tapones de los puertos de fluidos: se ven solo en los que no tienen tubería ni puerto delante.
func _refresh_fluid_caps() -> void:
	if _fluid_model == null or placed == null or island == null:
		return
	island.get_fluid_network(placed.id)   # recalcula las redes (y `fluid_links`) si algo cambió
	for i: int in placed.data.fluid_ports.size():
		var cap := _fluid_model.find_child("fluid_cap_%d" % i, true, false) as Node3D
		if cap != null:
			cap.visible = i >= placed.fluid_links.size() or not placed.fluid_links[i]


## Punto del mundo donde se engancha un cable a esta construcción. Con tomas (sesión 36): la punta de la clavija
## de la toma más cercana a `toward` (el horno tiene dos). Sin tomas: el nodo «cable_anchor» del modelo
## (reflejado y girado como la construcción) o, si no lo tiene, arriba del todo, en su centro.
static func cable_anchor(p_placed: PlacedBuilding, toward: Vector3 = Vector3.INF) -> Vector3:
	var sockets: Array[Transform3D] = cable_sockets(p_placed)
	if not sockets.is_empty():
		var socket: Transform3D = sockets[socket_toward(p_placed, toward)]
		return socket.origin - socket.basis.z * PLUG_LENGTH
	var center: Vector3 = GridMath.footprint_center(p_placed.origin, p_placed.data.size, p_placed.rotation, p_placed.ground_y)
	var local: Variant = _model_anchor(p_placed.data)
	if local != null:
		var offset: Vector3 = local
		if p_placed.flipped:
			offset.z = -offset.z # primero se refleja (como el modelo, escala −1 en Z) y luego se gira
		return center + offset.rotated(Vector3.UP, GridMath.rotation_to_yaw(p_placed.rotation))
	return center + Vector3(0.0, body_height(p_placed.data) - 0.1, 0.0)


## Tomas de cable en el mundo (nodos «cable_socket», «cable_socket_b»… del modelo): en la boca del hueco, con −Z
## hacia fuera. Vacío si el modelo no tiene tomas.
static func cable_sockets(p_placed: PlacedBuilding) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var center: Vector3 = GridMath.footprint_center(p_placed.origin, p_placed.data.size, p_placed.rotation, p_placed.ground_y)
	var turn := Basis(Vector3.UP, GridMath.rotation_to_yaw(p_placed.rotation))
	for local: Transform3D in _model_sockets(p_placed.data):
		var origin: Vector3 = local.origin
		var out: Vector3 = -local.basis.z
		if p_placed.flipped:
			origin.z = -origin.z # como el modelo: primero se refleja y luego se gira
			out.z = -out.z
		out = (turn * out).normalized()
		var up: Vector3 = Vector3.FORWARD if absf(out.y) > 0.95 else Vector3.UP
		result.append(Transform3D(Basis.looking_at(out, up), center + turn * origin))
	return result


## Índice de la toma cuya clavija queda más cerca de `toward` (0 si solo hay una o `toward` no es finito).
static func socket_toward(p_placed: PlacedBuilding, toward: Vector3) -> int:
	var sockets: Array[Transform3D] = cable_sockets(p_placed)
	if sockets.size() <= 1 or not toward.is_finite():
		return 0
	var best: int = 0
	var best_distance: float = INF
	for i: int in sockets.size():
		var tip: Vector3 = sockets[i].origin - sockets[i].basis.z * PLUG_LENGTH
		var distance: float = tip.distance_squared_to(toward)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


## Caja logística (D-093; C2b): el modelo trae nueve versiones de la cámara, una por combinación de entrada
## y salida (`BuildingData.ports_for`); enseña solo la elegida. En otros modelos no hace nada. La usa también
## el fantasma.
const OUTPUT_TUNNELS: Array[String] = ["tunnel_straight", "tunnel_right", "tunnel_left", "tunnel_v3", "tunnel_v4",
		"tunnel_v5", "tunnel_v6", "tunnel_v7", "tunnel_v8"]


static func show_output_tunnel(model: Node3D, turn: int) -> void:
	for i: int in OUTPUT_TUNNELS.size():
		var tunnel := model.find_child(OUTPUT_TUNNELS[i], true, false) as Node3D
		if tunnel != null:
			tunnel.visible = i == posmod(turn, OUTPUT_TUNNELS.size())


## Variantes de puertos (sesión 50, ensambladora E2/E3): las piezas cuyo nombre empieza por `data.extra_ports_nodes` solo
## se ven en la variante 1. En otros modelos no hace nada. La usa también el fantasma.
static func show_port_variant(model: Node3D, data: BuildingData, turn: int) -> void:
	if data != null:
		show_cook_variant(model, data.recipe)   # hoguera (sesión 57): también el fantasma enseña solo la variante de su receta
	if data == null or data.extra_ports_nodes == "":
		return
	var shown: bool = posmod(turn, 2) == 1
	for piece: Node in model.find_children(data.extra_ports_nodes + "*", "Node3D", true, false):
		(piece as Node3D).visible = shown


## Hoguera (sesión 57): piezas del modelo que se ven con cada receta. Lo que no está en `COOK_VIEWS`, con el fuego abierto.
## Cuando haya asar y hervir: su receta → [&"cook_fire", &"cook_grill"] y [&"cook_fire", &"cook_kettle"].
const COOK_VARIANTS: Array[StringName] = [&"cook_fire", &"cook_charcoal", &"cook_grill", &"cook_kettle"]
const COOK_VIEWS: Dictionary = {&"burn_charcoal": [&"cook_charcoal"]}
## Color al que llegan los troncos de la pila al acabar el carbón (multiplica el de la madera).
const CHARCOAL_DONE: Color = Color(0.14, 0.13, 0.13)
const CHARCOAL_GLOW: float = 2.0
## Lo deprisa que cambia el tono de los troncos cuando salta (al sacar el carbón): fracción por segundo.
const CHARCOAL_FADE: float = 1.5


static func cook_parts(recipe: RecipeData) -> Array:
	if recipe != null and COOK_VIEWS.has(recipe.id):
		return COOK_VIEWS[recipe.id]
	return [&"cook_fire"]


## Enseña las piezas de la hoguera de `recipe` (en otros modelos no hace nada). Sin fuego abierto, sin llamas ni brasas;
## sin la pila del carbón, sin sus brasas.
static func show_cook_variant(model: Node3D, recipe: RecipeData) -> void:
	if model.find_child("cook_fire", true, false) == null:
		return
	var parts: Array = cook_parts(recipe)
	for variant: StringName in COOK_VARIANTS:
		var node := model.find_child(String(variant), true, false) as Node3D
		if node != null:
			node.visible = parts.has(variant)
	for node: Node in model.find_children("hearth_*", "MeshInstance3D", true, false):
		(node as Node3D).visible = parts.has(&"cook_fire")
	var glow := model.find_child("charcoal_glow", true, false) as Node3D
	if glow != null:
		glow.visible = parts.has(&"cook_charcoal")


## Tomas «cable_socket*» dentro del modelo (sin girar), ordenadas por nombre. Instancia el modelo una sola vez.
static func _model_sockets(data: BuildingData) -> Array[Transform3D]:
	if not _socket_cache.has(data):
		var result: Array[Transform3D] = []
		if data.scene != null:
			var model := data.scene.instantiate() as Node3D
			var found: Array[Node] = model.find_children("cable_socket*", "Node3D", true, false)
			found.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
			for socket: Node in found:
				# Fuera del árbol no hay transformaciones globales: se suman a mano las de sus padres.
				var xform: Transform3D = (socket as Node3D).transform
				var node: Node = socket.get_parent()
				while node != model and node is Node3D:
					xform = (node as Node3D).transform * xform
					node = node.get_parent()
				result.append(xform)
			model.free()
		_socket_cache[data] = result
	return _socket_cache[data]


## Posición de «cable_anchor» dentro del modelo (sin girar), o null. Instancia el modelo una sola vez.
static func _model_anchor(data: BuildingData) -> Variant:
	if data.scene == null:
		return null
	if not _anchor_cache.has(data):
		var result: Variant = null
		var model := data.scene.instantiate() as Node3D
		var anchor := model.find_child("cable_anchor", true, false) as Node3D
		if anchor != null:
			# Fuera del árbol no hay posiciones globales: se suman a mano las de sus padres.
			var xform: Transform3D = anchor.transform
			var node: Node = anchor.get_parent()
			while node != model and node is Node3D:
				xform = (node as Node3D).transform * xform
				node = node.get_parent()
			result = xform.origin
		model.free()
		_anchor_cache[data] = result
	return _anchor_cache[data]


## Prepara la vista. Se llama ANTES de añadirla al árbol.
func setup(p_placed: PlacedBuilding, p_island: IslandState) -> void:
	placed = p_placed
	island = p_island
	# Las construcciones no se mueven con la física; lo que anima esta vista (fuelle, ítems de las cintas)
	# cambia en cada fotograma, así que no debe suavizarse con la interpolación de la física.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	name = "%s_%d" % [placed.data.id, placed.id]
	display_name_key = placed.data.name_key
	position = GridMath.footprint_center(placed.origin, placed.data.size, placed.rotation, placed.ground_y)
	var s: Vector2i = OccupancyGrid.rotated_size(placed.data.size, placed.rotation)
	if placed.is_belt():
		_setup_belt()
		return

	# Colisión del tamaño de la huella girada: bloquea el paso y el rayo de interacción la encuentra.
	var height: float = body_height(placed.data)
	var shape := BoxShape3D.new()
	shape.size = Vector3(s.x, height, s.y)
	if is_pole(placed.data):
		# Más estrecha que la casilla, pero lo bastante ancha y alta (altura 3: cruceta y aislante
		# incluidos) para apuntarle sin afinar al empezar o acabar un cable (César).
		shape.size = Vector3(0.6, height, 0.6)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height * 0.5
	add_child(collision)

	if placed.data.scene != null:
		# Modelo real: primero se refleja (escala −1 en Z, norte ↔ sur) y luego se gira.
		var model := placed.data.scene.instantiate() as Node3D
		model.rotation.y = GridMath.rotation_to_yaw(placed.rotation)
		if placed.flipped:
			model.scale.z = -1.0
		add_child(model)
		_insulator = model.find_child("cable_insulator", true, false) as MeshInstance3D
		# Un aro por toma, en el orden de las tomas: «cable_insulator», «cable_insulator_b»… (sesión 36).
		for ring: Node in model.find_children("cable_insulator*", "MeshInstance3D", true, false):
			_insulators.append(ring as MeshInstance3D)
		_insulators.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return String(a.name) < String(b.name))
		_add_port_models()
		_add_fluid_port_models()
		show_output_tunnel(model, placed.output_turn)
		show_port_variant(model, placed.data, placed.output_turn)
		_setup_machine_visuals(model)
		_setup_campfire(model)
		_setup_pit_embers(model)
		_setup_status_lights(model)
		if placed.data.plant_height > 0.0:
			_setup_fertilizer_crumbs()
		if placed.data.connect_group != &"":
			_join_model = model
			refresh_joins()
		if not placed.data.fluid_ports.is_empty():
			_fluid_model = model
			_refresh_fluid_caps()
	elif is_pole(placed.data):
		_add_box(Vector3(0.2, height, 0.2), Vector3(0.0, height * 0.5, 0.0), POLE_COLOR)
	else:
		var color: Color = BODY_COLOR
		if placed.data.power > 0.0:
			color = GENERATOR_COLOR
		_add_box(Vector3(s.x - 0.1, height, s.y - 0.1), Vector3(0.0, height * 0.5, 0.0), color)
		_add_port_markers()


func _process(delta: float) -> void:
	if placed == null:
		return
	if placed.is_belt():
		_update_belt_items()
		return
	if _status_material != null:
		_update_status_lights(delta)
	if placed.is_machine() or placed.is_extractor() or placed.is_harvester() or placed.is_workbench():
		_update_machine_visuals(delta)
	if _cook_glow != null:
		_update_campfire(delta)
	if _pit_material != null:
		_update_pit_embers()
	if _wheel != null:
		_update_water_wheel(delta)
	if _pump_beam != null:
		_update_pump(delta)
	if _spray != null:
		_spray.running = placed.pump_running
	if placed.data.plant_height > 0.0:
		_update_wet_soil(delta)
	if placed.is_storage():
		_update_storage_visuals()


## Parcela: mojada del todo mientras tiene tiempo de humedad y el chorro ya la ha tocado; seca si no. El cambio se suaviza
## (WET_FADE_IN al mojarse, WET_FADE_OUT al secarse) con la capa `soil_wet.gdshader`, que se quita cuando está seca.
func _update_wet_soil(delta: float) -> void:
	var target: float = 1.0 if placed.wet_seen and placed.wet_time_left > 0.0 else 0.0
	var rate: float = 1.0 / (WET_FADE_IN if target > _wet_shown else WET_FADE_OUT)
	_wet_shown = move_toward(_wet_shown, target, delta * rate)
	if is_equal_approx(_wet_shown, _wet_applied):
		return
	_wet_applied = _wet_shown
	if _wet_material == null:
		var shader := load(WET_SHADER) as Shader
		if shader == null:
			return
		_wet_material = ShaderMaterial.new()
		_wet_material.shader = shader
	var wet: bool = _wet_shown > 0.0
	var eased: float = smoothstep(0.0, 1.0, _wet_shown)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_overlay == _marked_material and _marked_material != null:
			continue   # marcada para desmontar: manda el rojo
		mesh.material_overlay = _wet_material if wet else null
		if wet:
			mesh.set_instance_shader_parameter(&"wetness", eased)


## Marca (o desmarca) la construcción para desmontarla: se tiñe de rojo (C2.2).
func set_marked(marked: bool) -> void:
	if _marked_material == null:
		_marked_material = StandardMaterial3D.new()
		_marked_material.albedo_color = Color(1.0, 0.2, 0.15, 0.4)
		_marked_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_marked_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _marked_material if marked else null
	_wet_applied = -1.0   # una parcela mojada vuelve a poner su capa al desmarcarla


## Efecto al colocar (B5.4, César), a juego con el sonido: mientras suena el zumbido la construcción crece
## desde pequeña; en el golpe se aplasta, rebota como un juguete (se pasa un ~5 % y se asienta) y suelta polvo
## alrededor de la base. Solo al construir: al cargar una partida aparece quieta (lo llama `IslandView`).
## Crecen y rebotan las piezas visibles, no la colisión.
func play_place_effect() -> void:
	_pop_nodes.clear()
	_pop_scales.clear()
	for child: Node in get_children():
		var visual := child as Node3D
		if visual == null or visual is CollisionShape3D or visual is Label3D or visual is GPUParticles3D:
			continue
		_pop_nodes.append(visual)
		_pop_scales.append(visual.scale)
	_set_grow(0.0)
	var tween: Tween = create_tween()
	tween.tween_method(_set_grow, 0.0, 1.0, PLACE_GROW_TIME)
	tween.tween_callback(_land)
	tween.tween_method(_set_pop, 0.0, 1.0, PLACE_POP_TIME)


## Efecto al SOLTAR una construcción que se movía (C2b): cae desde donde se llevaba, rebota y suelta polvo,
## sin crecer (eso es de construir). Lo llama `IslandView`.
func play_drop_effect() -> void:
	_pop_nodes.clear()
	_pop_scales.clear()
	_pop_positions.clear()
	for child: Node in get_children():
		var visual := child as Node3D
		if visual == null or visual is CollisionShape3D or visual is Label3D or visual is GPUParticles3D:
			continue
		_pop_nodes.append(visual)
		_pop_scales.append(visual.scale)
		_pop_positions.append(visual.position)
	_set_fall(0.0)
	var tween: Tween = create_tween()
	tween.tween_method(_set_fall, 0.0, 1.0, DROP_FALL_TIME)
	tween.tween_callback(_land)
	tween.tween_method(_set_pop, 0.0, 1.0, PLACE_POP_TIME)


## Caer: de DROP_HEIGHT al suelo, acelerando.
func _set_fall(t: float) -> void:
	for i: int in _pop_nodes.size():
		if is_instance_valid(_pop_nodes[i]):
			_pop_nodes[i].position = _pop_positions[i] + Vector3(0.0, DROP_HEIGHT * (1.0 - t * t), 0.0)


## Crecer: de PLACE_GROW_START a casi su tamaño, acelerando (como si cayera en su sitio).
func _set_grow(t: float) -> void:
	var size: float = lerpf(PLACE_GROW_START, 1.0, t * t)
	for i: int in _pop_nodes.size():
		if is_instance_valid(_pop_nodes[i]):
			_pop_nodes[i].scale = _pop_scales[i] * size


## El golpe: polvo alrededor de la base (esquinas y mitad de cada lado).
func _land() -> void:
	var s: Vector2i = OccupancyGrid.rotated_size(placed.data.size, placed.rotation)
	for side_x: float in [-0.5, 0.0, 0.5]:
		for side_z: float in [-0.5, 0.0, 0.5]:
			if side_x == 0.0 and side_z == 0.0:
				continue
			var spot := Vector3(side_x * s.x, 0.05, side_z * s.y)
			DustPuff.spawn(get_parent(), global_position + spot, PLACE_DUST_COLOR)


## Rebote amortiguado: `t` de 0 a 1. La altura oscila alrededor de 1 y lo ancho compensa (como goma).
func _set_pop(t: float) -> void:
	var stretch: float = 1.0 - PLACE_POP_SQUASH * exp(-4.0 * t) * cos(t * TAU * 1.5)
	if t >= 1.0:
		stretch = 1.0
	var wide: float = 1.0 / sqrt(stretch)
	for i: int in _pop_nodes.size():
		if is_instance_valid(_pop_nodes[i]):
			_pop_nodes[i].scale = _pop_scales[i] * Vector3(wide, stretch, wide)


## La ventana de esta construcción se abre o se cierra (C1.5): el arcón levanta o baja la tapa (unos 80°,
## desde la bisagra de atrás); el banco se anima mientras está abierta (ver `_update_machine_visuals`).
func set_window_open(open: bool) -> void:
	window_open = open
	if _lid != null:
		if _lid_tween != null:
			_lid_tween.kill()
		_lid_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_lid_tween.tween_property(_lid, "rotation:x", deg_to_rad(-80.0) if open else 0.0, 0.35)


## Rueda hidráulica: busca la rueda y decide hacia dónde gira. Girando en +X (local), las paletas de abajo
## van hacia el norte del modelo; si el agua corre al revés, gira al revés. Salpica del lado por el que
## las paletas salen del agua (el de aguas abajo).
func _setup_water_wheel(model: Node3D) -> void:
	_wheel = model.find_child("wheel_pivot", true, false) as Node3D
	if _wheel == null or placed.data.water_cells.is_empty() or island == null:
		return
	if not _wheel.has_meta(&"dipped"):   # una sola vez, aunque se vuelva a preparar el mismo modelo
		_wheel.position.y -= WHEEL_DIP
		_wheel.set_meta(&"dipped", true)
	var cell: Vector2i = OccupancyGrid.local_to_cell(placed.origin, placed.data.size, placed.rotation, placed.data.water_cells[0])
	var model_north: Vector2i = GridMath.rotate_offset(Vector2i(0, -1), placed.rotation)
	_wheel_sign = 1.0 if island.water.get(cell, model_north) == model_north else -1.0
	var splash := model.find_child("splash_origin", true, false) as Node3D
	if splash != null:
		_splash_local = splash.position
		_splash_local.z = absf(_splash_local.z) * -_wheel_sign # aguas abajo: norte (−Z) si gira en +X


## La rueda gira siempre (el agua siempre corre) y salpica cada poco.
func _update_water_wheel(delta: float) -> void:
	_wheel.rotation.x += WHEEL_SPIN * _wheel_sign * delta
	_splash_timer -= delta
	if _splash_timer <= 0.0 and _model_root != null:
		_splash_timer = SPLASH_INTERVAL
		DustPuff.spawn(self, _model_root.to_global(_splash_local), SPLASH_COLOR)


## ¿Le cabe algo más? (alguna casilla vacía o alguna pila sin llenar)
func _storage_has_space() -> bool:
	for stack: ItemStack in placed.output.slots:
		if stack == null or stack.space_left() > 0:
			return true
	return false


## Almacén con modelo: las mirillas se llenan según las casillas ocupadas, del color de lo primero que
## guarda (cambia si cambia lo que guarda).
func _update_storage_visuals() -> void:
	if _store_fill == null:
		return
	var used: int = 0
	var first: ItemData = null
	for stack: ItemStack in placed.output.slots:
		if stack != null:
			used += 1
			if first == null:
				first = stack.item
	var ratio: float = float(used) / maxf(placed.output.slots.size(), 1)
	_set_store_fill(ratio)
	if first != null and first != _store_fill_item:
		_store_fill_item = first
		_paint_store_fill(first)


## Sube el contenido de todas las mirillas hasta `ratio` (0 = vacías, ocultas).
func _set_store_fill(ratio: float) -> void:
	for fill: Node3D in _store_fills:
		fill.visible = ratio > 0.0
		fill.scale.y = maxf(ratio, 0.01)


## Pinta el contenido de todas las mirillas del color de `item`.
func _paint_store_fill(item: ItemData) -> void:
	var material: StandardMaterial3D = _material_for(item)
	for fill: Node3D in _store_fills:
		for mesh: Node in fill.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = material


## Ítems que guarda en su salida, de cualquier tipo.
## Madeja de esparto (la malla de la fibra de `items.glb`) en el sitio del tronco `log_node` de las bandejas del
## talador, algo más grande y a lo largo del tronco. Oculta hasta que guarde fibra.
const BUNDLE_SCALE: float = 1.7


func _make_store_bundle(log_node: Node3D, item: ItemData) -> Node3D:
	var mesh: Mesh = ItemModels.mesh_for(item) if item != null else null
	if mesh == null or log_node.get_parent() == null:
		return null
	var bundle := MeshInstance3D.new()
	bundle.mesh = mesh
	bundle.transform = log_node.transform
	bundle.scale = Vector3.ONE * BUNDLE_SCALE
	bundle.visible = false
	log_node.get_parent().add_child(bundle)
	return bundle


static var _wood_cache: ItemData = null
static var _fiber_cache: ItemData = null
static var _rush_cache: ItemData = null


static func _wood_item() -> ItemData:
	if _wood_cache == null:
		_wood_cache = Content.find_item(&"wood")
	return _wood_cache


static func _rush_item() -> ItemData:
	if _rush_cache == null:
		_rush_cache = Content.find_item(&"rush")
	return _rush_cache


static func _fiber_item() -> ItemData:
	if _fiber_cache == null:
		_fiber_cache = Content.find_item(&"fiber")
	return _fiber_cache


func _stored_total() -> int:
	var total: int = 0
	for stack: ItemStack in placed.output.slots:
		if stack != null:
			total += stack.amount
	return total


## Cinta: losa baja, flecha hacia la salida y un cubito por cada hueco de ítem.
func _setup_belt() -> void:
	collision_layer = BELT_COLLISION_LAYER
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, BELT_COLLISION_HEIGHT, 1.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = BELT_COLLISION_HEIGHT * 0.5
	add_child(collision)

	# Dirección: hacia donde mira su puerto de salida.
	for i: int in placed.data.ports.size():
		var port: PortData = placed.data.ports[i]
		if port.kind == PortData.Kind.OUTPUT:
			_belt_out_port = i
			var offset: Vector2i = PortData.side_offset(port.get_grid_side(placed.rotation, placed.flipped))
			_belt_forward = Vector3(offset.x, 0.0, offset.y)
		else:
			_belt_in_port = i
	if placed.data.scene != null:
		# Modelo real (B3.7): sin puertos estándar (la cinta encaja en los de las máquinas). Su banda avanza
		# con el material compartido belt_band, que mueve IslandView. En cada extremo se ve la vuelta de
		# banda mientras esté libre (ver set_linked_ports).
		var model := placed.data.scene.instantiate() as Node3D
		model.rotation.y = GridMath.rotation_to_yaw(placed.rotation)
		add_child(model)
		_belt_end_back = model.find_child("belt_end_back", true, false) as Node3D
		_belt_dock_back = model.find_child("belt_dock_back", true, false) as Node3D
		_belt_dock_front = model.find_child("belt_dock_front", true, false) as Node3D
		_belt_rail_tip_back = model.find_child("belt_rail_tip_back", true, false) as Node3D
		_belt_rail_tip_front = model.find_child("belt_rail_tip_front", true, false) as Node3D
		_set_piece_visible(_belt_dock_back, false)
		_set_piece_visible(_belt_dock_front, false)
		_belt_end_front = model.find_child("belt_end_front", true, false) as Node3D
		_belt_join_back = model.find_child("belt_join_back", true, false) as Node3D
		_belt_join_front = model.find_child("belt_join_front", true, false) as Node3D
		_show_belt_ends(false, false)
		# Banda de rectas y curvas (sesión 49): el shader dibuja los chevrones siguiendo también a las vecinas.
		for node: Node in model.find_children("belt_*", "MeshInstance3D", true, false):
			var band_name: String = String(node.name)
			if band_name == "belt_band" or band_name.begins_with("belt_join") or band_name.begins_with("belt_end") \
					or (band_name.begins_with("belt_corner_") and band_name.get_slice("_", 3) in ["band", "join", "end"]):
				_band_meshes.append(node as MeshInstance3D)
		# Curvas en L y cruce (C2b): ocultos hasta que las conexiones digan qué forma tiene.
		_belt_body = model.find_child("conveyor_body", true, false) as Node3D
		for turn: String in ["left", "right"]:
			var corner: Dictionary = {}
			for key: String in ["body", "band", "join", "end"]:
				var node_name: String = "belt_corner_" + turn + ("" if key == "body" else "_" + key)
				corner[key] = model.find_child(node_name, true, false)
				_set_piece_visible(corner[key], false)
				if (key == "band" or key == "join") and corner[key] is MeshInstance3D:
					(corner[key] as MeshInstance3D).material_override = BELT_BAND_CURVE_MATERIALS[turn]
			_belt_corners[turn] = corner
		_belt_hub = model.find_child("belt_hub", true, false) as Node3D
		_set_piece_visible(_belt_hub, false)
		_belt_hub_band = MeshInstance3D.new()
		_belt_hub_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_belt_hub_band.visible = false
		model.add_child(_belt_hub_band)
		# Las piezas de un lado están modeladas para el norte: se copian y se giran para los otros tres.
		var originals: Dictionary = {}
		originals["open"] = model.find_child("belt_hub_arm_open", true, false)
		originals["closed"] = model.find_child("belt_hub_arm_closed", true, false)
		originals["tip"] = model.find_child("belt_hub_arm_tip", true, false)   # puntas de los largueros (sesión 51)
		for side: int in 4:
			var arm: Dictionary = {}
			for key: String in originals:
				var original: Node3D = originals[key] as Node3D
				if original == null:
					continue
				var piece: Node3D = original
				if side > 0:
					piece = original.duplicate() as Node3D
					original.get_parent().add_child(piece)
				piece.rotation.y = GridMath.rotation_to_yaw(side)
				piece.visible = false
				arm[key] = piece
			_belt_hub_arms[side] = arm
		# Postes: modelados para la esquina noreste (entre el lado 0 y el 1); la esquina `corner` está entre el
		# lado `corner` y el siguiente, así que se gira igual que el brazo de ese lado.
		var post_originals: Dictionary = {}
		for key: String in ["miter", "a", "b"]:
			post_originals[key] = model.find_child("belt_hub_post_" + key, true, false)
		for post_corner: int in 4:
			var posts: Dictionary = {}
			for key: String in post_originals:
				var original: Node3D = post_originals[key] as Node3D
				if original == null:
					continue
				var piece: Node3D = original
				if post_corner > 0:
					piece = original.duplicate() as Node3D
					original.get_parent().add_child(piece)
				piece.rotation.y = GridMath.rotation_to_yaw(post_corner)
				piece.visible = false
				posts[key] = piece
			_belt_hub_posts[post_corner] = posts
	else:
		_add_box(Vector3(0.9, BELT_HEIGHT, 0.9), Vector3(0.0, BELT_HEIGHT * 0.5, 0.0), BELT_COLOR)
		# Flecha: un palo y una punta, sobre la losa.
		_add_box(_arrow_size(0.08, 0.5), _belt_forward * -0.05 + Vector3(0.0, BELT_HEIGHT + 0.01, 0.0), ARROW_COLOR)
		_add_box(_arrow_size(0.3, 0.08), _belt_forward * 0.22 + Vector3(0.0, BELT_HEIGHT + 0.01, 0.0), ARROW_COLOR)

	for side: PortData.PortSide in [PortData.PortSide.NORTH, PortData.PortSide.EAST, PortData.PortSide.SOUTH,
			PortData.PortSide.WEST]:
		var offset: Vector2i = PortData.side_offset(PortData.transform_side(side, placed.rotation, false))
		_belt_side_dirs.append(Vector3(offset.x, 0.0, offset.y))

	if _item_box == null:
		_item_box = BoxMesh.new()
		_item_box.size = Vector3(0.25, 0.25, 0.25)
	for i: int in placed.data.belt_capacity:
		var cube := MeshInstance3D.new()
		cube.visible = false
		add_child(cube)
		_belt_cubes.append(cube)
	for i: int in 3:
		var mouth_cube := MeshInstance3D.new()
		mouth_cube.visible = false
		add_child(mouth_cube)
		_mouth_cubes.append(mouth_cube)


## Caja plana alineada con la dirección de la cinta: `across` de ancho y `along` de largo.
func _arrow_size(across: float, along: float) -> Vector3:
	if absf(_belt_forward.x) > 0.5:
		return Vector3(along, 0.02, across)
	return Vector3(across, 0.02, along)


## Coloca los ítems según su avance (0 = detrás, 1 = delante). La simulación avanza a 10 pasos por segundo:
## entre paso y paso se predice el avance para que se deslicen sin saltitos. Cada ítem va con su modelo,
## apoyado en la banda y con su lado largo en la dirección en que avanza (también en las curvas).
func _update_belt_items() -> void:
	# Si la salida está conectada, el de delante puede asomar un poco por ella mientras llega el paso que
	# lo pasa a la siguiente (allí empieza justo donde iba): así no se para en cada unión.
	# Sesión 57: `view_belt_progress` mira qué hará el próximo paso (si el de delante sale, hasta dónde asoma) para no
	# dibujar saltos entre pasos. Sin salida conectada, el de delante se para en el borde.
	var shown: Array[float] = placed.view_belt_progress(Simulation.time_since_step()) if _belt_out_linked \
			else placed.predict_belt_progress(Simulation.time_since_step())
	var exit_order: Array[int] = [] # se calcula solo si algún ítem pasa de la mitad
	for i: int in _belt_cubes.size():
		var cube: MeshInstance3D = _belt_cubes[i]
		if i >= placed.belt_items.size():
			cube.visible = false
			continue
		var item: ItemData = placed.belt_items[i]
		# Cintas en L, T y X (C2b): la primera mitad viene del lado por el que entró y la segunda va hacia
		# la salida, girando en el centro. Con 3 por casilla (sesión 28) pueden pasar de la mitad dos: el de
		# delante va a la salida a la que le toca y el siguiente, a la de después (como hará `Simulation`).
		var t: float = shown[i]
		# Sin salida conectada, el de delante se para cuando su punta llega al borde (sesión 28, César: con los
		# modelos, la mitad del ítem asomaba por el final de la cinta). Se encoge toda la casilla y no solo el de
		# delante (sesión 32, César: si no, los dos últimos quedaban pegados y la separación no era la misma).
		if not _belt_out_linked:
			t *= 1.0 - ItemModels.half_length_for(item)
		var entry: int = placed.belt_entries[i] if i < placed.belt_entries.size() else PortData.PortSide.SOUTH
		var exit: int = PortData.PortSide.NORTH
		if t > 0.45 and _belt_shape != BeltShape.CORNER:
			if exit_order.is_empty():
				exit_order = _belt_exit_order(placed.belt_items[0])
			exit = exit_order[i % exit_order.size()]
		var offset: Vector3 = _belt_item_offset(t, entry, exit)
		# Mira hacia donde avanza: un poco más adelante en el mismo camino.
		_show_belt_item(cube, item, offset, _belt_item_offset(t + 0.05, entry, exit) - offset)
	# Cola por boca (D-241): el ítem que espera en cada boca, en su brazo, hacia el centro.
	var mouths: Array[Dictionary] = placed.predict_belt_mouths(Simulation.time_since_step())
	for i: int in _mouth_cubes.size():
		var mouth_cube: MeshInstance3D = _mouth_cubes[i]
		if i >= mouths.size():
			mouth_cube.visible = false
			continue
		var waiting: ItemData = mouths[i]["item"]
		var arm_t: float = float(mouths[i]["p"])
		if not _belt_out_linked:
			arm_t *= 1.0 - ItemModels.half_length_for(waiting)
		var arm: Vector3 = _belt_side_dirs[int(mouths[i]["side"])]
		_show_belt_item(mouth_cube, waiting, arm * (0.5 - arm_t), -arm)
	# Cola por salida: los de cada brazo, del centro hacia su salida (los que aún no han pasado del centro, en el
	# brazo por el que entraron).
	var exits: Array[Dictionary] = placed.predict_belt_exits(Simulation.time_since_step(), true)
	while _exit_cubes.size() < exits.size():
		var extra := MeshInstance3D.new()
		add_child(extra)
		_exit_cubes.append(extra)
	for i: int in _exit_cubes.size():
		var exit_cube: MeshInstance3D = _exit_cubes[i]
		if i >= exits.size():
			exit_cube.visible = false
			continue
		var exit_t: float = float(exits[i]["p"])
		var exit_entry: int = int(exits[i]["entry"])
		var exit_side: int = int(exits[i]["exit"])
		var exit_offset: Vector3 = _belt_item_offset(exit_t, exit_entry, exit_side)
		_show_belt_item(exit_cube, exits[i]["item"], exit_offset, _belt_item_offset(exit_t + 0.05, exit_entry, exit_side) - exit_offset)


## Pone el modelo de `item` (o un cubo de su color si no tiene) en `offset`, mirando hacia `ahead`.
func _show_belt_item(cube: MeshInstance3D, item: ItemData, offset: Vector3, ahead: Vector3) -> void:
	var mesh: Mesh = ItemModels.mesh_for(item)
	if mesh != null:
		if cube.mesh != mesh:
			cube.mesh = mesh
			cube.material_override = null
		var yaw: float = atan2(-ahead.z, ahead.x) if ahead.length_squared() > 0.000001 else 0.0
		cube.transform = Transform3D(Basis(Vector3.UP, yaw), offset + Vector3(0.0, BELT_HEIGHT + ItemModels.lift_for(item), 0.0))
	else:
		if cube.mesh != _item_box:
			cube.mesh = _item_box
		cube.material_override = _material_for(item)
		cube.transform = Transform3D(Basis.IDENTITY, offset + Vector3(0.0, BELT_HEIGHT + 0.125, 0.0))
	cube.visible = true


## Dónde va un ítem con avance `t`, según el lado SIN girar por el que entró y el de la salida.
func _belt_item_offset(t: float, entry: int, exit: int) -> Vector3:
	if _belt_shape == BeltShape.CORNER:
		return _corner_offset(t)
	if t <= 0.5:
		return _belt_side_dirs[entry] * (0.5 - t)
	return _belt_side_dirs[exit] * (t - 0.5)


## Curva en L: punto del arco (radio 0,5 alrededor de la esquina que comparten la entrada y la salida)
## para el avance `t`; pasado el final, sigue recto hacia la salida.
func _corner_offset(t: float) -> Vector3:
	var entry: Vector3 = _belt_side_dirs[_belt_corner_entry]
	var exit: Vector3 = _belt_side_dirs[_belt_corner_exit]
	if t > 1.0:
		return exit * (t - 0.5)
	var center: Vector3 = (entry + exit) * 0.5
	var angle: float = t * PI * 0.5
	return center - exit * 0.5 * cos(angle) - entry * 0.5 * sin(angle)


## Lados SIN girar por los que irán saliendo los ítems, empezando por el de delante (`item`): las salidas que
## pueden aceptarlo, por turnos desde la que le toca; si no puede ninguna, todas, por turnos (cuando se vacíe una,
## el de delante irá a la suya y el siguiente, a la otra). Sin salidas, por delante.
func _belt_exit_order(item: ItemData) -> Array[int]:
	var outgoing: Array = island.get_links_from(placed.id)
	var order: Array[int] = []
	if outgoing.is_empty():
		order.append(PortData.PortSide.NORTH)
		return order
	var count: int = outgoing.size()
	for k: int in count:
		var link: Dictionary = outgoing[(placed.out_turn + k) % count]
		if count == 1 or (link["to"] as PlacedBuilding).can_accept(item, link["in"]):
			order.append((link["out"] as PortData).side)
	if order.is_empty():
		for k: int in count:
			order.append((outgoing[(placed.out_turn + k) % count]["out"] as PortData).side)
	return order


static func _material_for(item: ItemData) -> StandardMaterial3D:
	if not _item_materials.has(item):
		var material := StandardMaterial3D.new()
		material.albedo_color = item.color
		_item_materials[item] = material
	return _item_materials[item]


## E: abre la ventana de la construcción (C1.3). El nombre y el estado los enseña el letrero de arriba
## (`FocusPanel`, C1.8), que sustituye a los textos flotantes; el detalle está en la ventana.
## Mide `ground_rect`: la caja de todas las mallas visibles del modelo, vista desde arriba. Se llama justo después de
## `setup()`, antes del efecto de crecer o caer (que cambia la escala y la posición de las piezas un momento).
func measure_ground_rect() -> void:
	var box := AABB()
	var first: bool = true
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or not mesh_node.visible:
			continue
		# Transformación de la malla respecto a esta vista (sin depender de que ya esté en el árbol).
		var to_view := Transform3D.IDENTITY
		var walker: Node = mesh_node
		while walker != null and walker != self:
			if walker is Node3D:
				to_view = (walker as Node3D).transform * to_view
			walker = walker.get_parent()
		var mesh_box: AABB = to_view * mesh_node.mesh.get_aabb()
		box = mesh_box if first else box.merge(mesh_box)
		first = false
	ground_rect = Rect2() if first else Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Pisadas (sesión 28, `Footsteps`): de qué está hecha la construcción.
func get_footstep_surface(_at: Vector3, _collider: Object) -> StringName:
	return placed.data.footstep_surface


func interact(by: Node) -> void:
	super(by)
	# E abre la ventana de la construcción (C1.3); el fusible se rearma desde ella. Las tuberías no tienen ventana.
	if placed != null and placed.data.is_pipe:
		return
	if by.has_method("open_building"):
		by.open_building(self)


## Qué hace la E aquí, para el letrero de arriba. Las cintas no tienen ventana.
func get_interact_hint_key() -> String:
	if placed == null or placed.is_belt() or placed.data.is_pipe:
		return ""
	return "HINT_OPEN"


## Tuberías (sesión 53): al mirarlas, bajo la mira, lo que pasa por ellas: «Agua · 6 L/min», «Agua quieta», «Sin agua»… y,
## si a la red le falta agua, cuánta llega de la que se pide.
func get_note_text() -> String:
	if placed == null or not placed.data.is_pipe or island == null:
		return super()
	var network: FluidNetwork = island.get_fluid_network(placed.id)
	if network == null or not network.is_valid() or network.supply <= FluidNetwork.EPSILON:
		return tr("PIPE_DRY")
	var fluid_name: String = tr(network.fluid.name_key) if network.fluid != null else ""
	var litres: float = network.flow_between(_pipe_from, placed.id) if _pipe_from != 0 else NAN
	if _pipe_is_hub:
		litres = minf(network.supply, network.demand)   # caja de unión: lo que mueve la red entera
	var text: String
	if is_nan(litres):
		text = tr("PIPE_LOOP") % fluid_name
	elif absf(litres) <= FluidNetwork.FLOW_ZERO:
		text = tr("PIPE_STILL") % fluid_name
	else:
		text = tr("PIPE_FLOW") % [fluid_name, String.num(absf(litres), 1)]
	if network.is_short():
		text += "  ·  " + tr("PIPE_SHORT") % [String.num(network.supply, 1), String.num(network.demand, 1)]
	return text


## Busca en el modelo las piezas que muestran el estado de la máquina y las prepara (todas son opcionales).
## Grumos de abono de una parcela (sesión 48): un `MultiMesh` con todos los que puede llegar a tener (3 cargas) repartidos
## al azar (siempre igual para la misma parcela) y solo se enseñan los de las cargas que le quedan. Uno de cada cinco es una
## hebra de esparto, alargada, seca o verde.
func _setup_fertilizer_crumbs() -> void:
	var total: int = FERTILIZER_CRUMBS_PER_CHARGE * PlacedBuilding.FERTILIZER_CHARGES
	var crumb := SphereMesh.new()
	crumb.radius = 0.02
	crumb.height = 0.024
	crumb.radial_segments = 6
	crumb.rings = 3
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true   # los colores de arriba son sRGB; si no, salen lavados y grises
	material.roughness = 1.0
	crumb.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = crumb
	multimesh.instance_count = total
	var rng := RandomNumberGenerator.new()
	rng.seed = placed.id * 7919 + 17
	var top: float = placed.data.plant_height + 0.004
	for i: int in total:
		var straw: bool = i % 5 == 3
		var shape: Vector3 = Vector3(2.6, 0.28, 0.32) if straw else \
				Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.45, 0.75), rng.randf_range(0.7, 1.3))
		var crumb_basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(shape)
		var spot := Vector3(rng.randf_range(-FERTILIZER_SPREAD, FERTILIZER_SPREAD), top,
				rng.randf_range(-FERTILIZER_SPREAD, FERTILIZER_SPREAD))
		multimesh.set_instance_transform(i, Transform3D(crumb_basis, spot))
		var crumb_color: Color = FERTILIZER_CRUMB_COLORS[rng.randi() % FERTILIZER_CRUMB_COLORS.size()]
		if straw:
			crumb_color = FERTILIZER_STRAW_COLORS[i % 2]
		multimesh.set_instance_color(i, crumb_color)
	_fertilizer_crumbs = MultiMeshInstance3D.new()
	_fertilizer_crumbs.multimesh = multimesh
	_fertilizer_crumbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fertilizer_crumbs)
	_update_fertilizer_crumbs()
	if island != null:
		island.fertilizer_changed.connect(_on_fertilizer_changed)


func _on_fertilizer_changed(building_id: int) -> void:
	if placed != null and building_id == placed.id:
		_update_fertilizer_crumbs()


func _update_fertilizer_crumbs() -> void:
	var count: int = FERTILIZER_CRUMBS_PER_CHARGE * clampi(placed.fertilizer_charges, 0, PlacedBuilding.FERTILIZER_CHARGES)
	_fertilizer_crumbs.multimesh.visible_instance_count = count
	_fertilizer_crumbs.visible = count > 0


## Hoguera (sesión 57): el fuego abierto usa la misma luz que el fogón del refugio (`LanternGlow`, en «hearth_light»); los
## troncos de la pila del carbón llevan una copia de la paleta para oscurecerlos y sus brasas, un material que brilla.
func _setup_campfire(model: Node3D) -> void:
	if model.find_child("cook_fire", true, false) == null:
		return
	var flames: Array[MeshInstance3D] = []
	for node: Node in model.find_children("hearth_flame*", "MeshInstance3D", true, false):
		flames.append(node as MeshInstance3D)
	var embers := model.find_child("hearth_embers", true, false) as MeshInstance3D
	_cook_glow = LanternGlow.new()
	_cook_glow.setup(flames, true, embers)
	var anchor := model.find_child("hearth_light", true, false) as Node3D
	(anchor if anchor != null else model).add_child(_cook_glow)
	_charcoal_wood = model.find_child("charcoal_wood", true, false) as MeshInstance3D
	if _charcoal_wood != null:
		var base: Material = _charcoal_wood.get_active_material(0)
		if base is StandardMaterial3D:
			_charcoal_material = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
			_charcoal_wood.material_override = _charcoal_material
	var glow := model.find_child("charcoal_glow", true, false) as MeshInstance3D
	if glow != null:
		_charcoal_glow_material = StandardMaterial3D.new()
		_charcoal_glow_material.albedo_color = EMBER_DARK
		_charcoal_glow_material.emission_enabled = true
		_charcoal_glow_material.emission = EMBER_COLOR
		_charcoal_glow_material.emission_energy_multiplier = 0.0
		glow.material_override = _charcoal_glow_material
	_cook_recipe = placed.recipe
	show_cook_variant(model, _cook_recipe)


## Hoguera: la variante de su receta, el fuego encendido mientras trabaja y la pila que se oscurece según el progreso (negra
## mientras haya carbón en la salida). La pila se ve con madera dentro, carbón en la salida o a medias.
func _update_campfire(delta: float) -> void:
	if placed.recipe != _cook_recipe:
		_cook_recipe = placed.recipe
		show_cook_variant(_model_root, _cook_recipe)
	var parts: Array = cook_parts(_cook_recipe)
	var burning: bool = _heat > 0.5
	var open_fire: bool = burning and parts.has(&"cook_fire")
	if _cook_glow.is_lit() != open_fire:
		_cook_glow.set_lit(open_fire)
	if _charcoal_wood != null and parts.has(&"cook_charcoal"):
		var duration: float = _cook_recipe.duration if _cook_recipe != null else 0.0
		var fraction: float = clampf(placed.progress / duration, 0.0, 1.0) if duration > 0.0 else 0.0
		var has_wood: bool = false
		for stack: ItemStack in placed.input.slots:
			if stack != null:
				has_wood = true
				break
		var has_charcoal: bool = false
		for stack: ItemStack in placed.output.slots:
			if stack != null:
				has_charcoal = true
				break
		# César: mientras haya carbón en la salida, los troncos se ven quemados del todo; al sacarlo, si queda madera, se ven
		# como va la quema de ahora. Al acabar un ciclo con el carbón dentro no vuelven a verse claros.
		var target: float = 1.0 if has_charcoal else fraction
		_charcoal_burnt = move_toward(_charcoal_burnt, target, CHARCOAL_FADE * delta) if target < _charcoal_burnt else target
		_charcoal_wood.visible = has_wood or has_charcoal or fraction > 0.0
		if _charcoal_material != null:
			_charcoal_material.albedo_color = Color.WHITE.lerp(CHARCOAL_DONE, _charcoal_burnt)
	if _charcoal_glow_material != null:
		var pulse: float = 0.75 + 0.25 * sin(_time * 2.1)
		_charcoal_glow_material.emission_energy_multiplier = CHARCOAL_GLOW * _heat * pulse
		_charcoal_glow_material.albedo_color = EMBER_DARK.lerp(EMBER_COLOR * 0.6, _heat)


## Horno de pozo: material propio para las brasas («pit_embers») y una luz sobre la boca.
func _setup_pit_embers(model: Node3D) -> void:
	var embers := model.find_child("pit_embers", true, false) as MeshInstance3D
	if embers == null:
		return
	_pit_material = StandardMaterial3D.new()
	_pit_material.emission_enabled = true
	embers.material_override = _pit_material
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pit_light = OmniLight3D.new()
	_pit_light.light_color = Color(1.0, 0.55, 0.22)
	_pit_light.omni_range = 2.2
	_pit_light.shadow_enabled = false
	_pit_light.distance_fade_enabled = true
	_pit_light.distance_fade_begin = 25.0
	_pit_light.distance_fade_length = 8.0
	var anchor := model.find_child("smoke_origin", true, false) as Node3D
	(anchor if anchor != null else model).add_child(_pit_light)
	_pit_sparks = _make_pit_sparks()
	(anchor if anchor != null else model).add_child(_pit_sparks)
	_pit_sparks.position = Vector3(0.0, -0.08, 0.0)   # en la boca, sobre las brasas
	_update_pit_embers()


## Punto redondo y difuminado para partículas (sesión 57, César: las chispas y el aire se veían cuadrados): blanco y
## opaco en el centro hasta `core` del radio y transparente en el borde. Se comparte entre las que lo piden.
static var _soft_dots: Dictionary = {}


static func soft_dot_texture(core: float) -> GradientTexture2D:
	if _soft_dots.has(core):
		return _soft_dots[core]
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.add_point(core, Color(1.0, 1.0, 1.0, 0.9))
	gradient.set_color(gradient.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 32
	texture.height = 32
	_soft_dots[core] = texture
	return texture


## Chispas del horno de pozo al soplar (sesión 57): suben desde las brasas, flotan un poco y se apagan.
func _make_pit_sparks() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.12
	process.direction = Vector3.UP
	process.spread = 28.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.0
	process.gravity = Vector3(0.0, -1.2, 0.0)
	process.damping_min = 0.6
	process.damping_max = 1.2
	process.scale_min = 0.5
	process.scale_max = 1.2
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.15
	# Colores por encima de 1 (César: que brillen más): con el resplandor de la cámara, cada chispa tiene su halo.
	var fade := Gradient.new()
	fade.set_color(0, Color(3.2, 2.8, 1.6, 1.0))
	fade.add_point(0.35, Color(3.0, 1.5, 0.4, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1.2, 0.3, 0.05, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	ramp.use_hdr = true
	process.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.018, 0.018)   # César: grandes se veían demasiado
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # brillan sobre lo de detrás, como chispas de verdad
	material.vertex_color_use_as_albedo = true
	# César: se veían cuadradas. Punto redondo con el centro claro y el borde que se apaga.
	material.albedo_texture = soft_dot_texture(0.25)
	mesh.material = material
	var sparks := GPUParticles3D.new()
	sparks.amount = 28
	sparks.lifetime = 1.1
	sparks.local_coords = false
	sparks.process_material = process
	sparks.draw_pass_1 = mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emitting = false
	return sparks


## Color de las brasas según el calor, el mismo degradado que el termómetro de la sopladora (`BlowerHud.HeatGauge`):
## apagadas en frío, rojo oscuro, naranja y amarillo claro. Brillan más cuanto más calor, con un temblor suave.
func _update_pit_embers() -> void:
	var heat: float = placed.heat
	var color: Color = BlowerHud.HeatGauge.color_at(heat)
	var flicker: float = 1.0 + 0.12 * sin(_time * 9.3 + _phase) + 0.06 * sin(_time * 21.7)
	_pit_material.albedo_color = Color(0.12, 0.09, 0.08).lerp(color, clampf(heat * 1.6, 0.0, 1.0))
	_pit_material.emission = color
	_pit_material.emission_energy_multiplier = 3.2 * heat * flicker
	_pit_light.visible = heat > 0.03
	_pit_light.light_energy = 1.6 * heat * flicker
	# Chispas mientras se sopla (y un poco después), más cuanto más calor.
	if _pit_sparks != null:
		_pit_sparks.emitting = Time.get_ticks_msec() - placed.last_blow_msec < 150
		_pit_sparks.amount_ratio = 0.35 + 0.65 * heat


func _setup_machine_visuals(model: Node3D) -> void:
	_model_root = model
	_setup_water_wheel(model)
	_last_progress = placed.progress
	_phase = randf() * TAU
	var embers: Array[Node] = model.find_children("ember_window*", "MeshInstance3D", true, false)
	for k: int in embers.size():
		var material := StandardMaterial3D.new()
		material.albedo_color = EMBER_DARK
		material.emission_enabled = true
		material.emission = EMBER_COLOR if k % 2 == 0 else EMBER_AMBER
		material.emission_energy_multiplier = 0.0
		(embers[k] as MeshInstance3D).material_override = material
		_ember_materials.append(material)
		_ember_rates.append(randf_range(1.1, 2.4))
		_ember_phases.append(randf() * TAU)
	if not _ember_materials.is_empty():
		_ember_material = _ember_materials[0]
	for smoke_origin: Node in model.find_children("smoke_origin*", "Node3D", true, false):
		var smoke: GPUParticles3D = _make_smoke(placed.data.smoke_color)
		smoke_origin.add_child(smoke)
		_smokes.append(smoke)
	_bellows = model.find_child("bellows_pivot", true, false) as Node3D
	_fan = model.find_child("fan_pivot", true, false) as Node3D
	_drill = model.find_child("drill_pivot", true, false) as Node3D
	if _drill != null:
		_drill_rest = _drill.position
	_dust_origin = model.find_child("dust_origin", true, false) as Node3D
	for node: Node in model.find_children("store_fill_pivot*", "Node3D", true, false):
		if not node is MeshInstance3D:
			_store_fills.append(node as Node3D)
			(node as Node3D).visible = false # vacío hasta que guarde algo
	if not _store_fills.is_empty():
		_store_fill = _store_fills[0]
	for side: String in ["east", "west"]:
		var jaw := model.find_child("jaw_pivot_" + side, true, false) as Node3D
		if jaw != null:
			_jaws.append(jaw)
			_jaw_signs.append(1.0 if side == "east" else -1.0) # las dos hojas cierran hacia delante
		var antenna := model.find_child("antenna_pivot_" + side, true, false) as Node3D
		if antenna != null:
			_antennas.append(antenna)
	_chips_origin = model.find_child("chips_origin", true, false) as Node3D
	if model.find_child("arm_pivot_north", true, false) != null:
		_assembler = AssemblerRig.new()
		if not _assembler.setup(model):
			_assembler = null
	# Trituradora (sesión 47): antenas a los lados norte y sur, engranajes, rodillos, pinzas y, si lo hay, cristal.
	for side: String in ["north", "south"]:
		var side_sign: float = 1.0 if side == "north" else -1.0
		var side_antenna := model.find_child("antenna_pivot_" + side, true, false) as Node3D
		if side_antenna != null:
			_antennas.append(side_antenna)
		var gear := model.find_child("gear_pivot_" + side, true, false) as Node3D
		if gear != null:
			_gears.append(gear)
		var roller := model.find_child("roller_pivot_" + side, true, false) as Node3D
		if roller != null:
			_rollers.append(roller)
			_roller_signs.append(side_sign)
			_is_crusher = true
	var crush_origin := model.find_child("crush_origin", true, false) as Node3D
	if crush_origin != null:
		_chunks = _make_chunks()
		_chunk_material = (_chunks.draw_pass_1 as BoxMesh).material as StandardMaterial3D
		crush_origin.add_child(_chunks)
	var glass := model.find_child("glass_pane", true, false) as MeshInstance3D
	if glass != null:
		var glass_material := StandardMaterial3D.new()
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.albedo_color = GLASS_COLOR
		glass_material.roughness = 0.05
		glass_material.metallic_specular = 0.8
		glass.material_override = glass_material
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var log_index: int = 0
	while true:
		var log_node := model.find_child("store_log_%d" % log_index, true, false) as Node3D
		if log_node == null:
			break
		log_node.visible = false # bandejas vacías hasta que tale algo
		_store_logs.append(log_node)
		_store_bundles.append(_make_store_bundle(log_node, _fiber_item()))
		_store_rushes.append(_make_store_bundle(log_node, _rush_item()))
		log_index += 1
	_setup_pump(model)
	_setup_sprinkler(model)
	_setup_workbench(model)

## Aspersor (sesión 52): si el modelo trae el cabezal y la boquilla, crea el chorro. Gira solo con energía.
func _setup_sprinkler(model: Node3D) -> void:
	if placed.data.spray_radius <= 0:
		return
	var head := model.find_child("sprinkler_head_pivot", true, false) as Node3D
	var nozzles: Array[Node3D] = []
	for nozzle_name: String in ["sprinkler_nozzle", "sprinkler_nozzle_b"]:
		var nozzle := model.find_child(nozzle_name, true, false) as Node3D
		if nozzle != null:
			nozzles.append(nozzle)
	if head == null or nozzles.is_empty():
		return
	_spray = SprinklerSpray.new()
	add_child(_spray)
	_spray.setup(head, nozzles, model.find_child("sprinkler_rotor_pivot", true, false) as Node3D)
	_spray.jet_landed.connect(_on_jet_landed)


## El chorro cae en un punto: si ahí hay una parcela regada, su tierra se oscurece desde ya (D-447).
func _on_jet_landed(world_position: Vector3) -> void:
	if island == null:
		return
	var target: PlacedBuilding = island.get_at(GridMath.world_to_cell(world_position))
	if target != null and target.data.plant_height > 0.0:
		target.wet_seen = true


## Pozo (sesión 52): busca las piezas del mecanismo. Si el modelo no las trae todas, no se anima.
func _setup_pump(model: Node3D) -> void:
	_pump_beam = model.find_child("pump_beam_pivot", true, false) as Node3D
	_pump_crank = model.find_child("pump_crank_pivot", true, false) as Node3D
	_pump_pitman = model.find_child("pump_pitman_pivot", true, false) as Node3D
	_pump_rod = model.find_child("pump_rod_pivot", true, false) as Node3D
	_pump_motor = model.find_child("pump_motor_pivot", true, false) as Node3D
	if _pump_beam == null or _pump_crank == null or _pump_pitman == null or _pump_rod == null:
		_pump_beam = null
		return
	_pump_linkage = PumpLinkage.new(Vector2(_pump_crank.position.x, _pump_crank.position.y),
			Vector2(_pump_beam.position.x, _pump_beam.position.y))
	_pump_pitman_z = _pump_pitman.position.z
	_pump_rod_base = _pump_rod.position.y


## Pozo (sesión 52, César): el mecanismo se mueve solo con energía y con alguna salida conectada. Arranca y se para
## poco a poco; con más salidas conectadas (más caudal y más consumo) va más deprisa. La manivela gira, el balancín sigue a
## la biela (cuatro barras exactas), el vástago sube y baja con la cabeza y la polea del motor gira con la correa.
func _update_pump(delta: float) -> void:
	var target: float = 0.0
	if placed.pump_running and placed.pump_outlets > 0:
		target = lerpf(PUMP_MIN_SPEED, 1.0, float(placed.pump_outlets) / maxf(placed.data.fluid_ports.size(), 1.0))
	var rate: float = PUMP_START if target > _pump_speed else PUMP_STOP
	_pump_speed = move_toward(_pump_speed, target, rate * delta)
	if _pump_speed <= 0.0:
		return   # parada: se queda como esté
	var step: float = PUMP_SPIN * _pump_speed * delta
	_pump_angle = fmod(_pump_angle + step, TAU)
	_pump_motor_angle = fmod(_pump_motor_angle + step * PumpLinkage.MOTOR_RATIO, TAU)
	var beam_rotation: float = _pump_linkage.beam_angle(_pump_angle)
	var pin: Vector2 = _pump_linkage.pin_at(_pump_angle)
	_pump_crank.rotation.z = _pump_angle
	_pump_beam.rotation.z = beam_rotation
	_pump_pitman.position = Vector3(pin.x, pin.y, _pump_pitman_z)
	_pump_pitman.rotation = Vector3(0.0, 0.0, (_pump_linkage.beam_tip(beam_rotation) - pin).angle())
	_pump_rod.scale.y = (_pump_linkage.head_height(beam_rotation) - _pump_rod_base) / PumpLinkage.ROD_REST_LEN
	if _pump_motor != null:
		_pump_motor.rotation.z = _pump_motor_angle


## Banco de trabajo: manivela, carrete, bobina que crece y flexo con luz propia (todo opcional).
func _setup_workbench(model: Node3D) -> void:
	_lid = model.find_child("lid_pivot", true, false) as Node3D # arcón
	_crank = model.find_child("crank_pivot", true, false) as Node3D
	_spool = model.find_child("spool_pivot", true, false) as Node3D
	_coil_fill = model.find_child("coil_fill_pivot", true, false) as Node3D
	var bulb := model.find_child("work_lamp", true, false) as MeshInstance3D
	if bulb != null:
		_lamp_material = StandardMaterial3D.new()
		_lamp_material.albedo_color = LAMP_DARK
		_lamp_material.emission_enabled = true
		_lamp_material.emission = LAMP_COLOR
		_lamp_material.emission_energy_multiplier = 0.0
		bulb.material_override = _lamp_material
	var anchor := model.find_child("lamp_light", true, false) as Node3D
	if anchor != null:
		_lamp_light = SpotLight3D.new()
		# Apunta hacia abajo pase lo que pase con el vacío (girar o reflejar la construcción no cambia «abajo»).
		_lamp_light.transform.basis = anchor.transform.basis.inverse() * Basis(Vector3.RIGHT, -PI * 0.5)
		_lamp_light.light_color = LAMP_COLOR
		_lamp_light.light_energy = 0.0
		_lamp_light.spot_range = 1.8
		_lamp_light.spot_angle = 50.0
		_lamp_light.shadow_enabled = false
		_lamp_light.distance_fade_enabled = true # de lejos no se calcula
		_lamp_light.distance_fade_begin = 30.0
		_lamp_light.distance_fade_length = 10.0
		_lamp_light.visible = false
		anchor.add_child(_lamp_light)


## Trabaja si su progreso cambió hace poco. El calor sube y baja suave, y de él dependen la brasa
## (con parpadeo), el humo y el fuelle.
func _update_machine_visuals(delta: float) -> void:
	if placed.is_workbench() and window_open:
		_working_hold = WORKING_HOLD # el banco trabaja mientras su ventana está abierta (César)
	elif placed.progress != _last_progress:
		_last_progress = placed.progress
		_working_hold = WORKING_HOLD
	else:
		_working_hold = maxf(_working_hold - delta, 0.0)
	var target: float = 0.0
	if _working_hold > 0.0:
		target = 1.0
	var rate: float = EMBER_FADE_OUT
	if target > _heat:
		rate = EMBER_FADE_IN
	_heat = move_toward(_heat, target, rate * delta)
	_time += delta
	for k: int in _ember_materials.size():
		# Respiración lenta de cada grupo (se aviva y se apaga) y un temblor pequeño encima.
		var breath: float = 0.5 + 0.5 * sin(_time * _ember_rates[k] + _ember_phases[k])
		var flicker: float = 0.45 + 0.5 * breath + 0.05 * sin(_time * 13.7 + _ember_phases[k] * 3.0)
		_ember_materials[k].emission_energy_multiplier = EMBER_ENERGY * _heat * flicker
		_ember_materials[k].albedo_color = EMBER_DARK.lerp(_ember_materials[k].emission, _heat * (0.35 + 0.3 * breath))
	for smoke: GPUParticles3D in _smokes:
		smoke.emitting = _heat > 0.5
	if _bellows != null:
		var squeeze: float = 0.5 + 0.5 * sin(_time * TAU * BELLOWS_RATE + _phase)
		_bellows.scale.y = 1.0 - BELLOWS_SQUEEZE * squeeze * _heat
	if _drill != null:
		# Gira (más rápido cuanto más «caliente») y sube y baja un poco, como si picara.
		_drill.rotation.y += DRILL_SPIN * _heat * delta
		_drill.position = _drill_rest + Vector3(0.0, -DRILL_BOB * _heat * (0.5 + 0.5 * sin(_time * TAU * DRILL_BOB_RATE + _phase)), 0.0)
	if _store_fill != null and placed.vein_item != null and placed.data.output_capacity > 0:
		var ratio: float = clampf(float(placed.output.get_total(placed.vein_item)) / placed.data.output_capacity, 0.0, 1.0)
		_set_store_fill(ratio)
		if not _store_fill_painted:
			# Del color del mineral que saca (el mismo material que sus cubitos en las cintas).
			_store_fill_painted = true
			_paint_store_fill(placed.vein_item)
	if not _jaws.is_empty():
		# Muerde JAW_RATE veces por segundo; con el «calor» la mordida crece o se apaga y se queda abierta.
		var bite: float = 0.5 - 0.5 * cos(_time * TAU * JAW_RATE + _phase)
		for i: int in _jaws.size():
			_jaws[i].rotation.y = _jaw_signs[i] * JAW_BITE * bite * _heat
		# Virutas justo cuando las hojas se cierran del todo.
		var closed: bool = bite > 0.9
		if closed and not _bite_closed and _heat > 0.5 and _chips_origin != null:
			DustPuff.spawn(self, _chips_origin.global_position, CHIPS_COLOR)
		_bite_closed = closed
	for i: int in _antennas.size():
		# Cada antena tantea a su ritmo (adelante y atrás, y a los lados), como una hormiga (César).
		var p: float = _phase + i * 1.7
		_antennas[i].rotation.x = ANTENNA_SWAY * _heat * sin(_time * 2.3 + p)
		_antennas[i].rotation.z = ANTENNA_SWAY * 0.7 * _heat * sin(_time * 1.4 + p * 1.3)
	if not _store_logs.is_empty():
		# Un tronco por cada LOG_WOOD de madera guardada (lo que da un árbol) y, en los sitios que quedan, una madeja
		# por cada mata de esparto cosechada (sesión 32: César, que se vea el esparto en lugar de los troncos).
		var logs: int = mini(ceili(float(placed.output.get_total(_wood_item())) / LOG_WOOD), _store_logs.size())
		var bundles: int = mini(ceili(float(placed.output.get_total(_fiber_item())) / IslandState.ESPARTO_FIBER),
				_store_logs.size() - logs)
		var rushes: int = mini(ceili(float(placed.output.get_total(_rush_item())) / IslandState.RUSH_BUNDLES),
				_store_logs.size() - logs - bundles)
		for i: int in _store_logs.size():
			_store_logs[i].visible = i < logs
			if _store_bundles[i] != null:
				_store_bundles[i].visible = i >= logs and i < logs + bundles
			if _store_rushes[i] != null:
				_store_rushes[i].visible = i >= logs + bundles and i < logs + bundles + rushes
	for i: int in _rollers.size():
		_rollers[i].rotation.x += _roller_signs[i] * ROLLER_SPIN * _heat * delta
	for gear: Node3D in _gears:
		gear.rotation.z += GEAR_SPIN * _heat * delta
	if _assembler != null and placed.is_machine():
		var big: bool = not placed.data.extra_ports.is_empty() and posmod(placed.output_turn, 2) == 1
		_assembler.update(placed, _heat, big, delta)
	if _chunks != null:
		_chunks.emitting = _heat > 0.5
		if _chunks.emitting:
			_chunk_material.albedo_color = _crush_chunk_color()
	if _fan != null:
		_fan.rotate_object_local(Vector3.BACK, FAN_SPIN * _heat * delta)
	if _crank != null:
		_crank.rotation.x += CRANK_SPIN * _heat * delta
	if _spool != null:
		_spool.rotation.x += SPOOL_SPIN * _heat * delta
	if _coil_fill != null and (placed.is_machine() or placed.is_workbench()):
		var done: float = 0.5 + 0.5 * sin(_time * 1.3) # el banco devana sin parar mientras está abierto
		if placed.is_machine():
			done = clampf(placed.progress / placed.recipe.duration, 0.0, 1.0)   # la receta elegida (sesión 48)
		var thick: float = lerpf(COIL_MIN_SCALE, 1.0, done)
		_coil_fill.scale = Vector3(1.0, thick, thick)
	if _lamp_material != null:
		_lamp_material.emission_energy_multiplier = LAMP_BULB_ENERGY * _heat
		_lamp_material.albedo_color = LAMP_DARK.lerp(LAMP_COLOR, _heat)
	if _lamp_light != null:
		_lamp_light.visible = _heat > 0.01
		_lamp_light.light_energy = LAMP_LIGHT_ENERGY * _heat
	if _dust_origin != null and _heat > 0.5:
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = DUST_INTERVAL
			var dust_color: Variant = _crush_dust_color()
			if dust_color != null:
				DustPuff.spawn(self, _dust_origin.global_position, dust_color)
			else:
				DustPuff.spawn(self, _dust_origin.global_position)


## Trituradora (sesión 47): trocitos facetados que saltan a lo largo de los rodillos y vuelven a caer dentro. Baratos:
## pocos, cortos y sin dibujar de lejos. El color lo pone `_crush_chunk_color()`.
func _make_chunks() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = 12
	particles.lifetime = 0.6
	particles.emitting = false
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.45, 0.02, 0.06)   # a lo largo del túnel (X del modelo)
	process.direction = Vector3.UP
	process.spread = 30.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 1.8
	process.gravity = Vector3(0.0, -9.8, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.3
	particles.process_material = process
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.035
	var material := StandardMaterial3D.new()
	material.roughness = 0.9
	material.albedo_color = CHUNK_DEFAULT_COLOR
	mesh.material = material
	particles.draw_pass_1 = mesh
	particles.visibility_aabb = AABB(Vector3(-1.0, -1.0, -1.0), Vector3(2.0, 2.0, 2.0))
	particles.visibility_range_end = 40.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


## Trituradora: color de los trocitos según lo que entra con la receta de ahora.
func _crush_chunk_color() -> Color:
	if placed.is_machine():
		for item: ItemData in placed.recipe.inputs:
			if CHUNK_COLORS.has(item.id):
				return CHUNK_COLORS[item.id]
	return CHUNK_DEFAULT_COLOR


## Trituradora (sesión 47): color del polvo según lo que sale con la receta de ahora; null si no es una trituradora.
func _crush_dust_color() -> Variant:
	if not _is_crusher or not placed.is_machine():
		return null
	for item: ItemData in placed.recipe.outputs:
		if CRUSH_DUST_COLORS.has(item.id):
			return CRUSH_DUST_COLORS[item.id]
	return null


## Humo de juguete: pocas «piedrecitas» de humo facetadas (icosaedro achatado, como el resto del arte
## low-poly), de gris carbón, con sombreado de dibujo animado y sin reflejos. Suben separadas, girando
## un poco y con algo de deriva (brisa), crecen y se desvanecen al final. Barato: 5 partículas por chimenea y no se dibuja
## a más de 60 m. Dónde tocar: cantidad y duración abajo (amount, lifetime); color en `fade`.
static func _make_smoke(color: Color) -> GPUParticles3D:
	if not _smoke_processes.has(color):
		var process := ParticleProcessMaterial.new()
		_smoke_processes[color] = process
		process.direction = Vector3.UP
		process.spread = 15.0
		process.initial_velocity_min = 0.5
		process.initial_velocity_max = 0.7
		process.gravity = Vector3(0.12, 0.05, 0.04) # brisa suave: la columna se tuerce un poco
		process.scale_min = 0.8
		process.scale_max = 1.3
		process.particle_flag_rotate_y = true # cada bolita con su giro: no salen todas iguales
		process.angle_min = 0.0
		process.angle_max = 360.0
		process.angular_velocity_min = -45.0
		process.angular_velocity_max = 45.0
		var grow := Curve.new()
		grow.max_value = 2.0
		grow.add_point(Vector2(0.0, 0.5))
		grow.add_point(Vector2(1.0, 1.8))
		var grow_texture := CurveTexture.new()
		grow_texture.curve = grow
		process.scale_curve = grow_texture
		var fade := Gradient.new()
		# Del color de la construcción (casi negro en el horno, César) y casi opaco hasta el 65 % de su vida;
		# luego se aclara un poco y se desvanece.
		var mid: Color = color.lightened(0.08)
		var end: Color = color.lightened(0.2)
		fade.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
		fade.colors = PackedColorArray([Color(color, 0.95), Color(mid, 0.85), Color(end, 0.0)])
		var fade_texture := GradientTexture1D.new()
		fade_texture.gradient = fade
		process.color_ramp = fade_texture
		var puff_material := StandardMaterial3D.new()
		puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_material.vertex_color_use_as_albedo = true
		puff_material.roughness = 1.0
		puff_material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON # dos tonos: luz y sombra, de juguete
		puff_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED # sin reflejos del cielo (no burbujas)
		if _smoke_mesh == null:
			_smoke_mesh = _make_puff_mesh()
			_smoke_mesh.surface_set_material(0, puff_material)
	var particles := GPUParticles3D.new()
	particles.amount = 5
	particles.lifetime = 3.0
	particles.randomness = 0.3
	particles.process_material = _smoke_processes[color]
	particles.draw_pass_1 = _smoke_mesh
	particles.emitting = false
	particles.local_coords = false
	particles.visibility_range_end = 60.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


## Bolita de humo facetada: un icosaedro (20 caras planas) de 0,14 m de radio, achatado en vertical.
## Cada cara lleva su propia normal, para que se vea en facetas como el resto del arte.
static func _make_puff_mesh() -> ArrayMesh:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var corners: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)]
	var radius: float = corners[0].length()
	var puff_scale: Vector3 = Vector3(0.14, 0.11, 0.14) / radius
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Vector3i in faces:
		var a: Vector3 = corners[face.x] * puff_scale
		var b: Vector3 = corners[face.y] * puff_scale
		var c: Vector3 = corners[face.z] * puff_scale
		var cross: Vector3 = (b - a).cross(c - a)
		if cross.dot(a + b + c) > 0.0:
			# Godot dibuja la cara de delante con los vértices en sentido horario visto desde fuera.
			var swap: Vector3 = b
			b = c
			c = swap
			cross = -cross
		st.set_normal(-cross.normalized()) # normal hacia fuera, la misma para toda la cara (facetas)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
	return st.commit()


## Puerto estándar en cada `PortData`: en el centro de su casilla, girado hacia su lado. Su lengüeta de
## cinta empieza oculta (la enseña `set_linked_ports`).
func _add_port_models() -> void:
	for port: PortData in placed.get_ports():
		var scene: PackedScene = PORT_INPUT_SCENE
		if port.kind == PortData.Kind.OUTPUT:
			scene = PORT_OUTPUT_SCENE
		var port_model := scene.instantiate() as Node3D
		var cell: Vector2i = port.get_grid_cell(placed.origin, placed.data.size, placed.rotation, placed.flipped)
		port_model.position = GridMath.cell_center(cell, position.y) - position
		port_model.rotation.y = GridMath.rotation_to_yaw(port.get_grid_side(placed.rotation, placed.flipped))
		add_child(port_model)
		var tongue := port_model.find_child("belt_tongue*", true, false) as Node3D
		if tongue != null:
			tongue.visible = false
		_port_tongues.append(tongue)


## Un puerto de fluidos azul por cada `fluid_ports`, colocado como los de las cintas.
func _add_fluid_port_models() -> void:
	for port: PortData in placed.data.fluid_ports:
		var port_model := PORT_FLUID_SCENE.instantiate() as Node3D
		var cell: Vector2i = port.get_grid_cell(placed.origin, placed.data.size, placed.rotation, placed.flipped)
		port_model.position = GridMath.cell_center(cell, position.y) - position
		port_model.rotation.y = GridMath.rotation_to_yaw(port.get_grid_side(placed.rotation, placed.flipped))
		add_child(port_model)


## Enseña la lengüeta de los puertos conectados. `linked`: índices de `placed.get_ports()` con conexión.
## En una cinta con modelo, decide en cada extremo si se ve la vuelta de banda o el tramo de unión.
func set_linked_ports(linked: Array[int]) -> void:
	if placed.is_belt():
		# Cintas (C2b): se mira en las conexiones de la isla qué hay en cada lado (los costados y la salida
		# por la trasera no están en `get_ports()`).
		var sides: Dictionary[int, int] = {}
		for link: Dictionary in island.get_links_into(placed.id):
			sides[(link["in"] as PortData).side] = PortData.Kind.INPUT
		for link: Dictionary in island.get_links_from(placed.id):
			sides[(link["out"] as PortData).side] = PortData.Kind.OUTPUT
		_belt_out_linked = not island.get_links_from(placed.id).is_empty()
		# Lados unidos a una máquina (no a otra cinta): ahí va el acople (sesión 51).
		_belt_dock_sides.clear()
		for link: Dictionary in island.get_links_into(placed.id):
			if not (link["from"] as PlacedBuilding).is_belt():
				_belt_dock_sides.append((link["in"] as PortData).side)
		for link: Dictionary in island.get_links_from(placed.id):
			if not (link["to"] as PlacedBuilding).is_belt():
				_belt_dock_sides.append((link["out"] as PortData).side)
		_update_belt_shape(sides)
		return
	for i: int in _port_tongues.size():
		if _port_tongues[i] != null:
			_port_tongues[i].visible = linked.has(i)


## Forma de la cinta (C2b, como en Alchemy Factory). `sides`: lado sin girar → `PortData.Kind`.
## - Recta: entra (si entra) por detrás y sale (si sale) por delante.
## - Curva en L: una sola entrada y una sola salida que no están en línea (o una entrada de lado y la
##   salida de delante libre).
## - Cruce (T o X): todo lo demás. El triángulo apunta a la entrada si divide y a la salida si junta.
func _update_belt_shape(sides: Dictionary[int, int]) -> void:
	var inputs: Array[int] = []
	var outputs: Array[int] = []
	for side: int in sides:
		if sides[side] == PortData.Kind.INPUT:
			inputs.append(side)
		else:
			outputs.append(side)
	var straight: bool = inputs.all(func(side: int) -> bool: return side == PortData.PortSide.SOUTH) \
			and outputs.all(func(side: int) -> bool: return side == PortData.PortSide.NORTH)
	_belt_shape = BeltShape.STRAIGHT if straight else BeltShape.HUB
	# Recta girada (sesión 28, César: al quitar el ramal de un cruce quedaban sus postes): una entrada y una
	# salida enfrentadas que no son la trasera y la delantera de la cinta. Se dibuja como recta, girada.
	var straight_quarter: int = 0
	if not straight and inputs.size() == 1 and outputs.size() == 1 and (inputs[0] + 2) % 4 == outputs[0]:
		_belt_shape = BeltShape.STRAIGHT
		straight_quarter = (inputs[0] + 2) % 4
	elif inputs.is_empty() and outputs.size() == 1 and outputs[0] % 2 == 1:
		# Sin nada detrás y saliendo solo por un costado (sesión 31, César: tramo que empieza junto al final de una
		# cinta): curva que entra por detrás, como se puso, y sale hacia el tramo nuevo. Con algo delante, la T.
		_belt_shape = BeltShape.CORNER
		_belt_corner_entry = PortData.PortSide.SOUTH
		_belt_corner_exit = outputs[0]
	elif not straight and inputs.size() == 1 and outputs.size() <= 1:
		var exit: int = outputs[0] if outputs.size() == 1 else PortData.PortSide.NORTH
		if (inputs[0] + exit) % 2 == 1:
			_belt_shape = BeltShape.CORNER
			_belt_corner_entry = inputs[0]
			_belt_corner_exit = exit
	# Cruce sin nada detrás (sesión 31, César: un tramo que sale del costado de una cinta con otra delante es una T
	# que entra por detrás, como se puso): su trasera se abre como entrada aunque aún no le llegue nada.
	if _belt_shape == BeltShape.HUB and inputs.is_empty() and not sides.has(PortData.PortSide.SOUTH):
		sides = sides.duplicate()
		sides[PortData.PortSide.SOUTH] = PortData.Kind.INPUT
		inputs.append(PortData.PortSide.SOUTH)
	if _belt_body == null:
		return # cinta sin modelo (pruebas): solo cambia el camino de los ítems

	_set_piece_visible(_belt_body, _belt_shape == BeltShape.STRAIGHT)
	for piece: Node3D in [_belt_body, _belt_end_back, _belt_end_front, _belt_join_back, _belt_join_front]:
		if piece != null:
			piece.rotation.y = GridMath.rotation_to_yaw(straight_quarter)
	if _belt_shape == BeltShape.STRAIGHT:
		_show_belt_ends(sides.has((PortData.PortSide.SOUTH + straight_quarter) % 4),
				sides.has((PortData.PortSide.NORTH + straight_quarter) % 4))
	else:
		for piece: Node3D in [_belt_end_back, _belt_end_front, _belt_join_back, _belt_join_front]:
			_set_piece_visible(piece, false)

	# Curva: los modelos entran por detrás (sur) y salen al oeste («left») o al este («right»). Se giran
	# para que la entrada quede en su lado.
	var turn: String = ""
	var quarter: int = 0
	if _belt_shape == BeltShape.CORNER:
		quarter = (_belt_corner_entry + 2) % 4
		turn = "left" if (PortData.PortSide.WEST + quarter) % 4 == _belt_corner_exit else "right"
	_band_turn = 0 if turn == "" else (1 if turn == "left" else -1)
	for key: String in _belt_corners:
		var corner: Dictionary = _belt_corners[key]
		var active: bool = key == turn
		var exit_linked: bool = active and outputs.size() == 1
		_set_piece_visible(corner["body"], active)
		_set_piece_visible(corner["band"], active)
		_set_piece_visible(corner["join"], active and exit_linked)
		_set_piece_visible(corner["end"], active and not exit_linked)
		if active:
			for piece_key: String in corner:
				if corner[piece_key] is Node3D:
					(corner[piece_key] as Node3D).rotation.y = GridMath.rotation_to_yaw(quarter)

	# Acople con el puerto (sesión 51): capota en los extremos unidos a una máquina, en la recta y en la curva. Los modelos
	# están en el extremo sur (detrás) y en el norte (delante); se giran hasta su lado. Con capota, sin punta de larguero.
	var dock_back_side: int = -1
	var dock_front_side: int = -1
	if _belt_shape == BeltShape.STRAIGHT:
		dock_back_side = (PortData.PortSide.SOUTH + straight_quarter) % 4
		dock_front_side = (PortData.PortSide.NORTH + straight_quarter) % 4
	elif _belt_shape == BeltShape.CORNER:
		dock_back_side = _belt_corner_entry
		dock_front_side = _belt_corner_exit
	var back_docked: bool = dock_back_side >= 0 and _belt_dock_sides.has(dock_back_side)
	var front_docked: bool = dock_front_side >= 0 and _belt_dock_sides.has(dock_front_side)
	# Cruce (César: una T junto al puerto perdía el acople): sus brazos abiertos que dan a una máquina, hasta dos.
	if _belt_shape == BeltShape.HUB:
		var docked: Array[int] = []
		for side: int in _belt_dock_sides:
			if sides.has(side) and not docked.has(side):
				docked.append(side)
		front_docked = docked.size() >= 1
		back_docked = docked.size() >= 2
		dock_front_side = docked[0] if front_docked else -1
		dock_back_side = docked[1] if back_docked else -1
	_set_piece_visible(_belt_dock_back, back_docked)
	_set_piece_visible(_belt_dock_front, front_docked)
	if _belt_dock_back != null and back_docked:
		_belt_dock_back.rotation.y = GridMath.rotation_to_yaw(posmod(dock_back_side - PortData.PortSide.SOUTH, 4))
	if _belt_dock_front != null and front_docked:
		_belt_dock_front.rotation.y = GridMath.rotation_to_yaw(posmod(dock_front_side - PortData.PortSide.NORTH, 4))
	var straight_shape: bool = _belt_shape == BeltShape.STRAIGHT
	_set_piece_visible(_belt_rail_tip_back, straight_shape and not back_docked)
	_set_piece_visible(_belt_rail_tip_front, straight_shape and not front_docked)
	for tip: Node3D in [_belt_rail_tip_back, _belt_rail_tip_front]:
		if tip != null:
			tip.rotation.y = GridMath.rotation_to_yaw(straight_quarter)

	# Cruce: boca abierta donde hay unión, pared donde no, y la banda según el camino.
	var hub: bool = _belt_shape == BeltShape.HUB
	_set_piece_visible(_belt_hub, hub)
	for side: int in _belt_hub_arms:
		var arm: Dictionary = _belt_hub_arms[side]
		var linked: bool = hub and sides.has(side)
		_set_piece_visible(arm.get("open"), linked)
		_set_piece_visible(arm.get("closed"), hub and not linked)
		# Con acople, el larguero acaba en su franja naranja (sesión 51): sin punta.
		_set_piece_visible(arm.get("tip"), linked and side != dock_front_side and side != dock_back_side)
	# Esquinas: con los dos lados abiertos, poste en inglete; con uno cerrado, su pared sigue recta hasta la boca
	# de al lado (César: en la T se veían esquinas donde tenía que ir pared recta).
	for post_corner: int in _belt_hub_posts:
		var posts: Dictionary = _belt_hub_posts[post_corner]
		var a_open: bool = sides.has(post_corner)
		var b_open: bool = sides.has((post_corner + 1) % 4)
		_set_piece_visible(posts.get("miter"), hub and a_open and b_open)
		_set_piece_visible(posts.get("a"), hub and not a_open)
		_set_piece_visible(posts.get("b"), hub and not b_open)
	if _belt_hub_band != null:
		_belt_hub_band.visible = hub
		if hub:
			_belt_hub_band.mesh = _hub_band_mesh(sides)


## Giro de la banda de esta cinta (sesión 49): 1 curva a la izquierda, −1 a la derecha, 0 recta o cruce.
func belt_band_turn() -> int:
	return _band_turn if _belt_shape == BeltShape.CORNER else 0


## Forma de las cintas de detrás y de delante (sesión 49), en el sentido de avance: 1 curva a la izquierda, −1 a la
## derecha, 0 recta o nada. El shader de la banda prolonga su eje con ellas para que los chevrones casen en la unión.
func set_belt_neighbors(back_turn: int, front_turn: int) -> void:
	for mesh: MeshInstance3D in _band_meshes:
		mesh.set_instance_shader_parameter(&"back_turn", float(back_turn))
		mesh.set_instance_shader_parameter(&"front_turn", float(front_turn))


## Banda del cruce (C2b, dibujos de César), en el espacio del modelo SIN girar (norte = −Z). Cada lado
## abierto tiene su zona, que avanza hacia dentro si entra por ahí y hacia fuera si sale: su boca y el
## triángulo del centro que va de ese lado al centro de la casilla. El triángulo de un lado cerrado se
## parte por la mitad y cada mitad es de su vecino (así una T queda como el dibujo B). Líneas claras entre
## zonas que van en distinta dirección. Usa el material de la banda («belt_band»), que `IslandView` hace
## avanzar, con los UV como los de la cinta recta.
static func _hub_band_mesh(sides: Dictionary[int, int]) -> ArrayMesh:
	var key: String = ""
	for side: int in 4:
		key += "-" if not sides.has(side) else ("I" if sides[side] == PortData.Kind.INPUT else "O")
	if _hub_band_meshes.has(key):
		return _hub_band_meshes[key]
	var normals: Array[Vector2] = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
	var half: float = HUB_BAND_HALF
	# Dirección de cada zona abierta (en el plano X, Z). Un lado cerrado sin vecinos abiertos toma la de
	# la primera entrada (`fallback`).
	var flow: Dictionary[int, Vector2] = {}
	for side: int in sides:
		flow[side] = normals[side] if sides[side] == PortData.Kind.OUTPUT else -normals[side]
	var fallback: Vector2 = Vector2(0, -1)
	for side: int in 4:
		if sides.get(side, -1) == PortData.Kind.INPUT:
			fallback = flow[side]
			break
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seams := SurfaceTool.new()
	seams.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_seams: bool = false
	for side: int in 4:
		var n: Vector2 = normals[side]
		var t: Vector2 = Vector2(-n.y, n.x) # hacia el lado siguiente (side + 1)
		var c1: Vector2 = (n + t) * half    # esquina con el lado siguiente
		var c2: Vector2 = (n - t) * half    # esquina con el lado anterior
		var next_flow: Vector2 = flow.get((side + 1) % 4, fallback)
		var prev_flow: Vector2 = flow.get((side + 3) % 4, fallback)
		if flow.has(side):
			_add_band_triangle(band, Vector2.ZERO, c1, c2, flow[side])
			var o1: Vector2 = n * 0.5 + t * half
			var o2: Vector2 = n * 0.5 - t * half
			_add_band_triangle(band, c1, o1, o2, flow[side])
			_add_band_triangle(band, c1, o2, c2, flow[side])
		else:
			var middle: Vector2 = n * half
			_add_band_triangle(band, Vector2.ZERO, c1, middle, next_flow)
			_add_band_triangle(band, Vector2.ZERO, middle, c2, prev_flow)
			if not next_flow.is_equal_approx(prev_flow):
				_add_seam(seams, Vector2.ZERO, middle)
				has_seams = true
		# Diagonal hacia la esquina con el lado siguiente: de un lado, este lado (o su mitad, que es del
		# siguiente si este está cerrado); del otro, el siguiente (o su mitad, que es de este si está cerrado).
		var here: Vector2 = flow[side] if flow.has(side) else next_flow
		var next_side: int = (side + 1) % 4
		var there: Vector2 = flow[next_side] if flow.has(next_side) else flow.get(side, fallback)
		if not here.is_equal_approx(there):
			_add_seam(seams, Vector2.ZERO, c1)
			has_seams = true
	var mesh: ArrayMesh = band.commit()
	mesh.surface_set_material(0, BELT_BAND_MATERIAL)
	if has_seams:
		seams.commit(mesh)
		if _hub_seam_material == null:
			_hub_seam_material = StandardMaterial3D.new()
			_hub_seam_material.albedo_color = Color8(0x7f, 0x80, 0x7d) # el nervio de la banda
			_hub_seam_material.roughness = 0.9
		mesh.surface_set_material(1, _hub_seam_material)
	_hub_band_meshes[key] = mesh
	return mesh


## Línea clara de 12 mm entre dos zonas del cruce, de `from` a `to`, un pelo por encima de la banda.
static func _add_seam(st: SurfaceTool, from: Vector2, to: Vector2) -> void:
	var along: Vector2 = (to - from).normalized()
	var across: Vector2 = Vector2(-along.y, along.x) * 0.006
	var quad: Array[Vector2] = [from + across, to + across, to - across, from - across]
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		for order: Array in [tri, [tri[0], tri[2], tri[1]]]:
			for index: int in order:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(quad[index].x, HUB_BAND_Y + 0.002, quad[index].y))


## Un triángulo de banda que avanza hacia `dir`, por las dos caras (así se ve sea cual sea el orden de
## los vértices). Devuelve false si no tiene área.
static func _add_band_triangle(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, dir: Vector2) -> bool:
	if absf((b - a).cross(c - a)) < 0.000001:
		return false
	var right: Vector2 = Vector2(-dir.y, dir.x)
	for order: Array in [[a, b, c], [a, c, b]]:
		for point: Vector2 in order:
			# Como la cinta recta: u a lo ancho (hacia la derecha del avance) y v a lo largo; en Godot la v
			# va al revés que en Blender (el glTF la invierte).
			var u: float = point.dot(right) / (2.0 * HUB_BAND_HALF) + 0.5
			var v: float = 1.0 - (point.dot(dir) + 0.5) * HUB_BAND_TEX_PER_M
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(point.x, HUB_BAND_Y, point.y))
	return true


## Fantasma de un cruce sobre una cinta que ya existe (C5.3d, César): solo las bocas abiertas de los lados `sides`
## (0 = norte, 1 = este…), por donde pasa el tramo que se arrastra; el centro, la banda y lo demás, ocultos, para
## no tapar la cinta construida.
func show_only_hub_arms(sides: Array[int]) -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visible = false
	for side: int in sides:
		var arm: Dictionary = _belt_hub_arms.get(side, {})
		var piece: Node3D = arm.get("open") as Node3D
		if piece == null:
			continue
		piece.visible = true
		if piece is MeshInstance3D:
			(piece as MeshInstance3D).visible = true
		for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).visible = true


static func _set_piece_visible(piece: Variant, value: bool) -> void:
	if piece is Node3D:
		(piece as Node3D).visible = value


## Extremo conectado → tramo recto de unión (la banda sigue en la cinta de al lado); libre → vuelta de banda.
func _show_belt_ends(back_linked: bool, front_linked: bool) -> void:
	if _belt_end_back != null:
		_belt_end_back.visible = not back_linked
	if _belt_join_back != null:
		_belt_join_back.visible = back_linked
	if _belt_end_front != null:
		_belt_end_front.visible = not front_linked
	if _belt_join_front != null:
		_belt_join_front.visible = front_linked


## Luces de estado (generadores): todas comparten un material propio de esta construcción.
func _setup_status_lights(model: Node3D) -> void:
	var lights: Array[Node] = model.find_children("status_light*", "MeshInstance3D", true, false)
	if lights.is_empty():
		return
	_status_material = StandardMaterial3D.new()
	_status_material.emission_enabled = true
	for light: Node in lights:
		(light as MeshInstance3D).material_override = _status_material
	_update_status_lights(0.0)


## Ámbar sin cable, verde con cable, rojo parpadeando con el fusible saltado (dato del propio generador).
## Almacenes y extractores: verde con sitio, ámbar llenos.
func _update_status_lights(delta: float) -> void:
	var color: Color = STATUS_COLOR
	var lit: bool = true
	if placed.is_storage():
		# Almacén (caja logística): verde si le cabe algo más, ámbar si está llena.
		color = STATUS_OK_COLOR if _storage_has_space() else STATUS_COLOR
	elif _drill != null:
		# Extractor (antenas, César): verde si al almacén le cabe más mineral, ámbar si está lleno.
		var full: bool = placed.vein_item != null and placed.output.get_total(placed.vein_item) >= placed.data.output_capacity
		color = STATUS_COLOR if full else STATUS_OK_COLOR
	elif _is_crusher or _assembler != null:
		# Trituradora (sesión 47) y ensambladora (sesión 50): verde trabajando, ámbar esperando material y rojo sin energía.
		if island != null and not island.is_powered(placed.id):
			color = STATUS_TRIPPED_COLOR
		elif _heat > 0.5:
			color = STATUS_OK_COLOR
		else:
			color = STATUS_COLOR
	elif placed.fuse_tripped:
		color = STATUS_TRIPPED_COLOR
		_status_time += delta
		lit = fposmod(_status_time * STATUS_BLINK_RATE, 1.0) < 0.5
	else:
		_status_time = 0.0
		if _cabled:
			color = STATUS_OK_COLOR
	_status_material.albedo_color = color if lit else STATUS_DARK
	_status_material.emission = color
	_status_material.emission_energy_multiplier = STATUS_ENERGY if lit else 0.0


## Ilumina el aro de las tomas que tienen cable y les pone la clavija, llegue o no la energía (decisión de César:
## sirve para ver de un vistazo qué está bien montado). `sockets`: índice de la toma de cada cable (en el orden
## de `cable_sockets`, repetido si llegan varios); en un modelo sin tomas basta con que no esté vacío.
func set_cabled(sockets: Array[int]) -> void:
	_cabled = not sockets.is_empty()
	if _cable_light == null:
		_cable_light = StandardMaterial3D.new()
		_cable_light.albedo_color = CABLE_LIGHT_COLOR
		_cable_light.emission_enabled = true
		_cable_light.emission = CABLE_LIGHT_COLOR
		_cable_light.emission_energy_multiplier = 1.0
	if _insulators.is_empty() and _insulator != null:
		_insulators.append(_insulator)
	for i: int in _insulators.size():
		var lit: bool = sockets.has(i) or (_insulators.size() == 1 and _cabled)
		_insulators[i].material_override = _cable_light if lit else null
	_update_plugs(sockets)


## Pone una clavija en cada toma con cable y quita las de las tomas que se han quedado sin él.
func _update_plugs(sockets: Array[int]) -> void:
	var transforms: Array[Transform3D] = cable_sockets(placed)
	var animate: bool = _plugs_shown and is_inside_tree()
	_plugs_shown = true
	var before: Dictionary[int, int] = _socket_cables.duplicate()
	_socket_cables.clear()
	for i: int in sockets:
		_socket_cables[i] = _socket_cables.get(i, 0) + 1
	for i: int in _plugs.keys():
		if not sockets.has(i) or i >= transforms.size():
			var old: Node3D = _plugs[i]
			_plugs.erase(i)
			if animate:
				_play_plug_sound(UNPLUG_SOUND, old.global_position)
				# Sale hacia fuera y desaparece.
				var tween := old.create_tween()
				tween.tween_property(old, "global_position", old.global_position - old.global_basis.z * PLUG_TRAVEL, PLUG_OUT_TIME)
				tween.tween_callback(old.queue_free)
			else:
				old.queue_free()
	if animate:
		# Un cable menos en una clavija que se queda: suena el desenchufe sin moverla.
		for i: int in before:
			if _plugs.has(i) and sockets.count(i) > 0 and sockets.count(i) < before[i]:
				_play_plug_sound(UNPLUG_SOUND, transforms[i].origin)
	for i: int in _socket_cables.keys(): # cada toma una vez, aunque le lleguen varios cables
		if i >= transforms.size():
			continue
		if _plugs.has(i): # ya estaba: se recoloca (la construcción puede haberse movido)
			_plugs[i].global_transform = transforms[i]
			if animate and sockets.count(i) > before.get(i, 0):
				_plug_spark(transforms[i]) # un cable más en una clavija ya puesta: «clac» y chispa, sin moverla
			continue
		var plug := PLUG_SCENE.instantiate() as Node3D
		plug.top_level = true # se coloca en el mundo, como la toma
		add_child(plug)
		plug.global_transform = transforms[i]
		_plugs[i] = plug
		if animate:
			# Entra desde fuera con un pequeño rebote, como al encajar (sesión 36).
			var seated: Vector3 = transforms[i].origin
			plug.global_position = seated - transforms[i].basis.z * PLUG_TRAVEL
			var tween := plug.create_tween()
			tween.tween_property(plug, "global_position", seated, PLUG_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			var socket: Transform3D = transforms[i]
			tween.tween_callback(func() -> void: _plug_spark(socket))


## Sonido de la clavija en `at` (enchufar o desenchufar), un reproductor que se borra al acabar.
## Un cable tiene una clavija en cada punta y las dos encajan (o salen) a la vez: suena solo la primera,
## para que conectar dos máquinas suene una vez y no dos (sesión 37).
func _play_plug_sound(stream: AudioStream, at: Vector3) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_plug_sound_msec < PLUG_SOUND_MERGE_MSEC:
		return
	_last_plug_sound_msec = now
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.bus = &"SFX"
	sound.pitch_scale = randf_range(0.94, 1.06)
	sound.top_level = true
	add_child(sound)
	sound.global_position = at
	sound.finished.connect(sound.queue_free)
	sound.play()


## «Clac» y chispa al encajar la clavija en `socket` (sesión 36). La chispa sale de la boca hacia fuera y se
## borra sola.
func _plug_spark(socket: Transform3D) -> void:
	if not is_inside_tree():
		return
	var out: Vector3 = -socket.basis.z
	_play_plug_sound(PLUG_SOUND, socket.origin)
	if _spark_process == null:
		_spark_process = ParticleProcessMaterial.new()
		_spark_process.direction = Vector3(0.0, 0.0, -1.0) # hacia fuera de la toma (−Z local)
		_spark_process.spread = 55.0
		_spark_process.initial_velocity_min = 1.2
		_spark_process.initial_velocity_max = 2.4
		_spark_process.gravity = Vector3(0.0, -6.0, 0.0)
		_spark_process.scale_min = 0.6
		_spark_process.scale_max = 1.0
		var fade := Gradient.new()
		fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
		fade.set_color(1, Color(1.0, 0.6, 0.2, 0.0))
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		_spark_process.color_ramp = ramp
		_spark_mesh = QuadMesh.new()
		_spark_mesh.size = Vector2(0.025, 0.025)
		var spark_material := StandardMaterial3D.new()
		spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spark_material.vertex_color_use_as_albedo = true
		spark_material.albedo_color = SPARK_COLOR
		spark_material.emission_enabled = true
		spark_material.emission = SPARK_COLOR
		spark_material.emission_energy_multiplier = 3.0
		_spark_mesh.material = spark_material
	var spark := GPUParticles3D.new()
	spark.top_level = true
	spark.one_shot = true
	spark.explosiveness = 0.9
	spark.amount = SPARK_COUNT
	spark.lifetime = SPARK_LIFETIME
	spark.local_coords = false
	spark.process_material = _spark_process
	spark.draw_pass_1 = _spark_mesh
	spark.finished.connect(spark.queue_free)
	add_child(spark)
	spark.global_transform = Transform3D(socket.basis, socket.origin + out * PLUG_LENGTH * 0.5)
	spark.emitting = true


## Un cubito por puerto, pegado al borde de su casilla por el lado del puerto.
func _add_port_markers() -> void:
	for port: PortData in placed.get_ports():
		var cell: Vector2i = port.get_grid_cell(placed.origin, placed.data.size, placed.rotation, placed.flipped)
		var offset: Vector2i = PortData.side_offset(port.get_grid_side(placed.rotation, placed.flipped))
		var world: Vector3 = GridMath.cell_center(cell, position.y + 0.2) + Vector3(offset.x, 0.0, offset.y) * 0.5
		var color: Color = COLOR_INPUT
		if port.kind == PortData.Kind.OUTPUT:
			color = COLOR_OUTPUT
		_add_box(Vector3(0.25, 0.25, 0.25), world - position, color)


func _add_box(size: Vector3, local_position: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = local_position
	add_child(mesh)
