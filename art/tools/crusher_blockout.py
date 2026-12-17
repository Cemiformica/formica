# Trituradora (sesión 47, D-404). 2×1: un tramo de GALERÍA de hormiguero tumbado, con la CABEZA DE SOLDADO en la entrada.
# Lo que llega por la cinta entra por la boca de la cabeza (las MANDÍBULAS lo parten), un TORNILLO SINFÍN dentado lo
# empuja y lo muele por dentro del túnel y sale molido por el PEINE de la boca de salida.
# Versión 3 (César): corte de «casita»: base RECTA (paredes verticales y suelo plano, más anchas y altas que los puertos,
# que quedan encajados y tapados) y TEJADO de tres caras que sobresale de ellos; el tejado tiene una RENDIJA a lo largo con
# barras de cobre por la que se ven las mandíbulas y el sinfín; sin ojos ni tiras de adorno; la toma de cable va en lo alto
# de la cabeza, entre las antenas. Engranajes de cobre en los dos costados. Sin patas.
# Versión 7: colores de la caja logística (paredes grises, tejado oscuro, bandas y franja naranjas), sin quitina ni emblema.
# Convenciones: sin girar, la ENTRADA está al OESTE (−X) y la SALIDA al ESTE (+X); los puertos los pone Godot.
# Origen en el centro de la huella, a ras de suelo. Huella: x ∈ [−1, 1], y ∈ [−0,5, 0,5].
# Regla de puertos: nada pasa de x = ±0,735 (cara interior de los puertos, que quedan pegados a la máquina).
#
# Versión 4 (César): sin mandíbulas; la rendija ocupa toda la cara de arriba y la tapa un cristal; antenas y toma en el centro
# de la cabeza.
# Nodos para Godot (v10): roller_pivot_north / roller_pivot_south (rodillos: giran en X en sentidos contrarios),
# crush_origin (centro de donde muerden los rodillos: saltan trocitos), gear_pivot_north / gear_pivot_south (engranajes:
# giran en Y), antenna_pivot_north / antenna_pivot_south (Godot las balancea), status_light_north / status_light_south (mazas de las
# antenas), dust_origin (polvo que cae por el peine de la salida), cable_insulator, cable_anchor y cable_socket
# (cable_socket.py).
#
# Uso: Editor de texto de Blender → abrir → Alt+P. Si ya existe «crusher», lo borra y lo rehace.
# Dónde tocar: las medidas están arriba y en build(); cada pieza dice su color como (fila, columna).

import bpy
import bmesh
import importlib
import math
import os
import sys
from mathutils import Matrix, Vector

# Toma de cable: pieza común de art/tools (sin dejar __pycache__ en el proyecto).
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.normpath(bpy.path.abspath("//../tools")))
import cable_socket   # toma de cable común (Puertos-de-cable.md)
importlib.reload(cable_socket)

PALETTE = 128
SWATCH = 8
ROOT = "crusher"
TEXTURE = "//../../assets/textures/palette.png"

METAL_LIGHT, METAL, METAL_DARK, METAL_DEEP, METAL_BLACK = (5, 2), (5, 3), (5, 4), (5, 5), (5, 6)
COPPER, COPPER_DARK = (3, 2), (3, 3)
GLASS = (7, 6)
ACCENT = (4, 2)      # naranja oscuro de las franjas y anillos de la caja logística, el extractor y el horno
# Versión 7 (César): colores de las demás máquinas del Nexo (caja logística): paredes grises, tejado oscuro como su
# caparazón, bandas naranjas, franja naranja abajo y reborde oscuro en el alero. Sin quitina roja ni emblema.
WALL_COLOR, ROOF_COLOR, HEAD_WALL = METAL, METAL_DEEP, METAL_DARK
# Versión 8 (César, las cinco propuestas): ARTESA abierta (sin tejado ni cristal) con borde grueso; PINZAS de hormiga que
# salen de los bordes hacia arriba y se cierran en ola; DOS RODILLOS de discos dentados que giran en sentido contrario
# (trituradora de dos ejes); VOLANTE de cobre en el costado norte; pinzas y discos en HIERRO FORJADO (fila 8), con el filo
# más claro.
IRON, IRON_EDGE, IRON_DARK = (8, 4), (8, 1), (8, 6)
# Versión 9 (César): la artesa tiene los bordes de arriba en SEMIHEXÁGONO, como la cabeza (pared recta y luego una
# vertiente hacia dentro), pero deja abierto casi todo el hueco; pinzas más rectas y gruesas; engranajes en los dos lados
# (sin volante).
# Versión 10 (César): sin pinzas; bordes más bajos y apertura más ancha (~0,68 m); rodillos grandes, casi a ras del borde,
# protagonistas; Godot hace saltar trocitos de lo que entra donde muerden los rodillos (crush_origin).
TROUGH = (0.45, 0.52, 0.39, 0.66)  # media anchura, alto de la pared recta, media anchura del borde de arriba y alto total
ROLLER_Z = 0.42      # eje de los dos rodillos (los dientes llegan casi al borde)
ROLLER_Y = 0.12      # separación de cada rodillo al centro
ROLLER_R = 0.15      # radio de los discos (sin los dientes)

