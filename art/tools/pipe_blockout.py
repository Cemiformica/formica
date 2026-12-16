# Tubería (sesión 51, v2, César: más sencilla y gruesa, como las de Satisfactory pero hexagonal). 1×1, lleva agua
# entre pozos y máquinas. Tubo de sección hexagonal de cobre, baja (eje a 0,3 m, el centro de la boca de los puertos), curvas que se doblan de verdad y
# cajas de unión solo en los cruces, con su mirilla de cristal.
# Convenciones: norte = +Y, este = +X, origen en el centro de la casilla a ras de suelo, todo dentro de x, y ∈ [−0,5, 0,5].
#
# Piezas, cada una bajo un vacío con su nombre; Godot elige cuáles se ven (`BuildingView.show_pipe_shape`) según las
# vecinas (lados sin girar: n, e, s, w):
#   - pipe_straight_ew / _ns: recta de borde a borde (dos lados opuestos abiertos);
#   - pipe_bend_ne / _es / _sw / _wn: codo de un cuarto de círculo (dos lados vecinos abiertos);
#   - pipe_hub + pipe_arm_<lado>: caja de unión con un brazo por cada lado abierto (cruces, T, extremos y sueltas);
#   - pipe_flange_<lado>: tapa de latón en el borde, en un extremo libre del tramo;
#   - pipe_support: pie gris del Nexo (bajo la caja y, en las rectas, cada 4 casillas) y pipe_clamp_ew / _ns, la
#     abrazadera de latón de la recta.
#
# Uso: con art/buildings/pipe.blend abierto, Editor de texto → abrir → Alt+P. Borra y rehace «pipe».
# Exportar: export_hierarchy("pipe", "//../../assets/models/buildings/pipe.glb") (export_glb.py).

import bpy
import bmesh
import math
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
SURFACE = "//../../assets/textures/palette_surface.png"

COPPER, COPPER_LIGHT = (3, 1), (3, 0)
BRASS, BRASS_DARK, BRASS_LIGHT = (10, 2), (10, 4), (10, 1)
GLASS = (7, 2)
NEXUS, NEXUS_DARK = (5, 3), (5, 5)

ROOT = "pipe"
PIPE_Z = 0.3           # eje del tubo: centrado en la boca de los puertos (como la cinta, HEX_Z de port_blockout.py)
TUBE_R = 0.19          # radio del hexágono (al vértice): 0,38 m, justo para la boca de los puertos de fluidos (0,40 m)
BEND_SEGMENTS = 8      # tramos del codo
HUB_HALF = 0.3         # caja de unión: medio lado; caras planas anchas en los cuatro lados y chaflanes pequeños
HUB_CUT = 0.07         # tamaño del chaflán de sus esquinas verticales
HUB_Z0, HUB_Z1 = 0.06, 0.56   # la tapa queda por encima de los aros de los brazos (César)
SIDES_HUB = 8
ARM_FROM = 0.22        # donde arrancan los brazos y sus aros, dentro de la caja
ROUND = 0.2            # fracción de cada lado del hexágono que ocupa el redondeo de cada esquina
ROUND_POINTS = 3       # puntos por esquina redondeada: el brillo real del metal rueda por ahí y se desvanece solo
BAND_R = 1.1           # manguito de unión (sesión 53): radio respecto al tubo; los de dos casillas vecinas se juntan en un aro
BAND_LEN = 0.04        # largo de cada medio manguito, pegado al borde de la casilla
MOUTH_OUT = 1.25       # boca del extremo libre: radio exterior de la brida respecto al tubo
MOUTH_IN = 0.84        # radio del hueco (deja una pared de unos 3 cm entre el hueco y el tubo)
MOUTH_FRONT = 0.488    # cara de la brida; los tornillos llegan hasta el borde (0,5)
MOUTH_DEPTH = 0.36     # dónde está el fondo oscuro del hueco
TURNS = {"e": 0, "n": 1, "w": 2, "s": 3}   # cuartos de vuelta en Z (antihorario) desde el este


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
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


def finish(name, bm, color, parent, material, bevel: float = 0.0, smooth: bool = True, highlight=None, sharp: float = 30.0):
    # `highlight` (sesión 51): color de los biseles y de los chaflanes marcados en la capa «hl» (brillo fijo en los
    # cantos, para que el metal se lea como metal).
    lit = set()
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", profile=0.5, clamp_overlap=True)
    tag = bm.faces.layers.int.get("hl")
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        use = highlight if highlight is not None and (f in lit or (tag is not None and f[tag] == 1)) else color
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*use)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.set_sharp_from_angle(angle=math.radians(sharp))
    return obj


