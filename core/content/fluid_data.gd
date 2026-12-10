class_name FluidData
extends Resource
## Tipo de fluido (sesión 51, `Fluidos.md` §2): agua cruda (`water`), agua depurada (`clean_water`)… Es contenido.
## Una red de tuberías lleva un solo fluido: unir dos redes de fluidos distintos no se permite.

## Identificador estable (se guarda con la partida).
@export var id: StringName = &""
## Clave de traducción del nombre visible (por ejemplo, "FLUID_WATER").
@export var name_key: String = ""
## Color de las tuberías de cristal y de los depósitos.
@export var color: Color = Color(0.3, 0.6, 0.9)