PORT_FACE = 0.735    # cara interior de los puertos (0,83 m de ancho y 0,63 m de alto)
SIDES = 8            # para las piezas redondas (bocas, sinfín)
CZ = 0.42            # eje del sinfín (alto, para que se vea por la rendija)
MOUTH_R = 0.2        # boca de entrada y de salida, frente al hueco de los puertos
MOUTH_Z = 0.3
WALL = 0.04          # grosor de las paredes
# Corte de «casita» (y, z): media anchura, alto de la pared recta, media anchura del tejado arriba y alto total.
BODY = (0.45, 0.62, 0.24, 0.86)
HEAD = (0.48, 0.64, 0.28, 0.82)   # la cabeza, algo más ancha y alta que la artesa (v11: más baja, César)
# Segmentos del cuerpo (como los de un abdomen), de x0 a x1; entre uno y otro, una banda de cobre.
HEAD_X = (-PORT_FACE, -0.4)
SEGMENTS = [(-0.4, -0.06), (-0.02, 0.34), (0.38, PORT_FACE - 0.07)]
BANDS = [(-0.08, 0.0), (0.32, 0.4)]
HEAD_MID = (HEAD_X[0] + HEAD_X[1]) / 2   # centro de la cabeza: ahí van las antenas y la toma
SLIT = 0.44          # ancho de la rendija del tejado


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
    # `color2`: color de las caras con material_index 1 (el interior de las piezas huecas); `color3`, de las de índice 2
    # (el tejado de fuera).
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


def cut_box(obj, size, center, color) -> None:
    # Resta una caja a `obj` (booleana aplicada); las caras del corte toman el color `color`.
    bm = box(size, center)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    _apply_cutter(obj, bm)


def cut_mesh(obj, bm, color) -> None:
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    _apply_cutter(obj, bm)


def _apply_cutter(obj, bm) -> None:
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


def tube_x(x0: float, x1: float, r0: float, r1: float, sides: int = SIDES, z: float = CZ, squash: float = 1.0):
    # Prisma macizo a lo largo de X, de x0 (radio r0) a x1 (radio r1). Con caras planas arriba, abajo y a los lados.
    # El ángulo inicial (−90° + medio lado) deja una cara plana arriba y otra abajo tras el giro.
    bm = prism(sides, r0, r1, 0.0, x1 - x0, angle=math.pi / sides)
    along(bm, "x", (x0, 0.0, z))
    if squash != 1.0:
        bmesh.ops.scale(bm, vec=(1.0, 1.0, squash), space=Matrix.Translation((0.0, 0.0, -z)), verts=bm.verts)
    return bm


