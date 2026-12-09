# Vida del fondo del mar (sesión 38, hoja `Fondo-del-mar.md`). Todo es decorado: no se recoge ni choca.
# Primera tanda (paso 4 de la hoja):
#   - seagrass_N: mata de hierba marina de 0,35–0,6 m: 7–9 briznas planas y facetadas que suben y se arquean, en verde
#     azulado de esmalte con alguna verde, y un pie de musgo oscuro. Las briznas son láminas de UNA cara (muchas copias
#     en el fondo): el shader del fondo (`seabed_plants.gdshader`) las dibuja por las dos caras.
#   - shell_spiral: caracola de anillos hexagonales que se estrechan y giran en espiral, tumbada en la arena.
#   - shell_fan: concha de abanico (vieira) con 7 costillas y las dos orejitas de la bisagra.
#   - shell_half: almeja cerrada (dos valvas juntas, una abombada encima y otra más clara debajo). Sesión 39: antes abierta con perla.
#     Sesión 46 (César: «un poco más grande, con más forma de concha o algún detalle que la haga parecer cosechable»): 12 cm
#     en lugar de 8, ocho costillas radiales en cada valva, borde de la bisagra recto y la valva de abajo asomando como un
#     labio claro (~160 triángulos).
#   - starfish: estrella de SEIS brazos (el hexágono del emblema y del panal), con el lomo de cada brazo marcado.
# Segunda tanda:
#   - kelp_N: alga larga de 1,2–2,2 m: tallo curvo de paja, 8–11 hojas alargadas (láminas de una cara) y un flotador
#     hexagonal cerca de la punta. Va junto a las rocas, frente a los acantilados.
#   - gorgonian_N: gorgonia (abanico de mar) de 0,28–0,4 m: red de ramas en tubo que se dividen en dos una y otra vez, en un
#     abanico vertical que se tuerce un poco fuera de su plano, sobre un tronquito, con otro abanico más pequeño girado.
#     César: la primera versión (lámina maciza) parecía una hoja caída, y la segunda (cintas planas), un dibujo en 2D.
#   - rock_tuft: mechón pequeño (8–12 cm) para poner encima de las piedras sumergidas.
#   - turf_N (sesión 46, César: «otra textura parecida al césped, más pequeña pero que cubra más espacio»): mechón muy bajo
#     (9–13 cm) de 12–14 briznas finas de 3 triángulos, en verde de césped con alguna verde azulada, para tapizar los claros
#     entre las matas de hierba marina. Barato (unos 40 triángulos) porque se pone a miles.
# Tercera tanda:
#   - fish_N: pececillo de juguete de 20 cm: cuerpo facetado de sección hexagonal, cola en V y aleta dorsal. Mira a +X
#     (Godot lo hace nadar en círculos desde el shader `seabed_fish.gdshader`, con la cola hacia -X).
# Convenciones (como `plants_blockout.py`): origen de cada pieza en su centro, a ras de suelo; cada pieza bajo su vacío;
# todo con la paleta compartida (paleta B, filas 2, 12, 13, 14 y 15).
#
# Uso: con art/props/seabed.blend abierto, Editor de texto → abrir → Alt+P (o exec). Borra y rehace todas las piezas.
# Exportar: export_hierarchy("seabed", "//../../assets/models/props/seabed.glb") (export_glb.py).
# Dónde tocar: PIECES (variantes, semillas y medidas), los colores de arriba y las funciones de cada familia.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

# Colores (fila, columna) de la paleta B. Esmaltes (fila 14): 0 blanco, 1 amarillo, 2 rojo, 3 azul, 4 verde azulado,
# 5 morado, 6 magenta, 7 azul noche. Quitina lacada (fila 12): rojos y granates. Musgos secos (fila 15).
GRASS_TEAL = (14, 4)
GRASS_GREEN = (2, 3)
GRASS_FOOT = (15, 5)
BONE = (14, 0)
CORAL = (12, 0)
CORAL_DARK = (12, 1)
SHELL_YELLOW = (14, 1)
SHELL_RED = (14, 2)
STAR_RED = (14, 2)
STAR_MAGENTA = (14, 6)
KELP_STALK = (13, 3)
KELP_FLOAT = (13, 2)
KELP_PURPLE = (14, 5)
FAN_YELLOW = (14, 1)
FAN_MAGENTA = (14, 6)
FAN_RED = (14, 2)

