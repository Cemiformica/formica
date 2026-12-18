# Naturaleza (B3.7, pieza 10, D-097): árboles por fases con variantes, tocones, rocas y palos (C3).
#   A — «frondoso»: tronco hexagonal con raíces y copa de bolas facetadas en verdes vecinos (el más común).
#   B — «pino de hexágonos»: conos hexagonales apilados y girados (eco del hexágono de la colonia).
#   C — «palmera datilera» (sesión 43): tronco recto de barriles hexagonales apilados y girados, copa compacta de
#       frondas rígidas en verde grisáceo y racimos de dátiles naranja que cuelgan bajo la copa (pieza aparte,
#       `tree_c_dates_N`, que Godot pone encima solo cuando hay fruto). Las cocoteras y bananeras de la isla tropical
#       serán D y E: tronco fino y curvo con frondas largas caídas, y pseudotallo con hojas anchas.
# Cada pieza sale de una SEMILLA: cambiarla da otra variante con la misma receta. Cada pieza va en su
# propio vacío raíz; al exportar, cada una se une en una sola malla con su nombre (Godot elige especie y
# variante según la casilla, D-097).
# Convenciones: origen de cada pieza en el centro de su casilla, a ras de suelo; el tronco dentro de la
# casilla (la copa puede salir) y todo por debajo de 3,5 m.
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Borra y rehace todas las piezas de PIECES.
# Exportar: con el .blend guardado, export_nature() une cada pieza en una malla con su nombre (en el origen)
# y escribe assets/models/props/nature.glb (escribe antes su .import si es la primera vez, D-083).
# Dónde tocar: la lista PIECES (qué variantes hay y con qué semilla) y las medidas de cada función.
# Sesión 60: las copas de los robles llevan tarjetas de hojas recortadas con la máscara `leaf_clusters.png` (constantes CARD_*,
# más abajo), con color de vértice «wind» para el viento; cada roble sale también en versión lejana sin ellas (`<nombre>_far`).
# Sesión 62: las agujas de los pinos van en coronas ordenadas por piso (constantes PINE_RING_*).
# Sesión 61: los pinos (maduro y joven) llevan también tarjetas, con ramitas de agujas (mitad derecha del atlas, constantes
# PINE_CARD_*) puestas sobre todo en el borde de cada piso, y su versión lejana.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"

BARK, BARK_DARK = (0, 5), (0, 6)
WOOD_END, WOOD_RING = (0, 1), (0, 2)
LEAVES_A = [(2, 2), (2, 3), (2, 4), (2, 5)]
LEAVES_B = [(2, 4), (2, 5), (2, 6)]
SPROUT = (2, 1)
STONE, STONE_DARK, STONE_LIGHT = (1, 4), (1, 5), (1, 3)
MOSS = (2, 4)
# Palmera datilera (sesión 43). Tronco en madera curtida (fila 11: la corteza de juguete del shader solo vale para la
# fila 0, y aquí las marcas las dan las anillas del modelo), frondas en musgos secos (fila 15, verde grisáceo que se
# distingue de los robles y los pinos), restos de hojas en paja (fila 13) y dátiles en ámbar (fila 6).
PALM_TRUNK = [(11, 3), (11, 2)]
PALM_BASE = (11, 4)
PALM_STRAW = (13, 4)
PALM_FROND = [(15, 3), (15, 2), (15, 4)]
PALM_DATE = [(6, 4), (6, 5)]

# (nombre, función, semilla). El nombre es el que buscará Godot.
PIECES = [
    ("tree_a_mature_0", "tree_a_mature", 7),
    ("tree_a_mature_1", "tree_a_mature", 21),
    ("tree_a_mature_2", "tree_a_mature", 40),
    ("tree_a_young_0", "tree_a_young", 5),
    ("tree_a_young_1", "tree_a_young", 13),
    ("tree_a_sprout_0", "tree_a_sprout", 2),
    ("tree_b_mature_0", "tree_b_mature", 11),
    ("tree_b_mature_1", "tree_b_mature", 30),
    ("tree_b_young_0", "tree_b_young", 4),
    ("tree_b_sprout_0", "tree_b_sprout", 6),
    ("tree_c_mature_0", "tree_c_mature", 14),
    ("tree_c_mature_1", "tree_c_mature", 33),
    ("tree_c_mature_2", "tree_c_mature", 52),
    ("tree_c_young_0", "tree_c_young", 8),
    ("tree_c_young_1", "tree_c_young", 19),
    ("tree_c_sprout_0", "tree_c_sprout", 3),
    ("tree_c_stump_0", "stump_c", 12),
    ("tree_c_dates_0", "tree_c_dates", 14),   # misma semilla que su palmera: mismo tronco, misma copa
    ("tree_c_dates_1", "tree_c_dates", 33),
    ("tree_c_dates_2", "tree_c_dates", 52),
    ("tree_a_stump_0", "stump_a", 3),
    ("tree_b_stump_0", "stump_b", 9),
    ("rock_0", "rock", 5),
    ("rock_1", "rock", 17),
    ("rock_2", "rock", 28),
    ("sticks_0", "sticks_fork", 41),
    ("sticks_1", "sticks_bundle", 52),
    ("sticks_2", "sticks_crooked", 63),
]


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    mat = bpy.data.materials.get("palette")
    if mat is not None:
        return mat
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    mat = bpy.data.materials.new("palette")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-350, 0)
    tex.image = img
    tex.interpolation = "Closest"
    bsdf.inputs["Roughness"].default_value = 0.8
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def finish(name: str, bm: bmesh.types.BMesh, color, parent, material, bevel: float = 0.0, organic: bool = False,
           sharp_angle: float = 30.0):
    # `organic` (sesión 59, kit D-517): sombreado suave en toda la pieza (copas, conos, frondas, piedras, palos).
    # No añade triángulos: solo cambia las normales, así las facetas no se marcan.
    # `sharp_angle`: aristas que se marcan (los troncos de 8 lados usan 50°: lados suaves, corte de arriba marcado).
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = True
    if not organic:
        mesh.set_sharp_from_angle(angle=math.radians(sharp_angle))
    return obj


def prism(sides: int, r_bottom: float, r_top: float, z0: float, z1: float, x=0.0, y=0.0, angle: float = 0.0):
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        bottom.append(bm.verts.new((x + r_bottom * math.cos(a), y + r_bottom * math.sin(a), z0)))
        top.append(bm.verts.new((x + r_top * math.cos(a), y + r_top * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def blob(center, radius: float, squash: float, rng: random.Random, jitter: float = 0.08, subdivisions: int = 1):
    # Bola facetada (icosaedro) con los vértices un poco movidos: orgánica, no perfecta.
    # Sesión 59: la forma irregular se hace SIEMPRE con la bola sencilla (12 puntos) y, si se pide más detalle, después
    # se redondea partiendo cada cara en cuatro. Mover al azar cada punto de la bola fina dejaba ondas pequeñas, y dos
    # bolas onduladas que se cruzan se cortan a trozos: manchas de la de atrás que asoman por la de delante (César).
    # Así la superficie queda lisa, dos bolas se cortan en una línea limpia y los números al azar son los de siempre.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
    for v in bm.verts:
        v.co *= 1.0 + rng.uniform(-jitter, jitter)
        v.co.z *= squash
    for _level in range(subdivisions - 1):
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=1.0)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def bar(p0, p1, r0: float, r1: float, sides: int = 5):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = prism(sides, r0, r1, 0.0, d.length)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def roots(prefix: str, root, mat, r_trunk: float, count: int, rng: random.Random, size: float = 1.0) -> None:
    # Raíces: cuñas cortas que salen del pie del tronco y se hunden en el suelo.
    start = rng.uniform(0, math.tau)
    for k in range(count):
        a = start + 2.0 * math.pi * k / count + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), -0.45)).normalized()
        p0 = Vector((0.0, 0.0, 0.17 * size))
        p1 = p0 + d * (r_trunk + 0.18 * size)
        finish("%s_root_%d" % (prefix, k), bar(p0, p1, 0.07 * size, 0.03 * size, 5), BARK_DARK, root, mat, organic=True)


# Troncos y tocones de roble y pino (sesión 59): 8 lados, con los lados suaves y el corte de arriba marcado.
TRUNK_SIDES = 8
TRUNK_SHARP = 50.0
# Palos (sesión 59, César: se veían pixelados): ramas de 8 lados y ramitas de 6.
STICK_SIDES = 8
TWIG_SIDES = 6

CANOPY_OVERLAP = 0.15  # cuánto baja la bola central por debajo de la punta del tronco (César: sin hueco)


