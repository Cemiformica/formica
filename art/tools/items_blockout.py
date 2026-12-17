# Ítems (C1.7, César): un modelo low-poly por ítem, para la mano de Mira (D-109) y para sacar su icono.
# Mismo estilo que el resto (paleta compartida, biseles pequeños, sombreado suave a 30°). Cada ítem cabe en
# unos 25 cm y cuelga de un vacío raíz «item_<id>» con el origen en su centro, para sujetarlo en la mano.
# En la escena van en fila, separados ITEM_SPACING, solo para verlos; las fotos y la exportación los
# llevan al origen uno a uno.
#
# Uso: con art/props/items.blend abierto, Editor de texto → abrir → Alt+P. Borra y rehace todos los ítems (o solo
# los de la lista ONLY, si se ejecuta con exec(src, {"ONLY": ["crushed_slag"]}), sesión 48).
# Dónde tocar: la lista ITEMS (qué ítems y en qué orden) y la función de cada uno.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
# Mapa de superficie (D-105): metálico en R y rugosidad en G por cuadrito. Así el cobre, el hierro y los
# cristales brillan aquí igual que en Godot (las fotos de los iconos salen de Blender).
SURFACE = "//../../assets/textures/palette_surface.png"
ITEM_SPACING = 0.4

# Cuadritos de la paleta (fila, columna): 0 madera, 1 piedra, 2 verdes, 3 cobre | malaquita,
# 4 arcilla, 5 grises del Nexo, 6 ámbar y fuego, 7 agua | cristal.
BARK, BARK_DARK = (0, 5), (0, 6)
WOOD_END, WOOD_RING = (0, 1), (0, 3)
STONE, STONE_LIGHT, STONE_DARK = (1, 4), (1, 3), (1, 6)
LEAF = (2, 3)
COPPER, COPPER_LIGHT, COPPER_DARK = (3, 2), (3, 1), (3, 3)
MALACHITE, MALACHITE_LIGHT, MALACHITE_DARK = (3, 5), (3, 4), (3, 6)
CLAY_DARK, CLAY_DEEP = (4, 6), (4, 7)
IRON, IRON_LIGHT, IRON_DARK = (5, 3), (5, 2), (5, 5)
CHARCOAL, CHARCOAL_LIGHT = (5, 7), (5, 6)
CELL, CELL_LIGHT, CELL_DEEP = (7, 3), (7, 2), (7, 4)
SEED, SEED_CAP = (0, 4), (0, 6)
PLANK, PLANK_GRAIN = (0, 2), (0, 4)   # madera labrada del madero (C4.2)
STRAW, STRAW_LIGHT, STRAW_DARK = (0, 1), (0, 0), (0, 3)   # esparto seco (C5.5): fibra y cuerda
ROPE_STRAND = (0, 2)                                     # franjas del trenzado
ESPARTO_GREEN = (2, 4)
RUSH_GREEN, RUSH_LIGHT, RUSH_DARK = (2, 5), (2, 4), (2, 6)   # junco (sesión 40): tallos verdes, más oscuros que el esparto
RUSH_FLOWER, RUSH_ROOT = (0, 5), (0, 6)                      # espiguillas pardas y raíces
RHIZOME, RHIZOME_NODE = (0, 4), (0, 5)                       # rizoma del esqueje
# Sesión 43: resina del pino (dorada y pulida), dátiles (pardo rojizo y brillantes) y su hueso (pardo oscuro).
RESIN, RESIN_LIGHT, RESIN_DARK = (6, 12), (14, 0), (6, 11)   # ámbar PULIDO (mitad derecha de la fila 6, rugosidad 0,1)
DATE, DATE_DARK, DATE_STALK = (12, 2), (12, 3), (13, 4)      # quitina lacada: pardo rojizo oscuro y brillante
DATE_PIT, DATE_PIT_GROOVE, PALM_LEAF = (4, 6), (4, 7), (15, 2)
# Sesión 46: brea (pez de pino): negro pardo muy pulido, de la quitina lacada de la fila 12; agujas de pino pegadas.
TAR = (12, 7)
# Sesión 48: escoria triturada (vidrio oscuro verdoso pulido, mitad derecha de la fila 15, entre los trozos de siempre de
# la escoria) y carbón triturado (polvo pardo negro mate de la fila 11; los granos con brillo usan CHARCOAL_LIGHT).
SLAG_GLASS, SLAG_GLASS_DEEP = (15, 14), (15, 15)
CHARCOAL_MATTE = (5, 15)                                 # negro mate (mitad derecha de la fila 5)
CHARCOAL_BLACK, CHARCOAL_BLACK_LIGHT = (8, 15), (8, 14)  # los negros más hondos (hierro forjado mate, fila 8; sesión 48, César: «más negro»)
SLAG_SLATE, SLAG_DEEP = (8, 11), (8, 12)                 # pizarra oscura mate (fila 8, mitad derecha)
SOIL, SOIL_DARK, SOIL_LIGHT = (11, 5), (11, 6), (11, 4)   # tierra del abono (sesión 48)
SLAG_BROWN = (11, 13)                                    # pardo muy oscuro (madera curtida), solo para variar

ITEMS = ["wood", "stone", "acorn", "copper_ore", "charcoal", "copper_ingot", "slag", "copper_coil",
        "iron_ingot", "solar_cell", "gravel", "pine_cone", "timber", "stone_tile", "fiber", "rope", "esparto_seed", "plank", "rush", "rush_cutting", "fabric",
        "resin", "date", "date_seed", "tar", "crushed_slag", "crushed_charcoal", "fertilizer", "nexus_cell"]   # al final: los de antes conservan su semilla (17 + posición)


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    # Paleta con su mapa de superficie (brillo por familia de color, D-105). Se rehace siempre los nodos.
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load(SURFACE, check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-450, 150)
    tex.image = img
    tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage"); stex.location = (-450, -150)
    stex.image = surface
    stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor"); sep.location = (-200, -150)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def finish(name, bm, color, parent, material, bevel: float = 0.0, organic: bool = False, sharp_angle: float = 30.0):
    # `organic` (sesión 59): sombreado suave en toda la pieza (piedras, bellota...). `sharp_angle`: aristas marcadas.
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