def empty(name, parent, location=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.2
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    obj.location = location
    return obj


def clear_previous():
    root = bpy.data.objects.get(ROOT)
    if root is None:
        return
    for obj in list(root.children_recursive) + [root]:
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if data is not None and data.users == 0:
            bpy.data.meshes.remove(data)


def hex_ring(center, axis_angle, r):
    # Hexágono perpendicular al eje horizontal de ángulo `axis_angle` (0 = +X), con caras planas arriba y abajo.
    tangent = Vector((math.cos(axis_angle), math.sin(axis_angle), 0.0))
    side = Vector((-tangent.y, tangent.x, 0.0))
    up = Vector((0.0, 0.0, 1.0))
    corners = [center + side * (r * math.cos(math.radians(60 * i))) + up * (r * math.sin(math.radians(60 * i))) for i in range(6)]
    # Esquinas redondeadas (sesión 51, César: sin franjas pintadas): curva de Bézier entre los dos lados de cada esquina.
    ring = []
    for i in range(6):
        c, prev, nxt = corners[i], corners[i - 1], corners[(i + 1) % 6]
        a, b = c + (prev - c) * ROUND, c + (nxt - c) * ROUND
        for k in range(ROUND_POINTS):
            t = k / (ROUND_POINTS - 1)
            ring.append(a * (1 - t) ** 2 + c * 2 * t * (1 - t) + b * t ** 2)
    return ring


def loft(rings, caps=False):
    # Une anillos seguidos (de `hex_ring`) en un tubo; marca los chaflanes en la capa «hl».
    bm = bmesh.new()
    tag = bm.faces.layers.int.new("hl")
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            face = bm.faces.new((a[i], a[j], b[j], b[i]))
            face[tag] = 0   # sin franjas pintadas: el brillo lo da la luz
    if caps:
        bm.faces.new(list(reversed(vs[0])))
        bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def tube_x(r, x0, x1, caps=False):
    return loft([hex_ring(Vector((x0, 0, PIPE_Z)), 0.0, r), hex_ring(Vector((x1, 0, PIPE_Z)), 0.0, r)], caps)


def turned(bm, turn):
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(turn * math.pi / 2, 3, "Z"))
    return bm


def band(frames, rb, rt):
    # Manguito hueco: aro de radio `rb` a lo largo de `frames` [(centro, ángulo del eje)], con un hombro en cada extremo
    # que baja hasta el radio del tubo `rt`. Sin tapas, para no tapar el hueco del tubo.
    bm = bmesh.new()
    tag = bm.faces.layers.int.new("hl")
    outer = [[bm.verts.new(p) for p in hex_ring(c, a, rb)] for c, a in frames]
    shoulder = []
    for idx in (0, len(frames) - 1):
        c, a = frames[idx]
        shoulder.append([bm.verts.new(p) for p in hex_ring(c, a, rt)])
    n = len(outer[0])
    walls, ends = [], []
    for A, B in zip(outer, outer[1:]):
        for i in range(n):
            j = (i + 1) % n
            walls.append(bm.faces.new((A[i], A[j], B[j], B[i])))
    for ring_o, ring_i in ((outer[0], shoulder[0]), (outer[-1], shoulder[1])):
        for i in range(n):
            j = (i + 1) % n
            ends.append(bm.faces.new((ring_o[i], ring_o[j], ring_i[j], ring_i[i])))
    for f in bm.faces:
        f[tag] = 0
    bm.normal_update()
    centers = [c for c, _ in frames]
    mid = sum(centers, Vector()) / len(centers)
    for f in walls:
        fc = f.calc_center_median()
        near = min(centers, key=lambda c: (c - fc).length)
        radial = fc - near
        radial -= radial.project(f.normal) * 0.0
        if f.normal.dot(radial) < 0:
            f.normal_flip()
    for f in ends:
        fc = f.calc_center_median()
        axis = (fc - mid)
        # componente a lo largo del eje: la dirección entre el primer y el último centro
        along = (centers[-1] - centers[0])
        if along.length < 1e-6:
            continue
        sign = 1.0 if (fc - mid).dot(along) > 0 else -1.0
        if f.normal.dot(along.normalized()) * sign < 0:
            f.normal_flip()
    return bm


def orient_radial(bm, outward):
    # Gira las caras de un tubo abierto para que miren hacia fuera (o hacia dentro) del eje (y = 0, z = PIPE_Z).
    bm.normal_update()
    for f in bm.faces:
        c = f.calc_center_median()
        radial = Vector((0.0, c.y, c.z - PIPE_Z))
        if (f.normal.dot(radial) < 0) == outward:
            f.normal_flip()
    return bm


def orient_axis(bm, sign):
    # Gira las caras planas para que miren a +X (sign 1) o -X (sign -1).
    bm.normal_update()
    for f in bm.faces:
        if f.normal.x * sign < 0:
            f.normal_flip()
    return bm