# Tarjetas de hojas sobre las bolas de la copa (sesión 60, tercera versión; César: los mechones de triángulos dejaban la copa
# calva, «pepitas pegadas a una bola»; opción B1). Cada tarjeta es un cuadrado con un racimo de hojas recortado: la silueta
# sale de la máscara `assets/textures/leaf_clusters.png` (la genera `make_leaf_mask.py`; atlas de 2 × 2 racimos) y el color,
# de la paleta, como todo. Así la copa se llena y el borde queda deshilachado con muy pocos triángulos. Reglas:
#  - Cada tarjeta nace en la superficie de una bola y se levanta hacia fuera y algo hacia abajo (como las tejas), con el
#    racimo creciendo desde su borde de abajo. Solo se ponen donde se ven (si su centro o su punta quedarían dentro de OTRA
#    bola, se descarta). Cada tarjeta toma el verde de su bola (a veces el vecino: más claro arriba, más oscuro abajo).
#  - Luz de bola: cada vértice toma casi del todo la normal de su bola (CARD_NORMAL), así la copa se lee como un volumen con
#    un solo degradado y no como mil planos sueltos.
#  - Dos caras (dos triángulos por lado): se ven por delante y por detrás sin cambiar el material de todo el árbol.
#  - Segunda UV («mask»): qué racimo del atlas usa la tarjeta. Color de vértice «wind»: R = lo que se mueve (0 abajo, 1
#    arriba), G = el desfase de la tarjeta, A = 1 (marca de tarjeta; el resto de piezas, A = 0). Lo lee `nature.gdshader`.
#  - Son piezas aparte (`_card_N`, una por color): las bolas no se tocan. La versión lejana (`<nombre>_far`) sale sin ellas.
# Dónde tocar: estas constantes (sin tarjetas: CARD_DENSITY y CARD_MIN a 0) y `make_leaf_mask.py` para la forma.
CARD_DENSITY = 85.0      # tarjetas por bola = esto × (radio de la bola / tamaño del árbol)², mínimo CARD_MIN
CARD_MIN = 12
CARD_SIZE = (1.10, 1.60) # lado de la tarjeta, en radios de la bola (mínimo, máximo)
CARD_LIFT = (2.0, 20.0)  # grados que se separa de la bola la tarjeta (mínimo, máximo); sesión 62b: antes (5, 35), las hojas se veían flotando
CARD_SINK = 0.28         # cuánto se hunde la base en la bola (en lados de tarjeta): el racimo nace dentro de la bola
CARD_YAW = 0.6           # giro al azar de cada tarjeta sobre la bola (radianes)
CARD_Z_MIN = -0.80       # hasta qué altura de la bola hay tarjetas (-1 = también bajo el todo; 1 = solo arriba)
CARD_HIDDEN = 0.50       # un punto con (distancia a otra bola)² por debajo de esto, en radios, está dentro de ella
CARD_TRIES = 12          # intentos por tarjeta para encontrar un sitio donde se vea
CARD_NORMAL = 0.9        # cuánto toma cada vértice la normal de la bola (1 = sombreado de bola lisa)
CARD_COLOR_SHIFT = 0.3   # parte de las tarjetas que toman el verde vecino al de su bola (0 = todas el de su bola)
CARD_ATLAS = 2           # racimos por lado de cada mitad del atlas de `leaf_clusters.png`
# Sesión 61: el atlas es doble de ancho (roble a la izquierda, agujas a la derecha): la U de la máscara va de 0 a 1 en todo él.
CARD_ATLAS_HALVES = 2


# Sesión 62 (César: con el viento, los grupos de hojas se atraviesan y no queda limpio): el desfase de cada tarjeta (canal G
# del color «wind») ya no es al azar, sino una onda que viaja por la copa según dónde está la tarjeta. Las vecinas se mecen
# casi a la vez (casi no se mueven unas respecto a otras: no se cruzan) y la copa entera sigue viéndose viva. Ciclos que
# cambia el desfase por metro en x, y, z del modelo (0,1 → a 0,5 m de distancia solo 18° de diferencia) y azar pequeño.
CARD_WAVE = (0.11, 0.07, 0.09)
CARD_WAVE_JITTER = 0.05   # ± ciclos de azar por tarjeta


def wave_phase(points: list, rng: random.Random) -> float:
    # Desfase (0–1) de una tarjeta a partir de su centro; siempre gasta un número del azar, así el resto de la receta no cambia.
    c = sum(points, Vector((0.0, 0.0, 0.0))) / len(points)
    jitter = (rng.random() - 0.5) * 2.0 * CARD_WAVE_JITTER
    return (c.x * CARD_WAVE[0] + c.y * CARD_WAVE[1] + c.z * CARD_WAVE[2] + jitter) % 1.0


def mask_uv_for(cell: int, needles: bool, corners: list) -> list:
    # UV de la máscara de una tarjeta: la imagen va de arriba (v = 1 en Blender) a abajo y el racimo nace abajo de su casilla.
    cu, cv = cell % CARD_ATLAS, cell // CARD_ATLAS
    cols = CARD_ATLAS * CARD_ATLAS_HALVES
    first = CARD_ATLAS if needles else 0
    return [((first + cu + u) / cols, 1.0 - (cv + 1.0 - v) / CARD_ATLAS) for u, v in corners]


def _inside_other(point: Vector, blobs: list, skip: int, squash: float) -> bool:
    for j, (cj, rj, _color) in enumerate(blobs):
        if j == skip:
            continue
        q = point - cj
        if (q.x / rj) ** 2 + (q.y / rj) ** 2 + (q.z / (rj * squash)) ** 2 < CARD_HIDDEN:
            return True
    return False


def add_cards(groups: dict, blobs: list, index: int, squash: float, size: float, rng: random.Random) -> None:
    # Pone las tarjetas de la bola `index` de `blobs` (lista de (centro, radio, color)) en `groups`: por color, una lista de
    # tarjetas (cuatro esquinas, normales, UV de la máscara y color de viento).
    c, radius, blob_color = blobs[index]
    count = max(CARD_MIN, int(round(CARD_DENSITY * (radius / size) ** 2)))
    placed = 0
    for _attempt in range(count * CARD_TRIES):
        if placed >= count:
            break
        z = rng.uniform(CARD_Z_MIN, 1.0)
        phi = rng.uniform(0.0, math.tau)
        ring = math.sqrt(max(0.0, 1.0 - z * z))
        d = Vector((ring * math.cos(phi), ring * math.sin(phi), z))
        normal = Vector((d.x, d.y, d.z / max(squash, 0.2))).normalized()   # normal del elipsoide aplastado
        surface = c + Vector((d.x * radius, d.y * radius, d.z * radius * squash))
        down = Vector((0.0, 0.0, -1.0))
        along = down - normal * down.dot(normal)                            # cuesta abajo sobre la bola
        if along.length < 0.2:                                              # arriba del todo: hacia fuera
            along = Vector((math.cos(phi), math.sin(phi), 0.0))
        along = (Matrix.Rotation(rng.uniform(-CARD_YAW, CARD_YAW), 3, normal) @ along.normalized()).normalized()
        across = along.cross(normal)
        lift = math.radians(rng.uniform(*CARD_LIFT))
        side = rng.uniform(*CARD_SIZE) * radius
        up = (along * math.cos(lift) + normal * math.sin(lift)).normalized()   # hacia donde crece el racimo
        origin = surface - up * (CARD_SINK * side)

        def place(u: float, v: float) -> Vector:
            return origin + across * ((u - 0.5) * side) + up * (v * side)

        if _inside_other(place(0.5, 0.55), blobs, index, squash) or _inside_other(place(0.5, 1.0), blobs, index, squash):
            continue   # quedaría tapada por otra bola
        placed += 1
        # El verde de su bola (así bola y tarjetas se funden), a veces el vecino: más claro arriba y más oscuro abajo.
        k = LEAVES_A.index(blob_color)
        if rng.random() < CARD_COLOR_SHIFT:
            k += -1 if z > 0.3 else (1 if z < -0.2 else rng.choice((-1, 1)))
        color = LEAVES_A[max(0, min(len(LEAVES_A) - 1, k))]
        cell = rng.randrange(CARD_ATLAS * CARD_ATLAS)
        corners = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        points = [place(u, v) for u, v in corners]
        normals = []
        for p in points:
            radial = Vector((p.x - c.x, p.y - c.y, (p.z - c.z) / (squash * squash))).normalized()
            face = across.cross(up).normalized()
            if face.dot(normal) < 0.0:
                face = -face
            normals.append((face * (1.0 - CARD_NORMAL) + radial * CARD_NORMAL).normalized())
        mask_uv = mask_uv_for(cell, False, corners)
        wind = [(v, 0.0, 0.0, 1.0) for _u, v in corners]
        phase = wave_phase(points, rng)
        wind = [(r, phase, b, a) for r, _g, b, a in wind]
        groups.setdefault(color, []).append((points, normals, mask_uv, wind))