def prism(sides, r0, r1, z0, z1, angle=0.0):
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + 2.0 * math.pi * i / sides
        bottom.append(bm.verts.new((r0 * math.cos(a), r0 * math.sin(a), z0)))
        top.append(bm.verts.new((r1 * math.cos(a), r1 * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def box(size, center=(0, 0, 0), top_scale=1.0):
    # Caja; con top_scale < 1 la cara de arriba es más pequeña (forma de lingote).
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        if v.co.z > 0 and top_scale != 1.0:
            v.co.x *= top_scale
            v.co.y *= top_scale
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def pine_cone(root, mat, rng):
    # Piña del pino (C1.9): eje oscuro y escamas en pisos de 6, giradas medio paso en cada piso, más anchas
    # en el centro; las puntas, más claras. Un poco inclinada, para que se lea en el icono.
    tilt = Matrix.Rotation(math.radians(15), 4, "Y")
    finish("cone_core", place(blob((0, 0, 0.005), 0.026, 2.0, rng, 0.03), rotation=tilt), BARK_DARK, root, mat)
    floors = 6
    for k in range(floors):
        t = k / (floors - 1)
        z = -0.045 + t * 0.095
        radius = 0.012 + 0.03 * math.sin(math.pi * (0.15 + 0.75 * t))
        length = 0.014 + 0.012 * math.sin(math.pi * (0.15 + 0.75 * t))
        for j in range(6):
            a = math.radians(60 * j + (30 if k % 2 else 0) + rng.uniform(-6, 6))
            rot = Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(62), 4, "Y")
            scale = prism(4, 0.011, 0.006, 0.0, length, math.radians(45))
            center = Vector((radius * 0.55 * math.cos(a), radius * 0.55 * math.sin(a), z))
            finish("cone_scale_%d_%d" % (k, j), place(scale, tilt @ center, tilt @ rot), BARK if (j + k) % 3 else WOOD_RING, root, mat)
    stem = place(prism(5, 0.006, 0.005, -0.065, -0.045), rotation=tilt)
    finish("cone_stem", stem, BARK_DARK, root, mat)


def blob(center, radius, squash, rng, jitter=0.12, subdivisions=1, round_off=0, rough=0.0):
    # `round_off` (sesión 59): la forma irregular se hace igual (mismos números al azar) y después se redondea partiendo
    # cada cara en cuatro, tantas veces como diga. Superficie lisa, sin las ondas de mover cada punto de una bola fina.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
    for v in bm.verts:
        v.co *= 1.0 + rng.uniform(-jitter, jitter)
        v.co.z *= squash
    for _level in range(round_off):
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=1.0)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
    if rough > 0.0:
        # Bultos pequeños después de redondear (escoria): rugosa sin volver a las caras planas.
        for v in bm.verts:
            v.co *= 1.0 + rng.uniform(-rough, rough)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def place(bm, location=(0, 0, 0), rotation=None):
    m = Matrix.Translation(Vector(location))
    if rotation is not None:
        m = m @ rotation
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


# --- Ítems ---

def wood(root, mat, rng):
    # Tronquito hexagonal tumbado: corteza, cortes claros con un anillo y una ramita cortada.
    lying = Matrix.Rotation(math.radians(90), 4, "Y")
    finish("wood_bark", place(prism(6, 0.055, 0.052, -0.12, 0.12), rotation=lying), BARK, root, mat, 0.006)
    for side in (-1, 1):
        cap = place(prism(6, 0.046, 0.046, 0.0, 0.006), (side * 0.12, 0, 0), Matrix.Rotation(math.radians(90 * side), 4, "Y"))
        finish("wood_end_%d" % (side + 1), cap, WOOD_END, root, mat)
        ring = place(prism(6, 0.022, 0.022, 0.0, 0.008), (side * 0.12, 0, 0), Matrix.Rotation(math.radians(90 * side), 4, "Y"))
        finish("wood_ring_%d" % (side + 1), ring, WOOD_RING, root, mat)
    twig = place(prism(5, 0.014, 0.01, 0.0, 0.05), (0.03, 0, 0.045), Matrix.Rotation(math.radians(-35), 4, "Y"))
    finish("wood_twig", twig, BARK_DARK, root, mat)


def stone(root, mat, rng):
    # Sesión 59 (César: menos geométrico): canto rodado redondeado y una piedrecita al lado.
    finish("stone_big", blob((0, 0, 0), 0.075, 0.75, rng, round_off=1), STONE, root, mat, organic=True)
    finish("stone_chip", blob((0.06, 0.03, -0.025), 0.035, 0.7, rng, round_off=1), STONE_LIGHT, root, mat, organic=True)


def acorn(root, mat, rng):
    # Bellota del roble (C1.9; antes «semilla») con su caperuza y un brote.
    # Sesión 59: cuerpo de huevo liso, caperuza redonda de 12 lados (lados suaves, borde marcado) y hojita blanda.
    finish("seed_body", blob((0, 0, -0.01), 0.04, 1.25, rng, 0.04, round_off=1), SEED, root, mat, organic=True)
    finish("seed_cap", place(prism(12, 0.042, 0.03, 0.0, 0.025), (0, 0, 0.025)), SEED_CAP, root, mat, 0.004,
           sharp_angle=50.0)
    leaf = blob((0.0, 0.0, 0.0), 0.02, 1.0, rng, 0.04, round_off=1)
    bmesh.ops.scale(leaf, vec=(0.45, 0.12, 1.0), verts=leaf.verts)
    leaf = place(leaf, (0.0, 0.006, 0.068), Matrix.Rotation(math.radians(25), 4, "X"))
    finish("seed_sprout", leaf, LEAF, root, mat, organic=True)


def copper_ore(root, mat, rng):
    # Malaquita: verde con bandas de varios verdes y algún resto de roca (César), y cristales que asoman.
    # Sesión 59: cuerpo, bandas y restos de roca redondeados; los cristales siguen hexagonales (es su forma natural).
    finish("ore_body", blob((0, 0, -0.005), 0.07, 0.8, rng, round_off=1), MALACHITE, root, mat, organic=True)
    for k, (c, r, color) in enumerate(((( 0.04, 0.02, 0.02), 0.035, MALACHITE_DARK), ((-0.035, -0.03, 0.01), 0.03, MALACHITE_LIGHT),
            ((0.0, 0.045, -0.02), 0.028, MALACHITE_DARK))):
        # Sesión 59: al redondear, el cuerpo las tapaba; un poco más fuera y más grandes, asoman como bultos.
        c = Vector(c) * 1.2
        finish("ore_band_%d" % k, blob(c, r * 1.15, 0.7, rng, round_off=1), color, root, mat, organic=True)
    for k, (c, r) in enumerate((((-0.05, 0.03, -0.025), 0.025), ((0.05, -0.035, -0.03), 0.02))):
        finish("ore_rock_%d" % k, blob(c, r, 0.7, rng, round_off=1), STONE_DARK, root, mat, organic=True)
    for k, (a, tilt, length) in enumerate(((20, 30, 0.07), (140, 40, 0.06), (260, 25, 0.075))):
        r = Matrix.Rotation(math.radians(a), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "Y")
        crystal = place(prism(6, 0.014, 0.005, 0.0, length), (0, 0, 0.02), r)
        finish("ore_crystal_%d" % k, crystal, (MALACHITE_LIGHT, MALACHITE, MALACHITE_LIGHT)[k], root, mat)


def charcoal(root, mat, rng):
    # Trozos de carbón: rocas negras e irregulares, con el leve brillo del carbón (César).
    for k, (c, r) in enumerate((((0, 0, 0), 0.055), ((0.06, 0.035, -0.015), 0.035), ((-0.05, 0.04, -0.02), 0.03))):
        finish("charcoal_%d" % k, blob(c, r, 0.75, rng, 0.22), (CHARCOAL, CHARCOAL_LIGHT, CHARCOAL)[k], root, mat)


def _ingot(name, root, mat, color, light, dark):
    # Lingote con la cara de arriba más clara y un hexágono de la colonia estampado en ella.
    finish(name + "_body", box((0.17, 0.07, 0.045), (0, 0, 0), 0.82), color, root, mat, 0.006)
    finish(name + "_top", box((0.12, 0.04, 0.004), (0, 0, 0.0235)), light, root, mat)
    finish(name + "_mark", prism(6, 0.012, 0.012, 0.0255, 0.0275, math.radians(30)), dark, root, mat)


def copper_ingot(root, mat, rng):
    _ingot("copper_ingot", root, mat, COPPER, COPPER_LIGHT, COPPER_DARK)


def iron_ingot(root, mat, rng):
    _ingot("iron_ingot", root, mat, IRON, IRON_LIGHT, IRON_DARK)


def slag(root, mat, rng):
    # Escoria: un puñado de piedrecitas oscuras y rugosas, alguna con brillo de vidrio (César).
    pieces = (((0, 0, 0), 0.03, CLAY_DARK), ((0.045, 0.02, -0.005), 0.024, CLAY_DEEP), ((-0.04, 0.025, -0.008), 0.026, STONE_DARK),
            ((0.01, -0.045, -0.008), 0.022, CLAY_DEEP), ((-0.03, -0.03, -0.01), 0.02, IRON_DARK))
    for k, (c, r, color) in enumerate(pieces):
        # Sesión 59: piedrecitas redondeadas y bultosas (el azar de siempre, después redondeado).
        # La gris oscura (metálica en la paleta) se queda con caras: lisa parecía una bola de metal; con caras es la
        # astilla «con brillo de vidrio».
        glassy = color == IRON_DARK
        finish("slag_%d" % k, blob(c, r, 0.75, rng, 0.25, round_off=0 if glassy else 1, rough=0.0 if glassy else 0.2),
               color, root, mat, organic=not glassy)


def wire_turn(radius, thickness, x, segments=12):
    # Una vuelta de hilo: anillo de sección cuadrada girada (rombo), eje en X. Los rombos juntos hacen
    # surcos entre vuelta y vuelta, y la luz los marca (que la bobina no se vea plana).
    bm = bmesh.new()
    rings = []
    for i in range(segments):
        a = 2.0 * math.pi * i / segments
        ring = []
        for dr, dx in ((thickness, 0.0), (0.0, thickness), (-thickness, 0.0), (0.0, -thickness)):
            r = radius + dr
            ring.append(bm.verts.new((x + dx, r * math.cos(a), r * math.sin(a))))
        rings.append(ring)
    for i in range(segments):
        a, b = rings[i], rings[(i + 1) % segments]
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def copper_coil(root, mat, rng):
    # Carrete del Nexo (gris, como las máquinas) con vueltas de hilo de cobre que se ven una a una
    # (César: que no se vea plana ni se confunda el cobre con el carrete). Eje en X (tumbado).
    lying = Matrix.Rotation(math.radians(90), 4, "Y")
    finish("coil_core", place(prism(8, 0.022, 0.022, -0.075, 0.075), rotation=lying), IRON_DARK, root, mat)
    finish("coil_fill", place(prism(12, 0.046, 0.046, -0.054, 0.054), rotation=lying), COPPER_DARK, root, mat)
    turns, thick = 8, 0.0068
    for k in range(turns):
        x = -0.054 + thick + k * (0.108 - 2 * thick) / (turns - 1)
        finish("coil_turn_%d" % k, wire_turn(0.05, thick, x), COPPER if k % 2 == 0 else COPPER_LIGHT, root, mat)
    # Cabo suelto del hilo: sale de lo alto de la última vuelta y asoma por encima del carrete, recortado
    # contra el fondo, para que se vea también en el icono (César).
    tail_dir = Vector((0.15, 0.35, 0.92)).normalized()
    tail_rot = tail_dir.to_track_quat("Z", "X").to_matrix().to_4x4()
    tail = place(prism(4, 0.006, 0.006, 0.0, 0.055, math.radians(45)), (0.04, 0.0, 0.048), tail_rot)
    finish("coil_tail", tail, COPPER_LIGHT, root, mat)
    for side in (-1, 1):
        flange = place(prism(8, 0.07, 0.07, -0.008, 0.008, math.radians(22.5)), (side * 0.064, 0, 0), lying)
        finish("coil_flange_%d" % (side + 1), flange, IRON, root, mat, 0.003)
        hub = place(prism(8, 0.026, 0.026, -0.003, 0.003, math.radians(22.5)), (side * 0.074, 0, 0), lying)
        finish("coil_hub_%d" % (side + 1), hub, IRON_DARK, root, mat)

def solar_cell(root, mat, rng):
    # Célula hexagonal del Nexo: marco gris, lámina negra y celda azul con nervios.
    finish("cell_frame", prism(6, 0.1, 0.1, -0.008, 0.008, math.radians(30)), IRON, root, mat, 0.003)
    finish("cell_back", prism(6, 0.088, 0.088, 0.008, 0.011, math.radians(30)), CHARCOAL, root, mat)
    finish("cell_face", prism(6, 0.078, 0.078, 0.011, 0.014, math.radians(30)), CELL_DEEP, root, mat)
    # Nervios en cruz que acaban justo en el borde de la celda (contra la lámina negra): el horizontal
    # llega a los lados planos del hexágono y el vertical a sus puntas, con las esquinas tocando las aristas.
    face_r, rib_w = 0.078, 0.004
    rib_x = 2.0 * face_r * math.cos(math.radians(30))
    rib_y = 2.0 * (face_r - rib_w / 2.0 * math.tan(math.radians(30)))
    for k, size in enumerate(((rib_x, rib_w, 0.002), (rib_w, rib_y, 0.002))):
        finish("cell_rib_%d" % k, box(size, (0, 0, 0.0145)), CELL, root, mat)


def gravel(root, mat, rng):
    # Grava (C1.9, César): un montoncito de piedrecitas pequeñas sobre una base, para que se lea como
    # gravilla y no como unas piedras sueltas.
    finish("gravel_base", blob((0, 0, -0.012), 0.06, 0.35, rng, 0.05), STONE_DARK, root, mat)
    radius, height = 0.065, 0.045
    for k in range(30):
        r = radius * rng.uniform(0.0, 1.0) ** 0.6
        a = rng.uniform(0.0, math.tau)
        z = -0.012 + height * (1.0 - r / radius) * rng.uniform(0.75, 1.0)
        color = (STONE, STONE_LIGHT, STONE_DARK, STONE)[k % 4]
        finish("gravel_%d" % k, blob((r * math.cos(a), r * math.sin(a), z), rng.uniform(0.009, 0.014), 0.8, rng, 0.2), color, root, mat)

def timber(root, mat, rng):
    # Madero (C4.2, D-115; antes «viga», D-150): madero escuadrado y tumbado en X, con los cantos achaflanados, testas claras con su
    # anillo, vetas oscuras a lo largo y el hexágono de la colonia marcado a fuego en la cara de arriba.
    lying = Matrix.Rotation(math.radians(90), 4, "Y")
    half_len, r = 0.13, 0.05
    top = r * math.cos(math.radians(45))   # media anchura de la sección cuadrada
    finish("timber_body", place(prism(4, r, r, -half_len, half_len, math.radians(45)), rotation=lying), PLANK, root, mat, 0.008)
    for side in (-1, 1):
        turn = Matrix.Rotation(math.radians(90 * side), 4, "Y")
        cap = place(prism(4, r * 0.84, r * 0.84, 0.0, 0.005, math.radians(45)), (side * half_len, 0, 0), turn)
        finish("timber_end_%d" % (side + 1), cap, WOOD_END, root, mat)
        ring = place(prism(6, 0.016, 0.016, 0.0, 0.007), (side * half_len, 0, 0), turn)
        finish("timber_ring_%d" % (side + 1), ring, WOOD_RING, root, mat)
    # Vetas: listones finísimos encima y en el costado de delante, de largos distintos.
    for k, (x, y, length) in enumerate(((0.0, -0.012, 0.2), (0.03, 0.014, 0.12), (-0.06, 0.004, 0.08))):
        finish("timber_grain_top_%d" % k, box((length, 0.003, 0.002), (x, y, top + 0.0005)), PLANK_GRAIN, root, mat)
    for k, (x, z, length) in enumerate(((-0.02, 0.01, 0.17), (0.05, -0.014, 0.1))):
        finish("timber_grain_side_%d" % k, box((length, 0.002, 0.003), (x, -top - 0.0005, z)), PLANK_GRAIN, root, mat)
    finish("timber_mark", prism(6, 0.013, 0.013, top - 0.0005, top + 0.0015, math.radians(30)), BARK_DARK, root, mat)


def stone_tile(root, mat, rng):
    # Baldosa (C4.2, D-115; antes «losa», D-150): baldosa hexagonal de piedra labrada, como una celda del panal. Cara de arriba más
    # clara con un surco hexagonal y un par de desconchones oscuros en el canto.
    finish("tile_body", prism(6, 0.1, 0.1, -0.018, 0.018, math.radians(30)), STONE, root, mat, 0.006)
    finish("tile_top", prism(6, 0.088, 0.088, 0.018, 0.021, math.radians(30)), STONE_LIGHT, root, mat, 0.002)
    finish("tile_groove", prism(6, 0.062, 0.062, 0.021, 0.0222, math.radians(30)), STONE_DARK, root, mat)
    finish("tile_inner", prism(6, 0.054, 0.054, 0.021, 0.0226, math.radians(30)), STONE_LIGHT, root, mat)
    for k, a in enumerate((50, 215)):
        c = (0.088 * math.cos(math.radians(a)), 0.088 * math.sin(math.radians(a)), 0.012)
        finish("tile_chip_%d" % k, blob(c, 0.014, 0.6, rng, 0.2), STONE_DARK, root, mat)


def plank(root, mat, rng):
    # Tablón (sesión 29, César: para el tablero de la pasarela del vado; 2 madera → 1 en el banco). Tabla plana y ancha
    # tumbada en X, de madera labrada como el madero pero clara de corte: así se distingue a primera vista del madero,
    # que es grueso y escuadrado. La testa de atrás es un corte de sierra con sus anillos; la de delante está cortada a
    # **bocados de mordedora** (dos mordiscos curvos con un pico en medio) y enseña madera fresca.
    half_len, half_w, half_t = 0.13, 0.045, 0.011
    bite_depth, bite_steps = 0.02, 6
    # Dos mordiscos: medio óvalo hacia dentro en cada mitad del canto de delante; las esquinas y el pico de en medio
    # quedan en la punta. El contorno va en sentido antihorario visto desde arriba.
    outline = [Vector((-half_len, -half_w, 0)), Vector((half_len, -half_w, 0))]
    for y0 in (-half_w, 0.0):
        for k in range(1, bite_steps + 1):
            t = k / bite_steps
            outline.append(Vector((half_len - bite_depth * math.sin(math.pi * t), y0 + half_w * t, 0)))
    outline.append(Vector((-half_len, half_w, 0)))
    bm = bmesh.new()
    bottom = [bm.verts.new((p.x, p.y, -half_t)) for p in outline]
    top = [bm.verts.new((p.x, p.y, half_t)) for p in outline]
    n = len(outline)
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.003, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    colors = []
    for f in bm.faces:
        c, nrm = f.calc_center_median(), f.normal
        if abs(nrm.z) < 0.6 and (nrm.x < -0.6 or (c.x > half_len - bite_depth - 0.002 and nrm.x > 0.2)):
            colors.append(WOOD_END)   # testas: corte de sierra atrás, madera mordida delante
        else:
            colors.append(PLANK)
    finish_colored("plank_body", bm, colors, root, mat)
    # Anillos de crecimiento en la testa de sierra: dos arcos finos, como si la tabla saliera del borde del tronco.
    for k, (radius, centre_z) in enumerate(((0.065, -0.06), (0.09, -0.092))):
        pts = []
        for s in range(7):
            y = -half_w * 0.8 + 1.6 * half_w * s / 6
            z = centre_z + math.sqrt(max(radius * radius - y * y, 0.0))
            if abs(z) < half_t - 0.002:
                pts.append(Vector((-half_len - 0.0006, y, z)))
        if len(pts) >= 2:
            ring, _ = tube(pts, 0.0012, 4)
            finish("plank_ring_%d" % k, ring, WOOD_RING, root, mat)
    # Vetas encima y debajo (listones finísimos de largos distintos) y un nudo en la cara de arriba.
    for k, (x, y, length) in enumerate(((-0.02, -0.022, 0.19), (0.01, 0.006, 0.15), (-0.05, 0.028, 0.11), (0.04, -0.004, 0.08))):
        finish("plank_grain_top_%d" % k, box((length, 0.003, 0.0016), (x, y, half_t + 0.0004)), PLANK_GRAIN, root, mat)
    for k, (x, y, length) in enumerate(((-0.01, 0.015, 0.17), (0.02, -0.025, 0.12))):
        finish("plank_grain_bottom_%d" % k, box((length, 0.003, 0.0016), (x, y, -half_t - 0.0004)), PLANK_GRAIN, root, mat)
    knot = prism(6, 0.011, 0.011, half_t - 0.0004, half_t + 0.0012, math.radians(30))
    bmesh.ops.scale(knot, vec=(1.5, 1.0, 1.0), verts=knot.verts)
    place(knot, (-0.06, -0.012, 0))
    finish("plank_knot", knot, WOOD_RING, root, mat)
    finish("plank_knot_core", place(prism(6, 0.004, 0.004, half_t, half_t + 0.0018, math.radians(30)), (-0.06, -0.012, 0)), BARK_DARK, root, mat)


# --- Construir ---

def tube(points, radius, sides=6, radius_at=None):
    # Tubo que sigue `points` (lista de Vector), con `sides` lados; `radius_at(k)` da el radio en el punto k (o
    # `radius`). Devuelve (bmesh, [(tramo, lado) de cada cara, en orden]) para pintar cada cara por su sitio.
    bm = bmesh.new()
    rings = []
    up_ref = Vector((0.0, 0.0, 1.0))
    for k, p in enumerate(points):
        a = points[max(k - 1, 0)]
        b = points[min(k + 1, len(points) - 1)]
        t = (b - a).normalized()
        ref = up_ref if abs(t.dot(up_ref)) < 0.95 else Vector((1.0, 0.0, 0.0))
        side = t.cross(ref).normalized()
        up = side.cross(t).normalized()
        r = radius_at(k) if radius_at is not None else radius
        ring = []
        for j in range(sides):
            ang = 2.0 * math.pi * j / sides
            ring.append(bm.verts.new(p + (side * math.cos(ang) + up * math.sin(ang)) * r))
        rings.append(ring)
    where = []
    for k in range(len(rings) - 1):
        for j in range(sides):
            jj = (j + 1) % sides
            bm.faces.new((rings[k][j], rings[k][jj], rings[k + 1][jj], rings[k + 1][j]))
            where.append((k, j))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    where += [(-1, 0), (len(rings) - 1, 0)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, where


def finish_colored(name, bm, colors, parent, material):
    # Como `finish`, pero con un color por cara (en el orden de `bm.faces`).
    uv = bm.loops.layers.uv.new("UVMap")
    bm.faces.ensure_lookup_table()
    for f, color in zip(bm.faces, colors):
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(50))
    return obj


def twisted(where, base, strand, period=3):
    # Colores de una cuerda trenzada: franjas en diagonal (el tramo y el lado avanzan a la vez).
    return [strand if (k + j) % period == 0 else base for k, j in where]


def fiber(root, mat, rng):
    # Fibra de esparto (C5.5; sesión 23, César: con la forma de lazo de la madeja): tres lazos alargados en abanico,
    # cada uno de tres hebras finas de esparto seco algo sueltas, apretados por el medio con una atadura. Sustituye al
    # manojo de hojas atado, que no convencía.
    half_len, half_w = 0.105, 0.05
    pinch = 0.3
    steps = 16
    for n, (tilt, fan) in enumerate(((-16.0, -9.0), (2.0, 0.0), (18.0, 9.0))):
        turn = Matrix.Rotation(math.radians(fan), 3, "Z") @ Matrix.Rotation(math.radians(tilt), 3, "X")
        for strand in range(3):
            spread = (strand - 1) * 0.006          # las hebras de un lazo, un poco separadas
            wobble = rng.uniform(0.0, 6.28)
            length = half_len * rng.uniform(0.92, 1.0)
            pts = []
            for k in range(steps):
                a = 2.0 * math.pi * k / steps
                x = length * math.cos(a)
                u = abs(x) / half_len
                w = half_w * (pinch + (1.0 - pinch) * u ** 0.8) + spread * u
                lift = 0.003 * math.sin(3.0 * a + wobble)
                pts.append(turn @ Vector((x, w * math.sin(a), lift + spread * 0.3)))
            pts.append(pts[0])
            bm, where = tube(pts, 0.0045, 4)
            color = (STRAW, STRAW_LIGHT, STRAW_DARK)[(n + strand) % 3]
            finish_colored("fiber_loop_%d_%d" % (n, strand), bm, [color] * len(bm.faces), root, mat)
    # Atadura: dos vueltas de cuerda alrededor del medio.
    bind_r = half_w * pinch + 0.012
    pts = []
    turns, per_turn = 2, 10
    for k in range(turns * per_turn + 1):
        a = 2.0 * math.pi * k / per_turn
        x = -0.011 + 0.022 * k / (turns * per_turn)
        pts.append(Vector((x, bind_r * math.cos(a), bind_r * math.sin(a))))
    bm, where = tube(pts, 0.0045, 5)
    finish_colored("fiber_tie", bm, twisted(where, STRAW_DARK, ROPE_STRAND, 2), root, mat)


def rope(root, mat, rng):
    # Cuerda (C5.5, César: componente del banco, 3 fibras → 1). Sesión 23, cuarta versión: un **rollo plano en espiral**,
    # como una cuerda enrollada en el suelo, con las franjas del trenzado en diagonal y la punta suelta saliendo por
    # fuera, sin cabos deshilachados (se veían raros). Antes: vueltas apiladas (parecían un nudo) y una madeja (pasó a
    # ser la fibra).
    rope_r = 0.0078
    inner, outer = 0.016, 0.07
    turns = 3.4
    steps = 72
    pts = []
    for k in range(steps + 1):
        t = k / steps
        a = 2.0 * math.pi * turns * t
        r = inner + (outer - inner) * t
        pts.append(Vector((r * math.cos(a), r * math.sin(a), rope_r + 0.002 * math.sin(a * 2.0))))
    # La punta: sigue hacia fuera un poco y cae al suelo.
    end = pts[-1]
    tangent = (pts[-1] - pts[-2]).normalized()
    for k in range(1, 6):
        p = end + tangent * (0.012 * k)
        pts.append(Vector((p.x, p.y, rope_r * (1.0 - 0.12 * k))))
    bm, where = tube(pts, rope_r, 6)
    # Trenzado en bandas diagonales de dos caras de ancho (con franjas de una cara salía a cuadritos).
    finish_colored("rope_coil", bm, [STRAW_DARK if (k + j) % 6 in (0, 1) else STRAW for k, j in where], root, mat)


def esparto_seed(root, mat, rng):
    # Semilla de esparto (C5.5): una espiga corta con sus granos alargados en dos filas y un par de hojitas verdes en la
    # base, para que se lea como «semilla de una mata» y no como un fruto.
    finish("seed_stem", prism(4, 0.004, 0.003, -0.09, 0.07), STRAW_DARK, root, mat)
    for k in range(7):
        z = -0.04 + k * 0.018
        for side in (-1, 1):
            grain = place(prism(6, 0.009, 0.004, 0.0, 0.028), (0.0, side * 0.004, z),
                          Matrix.Rotation(math.radians(28 * side), 4, "X") @ Matrix.Rotation(math.radians(k * 25), 4, "Z"))
            finish("seed_grain_%d_%d" % (k, side + 1), grain, STRAW_LIGHT if (k + side) % 2 else STRAW, root, mat)
    for k, angle in enumerate((-35, 30)):
        leaf = place(prism(3, 0.006, 0.001, 0.0, 0.09), (0.0, 0.0, -0.085), Matrix.Rotation(math.radians(angle), 4, "Y"))
        finish("seed_leaf_%d" % k, leaf, ESPARTO_GREEN, root, mat)


def rush(root, mat, rng):
    # Haz de junco (sesión 40, César: «2 juncos + 1 cuerda = tejido»): siete tallos redondos y verdes en un manojo
    # apretado por el medio con una atadura de cuerda y algo abiertos por las puntas; en tres de ellos, un racimo
    # pardo de espiguillas cerca de la punta (lo que distingue al junco de una brizna). Tumbado a lo largo de X.
    half = 0.115
    ring = [(0.0, 0.0)] + [(0.0108 * math.cos(2.0 * math.pi * k / 6.0), 0.0108 * math.sin(2.0 * math.pi * k / 6.0))
                           for k in range(6)]
    flower_on = {1, 2, 4, 5}
    for n, (dy, dz) in enumerate(ring):
        length = 2.0 * half * rng.uniform(0.93, 1.0)
        splay = 1.7                                   # cuánto se abren los extremos respecto al medio
        base = Vector((-half, dy * splay, dz * splay))
        mid = Vector((0.0, dy, dz))
        end = Vector((length - half, dy * splay * 1.15, dz * splay * 1.15))
        pts = [base.lerp(mid, k / 2.0) for k in range(3)] + [mid.lerp(end, k / 2.0) for k in range(1, 3)]
        radius = 0.0062
        def radius_at(k, count=len(pts)):
            t = k / (count - 1.0)
            return radius * (1.0 if t < 0.66 else max(0.25, (1.0 - t) / 0.34))
        bm, where = tube(pts, radius, 5, radius_at)
        color = (RUSH_GREEN, RUSH_LIGHT, RUSH_DARK)[n % 3]
        finish_colored("rush_stem_%d" % n, bm, [color] * len(bm.faces), root, mat)
        if n in flower_on:
            # Racimo de espiguillas: tres conitos que salen del tallo hacia fuera, a un 70 % de su largo.
            anchor = mid.lerp(end, 0.64)
            out = Vector((0.0, dy, dz)).normalized() if (dy or dz) else Vector((0.0, 0.0, 1.0))
            for j, ang in enumerate((-45.0, -15.0, 15.0, 45.0)):
                spike = prism(5, 0.0068, 0.0028, 0.0, 0.026)
                aim = (out * 0.5 + Vector((1.0, 0.0, 0.0))).normalized()
                rot = Vector((0.0, 0.0, 1.0)).rotation_difference(aim).to_matrix().to_4x4()
                place(spike, anchor + out * 0.004, rot @ Matrix.Rotation(math.radians(ang), 4, "Z"))
                finish("rush_flower_%d_%d" % (n, j), spike, RUSH_FLOWER, root, mat)
    # Atadura: dos vueltas de cuerda alrededor del medio.
    bind_r = 0.0108 + 0.0055 + 0.002
    pts = []
    turns, per_turn = 2, 10
    for k in range(turns * per_turn + 1):
        a = 2.0 * math.pi * k / per_turn
        x = -0.012 + 0.024 * k / (turns * per_turn)
        pts.append(Vector((x, bind_r * math.cos(a), bind_r * math.sin(a))))
    bm, where = tube(pts, 0.0048, 5)
    finish_colored("rush_tie", bm, twisted(where, STRAW_DARK, ROPE_STRAND, 2), root, mat)


def rush_cutting(root, mat, rng):
    # Esqueje de junco (sesión 40): un trozo de rizoma pardo con sus nudos, unas raicillas colgando y tres tallos
    # jóvenes con la punta fina que salen de él; para plantar en la orilla o en una parcela regada.
    rz_r = 0.011
    pts = [Vector((-0.06 + 0.12 * k / 8.0, 0.006 * math.sin(k * 0.8), -0.022 + 0.004 * math.sin(k * 0.5 + 1.0)))
           for k in range(9)]
    bm, where = tube(pts, rz_r, 6, lambda k: rz_r * (0.82 if k in (0, 8) else (1.0 if k % 2 else 0.9)))
    finish_colored("rush_rhizome", bm, [RHIZOME_NODE if (k % 2 == 0) else RHIZOME for k, j in where], root, mat)
    # Raicillas: una melena de raíces gruesas que cuelgan y se abren hacia los lados.
    for n in range(10):
        x = -0.052 + 0.104 * n / 9.0
        a = math.radians(rng.uniform(-80.0, 80.0)) + (math.pi if n % 2 else 0.0)
        reach = rng.uniform(0.9, 1.3)
        start = Vector((x, 0.0, -0.03))
        pts = [start + Vector((0.004 * k * math.cos(a) * 0.5, 0.012 * k * math.sin(a) * reach, -0.011 * k + 0.0012 * k * k))
               for k in range(5)]
        bm, where = tube(pts, 0.0036, 4, lambda k: 0.0036 * (1.0 - 0.2 * k))
        finish_colored("rush_root_%d" % n, bm, [RUSH_ROOT] * len(bm.faces), root, mat)
    # Tallos jóvenes: tres, de distinto largo, algo inclinados.
    for n, (x, length, lean, color) in enumerate(((-0.032, 0.115, -6.0, RUSH_GREEN), (0.004, 0.14, 2.0, RUSH_LIGHT),
                                                   (0.038, 0.095, 9.0, RUSH_DARK))):
        direction = Vector((math.sin(math.radians(lean)), 0.0, math.cos(math.radians(lean))))
        base = Vector((x, 0.0, -0.014))
        pts = [base + direction * (length * k / 5.0) for k in range(6)]
        bm, where = tube(pts, 0.0068, 5, lambda k: 0.0068 * (1.0 if k < 4 else 0.55 if k == 4 else 0.25))
        finish_colored("rush_shoot_%d" % n, bm, [color] * len(bm.faces), root, mat)


def fabric(root, mat, rng):
    # Tejido (sesión 40, D-340: 2 juncos + 1 cuerda en el banco): una estera plana de junco en tejido liso, seis columnas
    # por cinco filas, con las tiras de un sentido crema y las del otro verdes (así se lee como tejido y no como una
    # tabla); un dobladillo de cuerda trenzada en un canto y flecos de junco sueltos en el opuesto. Tumbada en el plano XY.
    cols, rows = 6, 5
    cx, cy = 0.034, 0.036
    x0, y0 = -cols * cx / 2.0, -rows * cy / 2.0
    finish("fabric_base", box((cols * cx, rows * cy, 0.004), (0.0, 0.0, -0.004)), RUSH_DARK, root, mat)
    for i in range(cols):
        for j in range(rows):
            x, y = x0 + (i + 0.5) * cx, y0 + (j + 0.5) * cy
            if (i + j) % 2 == 0:   # tira que va por encima, a lo largo de X
                finish("fabric_x_%d_%d" % (i, j), box((cx * 1.02, cy * 0.86, 0.008), (x, y, 0.0015)), STRAW_LIGHT, root, mat)
            else:                  # tira que va por encima, a lo largo de Y
                finish("fabric_y_%d_%d" % (i, j), box((cx * 0.86, cy * 1.02, 0.008), (x, y, 0.0015)), RUSH_LIGHT, root, mat)
    # Dobladillo de cuerda en el canto de atrás (−X), de punta a punta.
    hem = [Vector((x0 - 0.002 + 0.0015 * math.sin(k * 1.3), y0 - 0.004 + (rows * cy + 0.008) * k / 14.0, 0.0)) for k in range(15)]
    bm, where = tube(hem, 0.0058, 6)
    finish_colored("fabric_hem", bm, twisted(where, STRAW, STRAW_DARK), root, mat)
    # Flecos: puntas de junco que sobresalen por el canto de delante (+X), una por fila y alguna más.
    for k in range(rows * 2 - 1):
        y = y0 + (k + 0.5) * rows * cy / (rows * 2 - 1)
        length = rng.uniform(0.018, 0.03)
        fringe = place(prism(5, 0.0032, 0.0018, 0.0, length), (-x0 - 0.002, y, 0.0), Matrix.Rotation(math.radians(90), 4, "Y"))
        finish("fabric_fringe_%d" % k, fringe, RUSH_GREEN if k % 2 else RUSH_LIGHT, root, mat)


def _drop_shape(bm, radius, tip):
    # Da forma de gota espesa a una bola centrada en el origen: base plana, cuerpo redondo y punta suave arriba.
    for v in bm.verts:
        z = v.co.z / radius
        if z < -0.55:
            v.co.z = -0.55 * radius   # base plana, apoyada
        elif z > 0.0:
            narrow = 1.0 - tip * z * z
            v.co.x *= narrow
            v.co.y *= narrow
            v.co.z *= 1.0 + 0.45 * tip * z
    return bm


def resin(root, mat, rng):
    # Resina del pino (sesión 43, César: sin corteza, más brillante y redondeada, como una gota espesa). Una gota grande
    # con la punta suave y una gotita al lado, en ámbar pulido (la mitad derecha de la fila 6 se hizo pulida para ella;
    # el dorado del esmalte salía demasiado pálido), y un puntito de luz.
    big = bmesh.new()
    bmesh.ops.create_icosphere(big, subdivisions=3, radius=0.05)
    finish("resin_drop", _drop_shape(big, 0.05, 0.45), RESIN, root, mat)
    small = bmesh.new()
    bmesh.ops.create_icosphere(small, subdivisions=2, radius=0.022)
    _drop_shape(small, 0.022, 0.6)
    finish("resin_droplet", place(small, (0.05, 0.03, -0.0155)), RESIN_DARK, root, mat)
    finish("resin_shine_dot", blob((0.014, -0.03, 0.018), 0.006, 0.6, rng, 0.0, 1), RESIN_LIGHT, root, mat)


def tar(root, mat, rng):
    # Brea (sesión 46, César: se fabrica a mano con 2 de resina): una torta redonda y baja de pez negro pardo, muy
    # pulida (quitina lacada, fila 12), con el borde caído por un lado en dos goterones. Sin más piezas: primero llevaba
    # un manchón más claro encima (se veía granate) y dos agujas de pino (César: «líneas verdes que sobresalen»). El
    # brillo lo da el propio material pulido. Se distingue de la resina (gota ámbar) y del carbón (rocas mates).
    cake = bmesh.new()
    bmesh.ops.create_icosphere(cake, subdivisions=3, radius=0.062)
    for v in cake.verts:
        v.co.x *= 1.0 + rng.uniform(-0.04, 0.04)
        v.co.y *= 1.0 + rng.uniform(-0.04, 0.04)
        v.co.z *= 0.45
        if v.co.z < -0.013:
            v.co.z = -0.013   # base plana, apoyada
    finish("tar_cake", cake, TAR, root, mat)
    finish("tar_drip_big", blob((0.06, 0.012, -0.002), 0.022, 0.6, rng, 0.05, 2), TAR, root, mat)
    finish("tar_drip_small", blob((0.078, 0.03, -0.007), 0.011, 0.6, rng, 0.05, 2), TAR, root, mat)


def _date_body(rng, length, radius):
    # Dátil: óvalo alargado (no un cilindro) con la piel algo arrugada.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        wrinkle = 1.0 + rng.uniform(-0.06, 0.06)
        v.co.x *= radius * wrinkle
        v.co.y *= radius * wrinkle
        v.co.z *= length * 0.5
    return bm


def date(root, mat, rng):
    # Dátiles (sesión 43): tres óvalos alargados, pardo rojizos y brillantes como la piel del dátil (quitina lacada, fila
    # 12), que cuelgan de un tallo corto con sus rabitos. Primero eran prismas: parecían cilindros.
    knot = Vector((0.0, 0.0, 0.04))
    finish("date_stalk", place(prism(4, 0.0045, 0.0035, 0.0, 0.04), knot, Matrix.Rotation(math.radians(-20), 4, "Y")),
           DATE_STALK, root, mat)
    start = rng.uniform(0, math.tau)
    for k in range(3):
        a = start + math.tau * k / 3
        out = Vector((math.cos(a), math.sin(a), 0.0))
        axis = (out * 0.85 + Vector((0.0, 0.0, 1.0))).normalized()   # bien abiertos: se ve cada dátil
        top = knot + out * 0.016 - Vector((0.0, 0.0, 0.01))
        twig = bar_between(knot, top, 0.003)
        finish("date_twig_%d" % k, twig, DATE_STALK, root, mat)
        center = top - axis * 0.039
        rot = Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
        finish("date_fruit_%d" % k, place(_date_body(rng, 0.076, 0.0155), center, rot), DATE if k != 1 else DATE_DARK, root, mat)


def bar_between(p0, p1, radius):
    d = Vector(p1) - Vector(p0)
    bm = prism(4, radius, radius, 0.0, max(d.length, 0.001))
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    return place(bm, p0, rot)


def date_seed(root, mat, rng):
    # Hueso de dátil (sesión 43; César: la primera parecía una patata): fino y alargado, con las puntas romas, pardo
    # oscuro, con el surco hondo a lo largo, y un brote de palmera pequeño (dos hojitas plegadas) en una punta.
    pit = bmesh.new()
    bmesh.ops.create_icosphere(pit, subdivisions=2, radius=1.0)
    for v in pit.verts:
        v.co.x *= 0.05
        v.co.y *= 0.016
        v.co.z *= 0.017
        # Surco: hunde una franja a lo largo de la cara de arriba.
        if v.co.z > 0.0 and abs(v.co.y) < 0.006:
            v.co.z *= 0.55
    tilt = Matrix.Rotation(math.radians(-25), 4, "Z")
    finish("date_pit", place(pit, (0.0, 0.0, 0.0), tilt), DATE_PIT, root, mat)
    groove = bar_between(tilt @ Vector((-0.038, 0.0, 0.0105)), tilt @ Vector((0.038, 0.0, 0.0105)), 0.0022)
    finish("date_pit_groove", groove, DATE_PIT_GROOVE, root, mat)
    tip = tilt @ Vector((-0.048, 0.0, 0.004))
    for k, (dy, lean) in enumerate(((0.004, -25), (-0.004, -40))):
        leaf = place(prism(3, 0.005, 0.001, 0.0, 0.045), tip + Vector((0.0, dy, 0.0)),
                     Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Rotation(math.radians(20 if k else -20), 4, "X"))
        finish("date_seed_leaf_%d" % k, leaf, PALM_LEAF, root, mat)


def _shard(center, size, rng, y_range=(0.5, 0.8), z_range=(0.3, 0.5)):
    # Esquirla angulosa (sesión 48): un icosaedro de 20 triángulos estirado, aplastado y girado al azar, como un trozo de
    # roca recién partida. Con el sombreado a 30° se queda con las aristas vivas.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size)
    for v in bm.verts:
        v.co.x *= rng.uniform(0.85, 1.25)
        v.co.y *= rng.uniform(*y_range)
        v.co.z *= rng.uniform(*z_range)
        v.co *= 1.0 + rng.uniform(-0.12, 0.12)
    turn = (Matrix.Rotation(rng.uniform(0.0, math.tau), 3, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 3, "X")
            @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 3, "Y"))
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=turn)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def _pile(rng, count, radius, height, base_z=-0.015):
    # Puntos para un montón hecho solo de trozos (sesión 48, César: con una bola de base parecía «un bollo de pan con
    # pepitas»). Rellena el volumen de un cono bajo: los primeros puntos van abajo y por fuera (la falda) y los últimos
    # arriba y hacia el centro, así los trozos se apilan y no queda hueco por el que se vea el fondo.
    points = []
    for k in range(count):
        t = k / max(count - 1, 1)
        r = radius * (1.0 - 0.85 * t) * rng.uniform(0.55, 1.0) ** 0.5
        a = rng.uniform(0.0, math.tau)
        z = base_z + height * (1.0 - r / radius) * rng.uniform(0.55, 1.0)
        points.append((r * math.cos(a), r * math.sin(a), z))
    return points


