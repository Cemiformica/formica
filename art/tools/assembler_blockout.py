# Ensambladora (sesión 50, D-422). 3 casillas de largo × 2 de ancho: hace en serie los componentes del banco (tablón,
# madero, baldosa, bobina, cuerda, brea, tejido y abono) con su selector de recetas (`Maquinas-de-proceso.md` §4).
# Un ZÓCALO gris del Nexo con la cubierta biselada y, encima, DOS BRAZOS ARTICULADOS DE HORMIGA (base que gira, hombro,
# codo y muñeca con portaherramientas de cobre y dos mandíbulas finas): cada brazo coge lo de su BANDEJA DE ENTRADA, lo
# lleva al TORNILLO DE BANCO del centro y deja la pieza hecha en la BANDEJA DE SALIDA.
#
# v2 (César): el cuerpo ENCAJA los puertos como las demás máquinas: al oeste un REBORDE alto (más alto que los puertos)
# a lo largo de las tres entradas, y al este la CABEZA, que encaja el puerto de salida y lleva en lo alto la toma de cable
# (centrada en la máquina) entre las dos antenas. Bocas hexagonales alargadas como la del puerto. Emblema pintado en las
# caras norte y sur. Brazos más gruesos.
# v3 (César: «no entiendo los huecos»): cada bandeja tiene encima su TRAMPILLA de paso (cobre) en la cara interior del
# reborde o de la cabeza, para que se lea el camino puerto → trampilla → bandeja → brazo → tornillo → bandeja de salida;
# bandejas con fondo de chapa gris (parecían agujeros) y sin rieles. Cabeza con lo alto ancho para el borne (head_profile). Sin caras lisas: paneles
# de registro, rejillas, conducto de cobre en la cara este, remaches y juntas, y un portaherramientas con tres cabezales
# de recambio en la esquina noreste.
# v3b (César): sin la lamparita (se cruzaba con el brazo sur y ahorra triángulos). Excepción de presupuesto como el
# horno: ~4.400 triángulos (E2) y ~4.550 (E3).
#
# Convenciones: sin girar, las ENTRADAS están al OESTE (−X) y la SALIDA al ESTE (+X), centrada. Norte = +Y.
# Origen en el centro de la huella, a ras de suelo. Huella: x ∈ [−1, 1], y ∈ [−1,5, 1,5] (Godot: size = (2, 3)).
# Entradas en las casillas (0, 0), (0, 2) y, en la variante E3, (0, 1); salida en (1, 1). Los puertos los pone Godot.
# Regla de puertos: nada pasa de x = ±0,735 (cara interior de los puertos, 0,83 m de ancho y 0,62 m de alto).
#
# Variantes con F (César, sesión 50): E2 (entradas norte y sur) y E3 (también la del centro). El cuerpo es el mismo;
# lo de la entrada central empieza por «input_mid» y export_glb.py lo deja aparte para que Godot lo enseñe solo en E3.
#
# Nodos para Godot: arm_pivot_north / _south (base del brazo: gira en Z), arm_shoulder_* y arm_elbow_* (giran en el eje
# del brazo), arm_wrist_* (muñeca con las mandíbulas), tray_in_north / _mid / _south y tray_out (dónde se dibujan los
# ítems), vise_origin (la pieza en el tornillo), antenna_pivot_* y status_light_*,
# gear_pivot_south (engranaje: gira en Y), cable_insulator, cable_anchor y cable_socket (cable_socket.py).
#
# Uso: con art/buildings/assembler.blend abierto, Editor de texto → abrir → Alt+P. Si ya existe «assembler», lo rehace.
# Dónde tocar: las medidas están arriba; cada pieza dice su color como (fila, columna) de la paleta.

import bpy
import bmesh
import importlib
import math
import os
import sys
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # toma de cable común (Puertos-de-cable.md)
import crest          # emblema de la colonia
importlib.reload(cable_socket)
importlib.reload(crest)

PALETTE = 128
SWATCH = 8
ROOT = "assembler"
TEXTURE = "//../../assets/textures/palette.png"

METAL_LIGHT, METAL, METAL_DARK, METAL_DEEP, METAL_BLACK = (5, 2), (5, 3), (5, 4), (5, 5), (5, 6)
COPPER, COPPER_DARK = (3, 2), (3, 3)
GLASS = (7, 6)
ACCENT = (4, 2)                     # naranja de las franjas y bandas, como la trituradora y la caja logística
IRON, IRON_EDGE = (8, 4), (8, 1)    # hierro forjado de las mandíbulas y el tornillo, con el filo más claro