def ring_x(x0: float, x1: float, r_in: float, r_out: float, sides: int = SIDES, z: float = CZ):
    # Anillo hueco a lo largo de X (segmentos del cuerpo, bandas, forro).
    bm = bmesh.new()
    rings = []
    a0 = math.pi / sides
    for (r, h) in ((r_out, 0.0), (r_out, x1 - x0), (r_in, x1 - x0), (r_in, 0.0)):
        rings.append([bm.verts.new((r * math.cos(a0 + 2 * math.pi * i / sides), r * math.sin(a0 + 2 * math.pi * i / sides), h))
                      for i in range(sides)])
    for k in range(4):
        a_ring, b_ring = rings[k], rings[(k + 1) % 4]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a_ring[i], a_ring[j], b_ring[j], b_ring[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    along(bm, "x", (x0, 0.0, z))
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


def strut(p0, p1, thick: float, sides: int = 6) -> bmesh.types.BMesh:
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = prism(sides, thick / 2, thick / 2, 0.0, d.length)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def bead(center, r: float, subdiv: int = 1, squash=(1.0, 1.0, 1.0)) -> bmesh.types.BMesh:
    # Bola facetada (icosaedro): ojos compuestos y artejos de las antenas.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    bmesh.ops.scale(bm, vec=squash, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def flat_shape(outline, z0: float, z1: float) -> bmesh.types.BMesh:
    # Pieza plana: el contorno `outline` (lista de (x, y) en orden) extruido de z0 a z1.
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
    # Engranaje recto a lo largo de Z: contorno con dientes trapezoidales y un buje.
    outline = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        step = 2 * math.pi / teeth
        for (da, rr) in ((0.0, r), (0.2 * step, r + tooth), (0.5 * step, r + tooth), (0.7 * step, r)):
            outline.append((rr * math.cos(a + da), rr * math.sin(a + da)))
    return flat_shape(outline, -thick / 2, thick / 2)


def empty(name: str, location, parent, kind: str = "SPHERE", size: float = 0.03):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = kind
    obj.empty_display_size = size
    obj.location = location
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    return obj


def hang(objs, pivot) -> None:
    # Cuelga las piezas del pivote sin moverlas.
    for obj in objs:
        obj.parent = pivot
        obj.matrix_parent_inverse = Matrix.Translation(pivot.location).inverted()   # el pivote cuelga de la raíz, en el origen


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
    # Copias de referencia de los puertos de entrada (oeste) y salida (este) de port.blend (no se exportan).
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
    # Sin girar, el puerto mira al norte (+Y) con su borde exterior en y = 0,5. Al oeste: −90°; al este: +90°.
    for name, angle, x in (("port_input", math.radians(90), -0.5), ("port_output", math.radians(-90), 0.5)):
        src = wanted.get(name)
        if src is None:
            print("aviso: no encuentro", name, "en port.blend")
            continue
        obj = bpy.data.objects.new("ref_" + name, src.data)
        obj.location = (x, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, angle)
        refs.objects.link(obj)



PLINTH_TOP = 0.07    # alto del zócalo: las bandas y marcos de cobre empiezan encima, sin solaparse con él


def profile(shape, grow: float = 0.0, z0: float = 0.0):
    # Contorno del corte de «casita» en (y, z), en sentido antihorario visto desde +X: base recta y tejado de tres caras.
    w, hw, wr, ht = shape
    w, wr, ht = w + grow, wr + grow * 0.6, ht + grow
    return [(-w, z0), (w, z0), (w, hw), (wr, ht), (-wr, ht), (-w, hw)]


def shell_x(x0: float, x1: float, outer, inner) -> bmesh.types.BMesh:
    # Pieza hueca a lo largo de X con el contorno `outer` por fuera e `inner` por dentro (mismo número de puntos).
    # Las caras de dentro llevan material_index 1 (finish les da el segundo color).
    bm = bmesh.new()
    loops = []
    for (prof, x) in ((outer, x0), (outer, x1), (inner, x1), (inner, x0)):
        loops.append([bm.verts.new((x, y, z)) for (y, z) in prof])
    n = len(outer)
    for k in range(4):
        a, b = loops[k], loops[(k + 1) % 4]
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            if k == 2:
                f.material_index = 1
            elif k == 0 and i in (2, 3, 4):
                f.material_index = 2   # tejado de fuera (las dos vertientes y lo alto)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def solid_x(x0: float, x1: float, prof) -> bmesh.types.BMesh:
    # Pieza maciza a lo largo de X con el contorno `prof`.
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for (y, z) in prof]
    b = [bm.verts.new((x1, y, z)) for (y, z) in prof]
    bm.faces.new(a)
    bm.faces.new(b)
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        if n == 6 and i in (2, 3, 4):
            f.material_index = 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def inner_of(shape):
    w, hw, wr, ht = shape
    return profile((w - WALL, hw - WALL * 0.5, wr - WALL * 0.6, ht - WALL), z0=WALL)


def inner_shrunk(shape, d: float = 0.003):
    # Como inner_of, unos milímetros más adentro: para que una pieza que abraza la cabeza no comparta con ella sus caras
    # de dentro (sesión 58, parpadeos).
    w, hw, wr, ht = shape
    return profile((w - WALL - d, hw - WALL * 0.5 - d, wr - WALL * 0.6 - d, ht - WALL - d), z0=WALL + d)