def _sit(bm, base_z=-0.015):
    # Corta lo que asoma por debajo del suelo del montón: los trozos de abajo quedan apoyados, con la cara plana.
    for v in bm.verts:
        if v.co.z < base_z:
            v.co.z = base_z
    return bm


def crushed_slag(root, mat, rng):
    # Escoria triturada (sesión 48, César): un montón de esquirlas angulosas apiladas, sin base, en los pardos de la escoria
    # entera (barro oscuro y pardo muy oscuro, con algo de gris hierro; César: «un color marrón más parecido al ítem de la
    # escoria») y unas pocas esquirlas de vidrio verde oscuro pulido. Se distingue de la grava (piedras claras y redondeadas) y de la
    # escoria entera (cinco guijarros romos).
    colors = (CLAY_DEEP, CLAY_DARK, SLAG_BROWN, CLAY_DEEP, IRON_DARK, CLAY_DARK, CLAY_DEEP)
    points = _pile(rng, 46, 0.058, 0.055)
    glass = set(rng.sample(range(18, 46), 4))
    for k, point in enumerate(points):
        if k in glass:
            bm = _shard(point, rng.uniform(0.010, 0.014), rng, (0.5, 0.8), (0.45, 0.7))
            finish("crushed_slag_glass_%d" % k, _sit(bm), (SLAG_GLASS, SLAG_GLASS_DEEP)[k % 2], root, mat)
        else:
            bm = _shard(point, rng.uniform(0.011, 0.016), rng, (0.6, 0.9), (0.5, 0.8))
            finish("crushed_slag_%d" % k, _sit(bm), colors[k % len(colors)], root, mat)