# Sesión 62 (César: las tarjetas, vistas de lado, se ven como láminas planas que se atraviesan): cada tarjeta se dobla por la
# mitad a lo largo, como un tejado (el lomo hacia fuera), así de canto sigue habiendo grosor y la copa deja de leerse como
# papeles. Cuesta el doble de triángulos por tarjeta. Cuánto sale el lomo, en lados de tarjeta (0 = tarjetas planas, como antes).
CARD_FOLD = 0.22
# Sesión 62b (César: con el doblez, las hojas parecían flotar y la copa quedaba hueca): el lomo solo sale esta parte del
# doblez y las esquinas se hunden el resto hacia la bola; así la tarjeta sigue apoyada en ella en vez de hacer una tienda.
CARD_FOLD_RIDGE = 0.3


def _fold(points: list, normals: list, mask_uv: list, wind: list):
    # Una tarjeta de cuatro esquinas (0,0), (1,0), (1,1), (0,1) pasa a seis vértices: dos nuevos en medio del borde de abajo y
    # del de arriba, adelantados hacia donde mira la tarjeta. Devuelve (vértices, normales, uv, viento, caras).
    across = points[1] - points[0]
    face = across.cross(points[3] - points[0]).normalized()
    mean_normal = sum(normals, Vector((0.0, 0.0, 0.0)))
    if face.dot(mean_normal) < 0.0:
        face = -face
    fold = CARD_FOLD * across.length
    ridge = face * (fold * CARD_FOLD_RIDGE)
    sink = face * (fold * (1.0 - CARD_FOLD_RIDGE))

    def mid(i: int, j: int):
        point = (points[i] + points[j]) * 0.5 + ridge
        normal = ((normals[i] + normals[j]) * 0.5).normalized()
        uv = ((mask_uv[i][0] + mask_uv[j][0]) * 0.5, (mask_uv[i][1] + mask_uv[j][1]) * 0.5)
        w = tuple((a + b) * 0.5 for a, b in zip(wind[i], wind[j]))
        return point, normal, uv, w

    low, high = mid(0, 1), mid(3, 2)
    verts = [p - sink for p in points] + [low[0], high[0]]
    norms = list(normals) + [low[1], high[1]]
    uvs = list(mask_uv) + [low[2], high[2]]
    winds = list(wind) + [low[3], high[3]]
    return verts, norms, uvs, winds, [(0, 4, 5, 3), (4, 1, 2, 5)]


def finish_cards(name: str, cards: list, color, root, mat):
    # Malla de tarjetas de un color: cada una con sus dos caras, la UV de la paleta (primera, como todas las piezas), la UV
    # de la máscara (segunda), sus normales y el color de vértice «wind».
    verts, faces, normals, mask_uv, wind = [], [], [], [], []
    for points, card_normals, card_uv, card_wind in cards:
        if CARD_FOLD > 0.0:
            card_verts, card_norms, card_uvs, card_winds, card_faces = _fold(points, card_normals, card_uv, card_wind)
        else:
            card_verts, card_norms, card_uvs, card_winds, card_faces = points, card_normals, card_uv, card_wind, [(0, 1, 2, 3)]
        for side in (0, 1):
            base = len(verts)
            verts.extend(card_verts)
            normals.extend(card_norms)
            mask_uv.extend(card_uvs)
            wind.extend(card_winds)
            for quad in card_faces:
                faces.append(tuple(base + i for i in (quad if side == 0 else reversed(quad))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    swatch = swatch_uv(*color)
    uv_palette = mesh.uv_layers.new(name="UVMap")
    uv_mask = mesh.uv_layers.new(name="mask")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            uv_palette.data[li].uv = swatch
            uv_mask.data[li].uv = mask_uv[vi]
    mesh.materials.append(mat)
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.update()
    mesh.normals_split_custom_set_from_vertices(normals)
    attr = mesh.color_attributes.new("wind", "FLOAT_COLOR", "POINT")
    for i, rgba in enumerate(wind):
        attr.data[i].color = rgba
    mesh.color_attributes.active_color = attr
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    return obj


def canopy_center(trunk_top: float, size: float, squash: float) -> float:
    # Altura del centro de la copa para que su bola central abrace la punta del tronco.
    return trunk_top - CANOPY_OVERLAP * size + 0.75 * size * squash * 0.85


def canopy_a(name: str, root, mat, rng: random.Random, top: float, spread: float, count: int, size: float,
             squash: float = 0.85) -> None:
    # Una bola central y `count` alrededor, a alturas y tamaños distintos. `top` es el centro de la central.
    # Las hojas (sesión 60) usan su propio azar y van al final, así las bolas y el resto del árbol salen igual que antes.
    centre_color = rng.choice(LEAVES_A[1:3])
    blobs: list = [(Vector((0, 0, top)), 0.75 * size, centre_color)]
    finish(name + "_leaves_c", blob((0, 0, top), 0.75 * size, squash, rng, subdivisions=2), centre_color, root, mat, organic=True)
    start = rng.uniform(0, math.tau)
    for k in range(count):
        a = start + math.tau * k / count + rng.uniform(-0.35, 0.35)
        r = rng.uniform(0.38, 0.55) * size
        c = (math.cos(a) * spread * size, math.sin(a) * spread * size, top + rng.uniform(-0.35, 0.25) * size)
        color = rng.choice(LEAVES_A)
        finish("%s_leaves_%d" % (name, k), blob(c, r, squash, rng, subdivisions=2), color, root, mat, organic=True)
        blobs.append((Vector(c), r, color))
    top_center = (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), top + 0.48 * size)
    finish(name + "_leaves_t", blob(top_center, 0.45 * size, squash, rng, subdivisions=2),
           LEAVES_A[0], root, mat, organic=True)
    blobs.append((Vector(top_center), 0.45 * size, LEAVES_A[0]))
    cards: dict = {}
    card_rng = random.Random(name + "_cards")
    for index in range(len(blobs)):
        add_cards(cards, blobs, index, squash, size, card_rng)
    for index, color in enumerate(sorted(cards)):
        finish_cards("%s_card_%d" % (name, index), cards[color], color, root, mat)


# Tres siluetas de frondoso maduro (César: que se distingan): normal, ancho y bajo, y alto y estrecho.
# (altura del tronco, separación de las bolas, número de bolas, tamaño, aplastado)
A_SHAPES = [((1.4, 1.65), 0.45, 4, 1.0, 0.85), ((1.15, 1.3), 0.66, 5, 1.08, 0.72), ((1.75, 1.9), 0.28, 3, 0.82, 0.95)]


def tree_a_mature(name: str, root, mat, rng: random.Random) -> None:
    (h_min, h_max), spread, count, size, squash = A_SHAPES[int(name[-1]) % len(A_SHAPES)]
    h = rng.uniform(h_min, h_max)
    lean = Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 0.0))
    trunk = prism(TRUNK_SIDES, 0.17, 0.11, 0.0, h)
    for v in trunk.verts:
        v.co += lean * (v.co.z / h)
    finish(name + "_trunk", trunk, BARK, root, mat, sharp_angle=TRUNK_SHARP)
    roots(name, root, mat, 0.17, rng.choice((3, 4)), rng)
    a = rng.uniform(0, math.tau)
    branch_from = Vector((0, 0, h * 0.72)) + lean * 0.72
    finish(name + "_branch", bar(branch_from, branch_from + Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, 0.4)), 0.06, 0.035, 6),
           BARK, root, mat, organic=True)
    canopy_a(name, root, mat, rng, canopy_center(h, size, squash), spread, count, size, squash)
    for obj in root.children:
        if "_leaves" in obj.name or "_card" in obj.name:
            obj.location += lean


def tree_a_young(name: str, root, mat, rng: random.Random) -> None:
    # Más bajo y con la copa más llena (César: parecía una piruleta).
    h = rng.uniform(0.5, 0.6)
    finish(name + "_trunk", prism(TRUNK_SIDES, 0.11, 0.08, 0.0, h), BARK, root, mat, sharp_angle=TRUNK_SHARP)
    roots(name, root, mat, 0.11, 3, rng, 0.65)
    canopy_a(name, root, mat, rng, canopy_center(h, 0.66, 0.85), 0.3, 4, 0.66)


def tree_a_sprout(name: str, root, mat, rng: random.Random) -> None:
    finish(name + "_stem", prism(5, 0.025, 0.018, 0.0, 0.32), SPROUT, root, mat)
    for k in range(3):
        a = math.tau * k / 3 + rng.uniform(-0.3, 0.3)
        c = (math.cos(a) * 0.09, math.sin(a) * 0.09, 0.26 + 0.06 * k)
        finish("%s_leaf_%d" % (name, k), blob(c, 0.09, 0.45, rng, 0.05), LEAVES_A[k % 2], root, mat, organic=True)