def mouth_parts():
    # Extremo libre abierto (sesión 53, César: las tuberías no parecían huecas): pared gruesa de la brida, hueco con su
    # pared interior, fondo oscuro y seis tornillos. Todo mirando al este; `turned` lo gira a su lado.
    r_o, r_i = TUBE_R * MOUTH_OUT, TUBE_R * MOUTH_IN

    def at(x, r):
        return hex_ring(Vector((x, 0, PIPE_Z)), 0.0, r)

    wall = orient_radial(loft([at(0.43, r_o), at(MOUTH_FRONT, r_o)]), True)
    front = bmesh.new()
    outer = [front.verts.new(v) for v in at(MOUTH_FRONT, r_o)]
    inner = [front.verts.new(v) for v in at(MOUTH_FRONT, r_i)]
    for i in range(len(outer)):
        j = (i + 1) % len(outer)
        front.faces.new((outer[i], outer[j], inner[j], inner[i]))
    orient_axis(front, 1)
    bore = orient_radial(loft([at(MOUTH_FRONT, r_i), at(MOUTH_DEPTH, r_i)]), False)
    floor = bmesh.new()
    floor.faces.new([floor.verts.new(v) for v in at(MOUTH_DEPTH, r_i)])
    orient_axis(floor, 1)
    bolts = bmesh.new()
    mid = (r_o + r_i) / 2
    for i in range(6):
        a = math.radians(60 * i)
        cube = bmesh.ops.create_cube(bolts, size=1.0)
        verts = cube["verts"]
        bmesh.ops.scale(bolts, vec=(0.012, 0.024, 0.024), verts=verts)
        bmesh.ops.translate(bolts, vec=(MOUTH_FRONT + 0.006, mid * math.cos(a), PIPE_Z + mid * math.sin(a)), verts=verts)
    return wall, front, bore, floor, bolts


def prism_z(r, z0, z1, sides, angle):
    bm = bmesh.new()
    bottom = [bm.verts.new((r * math.cos(angle + 2 * math.pi * i / sides), r * math.sin(angle + 2 * math.pi * i / sides), z0)) for i in range(sides)]
    top = [bm.verts.new((v.co.x, v.co.y, z1)) for v in bottom]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def hub_prism(half, cut, z0, z1):
    # Octógono de caras desiguales: anchas hacia los cuatro lados (ahí apoyan los aros enteros) y chaflanes pequeños.
    pts = [(half, -half + cut), (half, half - cut), (half - cut, half), (-half + cut, half), (-half, half - cut),
           (-half, -half + cut), (-half + cut, -half), (half - cut, -half)]
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, z0)) for x, y in pts]
    top = [bm.verts.new((x, y, z1)) for x, y in pts]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def bend_ne():
    # Codo del borde este (x = 0,5) al borde norte (y = 0,5): cuarto de círculo de radio 0,5 con centro en la esquina.
    rings = []
    for k in range(BEND_SEGMENTS + 1):
        a = math.pi + math.pi * 0.5 * k / BEND_SEGMENTS   # desde la esquina: 180° = borde norte, 270° = borde este
        center = Vector((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a), PIPE_Z))
        rings.append(hex_ring(center, a + math.pi * 0.5, TUBE_R))
    return loft(rings)


def band_x(x0, x1):
    return band([(Vector((x0, 0, PIPE_Z)), 0.0), (Vector((x1, 0, PIPE_Z)), 0.0)], TUBE_R * BAND_R, TUBE_R * 0.97)


def bend_bands():
    # Los dos manguitos de los extremos del codo (mismo largo y radio que los de las rectas).
    delta = BAND_LEN / 0.5   # ángulo: largo del manguito sobre radio de la curva
    bands = []
    for a0, a1 in ((math.pi, math.pi + delta), (math.pi * 1.5 - delta, math.pi * 1.5)):
        frames = []
        for k in range(3):
            a = a0 + (a1 - a0) * k / 2
            frames.append((Vector((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a), PIPE_Z)), a + math.pi * 0.5))
        bands.append(band(frames, TUBE_R * BAND_R, TUBE_R * 0.97))
    return bands