def crushed_charcoal(root, mat, rng):
    # Carbón triturado (sesión 48, César): un montón de granos pequeños y achaparrados apilados, sin base, casi negros y
    # mates (César: con grises «parecía grava»), con alguno del negro azulado del carbón entero para que se lea el grano. Más fino que la
    # escoria triturada.
    colors = (CHARCOAL_BLACK, CHARCOAL_MATTE, CHARCOAL_BLACK, CHARCOAL, CHARCOAL_BLACK_LIGHT, CHARCOAL_MATTE)
    for k, point in enumerate(_pile(rng, 46, 0.058, 0.05)):
        bm = _shard(point, rng.uniform(0.010, 0.015), rng, (0.7, 1.0), (0.6, 0.9))
        finish("crushed_charcoal_%d" % k, _sit(bm), colors[k % len(colors)], root, mat)


def _ring(radius, z, thickness, sides=4, points=16, wobble=0.0, rng=None):
    # Aro cerrado horizontal (sesión 48): el borde enrollado y la atadura del saquito de abono.
    pts = []
    for k in range(points + 1):
        a = 2.0 * math.pi * k / points
        r = radius + (wobble * math.sin(3.0 * a) if wobble else 0.0)
        pts.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    return tube(pts, thickness, sides)


def fertilizer(root, mat, rng):
    # Abono (sesión 48, César: carbón triturado + esparto, hecho a mano en el banco): un saquito abierto de junco tejido en
    # dos tonos de paja (sin contraste fuerte: con verde y crema parecía una vasija pintada), algo arrugado, atado al cuello
    # con cuerda de esparto y colmado de tierra oscura y grumosa con hebras de esparto asomando. El saco lo distingue del
    # carbón triturado (un montón suelto y negro).
    sides, rings = 16, 9
    bottom, top = -0.038, 0.026
    def radius_at(k):
        t = k / (rings - 1)
        r = 0.038 + 0.011 * math.sin(math.pi * min(t * 1.3, 1.0))
        if t > 0.6:
            r -= 0.007 * math.sin(math.pi * (t - 0.6) / 0.4)   # cuello apretado por la atadura
        if t > 0.95:
            r += 0.004                                          # la boca se abre un poco
        return r
    body = [Vector((0.0, 0.0, bottom + (top - bottom) * k / (rings - 1))) for k in range(rings)]
    bm, where = tube(body, 0.04, sides, radius_at)
    for v in bm.verts:
        if v.co.z < bottom + 0.001:
            v.co.x *= 0.88
            v.co.y *= 0.88
        else:
            v.co.x *= 1.0 + rng.uniform(-0.05, 0.05)   # arrugas de la tela
            v.co.y *= 1.0 + rng.uniform(-0.05, 0.05)
            v.co.z += rng.uniform(-0.0015, 0.0015)
    colors = [STRAW_LIGHT if (k + j) % 2 == 0 else STRAW for k, j in where]
    finish_colored("fertilizer_sack", bm, colors, root, mat)
    neck_t = 0.8
    bm, where = _ring(radius_at(neck_t * (rings - 1)) + 0.001, bottom + (top - bottom) * neck_t, 0.0042, points=18, wobble=0.0015)
    finish_colored("fertilizer_tie", bm, twisted(where, STRAW_DARK, ROPE_STRAND), root, mat)
    finish("fertilizer_soil", blob((0.0, 0.0, top - 0.004), 0.035, 0.55, rng, 0.1, 2), SOIL, root, mat)   # dentro de la boca
    soil_colors = (SOIL_DARK, SOIL_LIGHT, SOIL_DARK, CHARCOAL_MATTE, SOIL)
    for k in range(14):
        a = rng.uniform(0.0, math.tau)
        r = 0.026 * rng.uniform(0.0, 1.0) ** 0.6
        z = top + 0.002 + 0.016 * (1.0 - r / 0.028)
        crumb = _shard((r * math.cos(a), r * math.sin(a), z), rng.uniform(0.006, 0.0095), rng, (0.7, 1.0), (0.6, 0.9))
        finish("fertilizer_crumb_%d" % k, crumb, soil_colors[k % 5], root, mat)
    for k in range(4):
        a = rng.uniform(0.0, math.tau)
        length = rng.uniform(0.028, 0.04)
        turn = Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(rng.uniform(40.0, 65.0)), 4, "Y")
        straw = place(prism(4, 0.0016, 0.0011, 0.0, length), (0.012 * math.cos(a), 0.012 * math.sin(a), top + 0.006), turn)
        finish("fertilizer_straw_%d" % k, straw, (ESPARTO_GREEN, STRAW_LIGHT)[k % 2], root, mat)