def trough_profile(shape, t: float, grow: float = 0.0, z0: float = 0.0):
    # Corte de la artesa (y, z): paredes rectas, vertiente hacia dentro arriba (semihexágono, como la cabeza) y abierta en
    # medio. Lados 0–2 y 10–11: fuera; 3 y 9: canto de arriba; 4–8: dentro.
    w, hw, ws, ht = shape
    w, ws, ht = w + grow, ws + grow * 0.6, ht + grow
    tw = t * 1.3          # grosor de la vertiente medido en horizontal
    return [(-w, z0), (w, z0), (w, hw), (ws, ht), (ws - tw, ht), (w - t, hw - t * 0.4), (w - t, z0 + t),
            (-w + t, z0 + t), (-w + t, hw - t * 0.4), (-ws + tw, ht), (-ws, ht), (-w, hw)]


def trough_x(x0: float, x1: float, prof) -> bmesh.types.BMesh:
    # Pieza en «U» a lo largo de X: caras de dentro con material_index 1 (oscuras); el canto de arriba, índice 2.
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for (y, z) in prof]
    b = [bm.verts.new((x1, y, z)) for (y, z) in prof]
    bm.faces.new(a)
    bm.faces.new(b)
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        if i in (4, 5, 6, 7, 8):
            f.material_index = 1          # dentro, oscuro
        elif i in (2, 3, 9, 10):
            f.material_index = 2          # vertientes y canto de arriba, como el tejado de la cabeza
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return bm


def cutter_disc(x: float, y: float, r: float, teeth: int, thick: float, phase: float) -> bmesh.types.BMesh:
    # Disco cortador de un rodillo: dientes en gancho alrededor, eje en X.
    outline = []
    step = 2 * math.pi / teeth
    for i in range(teeth):
        a = phase + i * step
        for (da, rr) in ((0.0, r), (0.5 * step, r + 0.055), (0.6 * step, r - 0.01)):
            outline.append((rr * math.cos(a + da), rr * math.sin(a + da)))
    bm = flat_shape(outline, -thick / 2, thick / 2)
    along(bm, "x", (x, y, ROLLER_Z))
    return bm