def pine_tier(sides: int, r: float, z0: float, z1: float, angle: float, rng: random.Random):
    # Capa de pino (sesión 59, segunda versión; César: la primera parecía una campana de tela). Como un abeto de
    # juguete: el perfil se abre hacia abajo (cóncavo: estrecho arriba y con la falda que se ensancha de golpe), el borde
    # hace puntas de rama (una larga y caída, otra corta y metida) y la parte de abajo, hundida hacia el tronco, lleva sus
    # propios vértices para que su sombra no se mezcle con la de arriba (el borde se ve nítido).
    bm = bmesh.new()
    hem, mid, high = [], [], []
    height = z1 - z0
    for i in range(sides):
        a = angle + math.tau * i / sides
        tip = i % 2 == 0
        rr = r * (1.0 if tip else 0.74) * rng.uniform(0.95, 1.05)
        drop = r * (0.18 if tip else 0.03)
        hem.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z0 - drop)))
        rm = r * (0.6 if tip else 0.54)
        mid.append(bm.verts.new((rm * math.cos(a), rm * math.sin(a), z0 + 0.3 * height)))
        rh = r * 0.22
        high.append(bm.verts.new((rh * math.cos(a), rh * math.sin(a), z0 + 0.66 * height)))
    apex = bm.verts.new((0.0, 0.0, z1))
    under_hem = [bm.verts.new(v.co) for v in hem]
    under = bm.verts.new((0.0, 0.0, z0 + 0.02 * height))   # plato casi plano: la capa tiene grosor
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((hem[i], hem[j], mid[j], mid[i]))
        bm.faces.new((mid[i], mid[j], high[j], high[i]))
        bm.faces.new((high[i], high[j], apex))
        bm.faces.new((under_hem[j], under_hem[i], under))
    # Orientación a mano (sesión 59): la capa es una superficie abierta y recalc_face_normals dejaba la cara de abajo
    # mirando hacia arriba; Godot no dibuja las caras por detrás y desde abajo la capa parecía una hoja de papel.
    # Arriba, hacia fuera y arriba; abajo, hacia abajo.
    bm.normal_update()
    under_set = set(under_hem) | {under}
    flip = []
    for f in bm.faces:
        c = f.calc_center_median()
        if all(v in under_set for v in f.verts):
            wanted = Vector((0.0, 0.0, -1.0))
        else:
            wanted = Vector((c.x, c.y, 0.0)).normalized() + Vector((0.0, 0.0, 0.6))
        if f.normal.dot(wanted) < 0.0:
            flip.append(f)
    bmesh.ops.reverse_faces(bm, faces=flip)
    bm.normal_update()
    return bm


PINE_SIDES = 10

# Tarjetas de agujas de los pinos (sesión 61, César: que los pinos no desentonen junto a los robles; opción A: mismos pisos
# y ramitas de agujas encima). Cada piso del pino hace de «bola»: las ramitas nacen dentro del piso, cerca de su borde, y
# salen hacia fuera y algo hacia abajo, casi planas (como las ramas de un abeto); unas pocas salen por encima del piso,
# más levantadas. La luz de cada vértice toma casi del todo la dirección desde el eje del pino (el piso se lee como un
# volumen). Dónde tocar: estas constantes (sin tarjetas en los pinos: PINE_RING_PER_RADIUS, PINE_RING_MIN y PINE_CARD_TUFT a 0).
# Sesión 62 (César: las hojas de los pinos se solapaban y salían en todas direcciones; opción A «pisos ordenados»): cada piso
# lleva coronas de ramitas a distancias iguales, todas hacia fuera y con la misma caída (como tejas), en vez de ramitas al azar.
PINE_RING_PER_RADIUS = 20.0   # ramitas de la corona del borde = esto × radio del piso (un piso de 0,88 m lleva ~18)
PINE_RING_MIN = 12            # mínimo de la corona del borde (pisos pequeños)
PINE_RING_INNER = 0.75        # corona de encima de la ladera, en partes de la del borde (girada media vuelta)
PINE_RING_INNER_START = (0.10, 0.30)   # dónde nace cada una, en radios del piso desde el eje
PINE_RING_JITTER = 0.12       # lo que se descoloca cada ramita de su sitio, en pasos de la corona (0 = reloj)
PINE_CARD_SIZE = (1.05, 1.25)   # lado de la tarjeta, en radios del piso (sesión 62b, César: quedaban calvos: más grandes)
PINE_CARD_MIN_SIDE = 0.45       # lado mínimo en metros (los pisos de arriba y los pinos jóvenes son pequeños)
PINE_CARD_UNDER = 0.5     # corona de debajo, en partes de la del borde (desde abajo se veía el plato oscuro del piso)
PINE_CARD_UNDER_DROOP = (45.0, 55.0)   # grados que caen las de debajo
PINE_CARD_TUFT = 6        # ramitas del penacho de la punta (último piso), hacia arriba
PINE_CARD_TUFT_LIFT = (45.0, 72.0)   # grados que suben las del penacho
PINE_CARD_START = (0.30, 0.45)  # dónde nace la ramita, en radios del piso desde el eje (dentro del piso)
PINE_CARD_DROOP = (24.0, 32.0)   # grados que cae la ramita del borde respecto a la horizontal
PINE_CARD_ROLL = 12.0     # giro al azar de la ramita sobre su largo (grados): casi plana, pero que se vea desde el lado
PINE_CARD_TOP_LIFT = (6.0, 14.0)   # grados que se levanta la ramita de encima sobre la ladera del piso (sesión 61b)
PINE_CARD_NORMAL = 0.85   # cuánto toma cada vértice la dirección desde el eje del pino (1 = piso liso)
PINE_CARD_COLOR_SHIFT = 0.3


def _pine_surface(t: float, z0: float, height: float) -> float:
    # Altura de la ladera de un piso (`pine_tier`) a `t` radios del eje: punta a 0,66 de alto y 0,22 de radio, anillo
    # medio a 0,3 de alto y 0,6 de radio, borde a 0 y radio 1 (sin las puntas caídas).
    if t <= 0.22:
        return z0 + 0.66 * height
    if t <= 0.6:
        return z0 + (0.3 + 0.36 * (0.6 - t) / 0.38) * height
    return z0 + 0.3 * height * (1.0 - t) / 0.4


def _pine_slope(t: float, r: float, height: float) -> float:
    # Ángulo de bajada (radianes) de esa ladera hacia fuera.
    if t <= 0.6:
        return math.atan2(0.36 * height, 0.38 * r)
    return math.atan2(0.3 * height, 0.4 * r)


def add_pine_cards(groups: dict, r: float, z0: float, z1: float, color, rng: random.Random, crown: bool = False) -> None:
    # Ramitas de un piso de pino de radio `r` entre `z0` y `z1` en `groups` (por color, como `add_cards`).
    ring = max(PINE_RING_MIN, int(round(PINE_RING_PER_RADIUS * r)))
    inner = max(6, int(round(ring * PINE_RING_INNER)))
    under = max(5, int(round(ring * PINE_CARD_UNDER)))
    height = z1 - z0
    centre = Vector((0.0, 0.0, z0 + 0.25 * height))   # centro de luz del piso: algo por encima de la falda
    start_phi = rng.uniform(0.0, math.tau)
    jit = PINE_RING_JITTER
    specs = []   # (ángulo, distancia al eje, altura, inclinación, ¿es de encima?)
    for i in range(ring):   # corona del borde
        phi = start_phi + math.tau * (i + rng.uniform(-jit, jit)) / ring
        start = rng.uniform(*PINE_CARD_START) * r
        z = z0 + 0.04 * height + (1.0 - start / r) * 0.22 * height
        specs.append((phi, start, z, -math.radians(rng.uniform(*PINE_CARD_DROOP)), False))
    for i in range(inner):   # corona de encima: como tejas sobre la ladera, girada media vuelta
        phi = start_phi + math.tau * (i + 0.5 + rng.uniform(-jit, jit)) / inner
        start = rng.uniform(*PINE_RING_INNER_START) * r
        z = _pine_surface(start / r, z0, height) - 0.04 * height
        pitch = -_pine_slope(start / r, r, height) + math.radians(rng.uniform(*PINE_CARD_TOP_LIFT))
        specs.append((phi, start, z, pitch, True))
    for i in range(under):   # corona de debajo: nacen bajo el plato y cuelgan hacia fuera
        phi = start_phi + math.tau * (i + 0.25 + rng.uniform(-jit, jit)) / under
        specs.append((phi, 0.45 * r, z0 - 0.02 * height, -math.radians(rng.uniform(*PINE_CARD_UNDER_DROOP)), False))
    if crown:   # penacho de la punta: pocas ramitas a intervalos iguales, hacia arriba
        for i in range(PINE_CARD_TUFT):
            phi = start_phi + math.tau * (i + rng.uniform(-jit, jit)) / PINE_CARD_TUFT
            specs.append((phi, 0.08 * r, z0 + 0.65 * height, math.radians(rng.uniform(*PINE_CARD_TUFT_LIFT)), True))
    for phi, start, z, pitch, on_top in specs:
        out = Vector((math.cos(phi), math.sin(phi), 0.0))
        tangent = Vector((-math.sin(phi), math.cos(phi), 0.0))
        up = (out * math.cos(pitch) + Vector((0.0, 0.0, 1.0)) * math.sin(pitch)).normalized()   # hacia donde crece
        across = (Matrix.Rotation(math.radians(rng.uniform(-PINE_CARD_ROLL, PINE_CARD_ROLL)), 3, up) @ tangent).normalized()
        side = max(PINE_CARD_MIN_SIDE, rng.uniform(*PINE_CARD_SIZE) * r)
        origin = Vector((out.x * start, out.y * start, z)) - up * (0.12 * side)

        def place(u: float, v: float) -> Vector:
            return origin + across * ((u - 0.5) * side) + up * (v * side)

        k = LEAVES_B.index(color)
        if rng.random() < PINE_CARD_COLOR_SHIFT:
            k += -1 if on_top else rng.choice((0, 1))
        card_color = LEAVES_B[max(0, min(len(LEAVES_B) - 1, k))]
        corners = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        points = [place(u, v) for u, v in corners]
        face = across.cross(up).normalized()
        if face.z < 0.0:
            face = -face
        normals = []
        for p in points:
            radial = Vector((p.x - centre.x, p.y - centre.y, (p.z - centre.z) * 1.6)).normalized()
            normals.append((face * (1.0 - PINE_CARD_NORMAL) + radial * PINE_CARD_NORMAL).normalized())
        phase = wave_phase(points, rng)
        wind = [(v, phase, 0.0, 1.0) for _u, v in corners]
        cell = rng.randrange(CARD_ATLAS * CARD_ATLAS)
        groups.setdefault(card_color, []).append((points, normals, mask_uv_for(cell, True, corners), wind))