def _soft(bm, offset, segments=3):
    # Cantos redondeados (D-443): bisel de varios segmentos en todas las aristas.
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=offset, segments=segments, affect="EDGES", profile=0.5, clamp_overlap=True)
    return bm


def nexus_cell(root, mat, rng):
    # Célula del Nexo (sesión 58, D-502): la pila azul de las herramientas, de pie. Cuerpo hexagonal (a propósito,
    # D-505) con los cantos suavizados, franja clara que brilla, tapas de metal oscuro redondeadas y borne de cobre.
    a = math.radians(30)
    finish("ncell_body", _soft(prism(6, 0.045, 0.045, -0.058, 0.058, a), 0.009, 2), CELL, root, mat)
    finish("ncell_band", _soft(prism(6, 0.0475, 0.0475, -0.014, 0.014, a), 0.004, 1), CELL_LIGHT, root, mat)
    for s in (-1, 1):
        z0, z1 = s * 0.056, s * 0.076
        cap = prism(10, 0.040, 0.033, min(z0, z1), max(z0, z1)) if s > 0 else prism(10, 0.033, 0.040, min(z0, z1), max(z0, z1))
        finish("ncell_cap_%d" % (s + 1), _soft(cap, 0.005, 1), IRON_DARK, root, mat)
    finish("ncell_pole", _soft(prism(8, 0.013, 0.011, 0.074, 0.09), 0.003, 1), COPPER, root, mat)
    # Hexágono de la colonia estampado en la franja (cara que mira a la cámara del icono)
    mark = prism(6, 0.009, 0.009, 0.0, 0.003, a)
    fa = math.radians(-60)  # cara plana del hexágono hacia -Y girada 60°: la que ve el icono (vista 0,55, -1)
    n = Vector((math.cos(fa), math.sin(fa), 0.0))
    q = n.to_track_quat("Z", "Y").to_matrix().to_4x4()
    r_face = 0.0475 * math.cos(math.radians(30))
    finish("ncell_mark", place(mark, n * r_face, q), CELL_DEEP, root, mat)