W = 0.735            # media anchura del cuerpo (x): la cara interior de los puertos
L = 1.45             # medio largo del cuerpo (y)
DECK = 0.5           # alto de la cubierta de trabajo
BEVEL = 0.09         # bisel de la cubierta
PLINTH_TOP = 0.07
# Reborde oeste y cabeza este: más altos que los puertos (0,62 m), con el canto biselado.
RIM_WALL = 0.625     # alto de la pared recta: justo sobre los puertos (0,62), como la trituradora; encima empieza el
                     # bisel (César: con 0,68 quedaba una tira gris sobre el puerto, tapada a medias por su flecha)
RIM_TOP = 0.74       # alto de lo alto
RIM_IN = -0.53       # pie del reborde por dentro, sobre la cubierta
RIM_TOP_IN = -0.6    # canto interior de lo alto del reborde
HEAD_IN = 0.43       # pie de la cabeza por dentro
HEAD_CHAMFER = 0.03  # chaflán de los cantos de lo alto de la cabeza
HEAD_HALF = 0.47     # media anchura (y) de la cabeza: tapa el puerto (0,415)
BAND_HALF = 0.03     # media anchura de las bandas naranjas
# Boca hexagonal alargada como la del puerto (port_blockout.py): 0,62 × 0,38 m con el centro a 0,30 m.
MOUTH_W, MOUTH_H, MOUTH_Z = 0.31, 0.19, 0.30
IN_Y = {"north": 1.0, "mid": 0.0, "south": -1.0}
TRAY_R = 0.17
TRAY_X = -0.36       # bandejas de entrada
OUT_X = 0.26         # bandeja de salida
VISE = Vector((-0.05, 0.0, DECK))
ARM_Y = 0.85         # bases de los brazos en (0, ±0,85)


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


def finish(name: str, bm: bmesh.types.BMesh, color, parent, material, bevel: float = 0.0, segments: int = 1, color2=None,
           color3=None):
    # `color2`: caras con material_index 1; `color3`: con índice 2 (la cubierta y lo alto).
    # Sesión 58 (regla D-443, César: muy geométrico): bisel redondeado de 2 segmentos (los < 9 mm, de 1), y solo en las
    # aristas que doblan: las diagonales de las caras trianguladas (planas) no se tocan.
    if bevel > 0.0:
        segments = 1 if bevel < 0.009 else max(segments, 2)
        edges = [e for e in bm.edges if not e.is_manifold or e.calc_face_angle(0.0) > 0.05]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, affect="EDGES",
                        profile=0.5, clamp_overlap=True)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        c = color
        if color2 is not None and f.material_index == 1:
            c = color2
        elif color3 is not None and f.material_index == 2:
            c = color3
        f.material_index = 0
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*c)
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


def cut_mesh(obj, bm, color) -> None:
    # Resta `bm` a `obj` (booleana exacta aplicada); las caras del corte toman `color`.
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    cutter_mesh = bpy.data.meshes.new("cutter")
    bm.to_mesh(cutter_mesh)
    bm.free()
    cutter_mesh.materials.append(obj.data.materials[0])
    cutter = bpy.data.objects.new("cutter", cutter_mesh)
    bpy.context.collection.objects.link(cutter)
    mod = obj.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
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


def ring(sides: int, r_in: float, r_out: float, z0: float, z1: float, x=0.0, y=0.0, angle: float = 0.0):
    # Anillo vertical hueco (borde de las bandejas, aros de los brazos).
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
    # Lleva una pieza hecha a lo largo de Z para que su eje vaya por X o por Y, y la pone en `center`.
    if axis == "x":
        rot = Matrix.Rotation(math.radians(90), 4, "Y")
    elif axis == "y":
        rot = Matrix.Rotation(math.radians(-90), 4, "X")
    else:
        rot = Matrix.Identity(4)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ rot, verts=bm.verts)
    return bm


def mouth_outline(shrink: float = 0.0):
    # Hexágono alargado de la boca del puerto, en (y, z): lados planos arriba y abajo.
    w, h = MOUTH_W - shrink, MOUTH_H - shrink
    s = h * math.tan(math.radians(30))
    return [(-w, MOUTH_Z), (-w + s, MOUTH_Z - h), (w - s, MOUTH_Z - h), (w, MOUTH_Z), (w - s, MOUTH_Z + h), (-w + s, MOUTH_Z + h)]