def cones_b(name: str, root, mat, rng: random.Random, tiers: list, z_base: float, cards: bool = False) -> None:
    turn = rng.uniform(0, 60)
    groups: dict = {}
    card_rng = random.Random(name + "_cards")   # azar propio: los pisos salen igual que antes
    for k, (r, z0, z1) in enumerate(tiers):
        cone = pine_tier(PINE_SIDES, r, z_base + z0, z_base + z1, math.radians(turn + rng.uniform(10, 20) * k), rng)
        color = LEAVES_B[(k + rng.randint(0, 1)) % 2 + 1]
        finish("%s_tier_%d" % (name, k), cone, color, root, mat, organic=True)
        if cards:
            add_pine_cards(groups, r, z_base + z0, z_base + z1, color, card_rng, crown=k == len(tiers) - 1)
    for index, color in enumerate(sorted(groups)):
        finish_cards("%s_card_%d" % (name, index), groups[color], color, root, mat)


def tree_b_mature(name: str, root, mat, rng: random.Random) -> None:
    finish(name + "_trunk", prism(TRUNK_SIDES, 0.15, 0.1, 0.0, 0.9), BARK, root, mat, sharp_angle=TRUNK_SHARP)
    roots(name, root, mat, 0.15, 3, rng)
    n = rng.choice((4, 5))
    top = rng.uniform(2.9, 3.25)
    tiers = []
    for k in range(n):
        t = k / n
        r = 0.88 - 0.6 * t + rng.uniform(-0.05, 0.05)
        z0 = 0.55 + (top - 0.95) * t
        tiers.append((r, z0, z0 + 0.95 - 0.25 * t))
    cones_b(name, root, mat, rng, tiers, 0.0, cards=True)


def tree_b_young(name: str, root, mat, rng: random.Random) -> None:
    finish(name + "_trunk", prism(TRUNK_SIDES, 0.08, 0.06, 0.0, 0.45), BARK, root, mat, sharp_angle=TRUNK_SHARP)
    cones_b(name, root, mat, rng, [(0.45, 0.25, 0.85), (0.33, 0.6, 1.15), (0.2, 0.92, 1.4)], 0.0, cards=True)


def tree_b_sprout(name: str, root, mat, rng: random.Random) -> None:
    finish(name + "_stem", prism(5, 0.022, 0.016, 0.0, 0.14), SPROUT, root, mat)
    cones_b(name, root, mat, rng, [(0.13, 0.1, 0.32), (0.08, 0.24, 0.42)], 0.0)


def stump(name: str, root, mat, rng: random.Random, r: float, h: float) -> None:
    finish(name + "_bark", prism(TRUNK_SIDES, r, r * 0.85, 0.0, h), BARK, root, mat, sharp_angle=TRUNK_SHARP)
    finish(name + "_cut", prism(TRUNK_SIDES, r * 0.78, r * 0.78, h - 0.005, h + 0.012), WOOD_END, root, mat,
           sharp_angle=TRUNK_SHARP)
    finish(name + "_ring", prism(TRUNK_SIDES, r * 0.4, r * 0.4, h + 0.01, h + 0.017), WOOD_RING, root, mat,
           sharp_angle=TRUNK_SHARP)
    roots(name, root, mat, r, rng.choice((3, 4)), rng)


def stump_a(name: str, root, mat, rng: random.Random) -> None:
    stump(name, root, mat, rng, 0.19, 0.26)


def stump_b(name: str, root, mat, rng: random.Random) -> None:
    stump(name, root, mat, rng, 0.16, 0.2)


def rock(name: str, root, mat, rng: random.Random) -> None:
    # Más pequeña que la primera prueba (César): visible, sin cargar el terreno. Unos 0,4–0,55 m.
    w = rng.uniform(0.2, 0.27)
    big = blob((0.0, 0.0, w * 0.4), w, rng.uniform(0.55, 0.75), rng, 0.15, subdivisions=2)
    bmesh.ops.scale(big, vec=(rng.uniform(1.0, 1.2), rng.uniform(0.8, 0.95), 1.0), verts=big.verts)
    finish(name + "_big", big, rng.choice((STONE, STONE_LIGHT)), root, mat, organic=True)
    if rng.random() < 0.7:
        a = rng.uniform(0, math.tau)
        c = (math.cos(a) * w * 0.95, math.sin(a) * w * 0.95, 0.04)
        finish(name + "_small", blob(c, w * 0.42, 0.65, rng, 0.15), STONE_DARK, root, mat, organic=True)
    if rng.random() < 0.6:
        finish(name + "_moss", blob((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), w * 0.85), w * 0.55, 0.25, rng, 0.1),
               MOSS, root, mat, organic=True)


def _branch(name: str, root, mat, points, r0: float, r1: float, color) -> None:
    # Rama de varios tramos rectos (más gruesa al principio), con un nudo en cada codo.
    n = len(points) - 1
    for k in range(n):
        ra = r0 + (r1 - r0) * k / n
        rb = r0 + (r1 - r0) * (k + 1) / n
        finish("%s_seg_%d" % (name, k), bar(points[k], points[k + 1], ra, rb, STICK_SIDES), color, root, mat, organic=True)
        if 0 < k:
            finish("%s_knot_%d" % (name, k), blob(points[k], ra * 1.15, 1.0, random.Random(k), 0.05), color, root, mat, organic=True)


def sticks_fork(name: str, root, mat, rng: random.Random) -> None:
    # A · Rama bifurcada (C3, César: variantes más distintas): una rama larga que se abre en Y en la punta,
    # con un par de hojas en las puntas. Unos 0,8 m.
    a = rng.uniform(0, math.tau)
    d = Vector((math.cos(a), math.sin(a), 0.0))
    side = Vector((-d.y, d.x, 0.0))
    r = 0.032
    start, fork = -d * 0.4 + Vector((0, 0, r)), d * 0.12 + Vector((0, 0, r))
    _branch(name + "_main", root, mat, [start, start.lerp(fork, 0.5) + side * 0.03, fork], r, r * 0.8, BARK)
    for s, k in ((1.0, "l"), (-1.0, "r")):
        tip = fork + (d + side * 0.65 * s).normalized() * rng.uniform(0.26, 0.34) + Vector((0, 0, 0.02))
        finish("%s_%s" % (name, k), bar(fork, tip, r * 0.75, r * 0.4, STICK_SIDES), BARK, root, mat, organic=True)
        finish("%s_leaf_%s" % (name, k), blob(tip, 0.05, 0.35, rng, 0.1), rng.choice(LEAVES_A), root, mat, organic=True)


def sticks_bundle(name: str, root, mat, rng: random.Random) -> None:
    # B · Montoncito de palitos cortos, cruzados unos sobre otros, claros y oscuros. Unos 0,45 m.
    base = rng.uniform(0, math.pi)
    for k in range(5):
        a = base + k * 0.7 + rng.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0.0)) * rng.uniform(0.18, 0.24)
        shift = Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), 0.0))
        r = rng.uniform(0.014, 0.02)
        z = Vector((0, 0, r + 0.014 * k))
        color = (BARK, BARK_DARK, WOOD_END)[k % 3]
        finish("%s_twig_%d" % (name, k), bar(shift - d + z, shift + d + z, r, r * 0.8, TWIG_SIDES), color, root, mat, organic=True)


