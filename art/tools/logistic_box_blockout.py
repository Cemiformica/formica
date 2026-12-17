# Caja logística (B3.7, D-093), versión 3: CÁMARA DE HORMIGUERO de una pieza (César). 1×2.
# Como el almacén del extractor: abajo, una caja metálica rígida de la altura del marco de los puertos
# (0,62 m), sin patas, con base oscura, franja naranja y reborde; encima, el caparazón de hormiga (segmentos
# oscuros abombados con anillos naranjas) y las antenas con las luces de estado. Mirillas hundidas que se
# llenan. Sin emblema desde la sesión 47 (César).
# La caja es la PROPIA cámara (ya no hay túnel): ocupa las dos casillas y queda a ras de los dos puertos.
# Tiene NUEVE versiones (C2b: entrada detrás, a la derecha o a la izquierda de la casilla de atrás × salida
# recta, a la derecha o a la izquierda de la de delante) y Godot enseña solo la elegida con F. Las tres
# primeras son las de siempre, con la entrada detrás (los nodos conservan los nombres
# tunnel_straight / tunnel_right / tunnel_left, que ya usa el código): recta (caja entera, a ras del puerto
# norte) y derecha / izquierda (en la casilla de delante, la caja se retira del lado del puerto lateral
# hasta su cara trasera y se alarga hacia el norte hasta cubrirla: «mordisco», elección de César).
# Puertos (los pone Godot): entrada al SUR de la casilla de atrás; salida al NORTE, ESTE u OESTE de la
# casilla de delante. Nada entra en el borde de un puerto (marco: 0,265 m desde el borde).
# Convenciones: sin girar, la salida recta mira al NORTE (+Y en Blender). Origen en el centro de la
# huella, a ras de suelo. Huella: x ∈ [−0,5, 0,5], y ∈ [−1, 1]. Altura declarada 1.
#
# Nodos para Godot: tunnel_straight / tunnel_right / tunnel_left (versiones de la cámara: se enseña una),
# status_light_east / status_light_west (puntas de las antenas: verde con sitio, ámbar llena) y
# store_fill_pivot (lo que guarda en las mirillas de atrás) y store_fill_pivot_straight / _right / _left
# (el de las mirillas de delante de cada versión): Godot los escala en vertical y los pinta del color de lo
# que guarda.
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Si ya existe «logistic_box», lo borra y lo rehace.
# Dónde tocar: las medidas están arriba y en build(); cada pieza dice su color como (fila, columna).

import bpy
import bmesh
import importlib
import math
import os
import sys
from mathutils import Matrix, Vector

# Emblema de la colonia: pieza común en art/tools/crest.py (sin dejar __pycache__ en el proyecto).
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import crest
importlib.reload(crest)

PALETTE = 128
SWATCH = 8
ROOT = "logistic_box"
TEXTURE = "//../../assets/textures/palette.png"

WOOD, WOOD_DARK, WOOD_END = (0, 3), (0, 4), (0, 2)
METAL_LIGHT, METAL, METAL_DARK, METAL_DEEP = (5, 2), (5, 3), (5, 4), (5, 5)
GLASS = (7, 6)
ACCENT = (4, 2)
ORE = (3, 5)

HALF_X = 0.44                # semiancho de la caja = el del marco del puerto (0,88 desde la sesión 51; sesión 58,
                             # César: con 0,4 los puertos asomaban por los lados)
BODY_Z0, BODY_Z1 = 0.07, 0.62  # la caja, sobre su base; arriba, a la altura del marco del puerto
END_Y = 0.735                # cara trasera de los puertos norte y sur (1 − 0,265)
SIDE_X = 0.235               # cara trasera de un puerto lateral (0,5 − 0,265)
SIDE_Y0, SIDE_Y1 = 0.06, 0.94  # lo que ocupa a lo largo un puerto lateral (centro 0,5 ± 0,44; sesión 58, César: con
                               # 0,1 y 0,9, del puerto de 0,88 asomaba la parte de atrás)
BEND_Y = 0.5                 # centro de la casilla de delante (pivote de las versiones)
WIN_Y, WIN_Z, WIN_W, WIN_H = -0.38, 0.3, 0.34, 0.14   # mirillas en los costados de la casilla de atrás
FRONT_WIN_Y = 0.38           # y las de la casilla de delante (en cada versión, los costados sin puerto)


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    # Paleta con su mapa de superficie (brillo por familia de color, D-105): así en Blender los metales se ven como en
    # Godot (sesión 58). Se rehacen siempre los nodos.
    mat = bpy.data.materials.get("palette") or bpy.data.materials.new("palette")
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    surface = bpy.data.images.load("//../../assets/textures/palette_surface.png", check_existing=True)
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


