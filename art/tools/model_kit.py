# Kit común de modelado de Formica (sesión 58, D-517). Lo que aprendimos repasando las máquinas, en un solo sitio:
# todo modelo NUEVO se hace con estas piezas y así nace con los cantos suaves, el material como en Godot y sin solapes.
# Los scripts antiguos llevan su propia copia de estas funciones; se pasan al kit cuando se toquen (no hace falta antes).
#
# Uso desde un *_blockout.py (con su .blend abierto en art/buildings, art/props o art/items):
#     import model_kit as kit
#     importlib.reload(kit)
#     mat = kit.get_material()
#     root = kit.empty("mi_modelo", (0, 0, 0), None, "PLAIN_AXES", 0.3)
#     kit.finish("cuerpo", kit.box((1, 1, 0.5), (0, 0, 0.25)), kit.METAL, root, mat, 0.02)
#     ...
#     kit.report("mi_modelo")          # triángulos, altura (≤ 2,80 m) y solapes, antes de exportar
#
# Reglas (Guía de arte, «Lista de comprobación de modelado»):
#  - Bisel en toda arista que dobla: 2 segmentos; si es de menos de 9 mm, 1 (finish lo decide solo).
#  - Piezas redondas: 12-16 lados; 24 si son grandes (ruedas, aros de más de 1 m). Hexágonos solo si son el motivo.
#  - Lo orgánico (copas, arbustos, piedras sueltas): sombreado suave (`organic=True`), no caras marcadas.
#  - Dos piezas nunca comparten una cara en el mismo plano: se separan 2-3 mm (también los fondos a ras de suelo).
#  - Altura máxima de un edificio: 2,80 m (cabe bajo un piso de 3 m con su forjado).

import bpy
import bmesh
import math
from mathutils import Matrix, Vector
from collections import defaultdict

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"
MAX_HEIGHT = 2.80
BEVEL_TWO_SEGMENTS = 0.009

# Colores más usados (fila, columna) de palette.png (make_palette.py tiene la lista completa)
WOOD_LIGHT, WOOD, WOOD_DARK = (0, 2), (0, 4), (0, 5)
STONE_LIGHT, STONE, STONE_DARK = (1, 1), (1, 3), (1, 5)
COPPER, COPPER_DARK = (3, 2), (3, 3)
ACCENT = (4, 2)                                   # naranja de franjas y bandas de las máquinas del Nexo
METAL_LIGHT, METAL, METAL_DARK, METAL_DEEP, METAL_BLACK = (5, 2), (5, 3), (5, 4), (5, 5), (5, 6)
AMBER = (6, 2)
GLASS, GLASS_DEEP = (7, 6), (7, 4)                # GLASS_DEEP: cristal azul con mucho reflejo (placa solar)
IRON, IRON_EDGE, IRON_DARK = (8, 4), (8, 1), (8, 6)


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    # Paleta con su mapa de superficie (R = metálico, G = rugosidad; D-105): en Blender se ve como en Godot.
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


def finish(name: str, bm: bmesh.types.BMesh, color, parent, material, bevel: float = 0.0, segments: int = 2,
           color2=None, color3=None, transform: Matrix = None, organic: bool = False):
    # Cierra una pieza: bisel (solo en aristas que doblan; 1 segmento si es < 9 mm), transformación, color de la paleta y
    # sombreado. `color2` / `color3`: color de las caras con material_index 1 / 2 (interior, tejado...).
    # `organic`: sombreado suave en toda la pieza (copas, arbustos, piedras), sin aristas marcadas.
    if bevel > 0.0:
        segments = 1 if bevel < BEVEL_TWO_SEGMENTS else max(segments, 2)
        edges = [e for e in bm.edges if not e.is_manifold or e.calc_face_angle(0.0) > 0.05]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, affect="EDGES", profile=0.5, clamp_overlap=True)
    if transform is not None:
        bmesh.ops.transform(bm, matrix=transform, verts=bm.verts)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        c = color
        if color2 is not None and f.material_index == 1:
            c = color2
        elif color3 is not None and f.material_index == 2:
            c = color3
        f.material_index = 0
        target = swatch_uv(*c)
        for loop in f.loops:
            loop[uv].uv = target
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
        mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


# --- Formas básicas (todas devuelven un BMesh para finish) ---

def box(size, center) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def prism(sides: int, r_bottom: float, r_top: float, z0: float, z1: float, x=0.0, y=0.0, angle: float = 0.0):
    # Prisma o tronco de n lados a lo largo de Z. Redondo: 12-16 lados (24 si es grande).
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


def ring(sides: int, r_in: float, r_out: float, z0: float, z1: float, x=0.0, y=0.0, angle: float = 0.0):
    # Aro hueco a lo largo de Z.
    bm = bmesh.new()
    loops = []
    for (r, z) in ((r_out, z0), (r_out, z1), (r_in, z1), (r_in, z0)):
        loops.append([bm.verts.new((x + r * math.cos(angle + 2 * math.pi * i / sides),
                                    y + r * math.sin(angle + 2 * math.pi * i / sides), z)) for i in range(sides)])
    for k in range(4):
        a, b = loops[k], loops[(k + 1) % 4]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def along(bm, axis: str, center) -> bmesh.types.BMesh:
    # Lleva una pieza hecha a lo largo de Z (prism, ring) para que su eje vaya por X o por Y, y la pone en `center`.
    if axis == "x":
        rot = Matrix.Rotation(math.radians(90), 4, "Y")
    elif axis == "y":
        rot = Matrix.Rotation(math.radians(-90), 4, "X")
    else:
        rot = Matrix.Identity(4)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ rot, verts=bm.verts)
    return bm


