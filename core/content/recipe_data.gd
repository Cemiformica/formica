class_name RecipeData
extends Resource
## Receta de una máquina: qué consume, qué produce y cuánto tarda (contenido, no estado).

## Identificador estable y único (se usará en el guardado).
@export var id: StringName = &""
## Ítems que consume cada ciclo.
@export var inputs: Dictionary[ItemData, int] = {}
## Cuál de los `inputs` hace de combustible (sesión 49, César): va siempre a la casilla del combustible de la máquina,
## sea cual sea la receta; el resto va a las casillas de material. Vacío = la receta no gasta combustible.
@export var fuel: ItemData
## Ítems que produce cada ciclo.
@export var outputs: Dictionary[ItemData, int] = {}
## Duración de un ciclo, en segundos.
@export var duration: float = 3.0
## Mejora en lugar de producto (sesión 40, D-117, D-204): `&"backpack_module"` añade un módulo a la mochila del jugador al
## fabricarla en el banco. Vacío = receta normal.
@export var upgrade: StringName = &""
## Coste de cada nivel de la mejora (sesión 40, César: «cada nivel más caro» y con componentes más difíciles): el primero
## es el del 2.º módulo, el segundo el del 3.º… Solo se usan sus `inputs`. Un nivel sin coste aún no se puede hacer
## (llegará con los componentes de las islas siguientes).
@export var upgrade_levels: Array[RecipeData] = []
## Nombre e icono de la tarjeta del banco cuando la receta no da ningún ítem (las mejoras).
@export var name_key: String = ""
@export var icon: Texture2D