def finish(name: str, bm: bmesh.types.BMesh, color, parent, material, bevel: float = 0.012, segments: int = 2):
    # Sesión 58 (César: muy geométrico; regla D-443): bisel redondeado de 2 segmentos; los muy pequeños (< 9 mm), de 1.
    if bevel < 0.009:
        segments = 1
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, affect="EDGES",
                        profile=0.5, clamp_overlap=True)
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
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return obj


def hang(obj, pivot, pivot_pos) -> None:
    # Cuelga `obj` de un vacío sin moverlo de sitio.
    obj.parent = pivot
    obj.matrix_parent_inverse = Matrix.Translation(Vector(pivot_pos)).inverted()


def hex_rivet(center, normal, r: float = 0.017, depth: float = 0.02, bm=None):
    # Remache o tornillo HEXAGONAL (guía de arte), orientado según la cara.
    target = bm if bm is not None else bmesh.new()
    n = Vector(normal).normalized()
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(n).to_matrix()
    c = Vector(center)
    low, high = [], []
    for i in range(6):
        a = 2.0 * math.pi * i / 6
        p = Vector((r * math.cos(a), r * math.sin(a), 0.0))
        low.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, -depth / 2)))))
        high.append(target.verts.new(c + rot @ (p + Vector((0.0, 0.0, depth / 2)))))
    faces = [target.faces.new(list(reversed(low))), target.faces.new(high)]
    for i in range(6):
        j = (i + 1) % 6
        faces.append(target.faces.new((low[i], low[j], high[j], high[i])))
    bmesh.ops.recalc_face_normals(target, faces=faces)
    return faces if bm is not None else target


def box(size, center) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def prism(sides: int, r_bottom: float, r_top: float, z0: float, z1: float, x=0.0, y=0.0,
          angle: float = 0.0) -> bmesh.types.BMesh:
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


def strut(p0, p1, thick: float, sides: int = 0) -> bmesh.types.BMesh:
    # Barra recta de p0 a p1 (caja, o prisma de `sides` lados).
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    if sides:
        bm = prism(sides, thick / 2, thick / 2, 0.0, d.length)
    else:
        bm = box((thick, thick, d.length), (0.0, 0.0, d.length / 2))
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def slab(points, z0: float, z1: float) -> bmesh.types.BMesh:
    # Extruye en Z un polígono (lista de (x, y) en sentido antihorario).
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, z0)) for (x, y) in points]
    top = [bm.verts.new((x, y, z1)) for (x, y) in points]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def empty(name: str, location, parent, kind: str = "SPHERE", size: float = 0.03):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = kind
    obj.empty_display_size = size
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def clear_previous() -> None:
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)