def sticks_crooked(name: str, root, mat, rng: random.Random) -> None:
    # C · Rama retorcida y gruesa, de corteza oscura, con nudos en los codos, una ramita rota y un poco de
    # musgo. Unos 0,75 m.
    a = rng.uniform(0, math.tau)
    d = Vector((math.cos(a), math.sin(a), 0.0))
    side = Vector((-d.y, d.x, 0.0))
    r = 0.04
    pts = [-d * 0.38 + Vector((0, 0, r)), -d * 0.12 + side * 0.09 + Vector((0, 0, r)),
           d * 0.12 - side * 0.06 + Vector((0, 0, r * 0.95)), d * 0.37 + side * 0.04 + Vector((0, 0, r * 0.85))]
    _branch(name + "_main", root, mat, pts, r, r * 0.65, BARK_DARK)
    stub = pts[1] + (side + d * 0.3).normalized() * 0.11 + Vector((0, 0, 0.05))
    finish(name + "_stub", bar(pts[1], stub, r * 0.5, r * 0.4, TWIG_SIDES), BARK, root, mat, organic=True)
    finish(name + "_stub_cut", blob(stub, r * 0.42, 0.6, rng, 0.05), WOOD_END, root, mat, organic=True)
    finish(name + "_moss", blob(pts[2] + Vector((0, 0, r * 0.7)), 0.055, 0.35, rng, 0.12), MOSS, root, mat, organic=True)


# ---------------------------------------------------------------------------------------------------------------
# C — Palmera datilera (sesión 43)
# ---------------------------------------------------------------------------------------------------------------

# Tres alturas de palmera madura (sesión 43, César: más altas que el resto y unas más que otras): ~3,5, ~4 y ~4,6 m con la copa.
# Tres siluetas de palmera madura: (rango de altura del tronco, inclinación, frondas, largo de fronda, caída).
# Cada una sale de su semilla; `palm_shape` es lo primero que saca del azar, así los dátiles (`tree_c_dates_N`, misma
# semilla) caen justo bajo la copa de su palmera.
C_SHAPES = [((2.9, 3.05), 0.16, 12, 1.2, 0.55), ((3.4, 3.6), 0.24, 13, 1.3, 0.70), ((3.95, 4.15), 0.36, 11, 1.2, 0.5)]


def palm_shape(name: str, rng: random.Random):
    (h_min, h_max), lean_mag, count, length, droop = C_SHAPES[int(name[-1]) % len(C_SHAPES)]
    h = rng.uniform(h_min, h_max)
    a = rng.uniform(0, math.tau)
    lean = Vector((math.cos(a), math.sin(a), 0.0)) * lean_mag
    return h, lean, count, length, droop


def add_prism(bm, sides: int, r0: float, r1: float, z0: float, z1: float, c0=(0.0, 0.0), c1=(0.0, 0.0), angle: float = 0.0):
    # Prisma (o tronco de cono) dentro de `bm`, con el centro de abajo en c0 y el de arriba en c1.
    bottom, top = [], []
    for i in range(sides):
        a = angle + math.tau * i / sides
        bottom.append(bm.verts.new((c0[0] + r0 * math.cos(a), c0[1] + r0 * math.sin(a), z0)))
        top.append(bm.verts.new((c1[0] + r1 * math.cos(a), c1[1] + r1 * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))


PALM_SIDES = 8


def add_barrel(bm, sides: int, r0: float, r_mid: float, r1: float, z0: float, z1: float, c0, c1, angle: float) -> None:
    # Barril redondo (sesión 59, César: los hexágonos se veían demasiado geométricos): ancho abajo, abombado en el medio
    # y estrecho arriba, con tapa solo abajo (la de arriba queda dentro del barril siguiente o de la copa).
    zm = (z0 + z1) * 0.5
    cm = ((c0[0] + c1[0]) * 0.5, (c0[1] + c1[1]) * 0.5)
    rings = []
    for (r, z, c) in ((r0, z0, c0), (r_mid, zm, cm), (r1, z1, c1)):
        rings.append([bm.verts.new((c[0] + r * math.cos(angle + math.tau * i / sides),
                                    c[1] + r * math.sin(angle + math.tau * i / sides), z)) for i in range(sides)])
    bm.faces.new(list(reversed(rings[0])))
    for k in range(2):
        lo, hi = rings[k], rings[k + 1]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))


def palm_trunk(name: str, root, mat, h: float, lean: Vector, r_base: float, r_top: float, segments: int) -> None:
    # Barriles redondos apilados, cada uno más ancho abajo que el final del anterior: las marcas de las hojas viejas.
    # Dos colores alternos. Lados suaves; el escalón entre barriles se marca solo (es un ángulo de casi 90°).
    even, odd = bmesh.new(), bmesh.new()
    for i in range(segments):
        z0, z1 = h * i / segments, h * (i + 1) / segments
        def off(z):
            return (lean.x * (z / h) ** 1.6, lean.y * (z / h) ** 1.6)
        ra = r_base + (r_top - r_base) * (z0 / h)
        rb = r_base + (r_top - r_base) * (z1 / h)
        target = even if i % 2 == 0 else odd
        add_barrel(target, PALM_SIDES, ra * 1.1, (ra + rb) * 0.5 * 1.04, rb * 0.9, z0, z1, off(z0), off(z1),
                   math.radians(22.5 * (i % 2)))
    for bm in (even, odd):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(name + "_trunk_a", even, PALM_TRUNK[0], root, mat, sharp_angle=TRUNK_SHARP)
    finish(name + "_trunk_b", odd, PALM_TRUNK[1], root, mat, sharp_angle=TRUNK_SHARP)
    # Pie un poco ensanchado, más oscuro.
    foot = bmesh.new()
    add_barrel(foot, PALM_SIDES, r_base * 1.5, r_base * 1.32, r_base * 1.12, -0.05, 0.16, (0.0, 0.0), (0.0, 0.0), 0.0)
    bmesh.ops.recalc_face_normals(foot, faces=foot.faces)
    finish(name + "_foot", foot, PALM_BASE, root, mat, sharp_angle=TRUNK_SHARP)