ROOT = "seabed"
SPACING = 0.8

# (nombre, familia, semilla, medida, extra)
PIECES = [
    ("seagrass_0", "seagrass", 3, 0.35, 7),
    ("seagrass_1", "seagrass", 8, 0.48, 8),
    ("seagrass_2", "seagrass", 14, 0.6, 9),
    ("shell_spiral", "spiral", 21, 0.11, BONE),
    ("shell_fan", "fan", 27, 0.09, SHELL_YELLOW),
    ("shell_half", "clam", 33, 0.12, CORAL),
    ("starfish", "star", 41, 0.1, STAR_RED),
    ("kelp_0", "kelp", 51, 1.3, KELP_PURPLE),
    ("kelp_1", "kelp", 57, 2.1, GRASS_TEAL),
    ("gorgonian_0", "gorgonian", 61, 0.28, FAN_YELLOW),
    ("gorgonian_1", "gorgonian", 66, 0.34, FAN_MAGENTA),
    ("gorgonian_2", "gorgonian", 72, 0.4, FAN_RED),
    ("rock_tuft", "tuft", 81, 0.1, None),
    ("turf_0", "turf", 101, 0.09, 12),
    ("turf_1", "turf", 107, 0.13, 14),
    ("fish_0", "fish", 91, 0.2, ((4, 1), (14, 1))),
    ("fish_1", "fish", 95, 0.2, ((14, 3), (14, 0))),
]


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_palette():
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load(SURFACE, check_existing=True)
    surface.colorspace_settings.name = "Non-Color"
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    stex = nt.nodes.new("ShaderNodeTexImage")
    stex.image = surface
    stex.interpolation = "Closest"
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(stex.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], bsdf.inputs["Metallic"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def finish(name, bm, parent, material, color, smooth=False):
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
        p.use_smooth = smooth
    return obj


def empty(name, parent=None, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.1
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def join(bms):
    out = bmesh.new()
    for bm in bms:
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        bm.free()
        out.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    return out


def closed(bm):
    # Normales hacia fuera en las piezas cerradas (las láminas de una cara se dejan como se crearon).
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


# --- Hierba marina ---

def blade(rng, height, foot_radius):
    # Brizna plana de una cara: sube, se arquea hacia fuera y se estrecha hasta la punta, con un giro suave sobre sí
    # misma (así coge la luz a tramos). 4 tramos y la punta: 7 triángulos.
    a = rng.uniform(0, math.tau)
    out = Vector((math.cos(a), math.sin(a), 0.0))
    foot = out * rng.uniform(0.0, foot_radius)
    h = height * rng.uniform(0.7, 1.0)
    reach = h * rng.uniform(0.15, 0.45)
    width = rng.uniform(0.018, 0.026) * (height / 0.45) ** 0.5
    twist = rng.uniform(-0.6, 0.6)
    bm = bmesh.new()
    rows = []
    for k in range(5):
        t = k / 4
        center = foot + out * reach * t * t + Vector((0, 0, h * t))
        # La cara mira hacia fuera, girando un poco a lo largo de la brizna.
        side_angle = a + math.pi * 0.5 + twist * t
        side = Vector((math.cos(side_angle), math.sin(side_angle), 0.0))
        w = width * (1.0 - t * 0.55) if k < 4 else 0.0
        if k < 4:
            rows.append((bm.verts.new(center - side * w), bm.verts.new(center + side * w)))
        else:
            rows.append((bm.verts.new(center),))
    for (l0, r0), nxt in zip(rows[:-1], rows[1:]):
        if len(nxt) == 2:
            bm.faces.new((l0, r0, nxt[1], nxt[0]))
        else:
            bm.faces.new((l0, r0, nxt[0]))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    return bm


def seagrass(name, root, mat, rng, height, count):
    teal, green = [], []
    for i in range(count):
        (green if rng.random() < 0.25 else teal).append(blade(rng, height, 0.05))
    foot = bmesh.new()
    bmesh.ops.create_cone(foot, cap_ends=True, segments=6, radius1=0.055, radius2=0.03, depth=0.04)
    bmesh.ops.translate(foot, vec=(0, 0, 0.005), verts=foot.verts)
    bmesh.ops.delete(foot, geom=[f for f in foot.faces if f.normal.z < -0.9], context="FACES")   # sin tapa de abajo
    finish(name + "_teal", join(teal), root, mat, GRASS_TEAL)
    if green:
        finish(name + "_green", join(green), root, mat, GRASS_GREEN)
    finish(name + "_foot", foot, root, mat, GRASS_FOOT)


def turf_blade(rng, height, foot_radius):
    # Brizna corta de una cara con solo 3 triángulos: un tramo cuadrado, un tramo hasta la punta y la punta. Sube y se
    # arquea un poco hacia fuera (como `blade`, pero más barata: el césped marino se reparte a miles).
    a = rng.uniform(0, math.tau)
    out = Vector((math.cos(a), math.sin(a), 0.0))
    foot = out * rng.uniform(0.0, foot_radius)
    h = height * rng.uniform(0.65, 1.0)
    reach = h * rng.uniform(0.3, 0.7)
    width = rng.uniform(0.0075, 0.0115)
    side_angle = a + math.pi * 0.5 + rng.uniform(-0.5, 0.5)
    side = Vector((math.cos(side_angle), math.sin(side_angle), 0.0))
    bm = bmesh.new()
    base = foot
    mid = foot + out * reach * 0.3 + Vector((0, 0, h * 0.55))
    tip = foot + out * reach + Vector((0, 0, h))
    l0, r0 = bm.verts.new(base - side * width), bm.verts.new(base + side * width)
    l1, r1 = bm.verts.new(mid - side * width * 0.55), bm.verts.new(mid + side * width * 0.55)
    top = bm.verts.new(tip)
    bm.faces.new((l0, r0, r1, l1))
    bm.faces.new((l1, r1, top))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    return bm


def turf(name, root, mat, rng, height, count):
    # Mechón de césped marino: sin pie de musgo (a ras de arena) y con la mayoría de briznas en verde de césped.
    green, teal = [], []
    for i in range(count):
        (teal if rng.random() < 0.3 else green).append(turf_blade(rng, height, 0.045))
    finish(name + "_green", join(green), root, mat, GRASS_GREEN)
    if teal:
        finish(name + "_teal", join(teal), root, mat, GRASS_TEAL)


# --- Conchas y estrella ---

def spiral(name, root, mat, rng, size, color):
    # Caracola de vueltas escalonadas: cada vuelta es un anillo hexagonal con su «hombro» (más ancho) y su cuello (más
    # estrecho), como tuercas apiladas que se estrechan hasta la punta. Las vueltas alternan dos colores. Boca abierta
    # y algo ensanchada en la primera vuelta. Tumbada en la arena.
    whorls = 5
    rings = []   # (radio, altura, giro)
    z = 0.0
    for k in range(whorls):
        t = k / whorls
        r = size * 0.36 * (1.0 - t) ** 0.9
        h = size * 0.22 * (1.0 - t * 0.5)
        spin = k * 0.5
        rings.append((r, z, spin))                  # hombro
        rings.append((r * 0.74, z + h, spin + 0.25))   # cuello
        z += h
    bands = [bmesh.new(), bmesh.new()]
    for k in range(len(rings) - 1):
        bm = bands[(k // 2) % 2]
        (r0, z0, s0), (r1, z1, s1) = rings[k], rings[k + 1]
        a = [bm.verts.new(Vector((math.cos(s0 + math.tau * j / 6) * r0, math.sin(s0 + math.tau * j / 6) * r0, z0)))
             for j in range(6)]
        b = [bm.verts.new(Vector((math.cos(s1 + math.tau * j / 6) * r1, math.sin(s1 + math.tau * j / 6) * r1, z1)))
             for j in range(6)]
        for j in range(6):
            bm.faces.new((a[j], a[(j + 1) % 6], b[(j + 1) % 6], b[j]))
    # Punta.
    last_r, last_z, last_s = rings[-1]
    bm = bands[((len(rings) - 1) // 2) % 2]
    ring = [bm.verts.new(Vector((math.cos(last_s + math.tau * j / 6) * last_r,
                                 math.sin(last_s + math.tau * j / 6) * last_r, last_z))) for j in range(6)]
    tip = bm.verts.new(Vector((0, 0, last_z + size * 0.16)))
    for j in range(6):
        bm.faces.new((ring[j], ring[(j + 1) % 6], tip))
    # Boca: un cuenco hundido en la base, con el labio un poco hacia fuera.
    r0, z0, s0 = rings[0]
    mouth_bm = bands[0]
    lip = [mouth_bm.verts.new(Vector((math.cos(s0 + math.tau * j / 6) * r0, math.sin(s0 + math.tau * j / 6) * r0, z0)))
           for j in range(6)]
    hollow = mouth_bm.verts.new(Vector((0, 0, size * 0.12)))
    for j in range(6):
        mouth_bm.faces.new((lip[(j + 1) % 6], lip[j], hollow))
    spin = Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z")
    tilt = Matrix.Rotation(math.radians(72), 3, "Y")
    pieces = []
    for bm in bands:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=tilt)
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=spin)
        pieces.append(bm)
    # Apoyada en el suelo y centrada en su huella (las dos bandas juntas).
    all_verts = [v.co for bm in pieces for v in bm.verts]
    low = min(c.z for c in all_verts)
    cx = sum(c.x for c in all_verts) / len(all_verts)
    cy = sum(c.y for c in all_verts) / len(all_verts)
    for bm in pieces:
        bmesh.ops.translate(bm, vec=(-cx, -cy, -low - size * 0.03), verts=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(name + "_bands_a", pieces[0], root, mat, color)
    finish(name + "_bands_b", pieces[1], root, mat, CORAL)


def fan(name, root, mat, rng, size, color):
    # Vieira: abanico de 7 costillas desde la bisagra, con el borde en zigzag (costilla arriba, surco abajo) y la
    # cúpula un poco levantada. Dos orejitas en la bisagra. Sin cara de abajo (va apoyada).
    bm = bmesh.new()
    hinge = Vector((0, -size * 0.45, 0.004))
    ribs = 7
    spread = math.radians(140)
    rim, mid = [], []
    steps = ribs * 2
    for k in range(steps + 1):
        a = -spread / 2 + spread * k / steps
        d = Vector((math.sin(a), math.cos(a), 0.0))
        ridge = 1.0 if k % 2 == 1 else 0.0
        rim.append(bm.verts.new(hinge + d * size + Vector((0, 0, 0.004 + ridge * size * 0.06))))
        mid.append(bm.verts.new(hinge + d * size * 0.55 + Vector((0, 0, size * 0.22 + ridge * size * 0.05))))
    top = bm.verts.new(hinge + Vector((0, size * 0.12, size * 0.16)))
    for k in range(steps):
        bm.faces.new((mid[k], mid[k + 1], rim[k + 1], rim[k]))
        bm.faces.new((top, mid[k + 1], mid[k]))
    # Cierre a ras de suelo por los lados.
    h = bm.verts.new(hinge)
    bm.faces.new((h, mid[0], top))
    bm.faces.new((h, top, mid[-1]))
    bm.faces.new((h, rim[0], mid[0]))
    bm.faces.new((h, mid[-1], rim[-1]))
    for sign in (-1, 1):
        e = [bm.verts.new(hinge + Vector((sign * x, y, z))) for x, y, z in
             ((0.0, 0.0, 0.0), (size * 0.28, -size * 0.02, 0.0), (size * 0.24, size * 0.12, size * 0.05),
              (size * 0.05, size * 0.14, size * 0.1))]
        bm.faces.new(e if sign > 0 else list(reversed(e)))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
    finish(name, bm, root, mat, color)


def valve(size, squash):
    # Media concha: media esfera facetada (6 lados, 3 alturas) aplastada, abierta por abajo.
    bm = bmesh.new()
    rings = []
    for k in range(3):
        a = (k / 3) * math.pi * 0.5
        r = math.cos(a) * size
        z = math.sin(a) * size * squash
        rings.append([bm.verts.new(Vector((math.cos(math.tau * j / 6) * r, math.sin(math.tau * j / 6) * r * 0.82, z)))
                      for j in range(6)])
    for a, b in zip(rings, rings[1:]):
        for j in range(6):
            bm.faces.new((a[j], a[(j + 1) % 6], b[(j + 1) % 6], b[j]))
    top = bm.verts.new(Vector((0, 0, size * squash)))
    for j in range(6):
        bm.faces.new((rings[-1][j], rings[-1][(j + 1) % 6], top))
    return bm


def ribbed_valve(size, squash, ribs=8, depth=0.2, hinge=-0.55):
    # Valva con costillas (sesión 46): tres anillos de 2 × ribs vértices con cresta y valle alternos (el surco se
    # difumina hacia la cima) y un punto arriba. La parte de atrás (y < 0) se recorta recta: es la bisagra. Abierta por abajo.
    n = ribs * 2
    bm = bmesh.new()
    rings = []
    for k in range(3):
        a = (k / 3) * math.pi * 0.5
        r = math.cos(a) * size
        z = math.sin(a) * size * squash
        groove = depth * (1.0 - k * 0.3)
        ring = []
        for j in range(n):
            ang = math.tau * j / n
            g = 1.0 - groove if j % 2 else 1.0
            x = math.cos(ang) * r * g
            y = max(math.sin(ang) * r * g * 0.84, hinge * r)
            ring.append(bm.verts.new(Vector((x, y, z))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j]))
    top = bm.verts.new(Vector((0, 0, size * squash)))
    for j in range(n):
        bm.faces.new((rings[-1][j], rings[-1][(j + 1) % n], top))
    return bm


def clam(name, root, mat, rng, size, color):
    # Almeja CERRADA (sesión 39, César: abierta y con perla no convencía): dos valvas juntas. La de arriba, abombada y un
    # poco más grande; la de abajo, más plana y de otro tono, asoma como un borde claro. Sin perla. Apoyada en la arena.
    # Sesión 46: con costillas radiales y la bisagra recta (`ribbed_valve`), para que se lea como concha cosechable.
    lower = ribbed_valve(size * 1.0, 0.3, depth=0.14)
    bmesh.ops.scale(lower, vec=(1, 1, -1), verts=lower.verts)          # cuenco hacia arriba
    bmesh.ops.reverse_faces(lower, faces=lower.faces)
    bmesh.ops.translate(lower, vec=(0, 0, size * 0.3), verts=lower.verts)
    upper = ribbed_valve(size * 1.04, 0.5)
    bmesh.ops.translate(upper, vec=(0, 0, size * 0.3), verts=upper.verts)
    spin = Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z")
    for bm in (upper, lower):
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=spin)
    finish(name + "_shells", upper, root, mat, color)
    finish(name + "_base", lower, root, mat, BONE)


def star(name, root, mat, rng, size, color):
    # Estrella de seis brazos: contorno de 6 puntas y 6 entrantes a ras de suelo, el centro levantado y un lomo por brazo.
    bm = bmesh.new()
    start = rng.uniform(0, math.tau)
    center = bm.verts.new(Vector((0, 0, size * 0.32)))
    tips, valleys, ridges = [], [], []
    for k in range(6):
        a = start + math.tau * k / 6
        b = a + math.tau / 12
        bend = rng.uniform(-0.15, 0.15)   # los brazos, un poco torcidos
        d = Vector((math.cos(a + bend), math.sin(a + bend), 0.0))
        tips.append(bm.verts.new(d * size + Vector((0, 0, size * 0.03))))
        ridges.append(bm.verts.new(d * size * 0.5 + Vector((0, 0, size * 0.24))))
        valleys.append(bm.verts.new(Vector((math.cos(b), math.sin(b), 0.0)) * size * 0.42))
    for k in range(6):
        v_prev = valleys[k - 1]
        v_next = valleys[k]
        bm.faces.new((center, v_prev, ridges[k]))
        bm.faces.new((center, ridges[k], v_next))
        bm.faces.new((v_prev, tips[k], ridges[k]))
        bm.faces.new((ridges[k], tips[k], v_next))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Si alguna normal quedó hacia abajo (sin cara de abajo no hay «fuera»), se da la vuelta.
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    finish(name, bm, root, mat, color)


# --- Algas ---

def tube(points, r0, r1, sides=4):
    # Tubo por una lista de puntos, de radio r0 a r1 (tallos). Cerrado en la punta; sin tapa abajo (va en el suelo).
    bm = bmesh.new()
    rings = []
    n = len(points)
    for i, p in enumerate(points):
        p = Vector(p)
        d = (Vector(points[min(i + 1, n - 1)]) - Vector(points[max(i - 1, 0)])).normalized()
        side = d.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        r = r0 + (r1 - r0) * i / (n - 1)
        rings.append([bm.verts.new(p + (side * math.cos(math.tau * k / sides) + up * math.sin(math.tau * k / sides)) * r)
                      for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[-1])
    return closed(bm)


def lamina(base, direction, length, width, lift, cup=0.0):
    # Hoja ancha de una cara: base, dos lados redondeados y punta (6 triángulos); `cup` la curva un poco hacia arriba
    # por los lados, como una cuchara.
    d = Vector(direction).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    rise = Vector((0, 0, 1))
    base = Vector(base)
    bm = bmesh.new()
    pts = [base]
    for t, w in ((0.3, 0.8), (0.65, 1.0)):
        center = base + d * length * t + rise * lift * t
        pts.append(center + side * width * w + rise * cup * width)
    tip = base + d * length + rise * lift
    pts.append(tip)
    for t, w in ((0.65, 1.0), (0.3, 0.8)):
        center = base + d * length * t + rise * lift * t
        pts.append(center - side * width * w + rise * cup * width)
    verts = [bm.verts.new(p) for p in pts]
    mid = bm.verts.new(base + d * length * 0.5 + rise * lift * 0.5)
    for k in range(len(verts)):
        bm.faces.new((verts[k], verts[(k + 1) % len(verts)], mid))
    return bm


def kelp(name, root, mat, rng, height, color):
    # Alga larga: tallo que sube haciendo una S suave, hojas alternas que salen hacia arriba y un flotador hexagonal.
    lean = rng.uniform(0, math.tau)
    out = Vector((math.cos(lean), math.sin(lean), 0.0))
    side_dir = Vector((-out.y, out.x, 0.0))
    points = []
    for k in range(7):
        t = k / 6
        wave = math.sin(t * math.pi * 1.5) * height * 0.06
        points.append(out * height * 0.18 * t * t + side_dir * wave + Vector((0, 0, height * t)))
    stalk = tube(points, 0.016, 0.008, 4)
    leaves = []
    count = rng.randint(8, 11)
    for i in range(count):
        t = 0.12 + 0.83 * i / (count - 1)
        k = t * 6
        a = int(k)
        f = k - a
        at = Vector(points[a]).lerp(Vector(points[min(a + 1, 6)]), f)
        turn = rng.uniform(0, math.tau) if i == 0 else turn + math.pi * rng.uniform(0.7, 1.1)
        d = Vector((math.cos(turn), math.sin(turn), 0.0))
        leaves.append(lamina(at, d, height * rng.uniform(0.24, 0.34) * (1.1 - t * 0.4), height * 0.04, height * 0.16, 0.25))
    float_bm = bmesh.new()
    bmesh.ops.create_cone(float_bm, cap_ends=True, segments=6, radius1=height * 0.025, radius2=height * 0.018,
                          depth=height * 0.05)
    bmesh.ops.translate(float_bm, vec=Vector(points[5]).lerp(Vector(points[6]), 0.5), verts=float_bm.verts)
    finish(name + "_stalk", stalk, root, mat, KELP_STALK)
    finish(name + "_leaves", join(leaves), root, mat, color)
    finish(name + "_float", closed(float_bm), root, mat, KELP_FLOAT)


def fan_branches(base, heading, height, levels, rng):
    # Abanico de ramas: desde la base, cada rama se divide en dos, una y otra vez (`levels` niveles), abriéndose sobre todo
    # dentro de un plano vertical pero torciéndose un poco fuera de él (volumen al rodearla, César: plana parecía un dibujo).
    # Cada rama es un tubo de 3 caras, más fino cuanto más arriba.
    h = Vector((math.cos(heading), math.sin(heading), 0.0))
    n = h.cross(Vector((0, 0, 1)))
    bm = bmesh.new()

    def ring(center, direction, radius):
        side = direction.cross(n)
        if side.length < 1e-4:
            side = h.copy()
        side.normalize()
        up = side.cross(direction).normalized()
        return [bm.verts.new(center + (side * math.cos(math.tau * k / 3) + up * math.sin(math.tau * k / 3)) * radius)
                for k in range(3)]

    def branch(start, direction, length, radius, level):
        end_point = start + direction * length
        r1 = max(radius * 0.72, height * 0.006)
        a = ring(start, direction, radius)
        b = ring(end_point, direction, r1)
        for k in range(3):
            bm.faces.new((a[k], a[(k + 1) % 3], b[(k + 1) % 3], b[k]))
        if level + 1 >= levels:
            bm.faces.new(b)   # punta cerrada
            return
        spread = rng.uniform(0.32, 0.55)
        for sign in (-1, 1):
            d = Matrix.Rotation(sign * spread + rng.uniform(-0.1, 0.1), 3, n) @ direction
            d = Matrix.Rotation(rng.uniform(-0.28, 0.28), 3, h) @ d   # fuera del plano
            if d.z < 0.25:   # sin pasar de unos 75° desde la vertical
                d.z = 0.25
            branch(end_point, d.normalized(), length * rng.uniform(0.74, 0.86), r1, level + 1)

    first = (Matrix.Rotation(rng.uniform(-0.1, 0.1), 3, n) @ Vector((0, 0, 1))).normalized()
    branch(Vector(base), first, height * 0.22, height * 0.03, 0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def gorgonian(name, root, mat, rng, height, color):
    # Gorgonia (abanico de mar): tronquito corto, un abanico grande y otro más pequeño girado al lado.
    trunk_top = Vector((0, 0, height * 0.12))
    heading = rng.uniform(0, math.tau)
    fans = [fan_branches(trunk_top, heading, height * 0.88, 6, rng)]
    side = heading + math.radians(rng.choice((-1, 1)) * rng.uniform(40, 60))
    fans.append(fan_branches(trunk_top + Vector((0, 0, -height * 0.04)), side, height * 0.6, 5, rng))
    trunk = tube([(0, 0, 0), (0, 0, height * 0.06), trunk_top], 0.014, 0.01, 4)
    finish(name + "_fan", join(fans), root, mat, color)
    finish(name + "_trunk", trunk, root, mat, (12, 2))


def tuft(name, root, mat, rng, height, _extra):
    # Mechón para las piedras: 5 briznas cortas y un pie de musgo pequeño.
    blades = [blade(rng, height, 0.02) for i in range(5)]
    foot = bmesh.new()
    bmesh.ops.create_cone(foot, cap_ends=True, segments=6, radius1=0.03, radius2=0.015, depth=0.02)
    bmesh.ops.delete(foot, geom=[f for f in foot.faces if f.normal.z < -0.9], context="FACES")
    finish(name + "_blades", join(blades), root, mat, GRASS_TEAL)
    finish(name + "_foot", foot, root, mat, GRASS_FOOT)


# --- Peces ---

def fish(name, root, mat, rng, length, colors):
    # Cuerpo: anillos hexagonales a lo largo de X, más altos que anchos (como un pez), de la boca a la base de la cola. Cola: dos triángulos en V. Aleta dorsal: un triángulo encima. Origen en el centro.
    body_color, fin_color = colors
    L = length
    rings = [(0.42, 0.10, 0.13), (0.22, 0.17, 0.22), (0.0, 0.16, 0.21), (-0.2, 0.1, 0.14), (-0.33, 0.035, 0.05)]
    bm = bmesh.new()
    loops = []
    for x, half_w, half_h in rings:
        loops.append([bm.verts.new(Vector((x * L, math.cos(math.tau * k / 6 + math.pi / 6) * half_w * L,
                                           math.sin(math.tau * k / 6 + math.pi / 6) * half_h * L))) for k in range(6)])
    nose = bm.verts.new(Vector((0.5 * L, 0, -0.01 * L)))
    for k in range(6):
        bm.faces.new((loops[0][(k + 1) % 6], loops[0][k], nose))
    for a, b in zip(loops, loops[1:]):
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    bm.faces.new(list(reversed(loops[-1])))
    closed(bm)
    fins = bmesh.new()
    base = Vector((-0.33 * L, 0, 0))
    for sign in (1, -1):   # cola en V: lóbulo de arriba y de abajo
        tip_a = Vector((-0.55 * L, 0, sign * 0.2 * L))
        notch = Vector((-0.46 * L, 0, sign * 0.03 * L))
        fins.faces.new([fins.verts.new(p) for p in (base, tip_a, notch)])
    dorsal = [Vector((0.12 * L, 0, 0.19 * L)), Vector((-0.12 * L, 0, 0.3 * L)), Vector((-0.16 * L, 0, 0.12 * L))]
    fins.faces.new([fins.verts.new(p) for p in dorsal])
    for sign in (1, -1):   # aletas de los lados, pequeñas
        side = [Vector((0.12 * L, sign * 0.15 * L, -0.06 * L)), Vector((-0.02 * L, sign * 0.28 * L, -0.12 * L)),
                Vector((0.0 * L, sign * 0.14 * L, -0.12 * L))]
        fins.faces.new([fins.verts.new(p) for p in side])
    finish(name + "_body", bm, root, mat, body_color)
    finish(name + "_fins", fins, root, mat, fin_color)


BUILDERS = {"seagrass": seagrass, "spiral": spiral, "fan": fan, "clam": clam, "star": star, "kelp": kelp,
            "gorgonian": gorgonian, "tuft": tuft, "turf": turf, "fish": fish}


def clear_previous():
    old = bpy.data.objects.get(ROOT)
    if old is not None:
        for obj in [old] + list(old.children_recursive):
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in [m for m in bpy.data.meshes if m.users == 0]:
        bpy.data.meshes.remove(mesh)


def build():
    clear_previous()
    mat = get_palette()
    root = empty(ROOT)
    for index, (name, family, seed, size, extra) in enumerate(PIECES):
        pivot = empty(name, root, ((index % 4) * SPACING, (index // 4) * SPACING, 0.0))
        BUILDERS[family](name, pivot, mat, random.Random(seed), size, extra)
    for name, *_ in PIECES:
        pivot = bpy.data.objects[name]
        tris = sum(len(p.vertices) - 2 for c in pivot.children_recursive if c.type == "MESH" for p in c.data.polygons)
        print(name, tris, "triángulos")


if __name__ == "__main__":
    build()