def arch_segment(x0: float, x1: float, half_y: float, z0: float, rise: float, sides: int = 14) -> bmesh.types.BMesh:
    # Sesión 58: 14 tramos (antes 6) para que el caparazón se vea redondo y no a facetas.
    # Segmento de tapa abombada: medio polígono (arco) en el plano YZ, extruido de x0 a x1.
    bm = bmesh.new()
    rings = []
    for x in (x0, x1):
        ring = []
        for i in range(sides + 1):
            a = math.pi * i / sides
            ring.append(bm.verts.new((x, half_y * math.cos(a), z0 + rise * math.sin(a))))
        rings.append(ring)
    for i in range(sides):
        bm.faces.new((rings[0][i], rings[0][i + 1], rings[1][i + 1], rings[1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def cut_recess(obj, size, center, color) -> None:
    # Hunde una caja en `obj` (booleana aplicada); las caras del hueco toman el color `color`.
    bm = box(size, center)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    cutter_mesh = bpy.data.meshes.new("recess_cutter")
    bm.to_mesh(cutter_mesh)
    bm.free()
    cutter = bpy.data.objects.new("recess_cutter", cutter_mesh)
    bpy.context.collection.objects.link(cutter)
    mod = obj.modifiers.new("recess", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    deps = bpy.context.evaluated_depsgraph_get()
    new_mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
    obj.modifiers.clear()
    old_mesh = obj.data
    obj.data = new_mesh
    bpy.data.meshes.remove(old_mesh)
    new_mesh.name = obj.name
    bpy.data.objects.remove(cutter, do_unlink=True)
    bpy.data.meshes.remove(cutter_mesh)
    for p in new_mesh.polygons:
        p.use_smooth = True
    new_mesh.set_sharp_from_angle(angle=math.radians(30))



def arch_segment_y(y0: float, y1: float, half_x: float, z0: float, rise: float, sides: int = 14) -> bmesh.types.BMesh:
    # Como arch_segment, pero el arco va en el plano XZ y se extruye a lo largo de Y.
    bm = arch_segment(y0, y1, half_x, z0, rise, sides)
    swap = Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    bmesh.ops.transform(bm, matrix=swap, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def outline(out: int, inn: int = 0):
    # Planta de la caja (antihoraria). out: salida 0 = recta (norte), 1 = derecha (este), −1 = izquierda (oeste).
    # inn: entrada 0 = detrás (sur), 1 = derecha (este), −1 = izquierda (oeste) (C2b, dibujo de César). Del lado
    # de un puerto lateral, la caja se retira hasta su cara trasera («mordisco») y, si no hay puerto en ese
    # extremo, se alarga hasta cubrirlo.
    y0 = -END_Y if inn == 0 else -SIDE_Y1
    y1 = END_Y if out == 0 else SIDE_Y1
    east = [(SIDE_X, y0), (SIDE_X, -SIDE_Y0), (HALF_X, -SIDE_Y0)] if inn == 1 else [(HALF_X, y0)]
    east += [(HALF_X, SIDE_Y0), (SIDE_X, SIDE_Y0), (SIDE_X, y1)] if out == 1 else [(HALF_X, y1)]
    west = [(-SIDE_X, y1), (-SIDE_X, SIDE_Y0), (-HALF_X, SIDE_Y0)] if out == -1 else [(-HALF_X, y1)]
    west += [(-HALF_X, -SIDE_Y0), (-SIDE_X, -SIDE_Y0), (-SIDE_X, y0)] if inn == -1 else [(-HALF_X, y0)]
    return east + west


def grow(points, d: float):
    # Agranda `d` una planta de lados rectos (ejes X e Y), esquinas entrantes incluidas.
    out = []
    n = len(points)
    for i in range(n):
        a, b, c = Vector(points[i - 1]), Vector(points[i]), Vector(points[(i + 1) % n])
        e0, e1 = (b - a).normalized(), (c - b).normalized()
        n0, n1 = Vector((e0.y, -e0.x)), Vector((e1.y, -e1.x))
        out.append(tuple(b + (n0 + n1) * d))
    return out


def grow_off_ports(points, d: float, port_d: float = -0.004):
    # Como `grow`, pero las paredes que tocan la cara trasera de un puerto (los extremos en ±END_Y y los mordiscos en
    # ±SIDE_X) se mueven `port_d` (un pelo hacia dentro) en vez de `d` (sesión 58, César: el zócalo asomaba por la esquina
    # redondeada de abajo del marco del puerto). La planta tiene esquinas en ángulo recto.
    n = len(points)

    def edge_d(a, b) -> float:
        if abs(a.y - b.y) < 1e-6 and abs(abs(a.y) - END_Y) < 1e-6:
            return port_d
        if abs(a.x - b.x) < 1e-6 and abs(abs(a.x) - SIDE_X) < 1e-6:
            return port_d
        return d

    out = []
    for i in range(n):
        a, b, c = Vector(points[i - 1]), Vector(points[i]), Vector(points[(i + 1) % n])
        e0, e1 = (b - a).normalized(), (c - b).normalized()
        n0, n1 = Vector((e0.y, -e0.x)), Vector((e1.y, -e1.x))
        out.append(tuple(b + n0 * edge_d(a, b) + n1 * edge_d(b, c)))
    return out


def shell(name: str, y0: float, y1: float, x0: float, x1: float, scale: float, root, mat, ring: bool = False):
    # Segmento de caparazón (o anillo naranja) sobre la caja entre x0 y x1.
    cx, half = (x0 + x1) / 2, (x1 - x0) / 2
    z = BODY_Z1 + 0.045
    if ring:
        bm = arch_segment_y(y0, y1, half + 0.035, z, 0.3 * scale + 0.025)
    else:
        bm = arch_segment_y(y0, y1, (half + 0.02) * (0.9 + 0.1 * scale), z, 0.3 * scale)
    bmesh.ops.translate(bm, vec=(cx, 0.0, 0.0), verts=bm.verts)
    return finish(name, bm, ACCENT if ring else METAL_DEEP, root, mat, 0.008 if ring else 0.015)


def window_parts(tag: str, sx: float, y: float, root, mat) -> list:
    # Marco (arriba y abajo), cristal y dos tornillos de una mirilla hundida.
    parts = []
    for k, dz in enumerate((WIN_H / 2 + 0.015, -WIN_H / 2 - 0.015)):
        parts.append(finish("window_frame_%s_%d" % (tag, k), box((0.02, WIN_W + 0.08, 0.03), (sx * (HALF_X + 0.005), y, WIN_Z + dz)),
                            METAL_DARK, root, mat, 0.004))
    # Lados del marco (sesión 58, César: que rodee toda la ventana). Algo más finos y bajos que los de arriba y abajo
    # para que ninguna cara coincida con ellos (parpadeos).
    for k, dy in enumerate((WIN_W / 2 + 0.03, -WIN_W / 2 - 0.03)):
        parts.append(finish("window_frame_%s_%d" % (tag, k + 2), box((0.018, 0.026, WIN_H + 0.05), (sx * (HALF_X + 0.005), y + dy, WIN_Z)),
                            METAL_DARK, root, mat, 0.004))
    # Sesión 58 (parpadeo): el cristal (opaco en Godot: es el fondo de la mirilla), delgado y al fondo; el relleno de
    # color que sube, 6 mm por delante y algo más pequeño, sin caras en común.
    parts.append(finish("store_window_" + tag, box((0.006, WIN_W, WIN_H), (sx * (HALF_X - 0.046), y, WIN_Z)), GLASS, root, mat, 0.0))
    for dy in (-0.25, 0.25):
        parts.append(finish("rivet_%s_%d" % (tag, dy > 0), hex_rivet((sx * (HALF_X + 0.004), y + dy, WIN_Z), (sx, 0, 0), r=0.016),
                            METAL_DEEP, root, mat, 0.0))
    return parts


def build_chamber(name: str, out: int, inn: int, root, mat):
    # Una versión de la cámara: planta con sus mordiscos, base, franja y reborde, mirillas y emblema en los
    # costados sin puerto, y el caparazón (más estrecho sobre un puerto lateral).
    objs = []
    pts = outline(out, inn)
    body = finish(name + "_body", slab(pts, BODY_Z0, BODY_Z1), METAL, root, mat, 0.02)
    objs.append(body)
    # Base, franja y reborde: sobresalen por los lados y se meten un poco en los marcos de los puertos.
    objs.append(finish(name + "_base", slab(grow_off_ports(pts, 0.02), 0.0, BODY_Z0 + 0.02), METAL_DEEP, root, mat, 0.012))
    objs.append(finish(name + "_band", slab(grow_off_ports(pts, 0.01), BODY_Z0 + 0.075, BODY_Z0 + 0.125), ACCENT, root, mat, 0.006))
    objs.append(finish(name + "_rim", slab(grow(pts, 0.02), BODY_Z1 - 0.005, BODY_Z1 + 0.045), METAL_DARK, root, mat, 0.014))
    # Mirillas en los costados SIN puerto: delante (César: en las dos en la recta) y detrás.
    front_sides = [sx for sx in (1.0, -1.0) if sx != out]
    back_sides = [sx for sx in (1.0, -1.0) if sx != inn]
    for sx in back_sides:
        cut_recess(body, (0.1, WIN_W, WIN_H), (sx * HALF_X, WIN_Y, WIN_Z), METAL_DEEP)
    for sx in front_sides:
        cut_recess(body, (0.1, WIN_W, WIN_H), (sx * HALF_X, FRONT_WIN_Y, WIN_Z), METAL_DEEP)
    suffix = name.split("_")[1]
    for row_y, sides, tag_row in ((FRONT_WIN_Y, front_sides, ""), (WIN_Y, back_sides, "back_")):
        fill_pos = Vector((0.0, row_y, WIN_Z - WIN_H / 2))
        fill = empty("store_fill_pivot_%s%s" % (tag_row, suffix), fill_pos, root, "ARROWS", 0.06)
        objs.append(fill)
        for sx in sides:
            tag = "%s%s_%s" % (tag_row, suffix, "e" if sx > 0 else "w")
            objs.extend(window_parts(tag, sx, row_y, root, mat))
            ore = finish("store_ore_" + tag, box((0.006, WIN_W - 0.01, WIN_H - 0.01), (sx * (HALF_X - 0.038), row_y, WIN_Z)), ORE, root, mat, 0.0)
            hang(ore, fill, fill_pos)
    # (Sin emblema en los costados: César, sesión 47.)
    # Caparazón: dos segmentos detrás y, delante, dos a todo lo ancho (salida recta) o uno; los que quedan
    # sobre un puerto lateral, más estrechos, para dejarlo libre. Anillos naranjas entre segmentos.
    narrow_out = (-HALF_X, SIDE_X) if out > 0 else (-SIDE_X, HALF_X)
    narrow_in = (-HALF_X, SIDE_X) if inn > 0 else (-SIDE_X, HALF_X)
    back_start = -END_Y - 0.02 if inn == 0 else -SIDE_Y1 - 0.02
    segs = [(back_start, -0.37, 0.8, True), (-0.33, 0.06, 1.0, True)]
    rings = [(-0.38, -0.32, True), (0.05, 0.11, False)]
    if out == 0:
        segs += [(0.1, 0.42, 1.0, False), (0.46, END_Y + 0.02, 0.75, False)]
        rings.append((0.41, 0.47, False))
    else:
        segs.append((0.1, SIDE_Y1 + 0.02, 0.85, False))
    for k, (y0, y1, scale, back) in enumerate(segs):
        x0, x1 = -HALF_X, HALF_X
        if back and inn != 0:
            x0, x1 = narrow_in
        elif not back and out != 0:
            x0, x1 = narrow_out
        objs.append(shell("%s_shell_%d" % (name, k), y0, y1, x0, x1, scale, root, mat))
    for k, (y0, y1, back) in enumerate(rings):
        x0, x1 = (narrow_in if back and inn != 0 else (-HALF_X, HALF_X))
        objs.append(shell("%s_ring_%d" % (name, k), y0, y1, x0, x1, 1.0, root, mat, ring=True))
    return objs


# Las 9 versiones (C2b): F en Godot las recorre en este orden; turn = entrada × 3 + salida. Las tres primeras
# conservan sus nombres de siempre (son las de antes, con la entrada detrás).
OUTS = (0, 1, -1)   # recta, derecha, izquierda
INS = (0, 1, -1)    # detrás, derecha, izquierda
VERSION_NAMES = ["tunnel_straight", "tunnel_right", "tunnel_left"] + ["tunnel_v%d" % k for k in range(3, 9)]


def build() -> None:
    clear_previous()
    mat = get_material()
    root = empty(ROOT, (0, 0, 0), None, "PLAIN_AXES", 0.3)

    # --- Cámara: nueve versiones (entrada detrás, derecha o izquierda × salida recta, derecha o izquierda);
    #     Godot enseña la elegida con F. Cada una lleva sus mirillas. ---
    for turn, name in enumerate(VERSION_NAMES):
        pivot_pos = Vector((0.0, BEND_Y, 0.0))
        pivot = empty(name, pivot_pos, root, "PLAIN_AXES", 0.1)
        for obj in build_chamber(name, OUTS[turn % 3], INS[turn // 3], root, mat):
            hang(obj, pivot, pivot_pos)

    # --- Antenas sobre el segmento grande del caparazón, con la luz de estado en la punta ---
    for side, sx in (("east", 1.0), ("west", -1.0)):
        p0 = Vector((sx * 0.12, -0.15, 0.98))
        p1 = Vector((sx * 0.2, -0.05, 1.12))
        p2 = Vector((sx * 0.3, 0.07, 1.18))
        # Sesión 58: redondas (tubos de 10 lados, codo en bola, base de 12 lados).
        finish("antenna_%s_socket" % side, prism(12, 0.04, 0.03, p0.z - 0.05, p0.z + 0.01, x=p0.x, y=p0.y), METAL_DEEP, root, mat, 0.008)
        finish("antenna_%s_0" % side, strut(p0, p1, 0.03, 10), METAL_DARK, root, mat, 0.0)
        finish("antenna_%s_1" % side, strut(p1, p2, 0.026, 10), METAL_DARK, root, mat, 0.0)
        joint = bmesh.new()
        bmesh.ops.create_uvsphere(joint, u_segments=10, v_segments=6, radius=0.027)
        bmesh.ops.translate(joint, vec=p1, verts=joint.verts)
        finish("antenna_%s_joint" % side, joint, ACCENT, root, mat, 0.0)
        finish("status_light_" + side, prism(6, 0.04, 0.028, p2.z - 0.015, p2.z + 0.05, x=p2.x, y=p2.y), GLASS, root, mat, 0.006)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("caja logística: piezas:", len(root.children_recursive), "triángulos:", tris)


build()