def build() -> None:
    clear_previous()
    mat = get_material()
    root = empty(ROOT, (0, 0, 0), None, "PLAIN_AXES", 0.3)
    hx0, hx1 = HEAD_X
    w = BODY[0]
    bx0, bx1 = hx1, PORT_FACE - 0.07

    # --- Zócalo: franja gris oscura al pie, de punta a punta ---
    # 3 mm dentro de cada punta: su cara no coincide con el frente de la cabeza (sesión 58).
    finish("plinth", solid_x(-PORT_FACE + 0.003, PORT_FACE - 0.003, profile((w + 0.015, 0.066, w + 0.015, 0.076))), METAL_DEEP,
           root, mat, 0.006)   # 6 mm más alto y bisel pequeño: su canto queda tras las bandas (sesión 58, César)

    # --- Artesa abierta: paredes rectas grises, por dentro oscura, con el borde grueso arriba ---
    # Fondos escalonados unos milímetros sobre el del zócalo (sesión 58: desde abajo parpadeaban todos a z = 0).
    finish("trough", trough_x(bx0, bx1, trough_profile(TROUGH, WALL, z0=0.002)), WALL_COLOR, root, mat, 0.012, color2=METAL_BLACK,
           color3=ROOF_COLOR)
    for side, sy in (("north", 1.0), ("south", -1.0)):
        # Franja naranja apoyada sobre el zócalo, cerrando abajo las bandas (v11, César).
        finish("side_stripe_" + side, box((bx1 - bx0, 0.014, 0.05), ((bx0 + bx1) / 2, sy * (w + 0.007), PLINTH_TOP + 0.025)),
               ACCENT, root, mat, 0.006)
    # Bandas naranjas en «U» que abrazan la artesa, con tornillos.
    for k, (x0, x1) in enumerate(BANDS):
        # Grosor 0,013 por dentro (no 0,015): su cara de dentro queda 2 mm por detrás de la de la artesa (sesión 58).
        finish("band_%d" % k, trough_x(x0, x1, trough_profile(TROUGH, WALL + 0.013, 0.015, PLINTH_TOP)), ACCENT,
               root, mat, 0.01, color2=METAL_BLACK)
        for sy in (1.0, -1.0):
            for z in (0.22, 0.52):
                finish("band_rivet_%d_%d_%d" % (k, sy > 0, z > 0.3), hex_rivet(((x0 + x1) / 2, sy * (w + 0.015), z), (0, sy, 0)),
                       METAL_DEEP, root, mat)

    # --- Cabeza (entrada): cerrada, con tejado de tres caras, más alta que la artesa; frente con la boca ---
    finish("head", shell_x(hx0 + 0.04, hx1, profile(HEAD, z0=0.002), inner_of(HEAD)), HEAD_WALL, root, mat, 0.02, color2=METAL_BLACK,
           color3=ROOF_COLOR)
    front = finish("head_front", solid_x(hx0, hx0 + 0.04, profile(HEAD, z0=0.002)), HEAD_WALL, root, mat, 0.015, color3=ROOF_COLOR)
    cut_mesh(front, tube_x(hx0 - 0.05, hx0 + 0.1, MOUTH_R, MOUTH_R, z=MOUTH_Z), METAL_BLACK)
    # Tapa trasera de la cabeza (por la artesa abierta se veía su hueco) y banda del cuello solo alrededor de la cabeza.
    finish("head_back", solid_x(hx1 - 0.04, hx1 - 0.003, profile(HEAD, -0.005, 0.004)), HEAD_WALL, root, mat, color3=ROOF_COLOR)
    # La banda sobresale 1 cm por detrás de la cabeza para que su cara no coincida con la de la cabeza (solape, César).
    finish("neck_band", shell_x(hx1 - 0.05, hx1 + 0.01, profile(HEAD, 0.012, 0.006), inner_shrunk(HEAD)), ACCENT, root, mat, 0.01,
           color2=METAL_BLACK)

    # Antenas acodadas (escapo, codo y artejos) con la maza de la punta como luz de estado, en lo alto de la cabeza.
    for side, sy in (("north", 1.0), ("south", -1.0)):
        base = Vector((HEAD_MID, sy * 0.17, HEAD[3] - 0.01))
        elbow = Vector((HEAD_MID - 0.07, sy * 0.22, HEAD[3] + 0.22))
        pivot = empty("antenna_pivot_" + side, base, root, "ARROWS", 0.05)
        finish("antenna_socket_" + side, prism(12, 0.035, 0.03, base.z - 0.025, base.z + 0.02, x=base.x, y=base.y), METAL_DEEP,
               root, mat, 0.006)
        parts = [finish("antenna_scape_" + side, strut(base, elbow, 0.026, 8), METAL_DARK, root, mat),
                 finish("antenna_elbow_" + side, bead(elbow, 0.024, 1), ACCENT, root, mat)]
        prev = elbow
        for k in range(3):
            nxt = elbow + Vector((-0.04 * (k + 1), sy * 0.06 * (k + 1), 0.035 * (k + 1)))
            parts.append(finish("antenna_seg_%s_%d" % (side, k), strut(prev, nxt, 0.02, 8), METAL_DARK, root, mat))
            parts.append(finish("antenna_bead_%s_%d" % (side, k), bead(nxt, 0.016, 1), METAL_DEEP, root, mat))
            prev = nxt
        tip = prev + Vector((-0.015, sy * 0.03, 0.02))
        parts.append(finish("status_light_" + side, bead(tip, 0.034, 1, (1.0, 1.0, 1.3)), GLASS, root, mat))
        hang(parts, pivot)
    # Toma de cable entre las antenas (César), mirando al cielo.
    cable_socket.add_socket(finish, root, mat, (HEAD_MID, 0.0, HEAD[3]), (0.0, 0.0, 1.0))

    # --- Dos rodillos de discos dentados (trituradora de dos ejes): giran en sentido contrario, en X ---
    rx0, rx1 = bx0 + 0.03, bx1 - 0.03
    disc_x = [rx0 + (rx1 - rx0) * (k + 0.5) / 5 for k in range(5)]
    for side, sy in (("north", 1.0), ("south", -1.0)):
        pos = Vector(((rx0 + rx1) / 2, sy * ROLLER_Y, ROLLER_Z))
        pivot = empty("roller_pivot_" + side, pos, root, "ARROWS", 0.1)
        parts = [finish("roller_shaft_" + side, tube_x(rx0, rx1, 0.05, 0.05, sides=12, z=ROLLER_Z), METAL_LIGHT, root, mat)]
        parts[0].location.y = sy * ROLLER_Y
        # Los discos de un rodillo quedan entre los del otro (se entrelazan).
        for k, x in enumerate(disc_x):
            dx = (rx1 - rx0) / 20 * (1 if sy > 0 else -1)
            parts.append(finish("roller_disc_%s_%d" % (side, k), cutter_disc(x + dx, sy * ROLLER_Y, ROLLER_R, 6, 0.05, k * 0.6),
                                IRON, root, mat, 0.006))
        hang(parts, pivot)
        for k, x in enumerate((rx0 - 0.01, rx1 + 0.01)):
            finish("roller_bearing_%s_%d" % (side, k), box((0.05, 0.1, ROLLER_Z - WALL), (x, sy * ROLLER_Y, WALL + (ROLLER_Z - WALL) / 2)),
                   METAL_DARK, root, mat, 0.01)

    # Donde muerden los rodillos: de aquí saltan los trocitos de lo que entra (Godot).
    empty("crush_origin", ((rx0 + rx1) / 2, 0.0, ROLLER_Z + ROLLER_R), root, "CUBE", 0.05)

    # --- Salida: marco naranja y tapa gris pegada al puerto, con la boca y el peine de dientes finos ---
    finish("exit_frame", trough_x(PORT_FACE - 0.07, PORT_FACE, trough_profile(TROUGH, WALL + 0.015, 0.015, PLINTH_TOP)),
           ACCENT, root, mat, 0.01, color2=METAL_BLACK)
    tw = TROUGH
    plate = finish("exit_plate", solid_x(PORT_FACE - 0.05, PORT_FACE - 0.01,
                                         [(-tw[0] + WALL, WALL), (tw[0] - WALL, WALL), (tw[0] - WALL, tw[1]), (tw[2] - WALL, tw[3] - 0.01),
                                          (-tw[2] + WALL, tw[3] - 0.01), (-tw[0] + WALL, tw[1])]),
                   METAL_DARK, root, mat, 0.006)
    cut_mesh(plate, tube_x(PORT_FACE - 0.1, PORT_FACE + 0.05, MOUTH_R, MOUTH_R, z=MOUTH_Z), METAL_BLACK)
    for k in range(7):
        y = -0.12 + 0.04 * k
        finish("comb_tooth_%d" % k, strut((PORT_FACE - 0.02, y, MOUTH_Z - MOUTH_R), (PORT_FACE - 0.02, y, MOUTH_Z + 0.05), 0.018),
               METAL_LIGHT, root, mat)
    empty("dust_origin", (PORT_FACE - 0.01, 0.0, MOUTH_Z - 0.1), root, "SPHERE", 0.05)

    # --- Engranajes de cobre en los dos costados (César), con su piñón y la caja del motor ---
    gx, gz = 0.12, 0.38
    for side, sy in (("north", 1.0), ("south", -1.0)):
        gy = sy * (w + 0.02)
        finish("motor_box_" + side, box((0.2, 0.04, 0.2), (gx + 0.03, gy - sy * 0.01, gz)), METAL_DARK, root, mat, 0.012)
        gp = empty("gear_pivot_" + side, (gx, gy + sy * 0.02, gz), root, "ARROWS", 0.08)
        g = finish("gear_" + side, along(gear(0.085, 10, 0.025), "y", (gx, gy + sy * 0.02, gz)), COPPER, root, mat)
        hub = finish("gear_hub_" + side, along(prism(12, 0.025, 0.025, -0.02, 0.02), "y", (gx, gy + sy * 0.04, gz)), METAL_DEEP,
                     root, mat, 0.006)
        hang([g, hub], gp)
        finish("pinion_" + side, along(gear(0.035, 6, 0.022, 0.018), "y", (gx + 0.11, gy + sy * 0.02, gz + 0.06)), COPPER_DARK, root,
               mat)

    tris = 0
    for child in root.children_recursive:
        if child.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in child.data.polygons)
    print("crusher: piezas:", len(root.children_recursive), "triángulos:", tris)
    place_reference_ports()


build()