def clear_previous(ids=None):
    for item_id in (ITEMS if ids is None else ids):
        root = bpy.data.objects.get("item_" + item_id)
        if root is None:
            continue
        for obj in list(root.children_recursive) + [root]:
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if data is not None and data.users == 0:
                bpy.data.meshes.remove(data)


def build(only=None):
    # `only`: ids de los ítems que rehacer (sesión 48); el resto de items.blend no se toca. Sin lista, rehace todos.
    ids = [i for i in ITEMS if only is None or i in only]
    clear_previous(ids)
    mat = get_material()
    for i, item_id in enumerate(ITEMS):
        if item_id not in ids:
            continue
        root = bpy.data.objects.new("item_" + item_id, None)
        root.empty_display_type = "PLAIN_AXES"
        root.empty_display_size = 0.05
        bpy.context.collection.objects.link(root)
        root.location = (i * ITEM_SPACING, 0.0, 0.0)
        globals()[item_id](root, mat, random.Random(17 + i))
    tris = 0
    for item_id in ids:
        root = bpy.data.objects["item_" + item_id]
        n = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in root.children if c.type == "MESH")
        tris += n
        print("%-14s %4d triángulos" % (item_id, n))
    print("total", tris)


build(globals().get("ONLY"))   # ONLY = [ids] rehace solo esos ítems (sesión 48)