def frond(base: Vector, yaw: float, pitch: float, length: float, droop: float, width: float, teeth: int = 3,
          thick: float = 0.035, fold: float = 0.4):
    # Fronda pinnada de juguete: un nervio con cresta arriba y foliolos a los dos lados, caídos hacia abajo (`fold`:
    # sección en V invertida, como las hojas de palmera de verdad). El borde hace dientes, uno por foliolo. Sale con
    # `pitch` y se arquea hacia abajo con `droop` (con droop alto la punta acaba por debajo de la base: cuelga).
    # Forma (sesión 43, César: parecían lechugas): pecíolo desnudo al principio, lo más ancho hacia el 40 % y punta fina.
    hdir = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    side = Vector((-hdir.y, hdir.x, 0.0))
    cp, sp = math.cos(pitch), math.sin(pitch)

    def pos(t):
        return base + hdir * (length * t * cp) + Vector((0.0, 0.0, length * t * sp - droop * length * t * t * 0.5))

    def profile(t):
        if t < 0.12:
            return 0.12
        u = (t - 0.12) / 0.88
        return 0.12 + 0.88 * (u / 0.4 if u < 0.4 else ((1.0 - u) / 0.6) ** 0.75)

    bm = bmesh.new()
    count = teeth * 2
    top, left, right = [], [], []
    for s in range(count + 1):
        t = s / count
        p = pos(t)
        tang = (pos(min(1.0, t + 0.02)) - pos(max(0.0, t - 0.02))).normalized()
        up = tang.cross(side).normalized()
        if s == count:
            tip = bm.verts.new(p)
            break
        w = width * profile(t) * (1.0 if s % 2 == 0 else 0.6)
        drop = up * (thick * 0.3 + w * fold)
        top.append(bm.verts.new(p + up * thick))
        left.append(bm.verts.new(p + side * w - drop))
        right.append(bm.verts.new(p - side * w - drop))
    last = count - 1
    for i in range(last):
        j = i + 1
        bm.faces.new((top[i], left[i], left[j], top[j]))
        bm.faces.new((top[i], top[j], right[j], right[i]))
        bm.faces.new((left[i], right[i], right[j], left[j]))
    bm.faces.new((top[last], left[last], tip))
    bm.faces.new((top[last], tip, right[last]))
    bm.faces.new((left[last], right[last], tip))
    bm.faces.new((top[0], right[0], left[0]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


# Coronas de frondas (sesión 43): (parte de las frondas, inclinación al salir, largo, arqueo, ancho).
# Un par de hojas nuevas casi verticales en el centro; el resto, todas de largo parecido, que se arquean y cuelgan:
# las de arriba hacia fuera y las de abajo, más caídas. `droop` de cada silueta (C_SHAPES) escala el arqueo.
CROWN_RINGS = [(0.0, 74.0, 0.5, 0.4, 0.45), (0.45, 50.0, 1.1, 1.35, 1.0), (0.55, 24.0, 1.1, 1.7, 0.95)]


def palm_crown(name: str, root, mat, rng: random.Random, center: Vector, count: int, length: float, droop: float,
               width: float, teeth: int = 3, upright: float = 1.0) -> None:
    # Cuello de hojas viejas (paja): un anillo hexagonal bajo las frondas.
    collar = bmesh.new()
    add_prism(collar, PALM_SIDES, 0.17 * length, 0.11 * length, center.z - 0.12, center.z + 0.02, (center.x, center.y),
              (center.x, center.y))
    bmesh.ops.recalc_face_normals(collar, faces=collar.faces)
    finish(name + "_collar", collar, PALM_STRAW, root, mat, sharp_angle=TRUNK_SHARP)
    droop_scale = droop / 0.6
    k = 0
    for ring, (share, pitch, len_factor, ring_droop, width_factor) in enumerate(CROWN_RINGS):
        n = 2 if share == 0.0 else max(3, round(count * share))
        offset = rng.uniform(0, math.tau)
        for i in range(n):
            yaw = offset + math.tau * (i + 0.5 * (ring % 2)) / n + rng.uniform(-0.15, 0.15)
            bm = frond(center, yaw, math.radians(pitch * (upright if ring == 0 else 1.0)) + rng.uniform(-0.08, 0.08),
                       length * len_factor * rng.uniform(0.9, 1.08), ring_droop * droop_scale * rng.uniform(0.85, 1.15),
                       width * width_factor, teeth)
            finish("%s_frond_%d" % (name, k), bm, PALM_FROND[k % len(PALM_FROND)], root, mat, organic=True)
            k += 1


def tree_c_mature(name: str, root, mat, rng: random.Random) -> None:
    h, lean, count, length, droop = palm_shape(name, rng)
    palm_trunk(name, root, mat, h, lean, 0.165, 0.12, 8)
    palm_crown(name, root, mat, rng, Vector((lean.x, lean.y, h - 0.05)), count, length, droop, 0.27, 4)


def tree_c_young(name: str, root, mat, rng: random.Random) -> None:
    h = rng.uniform(0.95, 1.15)
    lean = Vector((rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05), 0.0))
    palm_trunk(name, root, mat, h, lean, 0.105, 0.08, 4)
    palm_crown(name, root, mat, rng, Vector((lean.x, lean.y, h - 0.03)), 9, 0.7, 0.35, 0.17, 4, 0.9)


def tree_c_sprout(name: str, root, mat, rng: random.Random) -> None:
    # Brotes de palmera: un manojito de hojas finas y rígidas, como una pequeña hierba.
    finish(name + "_stem", prism(6, 0.035, 0.028, 0.0, 0.07), PALM_TRUNK[1], root, mat)
    for k in range(5):
        a = math.tau * k / 5 + rng.uniform(-0.2, 0.2)
        bm = frond(Vector((0.0, 0.0, 0.06)), a, math.radians(rng.uniform(48, 66)), rng.uniform(0.25, 0.33), 0.25, 0.04, 2, 0.012)
        finish("%s_leaf_%d" % (name, k), bm, PALM_FROND[k % 2], root, mat, organic=True)


def stump_c(name: str, root, mat, rng: random.Random) -> None:
    # Tocón: tres barriles del tronco (como el de la palmera madura), el corte arriba y unos restos de hojas.
    h = 0.34
    palm_trunk(name, root, mat, h, Vector((0.0, 0.0, 0.0)), 0.14, 0.125, 2)
    finish(name + "_cut", prism(PALM_SIDES, 0.115, 0.115, h - 0.005, h + 0.012), WOOD_END, root, mat,
           sharp_angle=TRUNK_SHARP)
    finish(name + "_ring", prism(PALM_SIDES, 0.05, 0.05, h + 0.01, h + 0.017), WOOD_RING, root, mat,
           sharp_angle=TRUNK_SHARP)
    for k in range(3):
        a = rng.uniform(0, math.tau)
        d = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        p0 = Vector((math.cos(a) * 0.1, math.sin(a) * 0.1, h - 0.06))
        finish("%s_stub_%d" % (name, k), bar(p0, p0 + d * 0.13, 0.03, 0.02, 3), PALM_STRAW, root, mat)


def tree_c_dates(name: str, root, mat, rng: random.Random) -> None:
    # Racimos de dátiles bajo la copa de su palmera (la misma semilla da el mismo tronco y la misma inclinación).
    # Tres racimos que cuelgan de tallos cortos: cada dátil, un prisma hexagonal alargado, naranja o naranja rojizo.
    h, lean, _count, _length, _droop = palm_shape(name, rng)
    center = Vector((lean.x, lean.y, h - 0.1))
    start = rng.uniform(0, math.tau)
    for b in range(3):
        a = start + math.tau * b / 3 + rng.uniform(-0.25, 0.25)
        out = Vector((math.cos(a), math.sin(a), 0.0))
        p1 = center + out * 0.3 + Vector((0.0, 0.0, -0.2))
        finish("%s_stalk_%d" % (name, b), bar(center + out * 0.08, p1, 0.022, 0.016, 3), PALM_STRAW, root, mat)
        for k in range(5):
            ka = math.tau * k / 5 + rng.uniform(-0.3, 0.3)
            kr = rng.uniform(0.02, 0.07)
            z = -rng.uniform(0.0, 0.16)
            c = p1 + Vector((math.cos(ka) * kr, math.sin(ka) * kr, z))
            dh = rng.uniform(0.08, 0.1)
            finish("%s_date_%d_%d" % (name, b, k), prism(4, 0.034, 0.026, c.z - dh, c.z, c.x, c.y, rng.uniform(0, 1)),
                   PALM_DATE[(b + k) % 2], root, mat)


# Bolas que asoman a trozos (sesión 59, César: manchas de una bola de atrás en la cara de la de delante). Pasa cuando las
# superficies de dos bolas quedan casi pegadas en una zona y se cruzan varias veces. Se busca como lo ve la pantalla: desde
# 26 direcciones alrededor del árbol se lanzan rayos en rejilla y se mira qué bola se ve en cada punto; una mancha pequeña
# de una bola rodeada del todo por OTRA sola es una isla: la bola de la mancha asoma. Se encoge sobre su centro un poco
# (ISLAND_STEP) y se repite hasta que no quede ninguna. No se mueve nada ni se tocan los números al azar.
# Solo para las copas de bolas (robles): las palmeras y los pinos no tienen bolas.
ISLAND_GRID = 64             # rayos por lado en cada dirección
ISLAND_MAX_CELLS = 40        # una mancha es «isla» si ocupa como mucho estas celdas
ISLAND_STEP = 0.97           # cuánto se encoge cada vez la bola que asoma
ISLAND_MIN_SCALE = 0.5       # una bola casi entera dentro de otra puede encogerse mucho: apenas se ve
ISLAND_PASSES = 40


def _island_offenders(root, blobs) -> set:
    from mathutils.bvhtree import BVHTree
    meshes = [o for o in root.children if o.type == "MESH" and "_card" not in o.name]   # las hojas (sesión 60) no cuentan
    verts, polys, owner = [], [], []
    for o in meshes:
        mw = o.matrix_world
        base = len(verts)
        verts.extend(mw @ v.co for v in o.data.vertices)
        for p in o.data.polygons:
            polys.append([base + k for k in p.vertices])
            owner.append(o.name)
    bvh = BVHTree.FromPolygons(verts, polys)
    lo = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
    hi = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
    center, size = (lo + hi) * 0.5, (hi - lo).length
    blob_names = {o.name for o in blobs}
    offenders = set()
    dirs = [Vector((x, y, z)).normalized() for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)]
    n = ISLAND_GRID
    for d in dirs:
        fwd = -d
        side = fwd.cross(Vector((0.0, 0.0, 1.0)))
        if side.length < 1e-4:
            side = Vector((1.0, 0.0, 0.0))
        side.normalize()
        up = side.cross(fwd)
        grid = []
        for j in range(n):
            row = []
            for i in range(n):
                start = center + d * size + side * ((i / (n - 1) - 0.5) * size) + up * ((0.5 - j / (n - 1)) * size)
                hit = bvh.ray_cast(start, fwd, size * 3.0)
                row.append(owner[hit[2]] if hit[0] is not None else None)
            grid.append(row)
        seen = [[False] * n for _ in range(n)]
        for j in range(n):
            for i in range(n):
                label = grid[j][i]
                if seen[j][i] or label not in blob_names:
                    continue
                stack, cells, border = [(j, i)], 0, set()
                seen[j][i] = True
                while stack:
                    cj, ci = stack.pop()
                    cells += 1
                    for nj, ni in ((cj + 1, ci), (cj - 1, ci), (cj, ci + 1), (cj, ci - 1)):
                        if not (0 <= nj < n and 0 <= ni < n):
                            border.add(None)
                            continue
                        other = grid[nj][ni]
                        if other == label:
                            if not seen[nj][ni]:
                                seen[nj][ni] = True
                                stack.append((nj, ni))
                        else:
                            border.add(other)
                if cells <= ISLAND_MAX_CELLS and len(border) == 1 and None not in border:
                    offenders.add(label)
    return offenders


