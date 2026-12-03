class_name NatureState
extends RefCounted
## Algo natural que ocupa una casilla de la isla (B2.7, B2.8; D-057, D-069): un árbol, una roca o unos palos
## caídos (C3, César: se recogen con la E como las rocas y dan madera para empezar sin herramientas).
## Bloquea construir en su casilla (ver `IslandState`).
##
## Ciclo del árbol: TOCÓN → BROTE → JOVEN → MADURO, 60 s por fase (180 s en total; César, sesión 32, para probar).
## Talar un árbol maduro deja un TOCÓN que, si no se arranca, rebrota solo (monte bajo).
## Solo el tocón se puede arrancar (libera la casilla).
##
## Mata de esparto (sesión 32, D-184): dos fases, REBROTE (`Stage.STUMP`) y MADURA (`Stage.MATURE`, con espigas).
## El rebrote madura en `ESPARTO_GROW_TIME`. Cosecharla (E o mordedora a mano, o el talador) deja el rebrote; arrancarla
## con la barrena libera la casilla. La semilla de esparto planta un rebrote.
##
## Mata de juncos (sesión 40, D-328): igual que el esparto (rebrote y madura, `RUSH_GROW_TIME`), pero crece junto al agua
## dulce y da haces de junco y esquejes. Los juncos del río y del lago del plano son estas matas.

enum Kind { TREE, ROCK, STICKS, ESPARTO, RUSH }   # siempre al final, para que las partidas guardadas sigan valiendo
## Especies de árbol (C1.9, César): cada una da su semilla y se dibuja con su modelo.
const OAK: StringName = &"oak"
const PINE: StringName = &"pine"
## Lo que planta la semilla de esparto (`ItemData.plants_tree`); no es una especie de árbol.
const ESPARTO: StringName = &"esparto"
## Lo que planta el esqueje de junco (`ItemData.plants_tree`); tampoco es una especie de árbol.
const RUSH: StringName = &"rush"
## Semilla que da cada especie al talarla a mano (y que la planta).
const SEED_ITEMS: Dictionary[StringName, StringName] = {OAK: &"acorn", PINE: &"pine_cone"}
## Árboles salvajes: uno de cada PINE_EVERY es pino, según su casilla (la misma regla que antes, así las
## partidas antiguas, que no guardaban la especie, conservan sus árboles).
const PINE_EVERY: int = 4
## El orden importa: cada fase pasa a la siguiente.
enum Stage { STUMP, SPROUT, YOUNG, MATURE }

## Segundos que dura cada fase hasta pasar a la siguiente.
const STAGE_TIME: float = 60.0
## Segundos que tarda el rebrote de esparto en madurar (César, sesión 32: 120 s para probar).
const ESPARTO_GROW_TIME: float = 120.0
## Segundos que tarda el rebrote de junco en madurar (como el esparto, para probar; D-328).
const RUSH_GROW_TIME: float = 120.0
## Talar a mano (D-090, César): golpes de E que hacen falta y segundos mínimos entre golpe y golpe.
## La herramienta necesaria llegará con las herramientas (fase C).
const CHOP_HITS: int = 4
const HIT_COOLDOWN: float = 1.0

var kind: Kind = Kind.TREE
## Especie del árbol (`OAK` o `PINE`); vacía en las rocas.
var species: StringName = &""
var stage: Stage = Stage.MATURE
## Segundos que lleva en la fase actual.
var timer: float = 0.0


func _init(p_kind: Kind = Kind.TREE, p_stage: Stage = Stage.MATURE, p_species: StringName = OAK) -> void:
	kind = p_kind
	stage = p_stage
	species = p_species if p_kind == Kind.TREE else &""


## Número fijo y bien repartido para una casilla (no cambia entre partidas). Lo usan la especie de los
## árboles salvajes y la vista (variante, giro y tamaño).
static func cell_hash(cell: Vector2i) -> int:
	var h: int = (cell.x * 73856093) ^ (cell.y * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


## Especie de un árbol salvaje en esta casilla.
static func wild_species(cell: Vector2i) -> StringName:
	return PINE if (cell_hash(cell) >> 3) % PINE_EVERY == 0 else OAK


## ¿Es un árbol maduro (se puede talar)?
func is_mature_tree() -> bool:
	return kind == Kind.TREE and stage == Stage.MATURE


## ¿Es una roca (se puede picar)?
func is_rock() -> bool:
	return kind == Kind.ROCK


## ¿Son unos palos caídos (se recogen con la E)?
func is_sticks() -> bool:
	return kind == Kind.STICKS


## ¿Es una mata de esparto (madura o rebrote)?
func is_esparto() -> bool:
	return kind == Kind.ESPARTO


## ¿Es una mata de esparto madura (con espigas: se puede cosechar)?
func is_ripe_esparto() -> bool:
	return kind == Kind.ESPARTO and stage == Stage.MATURE


## ¿Es una mata de juncos (madura o rebrote)?
func is_rush() -> bool:
	return kind == Kind.RUSH


## ¿Es una mata de juncos madura (se puede cosechar)?
func is_ripe_rush() -> bool:
	return kind == Kind.RUSH and stage == Stage.MATURE


## ¿Es una mata (esparto o junco), que solo tiene rebrote y madura?
func is_mat() -> bool:
	return kind == Kind.ESPARTO or kind == Kind.RUSH


## ¿Es una mata madura (esparto o junco)?
func is_ripe_mat() -> bool:
	return is_mat() and stage == Stage.MATURE


## Segundos que dura la fase actual hasta la siguiente (los árboles, el esparto y el junco crecen a ritmos distintos).
func stage_time() -> float:
	match kind:
		Kind.ESPARTO:
			return ESPARTO_GROW_TIME
		Kind.RUSH:
			return RUSH_GROW_TIME
	return STAGE_TIME


## ¿Es un tocón (se puede arrancar)?
func is_stump() -> bool:
	return kind == Kind.TREE and stage == Stage.STUMP


## Avanza `dt` segundos. Devuelve true si ha cambiado de fase (la vista se redibuja).
func grow(dt: float) -> bool:
	if (kind != Kind.TREE and not is_mat()) or stage == Stage.MATURE:
		return false
	timer += dt
	if timer + 0.0001 < stage_time():
		return false
	timer = 0.0
	# Las matas pasan del rebrote a madura de una vez; el árbol, fase a fase.
	stage = Stage.MATURE if is_mat() else (stage + 1) as Stage
	return true


func to_data(cell: Vector2i) -> Dictionary:
	var data: Dictionary = {"x": cell.x, "y": cell.y, "k": kind, "s": stage, "t": timer}
	if kind == Kind.TREE:
		data["sp"] = String(species)
	return data