def strut(p0, p1, thick: float, sides: int = 8, thick_end: float = -1.0) -> bmesh.types.BMesh:
    # Barra redonda de p0 a p1 (con `thick_end`, cambia de grosor hacia p1).
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    r1 = (thick_end if thick_end > 0 else thick) / 2
    bm = prism(sides, thick / 2, r1, 0.0, d.length, angle=math.pi / sides)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def ball(center, r: float, subdiv: int = 1, squash=(1.0, 1.0, 1.0)) -> bmesh.types.BMesh:
    # Bola (articulaciones, nudos, luces). Con `organic=True` en finish se ve redonda con pocas caras.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    bmesh.ops.scale(bm, vec=squash, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def hex_rivet(center, normal, r: float = 0.016, depth: float = 0.02) -> bmesh.types.BMesh:
    bm = prism(6, r, r, -depth / 2, depth / 2)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(Vector(normal).normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ rot, verts=bm.verts)
    return bm


def flat_shape(outline, z0: float, z1: float) -> bmesh.types.BMesh:
    # Pieza plana: el contorno (lista de (x, y)) extruido de z0 a z1 (engranajes, chapas recortadas).
    bm = bmesh.new()
    low = [bm.verts.new((x, y, z0)) for (x, y) in outline]
    high = [bm.verts.new((x, y, z1)) for (x, y) in outline]
    bm.faces.new(list(reversed(low)))
    bm.faces.new(high)
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[i], low[j], high[j], high[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return bm


# --- Jerarquía ---

def empty(name: str, location, parent, kind: str = "SPHERE", size: float = 0.03):
    # `location` en coordenadas del mundo; el vacío cuelga de `parent` sin girar.
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = kind
    obj.empty_display_size = size
    obj.parent = parent
    origin = parent.matrix_world.translation if parent is not None else Vector()
    obj.location = Vector(location) - origin
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.update()
    return obj


def hang(objs, pivot) -> None:
    # Cuelga piezas de un pivote (lo que Godot anima) sin moverlas.
    bpy.context.view_layer.update()
    inverse = pivot.matrix_world.inverted()
    for obj in objs:
        obj.parent = pivot
        obj.matrix_parent_inverse = inverse


def clear_previous(root_name: str) -> None:
    root = bpy.data.objects.get(root_name)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


# --- Comprobaciones antes de exportar ---

def overlaps(root_name: str, tol: float = 0.002):
    # Caras paralelas a los ejes de piezas DISTINTAS en el mismo plano y mirando al mismo lado que se pisan (parpadean en
    # Godot). Devuelve (eje, posición, sentido, pieza a, pieza b). Incluye los fondos a ras de suelo.
    root = bpy.data.objects[root_name]
    faces = []
    for o in root.children_recursive:
        if o.type != "MESH":
            continue
        mw = o.matrix_world
        for p in o.data.polygons:
            n = (mw.to_3x3() @ p.normal).normalized()
            vs = [mw @ o.data.vertices[i].co for i in p.vertices]
            for ax in range(3):
                if abs(n[ax]) > 0.99:
                    lo = [min(v[k] for v in vs) for k in range(3)]
                    hi = [max(v[k] for v in vs) for k in range(3)]
                    faces.append((ax, round(vs[0][ax], 4), n[ax] > 0, lo, hi, o.name))
    groups = defaultdict(list)
    for f in faces:
        groups[(f[0], f[1], f[2])].append(f)
    found = set()
    for key, fs in groups.items():
        for i in range(len(fs)):
            for j in range(i + 1, len(fs)):
                a, b = fs[i], fs[j]
                if a[5] == b[5]:
                    continue
                if all(min(a[4][k], b[4][k]) - max(a[3][k], b[3][k]) > tol for k in range(3) if k != key[0]):
                    found.add(("xyz"[key[0]], key[1], "+" if key[2] else "-", min(a[5], b[5]), max(a[5], b[5])))
    return sorted(found)


def report(root_name: str, building: bool = True, ignore=("crest", "socket", "insulator")) -> None:
    # Resumen para antes de exportar: triángulos, altura (aviso si un edificio pasa de 2,80 m) y solapes.
    root = bpy.data.objects[root_name]
    meshes = [c for c in root.children_recursive if c.type == "MESH"]
    tris = sum(sum(len(p.vertices) - 2 for p in c.data.polygons) for c in meshes)
    top = max(((c.matrix_world @ v.co).z for c in meshes for v in c.data.vertices), default=0.0)
    print("%s: piezas %d, triángulos %d, altura %.2f m" % (root_name, len(meshes), tris, top))
    if building and top > MAX_HEIGHT + 1e-4:
        print("  AVISO: pasa de %.2f m (regla de altura)" % MAX_HEIGHT)
    bad = [f for f in overlaps(root_name) if not any(w in f[3] + f[4] for w in ignore)]
    print("  solapes:", bad if bad else "ninguno")