def separate_blobs(root) -> int:
    if not root.name.startswith("tree_a"):
        return 0
    blobs = [o for o in root.children if o.type == "MESH" and ("_leaves" in o.name or "_leaf_" in o.name)]
    if len(blobs) < 2:
        return 0
    scale = {o.name: 1.0 for o in blobs}
    by_name = {o.name: o for o in blobs}
    for _pass in range(ISLAND_PASSES):
        bpy.context.view_layer.update()
        offenders = [name for name in _island_offenders(root, blobs) if scale[name] * ISLAND_STEP >= ISLAND_MIN_SCALE]
        if not offenders:
            break
        for name in offenders:
            me = by_name[name].data
            center = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
            for v in me.vertices:
                v.co = center + (v.co - center) * ISLAND_STEP
            me.update()
            scale[name] *= ISLAND_STEP
    return sum(1 for k in scale.values() if k < 1.0)


def clear_previous() -> None:
    for name, _func, _seed in PIECES:
        root = bpy.data.objects.get(name)
        if root is None:
            continue
        for obj in list(root.children_recursive) + [root]:
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if data is not None and data.users == 0:
                bpy.data.meshes.remove(data)
    for name in ("tree_a_mature", "tree_b_mature", "tree_stump", "rock"):  # piezas de la primera prueba
        root = bpy.data.objects.get(name)
        if root is not None:
            for obj in list(root.children_recursive) + [root]:
                bpy.data.objects.remove(obj, do_unlink=True)


def build() -> None:
    clear_previous()
    mat = get_material()
    funcs = globals()
    # Vista previa ordenada: una fila por especie (A, B) y otra para tocones y rocas.
    rows = {"tree_a": 0.0, "tree_b": -2.5, "tree_c": -7.5}
    col = {}
    for name, func, seed in PIECES:
        key = "tree_a" if name.startswith("tree_a") and "stump" not in name else "tree_b" if name.startswith("tree_b") and "stump" not in name else "misc"
        if name.startswith("tree_c") and "dates" not in name:
            key = "tree_c"
        y = rows.get(key, -5.0)
        x = col.get(key, 0.0)
        col[key] = x + 2.0
        if "_dates_" in name:   # los dátiles, justo sobre su palmera madura
            twin = bpy.data.objects["tree_c_mature_" + name[-1]]
            x, y = twin.location.x, twin.location.y
        root = bpy.data.objects.new(name, None)
        root.empty_display_type = "PLAIN_AXES"
        root.empty_display_size = 0.3
        root.location = (x, y, 0.0)
        bpy.context.collection.objects.link(root)
        bpy.context.view_layer.update()
        funcs[func](name, root, mat, random.Random(seed))
        shrunk = separate_blobs(root)
        if shrunk:
            print(name, "bolas encogidas para que no asomen:", shrunk)
        tris = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children_recursive if c.type == "MESH")
        print(name, "triángulos:", tris)



# Los árboles que llevan versión lejana (sin tarjetas de hojas): robles y, desde la sesión 61, pinos.
FAR_PIECES = ("tree_a_mature_", "tree_a_young_", "tree_b_mature_", "tree_b_young_")


# En la versión cercana (con tarjetas), las bolas de la copa se encogen hacia su centro: quedan de relleno por dentro y no
# cortan las hojas (César: de cerca se veía la pared lisa de la bola y hojas «medio atravesadas»). La versión lejana y la
# sombra las llevan enteras. 1 = sin encoger.
NEAR_BLOB_SCALE = 0.85
# Lo mismo con los pisos de los pinos (sesión 61), pero solo hacia el eje (la altura no cambia): las ramitas asoman más y
# entre ellas no se ve tanto la superficie lisa del piso. 1 = sin encoger.
# Sesión 61e (César: de cerca y desde abajo se seguían viendo los bordes y los platos de los conos): en la versión
# cercana los pisos quedan como un núcleo estrecho (la forma del pino la dan las ramitas) y se pintan con el verde más
# oscuro de los pinos (NEAR_TIER_COLOR), que entre las ramitas se lee como sombra de dentro. Los de arriba, algo más
# encogidos (NEAR_TIER_SCALE_TOP en el último). La versión lejana y la sombra llevan los pisos enteros y con su color.
NEAR_TIER_SCALE = 0.35
NEAR_TIER_SCALE_TOP = 0.3
NEAR_TIER_COLOR = (2, 6)


def _copies(root, temp, skip_cards: bool) -> list:
    # Copias de las mallas de una pieza, sin padre y con la posición relativa a la raíz.
    inv = root.matrix_world.inverted()
    has_cards = any("_card" in c.name for c in root.children_recursive)
    copies = []
    for child in root.children_recursive:
        if child.type != "MESH" or (skip_cards and "_card" in child.name):
            continue
        dup = child.copy()
        dup.data = child.data.copy()
        dup.parent = None
        temp.objects.link(dup)
        dup.matrix_world = inv @ child.matrix_world
        if has_cards and not skip_cards and "_leaves" in child.name:
            me = dup.data
            centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
            for v in me.vertices:
                v.co = centre + (v.co - centre) * NEAR_BLOB_SCALE
            me.update()
        if has_cards and not skip_cards and "_tier_" in child.name:
            tiers = sum(1 for c in root.children if "_tier_" in c.name)
            k = int(child.name.rsplit("_", 1)[1])
            t = k / max(1, tiers - 1)
            scale = NEAR_TIER_SCALE + (NEAR_TIER_SCALE_TOP - NEAR_TIER_SCALE) * t
            me = dup.data
            for v in me.vertices:
                v.co.x *= scale
                v.co.y *= scale
            dark = swatch_uv(*NEAR_TIER_COLOR)
            for loop_uv in me.uv_layers[0].data:
                loop_uv.uv = dark
            me.update()
        copies.append(dup)
    return copies


def _join(copies):
    bpy.ops.object.select_all(action="DESELECT")
    for dup in copies:
        dup.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    piece = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    wind = piece.data.color_attributes.get("wind")
    if wind is not None:   # al unir, las piezas sin hojas se rellenan con ceros: R = 0 es «no se mueve»
        piece.data.color_attributes.active_color = wind
    return piece


def _triangles(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export_nature(filepath: str = "//../../assets/models/props/nature.glb") -> None:
    # Copias temporales: cada pieza unida en una malla con su nombre y llevada al origen. El .blend no cambia.
    # Los robles y pinos adultos y jóvenes salen dos veces: la normal (`tree_a_mature_1`) y la lejana, sin tarjetas de hojas
    # (`tree_a_mature_1_far`), que Godot pone a partir de cierta distancia (`TreeView.LEAF_DISTANCE`).
    names = sorted(name for name, _func, _seed in PIECES)
    temp = bpy.data.collections.new("_export_tmp")
    bpy.context.scene.collection.children.link(temp)
    win = bpy.context.window_manager.windows[0]
    area = next(a for a in win.screen.areas if a.type == "VIEW_3D")
    region = next(r for r in area.regions if r.type == "WINDOW")
    joined = []
    with bpy.context.temp_override(window=win, area=area, region=region):
        for name in names:
            root = bpy.data.objects[name]
            joined.append((name, _join(_copies(root, temp, False))))
            if name.startswith(FAR_PIECES):
                joined.append((name + "_far", _join(_copies(root, temp, True))))
        originals = [bpy.data.objects[name] for name in names]
        for obj in originals:
            obj.name = "_orig_" + obj.name
        for name, piece in joined:
            piece.name = name
            piece.data.name = name
        for name, piece in joined:
            if name.startswith(FAR_PIECES):
                print(name, "triángulos:", _triangles(piece))
        bpy.ops.object.select_all(action="DESELECT")
        for _name, piece in joined:
            piece.select_set(True)
        bpy.ops.export_scene.gltf(filepath=bpy.path.abspath(filepath), export_format="GLB", use_selection=True,
                                  export_yup=True, export_apply=True, export_cameras=False, export_lights=False,
                                  export_animations=False, export_vertex_color="NAME", export_vertex_color_name="wind")
        for _name, piece in joined:
            mesh = piece.data
            bpy.data.objects.remove(piece, do_unlink=True)
            bpy.data.meshes.remove(mesh)
        bpy.data.collections.remove(temp)
        for obj in originals:
            obj.name = obj.name[len("_orig_"):]
    print("exportado:", filepath, "| piezas:", [n for n, _p in joined])

build()