def mouth(x0: float, x1: float, y: float, shrink: float = 0.0) -> bmesh.types.BMesh:
    # Prisma con la forma de la boca, de x0 a x1 (para cortar el hueco o para su tapa oscura).
    bm = bmesh.new()
    outline = mouth_outline(shrink)
    a = [bm.verts.new((x0, y + py, pz)) for (py, pz) in outline]
    b = [bm.verts.new((x1, y + py, pz)) for (py, pz) in outline]
    bm.faces.new(a)
    bm.faces.new(b)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def hex_rivet(center, normal, r: float = 0.016, depth: float = 0.02):
    bm = bmesh.new()
    n = Vector(normal).normalized()
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(n).to_matrix()
    c = Vector(center)
    low, high = [], []
    for i in range(6):
        a = 2.0 * math.pi * i / 6
        p = Vector((r * math.cos(a), r * math.sin(a), 0.0))
        low.append(bm.verts.new(c + rot @ (p + Vector((0.0, 0.0, -depth / 2)))))
        high.append(bm.verts.new(c + rot @ (p + Vector((0.0, 0.0, depth / 2)))))
    bm.faces.new(list(reversed(low)))
    bm.faces.new(high)
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((low[i], low[j], high[j], high[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def strut(p0, p1, thick: float, sides: int = 6, thick_end: float = -1.0) -> bmesh.types.BMesh:
    # Barra de p0 a p1 (con `thick_end`, cambia de grosor hacia p1, como los artejos de una pata).
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    r1 = (thick_end if thick_end > 0 else thick) / 2
    bm = prism(sides, thick / 2, r1, 0.0, d.length)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def bead(center, r: float, subdiv: int = 1, squash=(1.0, 1.0, 1.0)) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    bmesh.ops.scale(bm, vec=squash, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def flat_shape(outline, z0: float, z1: float) -> bmesh.types.BMesh:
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


def gear(r: float, teeth: int, thick: float, tooth: float = 0.025) -> bmesh.types.BMesh:
    outline = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        step = 2 * math.pi / teeth
        for (da, rr) in ((0.0, r), (0.2 * step, r + tooth), (0.5 * step, r + tooth), (0.7 * step, r)):
            outline.append((rr * math.cos(a + da), rr * math.sin(a + da)))
    return flat_shape(outline, -thick / 2, thick / 2)


def solid_y(y0: float, y1: float, prof, roof=()) -> bmesh.types.BMesh:
    # Pieza maciza a lo largo de Y con el contorno `prof` en (x, z). Los lados cuyo índice está en `roof` (el lado i va
    # del punto i al i + 1) llevan material_index 2: la cubierta y lo alto.
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for (x, z) in prof]
    b = [bm.verts.new((x, y1, z)) for (x, z) in prof]
    bm.faces.new(a)
    bm.faces.new(b)
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        if i in roof:
            f.material_index = 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return bm


def body_profile(grow: float = 0.0, z0: float = 0.0, east_in: float = 0.0):
    # Corte del cuerpo en (x, z): pared este con la cubierta biselada y, al oeste, el reborde alto de las entradas.
    # Lados: 0 suelo, 1 pared este, 2 bisel, 3 cubierta, 4 subida del reborde, 5 lo alto, 6 bisel, 7 pared oeste.
    # `east_in`: mete la pared este unos milímetros para que no coincida con la cara este de la cabeza (sesión 58).
    g = grow
    e = W + g - east_in
    return [(-W - g, z0), (e, z0), (e, DECK - BEVEL), (W - BEVEL, DECK + g), (RIM_IN, DECK + g),
            (RIM_TOP_IN, RIM_TOP + g), (-W + 0.06, RIM_TOP + g), (-W - g, RIM_WALL + g)]


BODY_ROOF = (2, 3, 4, 5, 6)


def head_profile(grow: float = 0.0, z0: float = DECK - 0.12):
    # Corte de la cabeza en (x, z): sube desde la cubierta y tapa por arriba el puerto de salida. La cara interior es casi
    # vertical y los dos cantos de arriba llevan un chaflán pequeño, para que lo alto sea plano y ancho (0,27 m) y el borne
    # se apoye entero (César, sesión 50: con la cuesta de antes, volaba sobre los biseles).
    g = grow
    return [(HEAD_IN - g, z0), (W + g, z0), (W + g, RIM_WALL + g), (W - HEAD_CHAMFER, RIM_TOP + g),
            (HEAD_IN + HEAD_CHAMFER, RIM_TOP + g), (HEAD_IN - g, RIM_TOP - HEAD_CHAMFER + g)]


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
    # Cuelga las piezas del pivote sin moverlas (sirve también para pivotes que cuelgan de otros pivotes).
    bpy.context.view_layer.update()
    inverse = pivot.matrix_world.inverted()
    for obj in objs:
        obj.parent = pivot
        obj.matrix_parent_inverse = inverse


def clear_previous() -> None:
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def place_reference_ports() -> None:
    # Copias de referencia de los puertos de port.blend (no se exportan): tres entradas al oeste y la salida al este.
    refs = bpy.data.collections.get("ref_ports")
    if refs is None:
        refs = bpy.data.collections.new("ref_ports")
        bpy.context.scene.collection.children.link(refs)
    for obj in list(refs.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    wanted = {"port_input": None, "port_output": None}
    for name in wanted:
        wanted[name] = next((o for o in bpy.data.objects if o.name == name and o.library is not None), None)
    missing = [n for n, o in wanted.items() if o is None]
    if missing:
        with bpy.data.libraries.load("//port.blend", link=True) as (src, dst):
            dst.objects = [n for n in missing if n in src.objects]
        for obj in dst.objects:
            wanted[obj.name] = obj
    places = [("port_input", math.radians(90), -0.5, y) for y in IN_Y.values()] + [("port_output", math.radians(-90), 0.5, 0.0)]
    for k, (name, angle, x, y) in enumerate(places):
        src = wanted.get(name)
        if src is None:
            print("aviso: no encuentro", name, "en port.blend")
            continue
        obj = bpy.data.objects.new("ref_%s_%d" % (name, k), src.data)
        obj.location = (x, y, 0.0)
        obj.rotation_euler = (0.0, 0.0, angle)
        refs.objects.link(obj)


def tray(prefix: str, x: float, y: float, root, mat) -> None:
    # Bandeja hexagonal sobre la cubierta: pie gris, fondo oscuro y borde de cobre.
    r = TRAY_R
    finish(prefix + "_foot", prism(6, r + 0.015, r, DECK - 0.01, DECK + 0.04, x, y), METAL_DARK, root, mat, 0.008)
    # Fondo 2 mm más estrecho y más alto que el borde de cobre: no comparten caras (sesión 58).
    finish(prefix + "_floor", prism(6, r - 0.032, r - 0.032, DECK + 0.042, DECK + 0.05, x, y), METAL, root, mat)
    finish(prefix + "_rim", ring(6, r - 0.03, r, DECK + 0.04, DECK + 0.085, x, y), COPPER, root, mat, 0.006)


def slope_plate(size, x_low: float, x_high: float, y: float, sign: float, offset: float, up: float = 0.0) -> bmesh.types.BMesh:
    # Placa (grosor, ancho en Y, alto a lo largo de la cuesta) tumbada sobre la cara inclinada que va de (x_low, DECK) a
    # (x_high, RIM_TOP), centrada en su mitad (más `up` cuesta arriba) y separada `offset` de la cara. `sign` = −1 en el
    # reborde oeste, +1 en la cabeza.
    d = Vector((x_high - x_low, 0.0, RIM_TOP - DECK))
    theta = math.atan2(d.x, d.z)
    normal = Vector((-sign * math.cos(theta), 0.0, abs(math.sin(theta))))
    mid = Vector(((x_low + x_high) / 2, y, (DECK + RIM_TOP) / 2)) + normal * offset + d.normalized() * up
    bm = box(size, (0.0, 0.0, 0.0))
    bmesh.ops.transform(bm, matrix=Matrix.Translation(mid) @ Matrix.Rotation(theta, 4, "Y"), verts=bm.verts)
    return bm


def hatch(name: str, y: float, sign: float, root, mat) -> None:
    # Trampilla de paso en la cuesta interior del reborde (sign −1): por aquí sale a la bandeja lo que entra por el puerto.
    # Marco de cobre, hueco oscuro y visera arriba. La de salida va en la cara vertical de la cabeza (`head_socket`).
    x_low, x_high = RIM_IN, RIM_TOP_IN
    finish(name + "_frame", slope_plate((0.012, 0.3, 0.19), x_low, x_high, y, sign, 0.006), COPPER, root, mat)
    finish(name + "_hole", slope_plate((0.012, 0.22, 0.12), x_low, x_high, y, sign, 0.009), METAL_BLACK, root, mat)
    finish(name + "_visor", slope_plate((0.05, 0.32, 0.022), x_low, x_high, y, sign, 0.025, 0.095), METAL_DARK, root, mat)


def wall_panel(name: str, center, normal, w: float, h: float, root, mat, slats: int = 0) -> None:
    # Panel de registro atornillado sobre una pared (normal ±X o ±Y): placa, cuatro remaches y, con `slats`, rejilla.
    n = Vector(normal)
    c = Vector(center)
    across = Vector((0.0, 1.0, 0.0)) if abs(n.x) > 0.5 else Vector((1.0, 0.0, 0.0))
    size = Vector((0.012, w, h)) if abs(n.x) > 0.5 else Vector((w, 0.012, h))
    finish(name, box(size, c + n * 0.006), METAL_DARK, root, mat)
    for i, (sa, sz) in enumerate(((1, 1), (1, -1), (-1, 1), (-1, -1))):
        finish("%s_rivet_%d" % (name, i), hex_rivet(c + n * 0.014 + across * sa * (w / 2 - 0.03) + Vector((0, 0, sz * (h / 2 - 0.03))),
                                                    n, 0.012, 0.012), METAL_LIGHT, root, mat)
    for k in range(slats):
        z = c.z - h / 2 + 0.05 + k * (h - 0.1) / max(1, slats - 1)
        slat = Vector((0.016, w - 0.12, 0.014)) if abs(n.x) > 0.5 else Vector((w - 0.12, 0.016, 0.014))
        finish("%s_slat_%d" % (name, k), box(slat, Vector((c.x, c.y, z)) + n * 0.016), METAL_BLACK, root, mat)


def head_center() -> Vector:
    # Centro de lo alto de la cabeza: ahí va el borne y, a sus lados, las antenas.
    return Vector(((HEAD_IN + W) / 2, 0.0, RIM_TOP))


def head_socket(root, mat, hatch_y: float) -> None:
    # Borne en lo alto de la cabeza y trampilla de salida en su cara interior (vertical), encima de la bandeja de salida
    # (`hatch_y`), con visera arriba.
    zc = (DECK + RIM_TOP - HEAD_CHAMFER) / 2 + 0.01
    finish("hatch_output_frame", box((0.012, 0.28, 0.18), (HEAD_IN - 0.006, hatch_y, zc)), COPPER, root, mat)
    finish("hatch_output_hole", box((0.01, 0.2, 0.11), (HEAD_IN - 0.009, hatch_y, zc)), METAL_BLACK, root, mat)
    finish("hatch_output_visor", box((0.045, 0.3, 0.022), (HEAD_IN - 0.022, hatch_y, zc + 0.1)), METAL_DARK, root, mat)
    c = head_center()
    cable_socket.add_socket(finish, root, mat, (c.x, 0.0, RIM_TOP), (0.0, 0.0, 1.0))


def build() -> None:
    clear_previous()
    mat = get_material()
    root = empty(ROOT, (0, 0, 0), None, "PLAIN_AXES", 0.3)

    # --- Zócalo y cuerpo: paredes grises, cubierta oscura y reborde alto al oeste que encaja los puertos ---
    # Sesión 58: zócalo 6 mm más alto que el pie de las bandas, con bisel pequeño (su canto queda tras ellas); el fondo del
    # cuerpo 2 mm sobre el del zócalo y su pared este 3 mm dentro de la cara este de la cabeza (parpadeos).
    finish("plinth", box((2 * W + 0.02, 2 * L + 0.03, PLINTH_TOP + 0.006), (0, 0, (PLINTH_TOP + 0.006) / 2)), METAL_DEEP, root, mat,
           0.006)
    body = finish("body", solid_y(-L, L, body_profile(z0=0.002, east_in=0.003), BODY_ROOF), METAL, root, mat, 0.015,
                  color3=METAL_DEEP)
    for y in (IN_Y["north"], IN_Y["south"]):
        cut_mesh(body, mouth(-W - 0.05, -W + 0.16, y), METAL_BLACK)
    # Boca de la entrada central (E3): tapa oscura a ras de la pared; con E2 no se ve y la pared queda lisa.
    finish("input_mid_mouth", mouth(-W - 0.002, -W + 0.006, IN_Y["mid"]), METAL_BLACK, root, mat)   # 2 mm fuera: no coincide con la pared

    # --- Cabeza al este: encaja el puerto de salida; en lo alto, la toma de cable entre las dos antenas ---
    head = finish("head", solid_y(-HEAD_HALF, HEAD_HALF, head_profile(), (2, 3, 4)), METAL_DARK, root, mat, 0.015, color3=METAL_DEEP)
    cut_mesh(head, mouth(W - 0.16, W + 0.05, 0.0), METAL_BLACK)
    # En el cuerpo, la boca 3 mm más ancha y honda que la de la cabeza: sus paredes no coinciden (sesión 58).
    cut_mesh(body, mouth(W - 0.163, W + 0.05, 0.0, -0.003), METAL_BLACK)
    for sy in (1.0, -1.0):
        finish("head_band_%d" % (sy > 0), solid_y(sy * HEAD_HALF - BAND_HALF, sy * HEAD_HALF + BAND_HALF, head_profile(0.012)),
               ACCENT, root, mat, 0.012)
    head_socket(root, mat, 0.0)
    head_mid = head_center()
    for side, sy in (("north", 1.0), ("south", -1.0)):
        base = Vector((head_mid.x, sy * 0.27, RIM_TOP - 0.005))
        elbow_a = base + Vector((-0.05, sy * 0.06, 0.2))
        pivot = empty("antenna_pivot_" + side, base, root, "ARROWS", 0.05)
        finish("antenna_socket_" + side, prism(12, 0.03, 0.026, base.z - 0.02, base.z + 0.02, base.x, base.y), METAL_DEEP, root, mat,
               0.006)
        parts = [finish("antenna_scape_" + side, strut(base, elbow_a, 0.022, 8), METAL_DARK, root, mat),
                 finish("antenna_elbow_" + side, bead(elbow_a, 0.02, 1), ACCENT, root, mat)]
        prev = elbow_a
        for k in range(2):
            nxt = elbow_a + Vector((-0.035 * (k + 1), sy * 0.05 * (k + 1), 0.03 * (k + 1)))
            parts.append(finish("antenna_seg_%s_%d" % (side, k), strut(prev, nxt, 0.017, 8), METAL_DARK, root, mat))
            prev = nxt
        parts.append(finish("status_light_" + side, bead(prev + Vector((-0.01, sy * 0.025, 0.015)), 0.03, 1, (1.0, 1.0, 1.3)),
                            GLASS, root, mat))
        hang(parts, pivot)

    # Franja naranja abajo en las caras norte y sur, y dos bandas naranjas que abrazan el cuerpo entre las entradas.
    for sy in (1.0, -1.0):
        finish("end_stripe_%d" % (sy > 0), box((2 * W, 0.014, 0.05), (0, sy * (L + 0.007), PLINTH_TOP + 0.025)), ACCENT, root, mat,
               0.006)
    # Centradas donde acaba la cabeza (±HEAD_HALF) y con su mismo ancho: la banda del cuerpo y la de la cabeza se leen
    # como una sola pieza que sube (César).
    for k, by in enumerate((HEAD_HALF, -HEAD_HALF)):
        finish("band_%d" % k, solid_y(by - BAND_HALF, by + BAND_HALF, body_profile(0.012, PLINTH_TOP)), ACCENT, root, mat, 0.012)
        finish("band_rivet_%d" % k, hex_rivet((W + 0.012, by, 0.25), (1, 0, 0)), METAL_DEEP, root, mat)

    # --- Bandejas: tres de entrada (la central solo en E3) y una de salida, cada una con su trampilla ---
    for key, y in IN_Y.items():
        prefix = "input_mid_tray" if key == "mid" else "tray_" + key
        tray(prefix, TRAY_X, y, root, mat)
        empty("tray_in_" + key, (TRAY_X, y, DECK + 0.06), root, "CUBE", 0.05)
        hatch(("input_mid_hatch" if key == "mid" else "hatch_" + key), y, -1.0, root, mat)
    tray("tray_output", OUT_X, 0.0, root, mat)
    empty("tray_out", (OUT_X, 0.0, DECK + 0.06), root, "CUBE", 0.05)

    # --- Tornillo de banco: base, yunque de cobre y dos mordazas de hierro con su manivela ---
    finish("vise_base", box((0.28, 0.24, 0.05), (VISE.x, VISE.y, DECK + 0.025)), METAL_DEEP, root, mat, 0.01)
    finish("vise_anvil", box((0.16, 0.12, 0.05), (VISE.x, VISE.y, DECK + 0.075)), COPPER_DARK, root, mat, 0.008)
    for sy in (1.0, -1.0):
        finish("vise_jaw_%d" % (sy > 0), box((0.16, 0.035, 0.09), (VISE.x, sy * 0.08, DECK + 0.095)), IRON, root, mat, 0.006)
        finish("vise_jaw_edge_%d" % (sy > 0), box((0.16, 0.01, 0.012), (VISE.x, sy * 0.06, DECK + 0.136)), IRON_EDGE, root, mat)
    finish("vise_screw", strut((VISE.x, -0.1, DECK + 0.08), (VISE.x, -0.2, DECK + 0.08), 0.022, 10), METAL_LIGHT, root, mat)
    finish("vise_handle", strut((VISE.x - 0.07, -0.2, DECK + 0.08), (VISE.x + 0.07, -0.2, DECK + 0.08), 0.016, 8), IRON, root, mat)
    empty("vise_origin", (VISE.x, VISE.y, DECK + 0.13), root, "CUBE", 0.04)

    # --- Dos brazos de hormiga: base que gira, hombro, codo y muñeca con portaherramientas y mandíbulas ---
    for side, sy in (("north", 1.0), ("south", -1.0)):
        base = Vector((0.04, sy * ARM_Y, DECK))
        finish("arm_ring_" + side, ring(6, 0.1, 0.15, DECK - 0.005, DECK + 0.035, base.x, base.y), ACCENT, root, mat, 0.008)
        yaw = empty("arm_pivot_" + side, base, root, "ARROWS", 0.12)
        shoulder_pos = base + Vector((0.0, 0.0, 0.24))
        turret = [finish("arm_turret_" + side, prism(6, 0.12, 0.1, DECK + 0.03, DECK + 0.11, base.x, base.y), METAL_DARK, root, mat,
                         0.012),
                  finish("arm_column_" + side, prism(12, 0.07, 0.06, DECK + 0.11, shoulder_pos.z, base.x, base.y), METAL_DEEP, root, mat)]
        for sx in (1.0, -1.0):
            turret.append(finish("arm_cheek_%s_%d" % (side, sx > 0),
                                 box((0.025, 0.11, 0.13), (base.x + sx * 0.085, base.y, shoulder_pos.z)), METAL_DARK, root, mat, 0.008))
        hang(turret, yaw)

        # Pose de reposo: el brazo mira al tornillo y la muñeca queda encima de él.
        elbow_pos = Vector((base.x, sy * 0.58, DECK + 0.66))
        wrist_pos = Vector((VISE.x + 0.02, sy * 0.16, DECK + 0.36))
        femur_mid = shoulder_pos.lerp(elbow_pos, 0.45)
        shoulder = empty("arm_shoulder_" + side, shoulder_pos, yaw, "ARROWS", 0.08)
        hang([finish("arm_shoulder_joint_" + side, along(prism(12, 0.055, 0.055, -0.075, 0.075), "x", shoulder_pos), COPPER, root, mat,
                     0.008),
              # Fémur grueso de hormiga: se ensancha hacia el medio y se estrecha hacia el codo.
              finish("arm_upper_a_" + side, strut(shoulder_pos, femur_mid, 0.08, 10, thick_end=0.115), METAL_DARK, root, mat),
              finish("arm_upper_b_" + side, strut(femur_mid, elbow_pos, 0.115, 10, thick_end=0.065), METAL_DARK, root, mat),
              finish("arm_upper_band_" + side, strut(shoulder_pos.lerp(elbow_pos, 0.4), shoulder_pos.lerp(elbow_pos, 0.5), 0.122, 10),
                     ACCENT, root, mat)],
             shoulder)
        elbow = empty("arm_elbow_" + side, elbow_pos, shoulder, "ARROWS", 0.06)
        hang([finish("arm_elbow_joint_" + side, bead(elbow_pos, 0.05, 1), COPPER, root, mat),
              finish("arm_fore_" + side, strut(elbow_pos, wrist_pos, 0.07, 10, thick_end=0.048), METAL_DARK, root, mat)],
             elbow)
        wrist = empty("arm_wrist_" + side, wrist_pos, elbow, "ARROWS", 0.05)
        tool = wrist_pos + Vector((0.0, 0.0, -0.07))
        parts = [finish("arm_wrist_joint_" + side, bead(wrist_pos, 0.034, 1), METAL_DEEP, root, mat),
                 finish("arm_tool_" + side, prism(12, 0.042, 0.034, tool.z, wrist_pos.z - 0.015, tool.x, tool.y), COPPER, root, mat)]
        # Dos mandíbulas finas en gancho (hierro, la punta más clara), abiertas a lo largo de X.
        for sx in (1.0, -1.0):
            a = tool + Vector((sx * 0.028, 0.0, 0.0))
            b = tool + Vector((sx * 0.052, 0.0, -0.05))
            c = tool + Vector((sx * 0.014, 0.0, -0.1))
            parts.append(finish("arm_mandible_a_%s_%d" % (side, sx > 0), strut(a, b, 0.024, 8, thick_end=0.019), IRON, root, mat))
            parts.append(finish("arm_mandible_b_%s_%d" % (side, sx > 0), strut(b, c, 0.019, 8, thick_end=0.008), IRON_EDGE, root, mat))
        hang(parts, wrist)

    # --- Caja del motor en la esquina sureste, con aletas, y engranaje de cobre en la cara sur ---
    mx, my = 0.42, -1.12
    finish("motor_box", box((0.32, 0.34, 0.16), (mx, my, DECK + 0.07)), METAL_DARK, root, mat, 0.012)
    for k in range(4):
        finish("motor_fin_%d" % k, box((0.3, 0.018, 0.03), (mx, my - 0.12 + k * 0.08, DECK + 0.165)), METAL_DEEP, root, mat)
    gx, gz = 0.42, 0.28
    gp = empty("gear_pivot_south", (gx, -L - 0.025, gz), root, "ARROWS", 0.08)
    g = finish("gear_south", along(gear(0.1, 12, 0.025), "y", (gx, -L - 0.025, gz)), COPPER, root, mat)
    hub = finish("gear_hub_south", along(prism(12, 0.03, 0.03, -0.022, 0.022), "y", (gx, -L - 0.045, gz)), METAL_DEEP, root, mat, 0.006)
    hang([g, hub], gp)
    finish("pinion_south", along(gear(0.04, 7, 0.022, 0.018), "y", (gx + 0.16, -L - 0.022, gz + 0.06)), COPPER_DARK, root, mat)

    # --- Emblema pintado en las caras norte y sur (César: en los dos lados o en ninguno) ---
    for sy in (1.0, -1.0):
        crest.add_crest(finish, root, mat, location=(-0.2, sy * L, 0.3), facing=(0.0, sy, 0.0), scale=0.75, style="painted")

    # --- Detalles para que no haya caras lisas (César) ---
    # Cara este, a los dos lados de la cabeza: paneles de registro (el sur con rejilla) y conducto de cobre con abrazaderas.
    for sy in (1.0, -1.0):
        wall_panel("east_panel_%d" % (sy > 0), (W, sy * 0.95, 0.22), (1, 0, 0), 0.5, 0.2, root, mat, 0 if sy > 0 else 4)
        y0, y1 = sy * (HEAD_HALF + 0.03), sy * 1.38
        finish("conduit_%d" % (sy > 0), along(prism(12, 0.022, 0.022, 0.0, abs(y1 - y0), angle=math.radians(15)), "y",
                                              (W + 0.026, min(y0, y1) if sy < 0 else y0, 0.36)), COPPER_DARK, root, mat)
        for k in range(3):
            yk = y0 + (y1 - y0) * (0.15 + 0.35 * k)
            finish("conduit_clamp_%d_%d" % (sy > 0, k), box((0.03, 0.03, 0.06), (W + 0.02, yk, 0.36)), METAL_DEEP, root, mat)
        finish("junction_%d" % (sy > 0), box((0.04, 0.1, 0.1), (W + 0.02, y1, 0.34)), METAL_DARK, root, mat, 0.008)
    # Cara norte: rejilla de ventilación.
    wall_panel("north_vent", (0.35, L, 0.3), (0, 1, 0), 0.42, 0.24, root, mat, 4)
    # Remaches a lo largo de lo alto del reborde, fuera de las bandas.
    rim_x = (-W + 0.06 + RIM_TOP_IN) / 2
    for k, y in enumerate((-1.25, -0.75, -0.25, 0.25, 0.75, 1.25)):
        finish("rim_rivet_%d" % k, hex_rivet((rim_x, y, RIM_TOP), (0, 0, 1), 0.014, 0.014), METAL_LIGHT, root, mat)
    # Juntas de chapa en la cubierta (tiras oscuras finas) junto a las bandas, con remaches.
    for k, by in enumerate((HEAD_HALF, -HEAD_HALF)):
        for s2 in (1.0, -1.0):
            yj = by + s2 * 0.075
            finish("deck_seam_%d_%d" % (k, s2 > 0), box((0.86, 0.008, 0.004), (-0.05, yj, DECK + 0.002)), METAL_BLACK, root, mat)
    # Portaherramientas en la esquina noreste: tres cabezales de recambio en sus encajes, por si los brazos cambian de útil.
    rx, ry = 0.38, 1.12
    finish("tool_rack_base", box((0.18, 0.44, 0.04), (rx, ry, DECK + 0.02)), METAL_DEEP, root, mat, 0.008)
    # 3 mm dentro de los bordes de la base por detrás y a los lados (sesión 58, parpadeos).
    finish("tool_rack_back", box((0.03, 0.434, 0.16), (rx + 0.072, ry, DECK + 0.1)), METAL_DARK, root, mat, 0.006)
    for k in range(3):
        ty = ry - 0.14 + k * 0.14
        finish("tool_rack_cup_%d" % k, prism(6, 0.05, 0.045, DECK + 0.04, DECK + 0.07, rx - 0.01, ty), ACCENT, root, mat, 0.006)
        finish("tool_spare_%d" % k, prism(10, 0.038, 0.032, DECK + 0.06, DECK + 0.13, rx - 0.01, ty), COPPER, root, mat)
        tip = (IRON, IRON_EDGE, COPPER_DARK)[k]
        finish("tool_spare_tip_%d" % k, prism(10, 0.016, 0.004, DECK + 0.13, DECK + 0.2, rx - 0.01, ty), tip, root, mat)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("assembler: piezas:", len(root.children_recursive), "triángulos:", tris)
    place_reference_ports()


# Solo al ejecutarlo (Alt+P); constructor_blockout.py lo importa para usar sus piezas y no debe rehacer la ensambladora.
if __name__ == "__main__":
    build()