def build_pieces(root, mat):
    straight = empty("pipe_straight_ew", root)
    finish("pipe_straight_ew_tube", tube_x(TUBE_R, -0.5, 0.5), COPPER, straight, mat, smooth=True, sharp=35.0)
    for k, (x0, x1) in enumerate(((-0.5, -0.5 + BAND_LEN), (0.5 - BAND_LEN, 0.5))):
        finish("pipe_straight_ew_band_%d" % k, band_x(x0, x1), BRASS, straight, mat, smooth=True, sharp=35.0)
    straight = empty("pipe_straight_ns", root)
    finish("pipe_straight_ns_tube", turned(tube_x(TUBE_R, -0.5, 0.5), 1), COPPER, straight, mat, smooth=True, sharp=35.0)
    for k, (x0, x1) in enumerate(((-0.5, -0.5 + BAND_LEN), (0.5 - BAND_LEN, 0.5))):
        finish("pipe_straight_ns_band_%d" % k, turned(band_x(x0, x1), 1), BRASS, straight, mat, smooth=True, sharp=35.0)
    for name, turn in (("ne", 0), ("wn", 1), ("sw", 2), ("es", 3)):
        pivot = empty("pipe_bend_" + name, root)
        finish("pipe_bend_%s_tube" % name, turned(bend_ne(), turn), COPPER, pivot, mat, smooth=True, sharp=35.0)
        for k, arc in enumerate(bend_bands()):
            finish("pipe_bend_%s_band_%d" % (name, k), turned(arc, turn), BRASS, pivot, mat, smooth=True, sharp=35.0)
    hub = empty("pipe_hub", root)
    finish("pipe_hub_box", hub_prism(HUB_HALF, HUB_CUT, HUB_Z0, HUB_Z1), BRASS, hub, mat, bevel=0.016, smooth=True, sharp=50.0)
    finish("pipe_hub_band_top", hub_prism(HUB_HALF + 0.008, HUB_CUT, HUB_Z1 - 0.05, HUB_Z1 - 0.025), BRASS_DARK, hub, mat, smooth=False)
    finish("pipe_hub_rim", prism_z(0.14, HUB_Z1, HUB_Z1 + 0.012, 6, 0.0), BRASS_DARK, hub, mat, smooth=False)
    finish("pipe_hub_window", prism_z(0.115, HUB_Z1, HUB_Z1 + 0.018, 6, 0.0), GLASS, hub, mat, bevel=0.004, smooth=False)
    apothem = HUB_HALF
    for side, turn in TURNS.items():
        arm = empty("pipe_arm_" + side, root)
        # Las caras planas de la caja (0,19 m) son más estrechas que el tubo: brazo y aro arrancan bien dentro de ella
        # (ARM_FROM) para que en los chaflanes no asome cobre entre la caja y el aro (César).
        finish("pipe_arm_%s_tube" % side, turned(tube_x(TUBE_R, ARM_FROM, 0.5), turn), COPPER, arm, mat, smooth=True, sharp=35.0)
        finish("pipe_arm_%s_band" % side, turned(band_x(0.5 - BAND_LEN, 0.5), turn), BRASS, arm, mat, smooth=True, sharp=35.0)
        finish("pipe_arm_%s_ring" % side, turned(tube_x(TUBE_R * 1.15, ARM_FROM, apothem + 0.04, True), turn), BRASS, arm, mat, smooth=True, sharp=35.0)
        flange = empty("pipe_flange_" + side, root)
        wall, front, bore, floor, bolts = mouth_parts()
        finish("pipe_flange_%s_ring" % side, turned(wall, turn), BRASS, flange, mat, smooth=True, sharp=35.0)
        finish("pipe_flange_%s_front" % side, turned(front, turn), BRASS, flange, mat, bevel=0.003, smooth=True, sharp=35.0)
        finish("pipe_flange_%s_bore" % side, turned(bore, turn), BRASS_DARK, flange, mat, smooth=True, sharp=35.0)
        finish("pipe_flange_%s_floor" % side, turned(floor, turn), NEXUS_DARK, flange, mat, smooth=False)
        finish("pipe_flange_%s_bolts" % side, turned(bolts, turn), BRASS_LIGHT, flange, mat, smooth=False)
    support = empty("pipe_support", root)
    finish("pipe_support_foot", prism_z(0.15, 0.0, 0.03, 6, 0.0), NEXUS_DARK, support, mat, bevel=0.006, smooth=False)
    finish("pipe_support_post", prism_z(0.06, 0.03, PIPE_Z - TUBE_R * 0.8, 6, 0.0), NEXUS, support, mat, smooth=False)
    clamp = empty("pipe_clamp_ew", root)
    finish("pipe_clamp_ew_ring", tube_x(TUBE_R * 1.12, -0.035, 0.035, True), BRASS, clamp, mat, smooth=True, sharp=35.0)
    clamp = empty("pipe_clamp_ns", root)
    finish("pipe_clamp_ns_ring", turned(tube_x(TUBE_R * 1.12, -0.035, 0.035, True), 1), BRASS, clamp, mat, smooth=True, sharp=35.0)


def build():
    clear_previous()
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    root.empty_display_type = "PLAIN_AXES"
    bpy.context.collection.objects.link(root)
    build_pieces(root, mat)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children_recursive if o.type == "MESH")
    print(ROOT, tris, "triángulos (todas las piezas)")


build()
